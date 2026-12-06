extends RefCounted
## Converts Task 06's validated LayeredRoute.spans to Task 07 build inputs.

const RoadSegment = preload("road_surface_segment.gd")
const PANEL_LENGTH_M := 2.5


## Pass consecutive spans from the same layer. Keep their original diagonal
## so paint uses the exact assembled deck. The first authored ID seeds paint.
static func paint_surface(spans: Array[Dictionary]) -> RoadSegment:
    if spans.is_empty():
        return null
    var layer: StringName = spans[0].layer
    var arcs := PackedFloat32Array()
    var left := PackedVector3Array()
    var right := PackedVector3Array()
    var normals := PackedVector3Array()
    for span in spans:
        var a: Vector3 = span.l0
        var b: Vector3 = span.r0
        var c: Vector3 = span.l1
        var d: Vector3 = span.r1
        var start_normal := (b - a).cross(c - a).normalized()
        var end_normal := (d - b).cross(c - b).normalized()
        if StringName(span.layer) != layer:
            return null
        if arcs.is_empty():
            arcs.append(span.arc)
            left.append(a)
            right.append(b)
            normals.append(start_normal)
        elif not is_equal_approx(arcs[-1], span.arc) or not left[-1].is_equal_approx(a) \
                or not right[-1].is_equal_approx(b):
            return null
        else:
            normals[-1] = (normals[-1] + start_normal).normalized()
        arcs.append(span.arc + span.length)
        left.append(c)
        right.append(d)
        normals.append(end_normal)
    return RoadSegment.new(StringName(spans[0].id), layer, arcs, left, right, normals)


## Subdivide a single authored span along its exact edge rails for modular
## barriers. Resolve a contact subspan with snapshot.span_at(contact.arc_m).
## Barrier row subdivisions never feed the asphalt paint builder.
static func barrier_surface(span: Dictionary) -> RoadSegment:
    var count := maxi(1, ceili(span.length / PANEL_LENGTH_M))
    var a: Vector3 = span.l0
    var b: Vector3 = span.r0
    var c: Vector3 = span.l1
    var d: Vector3 = span.r1
    var first_normal := (b - a).cross(c - a).normalized()
    var last_normal := (d - b).cross(c - b).normalized()
    var arcs := PackedFloat32Array()
    var left := PackedVector3Array()
    var right := PackedVector3Array()
    var normals := PackedVector3Array()
    for i in range(count + 1):
        var t := float(i) / count
        arcs.append(span.arc + t * span.length)
        left.append(a.lerp(c, t))
        right.append(b.lerp(d, t))
        normals.append(first_normal.lerp(last_normal, t).normalized())
    return RoadSegment.new(StringName(span.id), StringName(span.layer), arcs, left, right, normals)
