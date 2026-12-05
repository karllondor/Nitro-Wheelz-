extends RefCounted
## Render-only Japanese public-road paint. The caller supplies the region
## and road usage separately from the surface, so theme alone cannot enable it.

const RoadSegment = preload("road_surface_segment.gd")
const TransverseLane = preload("touge_transverse_lane.gd")
const PAINT_SHADER = preload("touge_paint.gdshader")
const WARNING_MASK = preload("slow_warning_mask.png")

enum RedTreatment { MIXED, BANDS, CONTINUOUS }
enum TextVariant { NONE, SPARSE }
enum PaintLane { RED_OUTSIDE, WHITE_BLOCKS, WHITE_HATCH }

const WHITE := Color("#d5d2c4")
const AMBER := Color("#b77944")
const RED := Color("#823938")
const RED_PAVEMENT := Color("#773537")
const MAX_RED_RADIUS := 34.0
const MAX_HATCH_RADIUS := 23.0
const MIN_TURN_ARC := 7.0
const RED_WIDTH_M := 1.08
const RED_PITCH_M := 3.12
const HATCH_WIDTH_M := 0.27
const HATCH_PITCH_M := 2.42
const WARNING_LENGTH_M := 5.4
const WARNING_SPACING := 150.0


class Profile:
    var seed: int = 0
    var red_treatment := RedTreatment.MIXED
    var text_variant := TextVariant.NONE
    var amber_center: bool = true
    ## Increasing arc is the forward direction. A Japanese two-way road
    ## approaches in its left lane from either direction.
    var travel_direction: int = 1


static func build(road: RoadSegment, region: StringName, usage: StringName,
        profile: Profile = null, reserved_arcs: Array[Vector2] = []) -> MeshInstance3D:
    if region != &"jp_touge" or usage != &"touge" or road == null or not road.is_valid():
        return null
    if profile == null:
        profile = Profile.new()

    var batch := SurfaceTool.new()
    batch.begin(Mesh.PRIMITIVE_TRIANGLES)
    var first := road.arcs[0]
    var last := road.arcs[-1]
    var exclusions := _merge_exclusions(reserved_arcs, first, last)
    _strip(batch, road, first, last, 0.020, 0.035, WHITE, exclusions)
    _strip(batch, road, first, last, 0.965, 0.980, WHITE, exclusions)
    if profile.amber_center:
        _strip(batch, road, first, last, 0.492, 0.508, AMBER, exclusions)

    var rng := RandomNumberGenerator.new()
    rng.seed = profile.seed ^ hash(road.segment_id) ^ hash(road.layer_id)
    var turns := _turns(road)
    var next_warning := first
    var lanes := {}
    var last_red := Vector2(first, first)
    for index in turns.size():
        var turn := turns[index]
        var start := maxf(first, turn.x - 4.0)
        var end := minf(last, turn.y + 1.0)
        var inner := int(signf(turn.z))
        var outer_lane := Vector2(0.081, 0.466) if inner > 0 else Vector2(0.534, 0.919)
        var choice := rng.randi_range(0, 1)
        var red_start := maxf(start, last_red.x if inner > 0 else last_red.y)
        var red_end := maxf(red_start, end)
        if profile.red_treatment == RedTreatment.CONTINUOUS \
                or (profile.red_treatment == RedTreatment.MIXED and choice == 1):
            _strip(batch, road, red_start, end, outer_lane.x, outer_lane.y, RED_PAVEMENT, exclusions)
        else:
            var lane := _lane(road, -inner, PaintLane.RED_OUTSIDE, lanes)
            red_end = _strokes(batch, lane, Vector2(red_start, end),
                RED_WIDTH_M, RED_PITCH_M, 0.0, RED, exclusions)
        if inner > 0:
            last_red.x = red_end
        else:
            last_red.y = red_end
        _white_warnings(batch, road, turn, inner, lanes, exclusions)

        var direction := 1 if profile.travel_direction >= 0 else -1
        var text_start := start - 11.0 if direction > 0 else end + 4.0
        var text_end := text_start + WARNING_LENGTH_M
        var previous_end := first if index == 0 else turns[index - 1].y + 1.0
        var following_start := last if index + 1 == turns.size() else turns[index + 1].x - 4.0
        if profile.text_variant == TextVariant.SPARSE and absf(turn.z) >= 1.0 / MAX_HATCH_RADIUS \
                and text_start >= maxf(next_warning, previous_end) and text_end <= following_start \
                and not _overlaps(text_start, text_end, exclusions):
            var low := 0.14 if direction > 0 else 0.62
            var width := 0.24
            _patch(batch, road, _quad(text_start, text_end, low, low + width), WHITE,
                Rect2(text_start, low, WARNING_LENGTH_M, width), direction)
            next_warning = text_end + WARNING_SPACING

    var mesh := batch.commit()
    if mesh == null or mesh.get_surface_count() == 0:
        return null
    var material := ShaderMaterial.new()
    material.shader = PAINT_SHADER
    material.set_shader_parameter("warning_mask", WARNING_MASK)
    var instance := MeshInstance3D.new()
    instance.name = "Touge road paint"
    instance.mesh = mesh
    instance.material_override = material
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return instance


## Arc-local horizontal curvature. A run ends at a straight or at an
## inflection, so S-curves choose the outside independently on each turn.
static func _turns(road: RoadSegment) -> Array[Vector3]:
    var turns: Array[Vector3] = []
    var start := 0.0
    var end := 0.0
    var peak := 0.0
    for i in range(1, road.arcs.size() - 1):
        var incoming := road.center(i) - road.center(i - 1)
        var outgoing := road.center(i + 1) - road.center(i)
        var angle := Vector2(incoming.x, incoming.z).angle_to(Vector2(outgoing.x, outgoing.z))
        var spacing := (road.arcs[i + 1] - road.arcs[i - 1]) * 0.5
        var curvature := angle / spacing
        var active := absf(curvature) >= 1.0 / MAX_RED_RADIUS
        if absf(peak) > 0.0 and (not active or signf(peak) != signf(curvature)):
            if end - start >= MIN_TURN_ARC:
                turns.append(Vector3(start, end, peak))
            peak = 0.0
        if active:
            if is_zero_approx(peak):
                start = (road.arcs[i - 1] + road.arcs[i]) * 0.5
            end = (road.arcs[i] + road.arcs[i + 1]) * 0.5
            if absf(curvature) > absf(peak):
                peak = curvature
    if absf(peak) > 0.0 and end - start >= MIN_TURN_ARC:
        turns.append(Vector3(start, end, peak))
    return turns


static func _white_warnings(batch: SurfaceTool, road: RoadSegment, turn: Vector3, side: int,
        lanes: Dictionary, exclusions: Array[Vector2]) -> void:
    var angle := deg_to_rad(38.0) * side
    var hatch_start := turn.x + 7.0
    var blocks := _lane(road, side, PaintLane.WHITE_BLOCKS, lanes)
    _strokes(batch, blocks, Vector2(turn.x, minf(hatch_start, turn.y)),
        0.40, 2.0, angle, WHITE, exclusions)
    if absf(turn.z) >= 1.0 / MAX_HATCH_RADIUS:
        var hatch := _lane(road, side, PaintLane.WHITE_HATCH, lanes)
        _strokes(batch, hatch, Vector2(hatch_start, turn.y - 1.5),
            HATCH_WIDTH_M, HATCH_PITCH_M, angle, WHITE, exclusions)


static func _lane(road: RoadSegment, side: int, pattern: PaintLane, lanes: Dictionary) -> TransverseLane:
    var key := Vector2i(side, pattern)
    if lanes.has(key):
        return lanes[key]
    var bounds := PackedVector2Array()
    for i in road.arcs.size():
        var width := road.left[i].distance_to(road.right[i])
        var left_bounds := Vector2(0.16, 0.26)
        match pattern:
            PaintLane.RED_OUTSIDE:
                left_bounds = Vector2(0.035 + 0.40 / width, 0.492 - 0.24 / width)
            PaintLane.WHITE_HATCH:
                left_bounds = Vector2(0.035 + 0.27 / width, minf(0.27, 0.035 + 1.18 / width))
        if left_bounds.x >= left_bounds.y:
            return null
        bounds.append(left_bounds if side < 0 else Vector2(1.0 - left_bounds.y, 1.0 - left_bounds.x))
    var lane := TransverseLane.new(road, bounds)
    lanes[key] = lane
    return lane


## Pitch is measured on the curved lane centre in 3D. Keep complete
## strokes and drop any on an endpoint, reservation, or preceding stroke.
static func _strokes(batch: SurfaceTool, lane: TransverseLane, route_range: Vector2, width: float,
        pitch: float, angle: float, color: Color, exclusions: Array[Vector2]) -> float:
    var last := route_range.x
    if lane == null or route_range.y <= route_range.x:
        return last
    var station := lane.metres_at(route_range.x) + pitch * 0.5
    var end := lane.metres_at(route_range.y)
    while station < end:
        var stroke := lane.stroke_at(station, width, angle)
        if stroke.is_complete() and stroke.first >= last and stroke.last <= route_range.y \
                and not _overlaps(stroke.first, stroke.last, exclusions):
            for patch in stroke.pieces:
                _emit_polygon(batch, lane.road, patch.span, patch.outline, color, Rect2(), 1)
            last = stroke.last
        station += pitch
    return last


static func _merge_exclusions(ranges: Array[Vector2], first: float, last: float) -> Array[Vector2]:
    var merged: Array[Vector2] = []
    var sorted := ranges.duplicate()
    sorted.sort()
    for interval: Vector2 in sorted:
        var clipped := Vector2(maxf(interval.x, first), minf(interval.y, last))
        if clipped.x >= clipped.y:
            continue
        if not merged.is_empty() and clipped.x <= merged[-1].y:
            merged[-1] = Vector2(merged[-1].x, maxf(merged[-1].y, clipped.y))
        else:
            merged.append(clipped)
    return merged


static func _overlaps(start: float, end: float, exclusions: Array[Vector2]) -> bool:
    for interval in exclusions:
        if start < interval.y and end > interval.x:
            return true
    return false


static func _strip(batch: SurfaceTool, road: RoadSegment, start: float, end: float,
        low: float, high: float, color: Color, exclusions: Array[Vector2]) -> void:
    var cursor := start
    for interval in exclusions:
        if interval.y <= cursor:
            continue
        if interval.x >= end:
            break
        if cursor < interval.x:
            _patch(batch, road, _quad(cursor, interval.x, low, high), color)
        cursor = maxf(cursor, interval.y)
    if cursor < end:
        _patch(batch, road, _quad(cursor, end, low, high), color)


static func _quad(start: float, end: float, low: float, high: float) -> PackedVector2Array:
    return PackedVector2Array([Vector2(start, low), Vector2(end, low),
        Vector2(end, high), Vector2(start, high)])


## Clip in arc/width space to each span and its actual asphalt diagonal. UVs
## for the warning are derived after clipping, so both halves share the stencil.
static func _patch(batch: SurfaceTool, road: RoadSegment, outline: PackedVector2Array,
        color: Color, warning: Rect2 = Rect2(), direction: int = 1) -> void:
    var first := INF
    var last := -INF
    for point in outline:
        first = minf(first, point.x)
        last = maxf(last, point.x)
    for i in range(road.span_at(first), road.span_at(last) + 1):
        var start := road.arcs[i]
        var length := road.arcs[i + 1] - start
        var local := PackedVector2Array()
        for point in outline:
            local.append(Vector2((point.x - start) / length, point.y))
        local = TransverseLane.clip(local, Vector2(-1, 0), 0.0)
        local = TransverseLane.clip(local, Vector2(1, 0), 1.0)
        for upper in [false, true]:
            var polygon := TransverseLane.clip_triangle(local, road, i, upper)
            _emit_polygon(batch, road, i, polygon, color, warning, direction)


static func _emit_polygon(batch: SurfaceTool, road: RoadSegment, i: int,
        polygon: PackedVector2Array, color: Color, warning: Rect2, direction: int) -> void:
    var start := road.arcs[i]
    var length := road.arcs[i + 1] - start
    for j in range(1, polygon.size() - 1):
        var a := polygon[j]
        var b := polygon[j + 1]
        var cross := (a - polygon[0]).cross(b - polygon[0])
        if absf(cross) < 0.0000001:
            continue
        for uv: Vector2 in [polygon[0], a if cross > 0.0 else b, b if cross > 0.0 else a]:
            var sample_uv := Vector2(-1, -1)
            if warning.has_area():
                var along := inverse_lerp(warning.position.x, warning.end.x, start + uv.x * length)
                var across := inverse_lerp(warning.position.y, warning.end.y, uv.y)
                sample_uv = Vector2(across, 1.0 - along) if direction > 0 \
                    else Vector2(1.0 - across, along)
                sample_uv = sample_uv.clamp(Vector2.ZERO, Vector2.ONE)
            batch.set_uv(sample_uv)
            batch.set_color(color)
            batch.set_normal(road.normal_at(i, uv.x))
            batch.add_vertex(road.surface_point(i, uv))
