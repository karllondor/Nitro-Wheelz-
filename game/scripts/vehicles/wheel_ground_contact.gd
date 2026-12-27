extends RefCounted
## Suspend the visual uprights against the triangles that draw the asphalt.
## Body pose stays in the recorded/physics coordinate system.
var car: Node3D
var wheels: Array[Node3D] = []
var uprights: Array[Node3D] = []
var rest := PackedVector3Array()
var profiles: Array[PackedVector2Array] = []
var radii := PackedFloat32Array()
var rear: Array[Node3D] = []
var segment := -1

func bind(body: Node3D) -> void:
    car = body
    for roll: Node3D in body.rolling_wheels:
        var upright := roll.get_parent_node_3d()
        if body is NitroGlbCar:
            upright = upright.get_parent_node_3d() # Camber and caliper move together.
        wheels.append(roll)
        uprights.append(upright)
        rest.append(upright.position)
        profiles.append(_tyre_profile(roll))
        var radius := float(roll.get_meta("radius", 0.0))
        if radius <= 0:
            radius = body.WHEEL_RADIUS_M
        radii.append(radius)
        if upright not in body.front_wheels:
            rear.append(roll)
    rear.sort_custom(func(a, b): return body.to_local(a.global_position).x < body.to_local(b.global_position).x)

## The outer radius varies across the tread and sidewall. Measure the rolling
## mesh once, including the fitted GLB scale and the left wheel's mirror.
static func _tyre_profile(roll: Node3D) -> PackedVector2Array:
    var sections := {}
    var inverse := roll.global_transform.affine_inverse()
    for mesh: MeshInstance3D in roll.find_children("*", "MeshInstance3D", true, false):
        if not mesh.visible or not mesh.mesh or mesh.visibility_range_begin > 0:
            continue
        var xf := inverse * mesh.global_transform
        for s in mesh.mesh.get_surface_count():
            var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
            for vertex in vertices:
                var p := xf * vertex
                var x := snappedf(p.x, 0.0001)
                sections[x] = maxf(sections.get(x, 0.0), Vector2(p.y, p.z).length())
    var points := PackedVector2Array()
    for x in sections:
        points.append(Vector2(x, sections[x]))
    return Geometry2D.convex_hull(points) if points.size() > 2 else points

func fit(track: NitroDriftTrack) -> void:
    if track.centerline.size() < 2:
        return
    var last := track._segment_count()
    for i in wheels.size():
        var upright := uprights[i]
        upright.position = rest[i]
        var roll := wheels[i]
        var hub := roll.global_position
        var p := Vector2(hub.x, hub.z)
        var plane := Plane()
        # Neighbouring wheels normally share one segment or span a join.
        for attempt in 2:
            if segment < 0 or attempt == 1:
                segment = int(track.sample_info(p).index)
            for offset in [0, -1, 1, -2, 2]:
                var j := segment + int(offset)
                if track.closed_loop:
                    j = posmod(j, last)
                elif j < 0 or j >= last:
                    continue
                plane = track.asphalt_plane(j, p)
                if plane.normal.y > 0:
                    segment = j
                    break
            if plane.normal.y > 0:
                break
        if plane.normal.y <= 0:
            continue
        var basis := roll.global_basis
        var axial := plane.normal.dot(basis.x)
        var radial := Vector2(plane.normal.dot(basis.y), plane.normal.dot(basis.z)).length()
        var support := -INF
        for section in profiles[i]:
            support = maxf(support, section.y * radial - section.x * axial)
        if not is_finite(support):
            support = radii[i] * radial
        var lift := (support - plane.distance_to(hub)) / plane.normal.y
        upright.global_position += Vector3.UP * lift
