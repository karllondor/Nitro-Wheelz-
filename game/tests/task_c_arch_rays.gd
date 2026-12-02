extends SceneTree
## Side-on cross-sections of the actual RYU casting triangles. Rays through
## wheel volumes include all four mounted wheels at their factory transforms.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const WIDTH := 256
const HEIGHT := 144

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var car := CARS.make("blue") as NitroGlbCar
    root.add_child(car)
    var body := car.body.find_child("RYU32_Body", true, false) as MeshInstance3D
    var installed := body.get_node_or_null("Body shadow") as MeshInstance3D
    if installed == null or installed.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
        printerr("Missing RYU shadow-only geometry")
        quit(1)
        return
    var complete := _bvh(body, false)
    var coarse := _bvh(body, true)
    var candidate := _bvh(installed, false)
    var wheel_faces := PackedVector3Array()
    for wheel in car.rolling_wheels:
        for mesh in wheel.find_children("*", "MeshInstance3D", true, false):
            if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
                printerr("Animated wheel caster missing")
                quit(1)
                return
            wheel_faces.append_array(_triangles(mesh, false))
    var wheels := TriangleMesh.new()
    wheels.create_from_faces(wheel_faces)
    var original_misses := 0
    var fixed_misses := 0
    var reference_open := 0
    var open_preserved := 0
    var out := OS.get_environment("OUT_DIR")
    if not out.is_empty():
        DirAccess.make_dir_recursive_absolute(out)
    for angle in [10, 17, 45]:
        var directions := Vector3(cos(deg_to_rad(angle)), sin(deg_to_rad(angle)), 0)
        var map := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
        var counts := [0, 0, 0, 0, 0, 0]
        for v in HEIGHT:
            for u in WIDTH:
                var z := lerpf(-2.45, 2.45, (u + 0.5) / WIDTH)
                var y := lerpf(1.55, -0.75, (v + 0.5) / HEIGHT)
                var ray := Vector3(0, y, z) - directions * 4
                var wheel_hit := not wheels.intersect_ray(ray, directions).is_empty()
                var real := wheel_hit or not complete.intersect_ray(ray, directions).is_empty()
                var old := wheel_hit or not coarse.intersect_ray(ray, directions).is_empty()
                var fixed := wheel_hit or not candidate.intersect_ray(ray, directions).is_empty()
                var arch := minf(absf(z + 1.2325), absf(z - 1.3825)) <= 0.45 and y < 0.82 and y > -0.3
                if arch:
                    counts[0] += int(real and not old)
                    counts[1] += int(real and not fixed)
                    counts[2] += int(not real)
                    counts[3] += int(not real and not fixed)
                    counts[4] += int(not real and old)
                    counts[5] += int(wheel_hit)
                var colour := Color("#273348") if real else Color("#f7f4e9")
                if old != real and fixed == real:
                    colour = Color("#21aa83")
                if fixed != real:
                    colour = Color("#d95546")
                map.set_pixel(u,v,colour)
        print("ARCH degrees=", angle, " coarse_missed=", counts[0], " fixed_missed=", counts[1],
            " physical_clear=", counts[2], " clear_preserved=", counts[3], " coarse_extra=", counts[4], " wheel_hits=", counts[5])
        original_misses += counts[0]
        fixed_misses += counts[1]
        reference_open += counts[2]
        open_preserved += counts[3]
        if not out.is_empty():
            map.save_png(out.path_join("arch-%d.png" % angle))
    car.free()
    if original_misses <= fixed_misses or open_preserved < 0.99 * reference_open or reference_open == 0:
        printerr("FAIL: RYU arch reference or clearance")
        quit(1)
        return
    print("PASS: RYU side-on opaque ray coverage improves and valid clearance persists")
    quit()

func _bvh(node: MeshInstance3D, coarse: bool) -> TriangleMesh:
    var bvh := TriangleMesh.new()
    bvh.create_from_faces(_triangles(node, coarse))
    return bvh

func _triangles(node: MeshInstance3D, coarse: bool) -> PackedVector3Array:
    var result := PackedVector3Array()
    var src := ImporterMesh.from_mesh(node.mesh)
    for s in src.get_surface_count():
        if src.get_surface_name(s) == "NW_Glass":
            continue
        var arrays := src.get_surface_arrays(s)
        var positions: PackedVector3Array = node.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
        var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
        if coarse and src.get_surface_lod_count(s) > 0:
            indices = src.get_surface_lod_indices(s, src.get_surface_lod_count(s) - 1)
        for index in indices:
            result.append(positions[index])
    return result
