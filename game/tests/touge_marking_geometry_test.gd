extends SceneTree
## Measure the actual committed paint triangles on an uneven, rolled hairpin.

const Markings = preload("res://scripts/world/road_markings/touge_markings.gd")
const Road = Markings.RoadSegment
const Route = preload("res://scripts/world/touge_lab/touge_lab_route.gd")
const RADIUS := 15.0
const GRADE := 0.14
const ARC_START := 7.0
const TANGENT_WINDOW := 0.65
const WIDTH := 1.08
const PITCH := 3.12

var failures := 0


func _initialize() -> void:
    var road := _hairpin()
    var profile := Markings.Profile.new()
    profile.red_treatment = Markings.RedTreatment.BANDS
    var paint := Markings.build(road, &"jp_touge", &"touge", profile)
    var reserved := Vector2(21.0, 23.0)
    var masked := Markings.build(road, &"jp_touge", &"touge", profile, [reserved])
    if paint == null or masked == null:
        push_error("Expected a paint mesh on the banked geometry fixture")
        quit(1)
        return

    var bands := _paint_components(paint.mesh, Markings.RED)
    var masked_bands := _paint_components(masked.mesh, Markings.RED)
    _check(bands.size() >= 15, "Curved lane should carry a complete sequence of red bands")
    _check(masked_bands.size() < bands.size(), "Reservation did not remove a band")
    for band in masked_bands:
        _check(bands.has(band), "Reservation clipped or repositioned a red band")
    _measure_bands(road, bands)
    _verify_surface(road, paint)
    _measure_hatch(road)
    _measure_entry_warnings()
    _verify_hairpin_entry_count()
    paint.free()
    masked.free()
    if failures == 0:
        print("PASS: 3D lane pitch, world-metre band width, perpendicular cuts, hatching and asphalt seams")
    else:
        print("FAIL: %d Touge geometry assertions" % failures)
    quit(0 if failures == 0 else 1)


func _hairpin() -> Road:
    var arcs := PackedFloat32Array()
    var left := PackedVector3Array()
    var right := PackedVector3Array()
    var normals := PackedVector3Array()
    var diagonals := PackedByteArray()
    var distance := 0.0
    var samples := [0.38, 1.78, 0.78, 1.05]
    while distance <= PI * RADIUS + 0.02:
        var angle := distance / RADIUS
        var out := Vector3(cos(angle), 0.0, sin(angle))
        var along := Vector3(-sin(angle), 0.0, cos(angle))
        var center := out * RADIUS + Vector3.UP * (9.0 + GRADE * distance)
        var half_width := 4.9 + 0.6 * sin(angle * 2.0)
        var bank := 0.52 + 0.08 * cos(angle)
        var rail := out * half_width + along * (0.30 * sin(angle * 3.0)) + Vector3.UP * bank
        arcs.append(ARC_START + distance * sqrt(1.0 + GRADE * GRADE))
        left.append(center + rail)
        right.append(center - rail)
        normals.append(along.cross(rail).normalized())
        if arcs.size() > 1:
            diagonals.append(arcs.size() % 2)
        distance += samples[(arcs.size() - 1) % samples.size()]
    return Road.new(&"rolled-hairpin", &"upper", arcs, left, right, normals, diagonals)


func _paint_components(mesh: Mesh, color: Color) -> Array[Dictionary]:
    var data := mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
    var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
    var points := {}
    var links := {}
    var target_color := color.to_html(false)
    for i in range(0, vertices.size(), 3):
        if colors[i].to_html(false) != target_color:
            continue
        var triangle: Array[Vector3i] = []
        for k in 3:
            var p := vertices[i + k]
            var key := Vector3i((p * 1000.0).round())
            triangle.append(key)
            points[key] = p
            if not links.has(key):
                links[key] = []
        for key in triangle:
            links[key].append_array(triangle)
    var components: Array[Dictionary] = []
    var visited := {}
    for key in points:
        if visited.has(key):
            continue
        var component := {}
        var pending := [key]
        visited[key] = true
        while not pending.is_empty():
            var point: Vector3i = pending.pop_back()
            component[point] = points[point]
            for neighbor in links[point]:
                if not visited.has(neighbor):
                    pending.append(neighbor)
                    visited[neighbor] = true
        components.append(component)
    return components


func _measure_bands(road: Road, bands: Array[Dictionary]) -> void:
    var lane := Markings._lane(road, -1, Markings.PaintLane.RED_OUTSIDE, {})
    for i in road.arcs.size():
        var width := road.left[i].distance_to(road.right[i])
        _check(absf((lane.bounds[i].x - 0.035) * width - 0.40) < 0.0001
            and absf((0.492 - lane.bounds[i].y) * width - 0.24) < 0.0001,
            "Band rail clearance changed with the road width or banking")
    var measured_stations := PackedFloat32Array()
    var crossed_joint := false
    for band in bands:
        var mean := Vector3.ZERO
        for v: Vector3 in band.values():
            mean += v
        mean /= band.size()
        var route_guess := ARC_START + atan2(mean.z, mean.x) * RADIUS * sqrt(1.0 + GRADE * GRADE)
        var lane_guess := lane.metres_at(route_guess)
        var station := (roundf((lane_guess - PITCH * 0.5) / PITCH) + 0.5) * PITCH
        measured_stations.append(station)
        var i := clampi(lane._lane_arcs.bsearch(station) - 1, 0, lane._lane_arcs.size() - 2)
        var t := inverse_lerp(lane._lane_arcs[i], lane._lane_arcs[i + 1], station)
        var route_arc := lerpf(lane._road_arcs[i], lane._road_arcs[i + 1], t)
        var origin := lane._points[i].lerp(lane._points[i + 1], t)
        var cut := lane.stroke_at(station, WIDTH)
        crossed_joint = crossed_joint or road.span_at(cut.first) != road.span_at(cut.last)
        var tangent := (_center(road, route_arc + TANGENT_WINDOW)
            - _center(road, route_arc - TANGENT_WINDOW)).normalized()
        var near_edge := 0
        var far_edge := 0
        for v: Vector3 in band.values():
            var longitudinal := (v - origin).dot(tangent)
            _check(absf(longitudinal) <= WIDTH * 0.5 + 0.002, "Band extends beyond its width plane")
            if absf(longitudinal + WIDTH * 0.5) < 0.002:
                near_edge += 1
            if absf(longitudinal - WIDTH * 0.5) < 0.002:
                far_edge += 1
        _check(near_edge >= 2 and far_edge >= 2, "Band missed a complete perpendicular edge")
    _check(crossed_joint, "Geometry fixture did not exercise a band crossing a mesh join")
    measured_stations.sort()
    for i in range(1, measured_stations.size()):
        _check(absf(measured_stations[i] - measured_stations[i - 1] - PITCH) < 0.002,
            "Red band centres did not follow their 3D lane pitch")


func _center(road: Road, arc: float) -> Vector3:
    var i := road.span_at(arc)
    return road.center(i).lerp(road.center(i + 1), road.fraction_at(i, arc))


func _verify_surface(road: Road, paint: MeshInstance3D) -> void:
    var data := paint.mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
    for i in range(0, vertices.size(), 3):
        var p := (vertices[i] + vertices[i + 1] + vertices[i + 2]) / 3.0
        var hit: Variant = null
        for span in range(road.arcs.size() - 1):
            var a := road.left[span]
            var b := road.right[span]
            var c := road.left[span + 1]
            var d := road.right[span + 1]
            var reverse := road.uses_reverse_diagonal(span)
            var ray := p + Vector3.UP * 2.0
            hit = Geometry3D.ray_intersects_triangle(ray, Vector3.DOWN, a, b, d if reverse else c)
            if hit == null:
                hit = Geometry3D.ray_intersects_triangle(ray, Vector3.DOWN, a if reverse else b, c, d)
            if hit != null and absf(hit.y - p.y) < 0.0002:
                break
        _check(hit != null and absf(hit.y - p.y) < 0.0002, "Paint triangle departed from asphalt")


func _measure_hatch(road: Road) -> void:
    var lane := Markings._lane(road, 1, Markings.PaintLane.WHITE_HATCH, {})
    for arc in [16.0, 22.4, 34.2, 46.5]:
        var hatch := lane.stroke_at(lane.metres_at(arc), 0.27, deg_to_rad(38.0))
        _check(hatch.is_complete(), "Hatch must reach both shoulder rails at full width")
        for piece in hatch.pieces:
            for uv in piece.outline:
                var rails := lane.bounds[piece.span].lerp(lane.bounds[piece.span + 1], uv.x)
                _check(uv.y >= rails.x - 0.00001 and uv.y <= rails.y + 0.00001,
                    "Hatch left the shoulder zone")


func _measure_entry_warnings() -> void:
    var road := Road.new(&"warning-angles", &"ground", PackedFloat32Array([0, 28]),
        PackedVector3Array([Vector3(-4.6, 0, 0), Vector3(-4.6, 0, -28)]),
        PackedVector3Array([Vector3(4.6, 0, 0), Vector3(4.6, 0, -28)]),
        PackedVector3Array([Vector3.UP, Vector3.UP]))
    for side in [-1, 1]:
        var batch := SurfaceTool.new()
        batch.begin(Mesh.PRIMITIVE_TRIANGLES)
        Markings._white_warnings(batch, road, Vector3(3, 24, side / 16.0), side, {}, [])
        var vertices: PackedVector3Array = batch.commit().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        var axis := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(38.0) * side)
        var first_center := Vector3(2.668 * side, 0, -4)
        var pitch := 2.0 * axis.dot(Vector3.FORWARD)
        var edges := PackedInt32Array([0, 0, 0])
        for point in vertices:
            if -point.z > 9.2:
                continue
            var distance := (point - first_center).dot(axis)
            var mark := clampi(roundi(distance / pitch), 0, 2)
            var offset := distance - mark * pitch
            _check(absf(offset) <= 0.2002, "Entry warning did not share the hatch angle")
            if absf(offset + 0.20) < 0.0002:
                edges[mark] |= 1
            if absf(offset - 0.20) < 0.0002:
                edges[mark] |= 2
        _check(edges == PackedInt32Array([3, 3, 3]), "Expected three complete angled entry warnings")


func _verify_hairpin_entry_count() -> void:
    var road := Route.make()
    for turn in Markings._turns(road):
        var side := int(signf(turn.z))
        # Keep the real arc window and disable the following hatches for counting.
        var entry := Vector3(turn.x, turn.y, side / 30.0)
        var batch := SurfaceTool.new()
        batch.begin(Mesh.PRIMITIVE_TRIANGLES)
        Markings._white_warnings(batch, road, entry, side, {}, [])
        _check(_paint_components(batch.commit(), Markings.WHITE).size() == 3,
            "Expected three entry warnings on each fixture hairpin")


func _check(condition: bool, message: String) -> void:
    if not condition:
        failures += 1
        if failures <= 12:
            push_error(message)
