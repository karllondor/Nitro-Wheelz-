extends "res://tests/capture_rendering_quality.gd"
## Use the shipped RYU shadow, the original factory caster, no body caster,
## and a full-detail opaque reference at identical fixed-camera poses.
func _run() -> void:
    if DisplayServer.get_name() == "headless" or out.is_empty():
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    DEV.set_value("developer", "tree_shadows", true)
    DEV.set_value("developer", "shadow_quality", 8)
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/fuji_speedway_short.json")
    ProjectSettings.set_setting("nitro/car_variant", "blue")
    race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    race.set_camera_mode(0, false)
    race._apply_time_of_day(TIME.Preset.DAWN)
    race.race_environment._sun.rotation_degrees.x = -10.0 # Historical C1 fixture.
    _freeze_animation(race)
    _park_at_kerb(822.019679314659)
    if race.race_environment.describe().get("atlas_submitted_px") != 4096:
        quit(1)
        return
    var body := race.car_root.find_child("RYU32_Body", true, false) as MeshInstance3D
    var installed := body.get_node_or_null("Body shadow") as MeshInstance3D
    if installed == null or body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
        printerr("Missing exclusive RYU body caster")
        quit(1)
        return
    var source := ImporterMesh.from_mesh(body.mesh)
    var mesh := ArrayMesh.new()
    for s in source.get_surface_count():
        var name := source.get_surface_name(s)
        if name == "NW_Glass":
            continue
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.get_surface_arrays(s))
        mesh.surface_set_material(mesh.get_surface_count() - 1, body.get_active_material(s))
    var reference := MeshInstance3D.new()
    reference.mesh = mesh
    reference.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
    body.add_child(reference)
    reference.hide()
    var yaw: float = race.car_root.rotation.y
    var failed := false
    var errors := []
    for i in 24:
        race.car_root.rotation.y = yaw + TAU * i / 24.0
        var stem := out.path_join("%02d-" % i)
        installed.show()
        var candidate := await _capture(stem + "candidate")
        installed.hide()
        body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        var original := await _capture(stem + "original")
        var repeat := await _capture(stem + "repeat")
        body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        await _capture(stem + "absent")
        reference.show()
        var detailed := await _capture(stem + "detailed")
        reference.hide()
        # Pixel-wise RGB absolute error over the complete fixed-camera image.
        var baseline_error := _difference(original, detailed)
        var candidate_error := _difference(candidate, detailed)
        var noise := _difference(original, repeat)
        errors.append({"yaw_degrees": i * 15, "original": baseline_error, "candidate": candidate_error, "repeat": noise})
        if noise > 0 or baseline_error <= 0 or candidate_error >= baseline_error:
            failed = true
    var f := FileAccess.open(out.path_join("errors.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify(errors, "  "))
    f.close()
    print("RYU body 24-pose full-detail comparison ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)

func _capture(path: String) -> Image:
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if image.save_png(path + ".png") != OK:
        push_error("Cannot write " + path)
        quit(1)
    return image

func _difference(a: Image, b: Image) -> int:
    var left := a.get_data()
    var right := b.get_data()
    var error := 0
    for i in left.size():
        error += absi(left[i] - right[i])
    return error
