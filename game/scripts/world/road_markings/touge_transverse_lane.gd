extends RefCounted
## Arc length along the painted lane, with bands cut by parallel world-space
## planes. Road coordinates are used only to clip to the actual asphalt.

const RoadSegment = preload("road_surface_segment.gd")
const TANGENT_SAMPLE_M := 0.65
const CORNER_EPSILON := 0.002


class Patch:
    var span: int
    var outline: PackedVector2Array

    func _init(road_span: int, polygon: PackedVector2Array) -> void:
        span = road_span
        outline = polygon


class Stroke:
    var pieces: Array[Patch] = []
    var first := INF
    var last := -INF
    var corners := 0

    func is_complete() -> bool:
        return corners == 15


var road: RoadSegment
var bounds: PackedVector2Array
var _road_arcs := PackedFloat32Array()
var _lane_arcs := PackedFloat32Array()
var _points := PackedVector3Array()


func _init(surface: RoadSegment, lane_bounds: PackedVector2Array) -> void:
    road = surface
    bounds = lane_bounds
    _sample(0, 0.0)
    for i in range(road.arcs.size() - 1):
        # The lane centre changes direction at the real asphalt diagonal.
        var u0 := _middle(i)
        var u1 := _middle(i + 1)
        var crossing := u0 / (1.0 - u1 + u0) if road.uses_reverse_diagonal(i) \
            else (1.0 - u0) / (1.0 + u1 - u0)
        if crossing > 0.0001 and crossing < 0.9999:
            _sample(i, crossing)
        _sample(i, 1.0)


func metres_at(route_arc: float) -> float:
    var i := _interval(_road_arcs, route_arc)
    var t := clampf(inverse_lerp(_road_arcs[i], _road_arcs[i + 1], route_arc), 0.0, 1.0)
    return lerpf(_lane_arcs[i], _lane_arcs[i + 1], t)


func stroke_at(lane_arc: float, width: float, angle: float = 0.0) -> Stroke:
    var stroke := Stroke.new()
    var i := _interval(_lane_arcs, lane_arc)
    var t := clampf(inverse_lerp(_lane_arcs[i], _lane_arcs[i + 1], lane_arc), 0.0, 1.0)
    var origin := _points[i].lerp(_points[i + 1], t)
    var route_arc := lerpf(_road_arcs[i], _road_arcs[i + 1], t)
    var middle_span := road.span_at(route_arc)
    var tangent := (_center_at(route_arc + TANGENT_SAMPLE_M) - _center_at(route_arc - TANGENT_SAMPLE_M)).normalized()
    if not is_zero_approx(angle):
        var up := road.normal_at(middle_span, road.fraction_at(middle_span, route_arc))
        tangent = tangent.rotated(up, angle)

    var half_width := width * 0.5
    if not _append_span(stroke, middle_span, origin, tangent, half_width):
        return stroke
    # Follow the local mesh run in both directions. A distant leg of a
    # hairpin can intersect the same planes after the local paint ends.
    for j in range(middle_span - 1, -1, -1):
        if not _crosses_station(j + 1, origin, tangent, half_width) \
                or not _append_span(stroke, j, origin, tangent, half_width):
            break
    for j in range(middle_span + 1, road.arcs.size() - 1):
        if not _crosses_station(j, origin, tangent, half_width) \
                or not _append_span(stroke, j, origin, tangent, half_width):
            break
    return stroke


func _middle(i: int) -> float:
    return (bounds[i].x + bounds[i].y) * 0.5


func _sample(i: int, t: float) -> void:
    var u := lerpf(_middle(i), _middle(i + 1), t)
    var point := road.surface_point(i, Vector2(t, u))
    var lane_arc := 0.0 if _points.is_empty() else _lane_arcs[-1] + _points[-1].distance_to(point)
    _lane_arcs.append(lane_arc)
    _road_arcs.append(lerpf(road.arcs[i], road.arcs[i + 1], t))
    _points.append(point)


func _center_at(route_arc: float) -> Vector3:
    var i := road.span_at(route_arc)
    return road.center(i).lerp(road.center(i + 1), road.fraction_at(i, route_arc))


static func _interval(stations: PackedFloat32Array, station: float) -> int:
    return clampi(stations.bsearch(station, false) - 1, 0, stations.size() - 2)


func _crosses_station(i: int, origin: Vector3, tangent: Vector3, half_width: float) -> bool:
    var across := road.right[i] - road.left[i]
    var low := (road.left[i] + across * bounds[i].x - origin).dot(tangent)
    var high := (road.left[i] + across * bounds[i].y - origin).dot(tangent)
    return minf(low, high) < half_width and maxf(low, high) > -half_width


func _append_span(stroke: Stroke, i: int, origin: Vector3, tangent: Vector3, half_width: float) -> bool:
    var a := bounds[i]
    var b := bounds[i + 1]
    var lane := PackedVector2Array([Vector2(0, a.x), Vector2(1, b.x),
        Vector2(1, b.y), Vector2(0, a.y)])
    var before := stroke.pieces.size()
    for upper in [false, true]:
        var triangle := clip_triangle(lane, road, i, upper)
        var projection := _project_triangle(i, upper, origin, tangent)
        var axis := Vector2(projection.x, projection.y)
        var outline := clip(clip(triangle, axis, half_width - projection.z),
            -axis, half_width + projection.z)
        if not _has_area(outline):
            continue
        stroke.pieces.append(Patch.new(i, outline))
        for uv in outline:
            var arc := lerpf(road.arcs[i], road.arcs[i + 1], uv.x)
            stroke.first = minf(stroke.first, arc)
            stroke.last = maxf(stroke.last, arc)
            var rail := a.lerp(b, uv.x)
            var side := 0
            if absf(uv.y - rail.x) < 0.00001:
                side = 1
            elif absf(uv.y - rail.y) < 0.00001:
                side = 2
            var along := uv.dot(axis) + projection.z
            if absf(along + half_width) < CORNER_EPSILON:
                stroke.corners |= side
            elif absf(along - half_width) < CORNER_EPSILON:
                stroke.corners |= side << 2
    return stroke.pieces.size() > before


static func _has_area(outline: PackedVector2Array) -> bool:
    for i in range(1, outline.size() - 1):
        if absf((outline[i] - outline[0]).cross(outline[i + 1] - outline[0])) > 0.0000001:
            return true
    return false


## Signed distance to the band centre plane is affine on each asphalt
## triangle. An affine clip preserves a single cut across the shared edges.
func _project_triangle(i: int, upper: bool, origin: Vector3, tangent: Vector3) -> Vector3:
    var a := road.left[i]
    var b := road.right[i]
    var c := road.left[i + 1]
    var d := road.right[i + 1]
    var along: Vector3
    var across: Vector3
    if road.uses_reverse_diagonal(i):
        along = d - b if upper else c - a
        across = b - a if upper else d - c
    elif upper:
        along = d - b
        across = d - c
        a = d - along - across
    else:
        along = c - a
        across = b - a
    return Vector3(tangent.dot(along), tangent.dot(across), tangent.dot(a - origin))


static func clip_triangle(outline: PackedVector2Array, surface: RoadSegment,
        i: int, upper: bool) -> PackedVector2Array:
    var normal := Vector2(-1, 1) if surface.uses_reverse_diagonal(i) else Vector2(1, 1)
    var limit := 0.0 if surface.uses_reverse_diagonal(i) else 1.0
    var side := -1.0 if upper else 1.0
    return clip(outline, normal * side, limit * side)


static func clip(polygon: PackedVector2Array, normal: Vector2, limit: float) -> PackedVector2Array:
    var clipped := PackedVector2Array()
    if polygon.is_empty():
        return clipped
    var previous := polygon[-1]
    var distance := previous.dot(normal) - limit
    for point in polygon:
        var next_distance := point.dot(normal) - limit
        if (distance < 0.0) != (next_distance < 0.0):
            clipped.append(previous.lerp(point, distance / (distance - next_distance)))
        if next_distance <= 0.0:
            clipped.append(point)
        previous = point
        distance = next_distance
    return clipped
