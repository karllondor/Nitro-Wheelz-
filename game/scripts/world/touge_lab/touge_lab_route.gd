extends RefCounted
## An original three-hairpin test route, graded and cross-banked.

const RoadSegment = preload("../road_markings/road_surface_segment.gd")
const HALF_WIDTH := 4.6
const SECTION_LENGTHS := [44.0, PI * 17.0, 58.0, PI * 20.0, 53.0, PI * 15.0, 32.0]


static func make() -> RoadSegment:
    var arcs := PackedFloat32Array([0.0])
    var points := PackedVector2Array([Vector2(-43.0, -52.0)])
    var heading := 0.0
    var turns := [0.0, 1.0 / 17.0, 0.0, -1.0 / 20.0, 0.0, 1.0 / 15.0, 0.0]
    for section in SECTION_LENGTHS.size():
        var step_count := ceili(SECTION_LENGTHS[section] / 2.25)
        var step: float = SECTION_LENGTHS[section] / step_count
        var curvature: float = turns[section]
        for i in step_count:
            var delta := curvature * step
            var chord := step if is_zero_approx(delta) else 2.0 * sin(delta * 0.5) / curvature
            points.append(points[-1] + Vector2.from_angle(heading + delta * 0.5) * chord)
            arcs.append(arcs[-1] + step)
            heading += delta

    var left := PackedVector3Array()
    var right := PackedVector3Array()
    var normals := PackedVector3Array()
    for i in points.size():
        var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
        var across := Vector2(-tangent.y, tangent.x)
        var arc := arcs[i]
        var height := 0.034 * arc + 0.75 * sin(arc * 0.027)
        var bank := 0.19 * sin(arc * 0.058)
        var a := points[i] - across * HALF_WIDTH
        var b := points[i] + across * HALF_WIDTH
        left.append(Vector3(a.x, height - bank, a.y))
        right.append(Vector3(b.x, height + bank, b.y))
        normals.append(Vector3(-across.x * bank / HALF_WIDTH, 1.0,
            -across.y * bank / HALF_WIDTH).normalized())
    return RoadSegment.new(&"fixture", &"mountainside", arcs, left, right, normals)


static func slice(road: RoadSegment, first: int, last: int, id: StringName) -> RoadSegment:
    return RoadSegment.new(id, road.layer_id, road.arcs.slice(first, last + 1),
        road.left.slice(first, last + 1), road.right.slice(first, last + 1),
        road.normals.slice(first, last + 1))


static func nearest(road: RoadSegment, position: Vector2) -> Vector3:
    var nearest_info := Vector3(INF, 0, 0)
    for i in range(road.arcs.size() - 1):
        var from := road.center(i)
        var to := road.center(i + 1)
        var a := Vector2(from.x, from.z)
        var chord := Vector2(to.x, to.z) - a
        var t := clampf((position - a).dot(chord) / chord.length_squared(), 0.0, 1.0)
        var distance_sq := position.distance_squared_to(a + chord * t)
        if distance_sq < nearest_info.x:
            nearest_info = Vector3(distance_sq, i, t)
    nearest_info.x = sqrt(nearest_info.x)
    return nearest_info
