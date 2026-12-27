extends SceneTree
## Validate the committed depth resources against the current import, including
## the distant levels and variant masks that cannot all occur in one screenshot.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var cars: Array[Node3D] = []
    var problem := ""
    for spec in [["red", false], ["white", false], ["white", true]]:
        var car := CARS.make(spec[0], null, spec[1]) as NitroGlbCar
        root.add_child(car)
        cars.append(car)
        problem = _check_body(car)
        if not problem.is_empty():
            break
        car.set_motion(0.2, 8.0, 0.1)
        car.apply_wheels(car.cosmetic)
        for roll in car.rolling_wheels:
            var rim := roll.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
            if rim.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
                problem = "Replacement wheel lost its caster"
        if car.shadow.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
            problem = "Contact plane casts"
        if spec[1]:
            for part in ["FrontBumper", "RearBumper"]:
                var bumper := car.body.find_child(part, true, false) as MeshInstance3D
                if bumper.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
                    problem = "Split bumper lost its independent caster"
        if not problem.is_empty():
            break
    for car in cars:
        car.free()
    await process_frame
    if not problem.is_empty():
        printerr("FAIL: ", problem)
        quit(1)
        return
    print("PASS: simultaneous red, white and split-bumper bodies retain every casting triangle at every imported LOD, independent bumpers, wheel swaps and contact planes")
    quit()

func _check_body(car: NitroGlbCar) -> String:
    var body := car.body.find_child("Lada_2106_Body", true, false) as MeshInstance3D
    var proxy := body.get_node_or_null("Body shadow") as MeshInstance3D
    if proxy == null or proxy.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
        return "Missing shadow-only child of " + car.variant
    if body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not body.visible:
        return "Visible body or original cast mode"
    var visible := ImporterMesh.from_mesh(body.mesh)
    var depth := ImporterMesh.from_mesh(proxy.mesh)
    if visible.get_surface_count() != 3 or depth.get_surface_count() != 2:
        return "Unexpected Lada material layout"
    for s in depth.get_surface_count():
        var original := (body.mesh as ArrayMesh).surface_find_by_name(depth.get_surface_name(s))
        if original < 0 or proxy.get_active_material(s) != body.get_active_material(original):
            return "Depth face culling differs from the original"
        if visible.get_surface_lod_count(original) != depth.get_surface_lod_count(s):
            return "LOD count differs on " + depth.get_surface_name(s)
        var src := visible.get_surface_arrays(original)
        var dst := depth.get_surface_arrays(s)
        var vertices: PackedVector3Array = src[Mesh.ARRAY_VERTEX].duplicate()
        var tags: PackedVector2Array = src[Mesh.ARRAY_TEX_UV2]
        for v in vertices.size():
            if tags[v].x > 0.5 and absf(tags[v].x - car.variant_slot) > 0.25:
                vertices[v] = Vector3.ZERO
        for level in range(-1, depth.get_surface_lod_count(s)):
            var ix: PackedInt32Array = src[Mesh.ARRAY_INDEX]
            var iy: PackedInt32Array = dst[Mesh.ARRAY_INDEX]
            if level >= 0:
                if depth.get_surface_lod_size(s, level) != visible.get_surface_lod_size(original, level):
                    return "LOD selection distance differs"
                ix = visible.get_surface_lod_indices(original, level)
                iy = depth.get_surface_lod_indices(s, level)
            var j := 0
            for i in range(0, ix.size(), 3):
                var a := vertices[ix[i]]
                var b := vertices[ix[i+1]]
                var c := vertices[ix[i+2]]
                if a == b or b == c or c == a:
                    continue
                if j+2 >= iy.size() or a != dst[Mesh.ARRAY_VERTEX][iy[j]] or b != dst[Mesh.ARRAY_VERTEX][iy[j+1]] or c != dst[Mesh.ARRAY_VERTEX][iy[j+2]]:
                    return "%s %s LOD %d mismatched triangle %d" % [car.variant, depth.get_surface_name(s), level, i/3]
                j += 3
            if j != iy.size():
                return "Extra depth geometry"
        print(car.variant, " ", depth.get_surface_name(s), " indices ", src[Mesh.ARRAY_INDEX].size(), " -> ", dst[Mesh.ARRAY_INDEX].size())
    return ""
