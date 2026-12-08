extends "res://tests/task_c_shadow_capture.gd"
## Isolate the PR #142 glass-only caster in the real race on the pinned Fuji section.
func _run() -> void:
    var method := RenderingServer.get_current_rendering_method()
    if DisplayServer.get_name() == "headless" or out.is_empty() or method != OS.get_environment("EXPECT_METHOD"):
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    DEV.set_render_quality(DEV.RENDER_QUALITY_NAMES.find("MEDIUM"))
    DEV.set_value("developer", "atmosphere_clouds", false)
    var rows := {}
    for car in ["e30", "a86_kitsune"]:
        seed(89)
        ProjectSettings.set_setting("nitro/car_variant", car)
        ProjectSettings.set_setting("nitro/selected_track", "res://tracks/fuji_speedway_short.json")
        race = RACE.instantiate()
        root.add_child(race)
        current_scene = race
        race.set_physics_process(false)
        race.set_process(false)
        race.hud.hide()
        race.touch.hide()
        _freeze_animation(race)
        race.set_camera_mode(2, false)
        race._apply_time_of_day(TIME.Preset.DAWN)
        road_centre = true
        _park_at_kerb(822.019679)
        var casters := race.car_root.find_children("Glass shadow", "MeshInstance3D", true, false) as Array[Node]
        if casters.is_empty():
            push_error("Missing glass caster on " + str(car))
            quit(1)
            return
        for state in ["on", "off", "repeat"]:
            for caster in casters:
                caster.visible = state != "off"
            var shot := await _frame(3)
            if shot.save_png(out.path_join(car + "-" + state + ".png")) != OK:
                quit(1)
                return
        rows[car] = {"casters": casters.size(), "car_pose": str(race.car_root.transform),
            "camera": str(root.get_camera_3d().global_transform), "renderer": method}
        race.queue_free()
        await process_frame
        await process_frame
    var f := FileAccess.open(out.path_join("glass.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify(rows, "  "))
    print("PASS: glass caster isolated on ", method)
    quit()
