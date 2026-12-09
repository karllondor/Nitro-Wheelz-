extends "res://tests/capture_rendering_quality.gd"
const Studio := preload("res://scenes/replay/studio.tscn")
const Lens := preload("res://scripts/replay/photo_lens.gd")

func _run() -> void:
    var method := RenderingServer.get_current_rendering_method()
    if DisplayServer.get_name() == "headless" or out.is_empty() or method != OS.get_environment("EXPECT_METHOD"):
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    DEV.set_render_quality(DEV.RENDER_QUALITY_NAMES.find("LOW"))
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/harbor_drift_lab.json")
    race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.set_process(false)
    race.replay_recorder.begin(race)
    var take = race.replay_recorder.take
    race.replay_recorder._frame(race, 1.0, 0.0, 0.0, 0.0, race.last_progress, 0.0)
    race.free()
    var studio := Studio.instantiate()
    studio.current_take = take
    root.add_child(studio)
    for i in 19:
        await process_frame
    studio.begin_edit()
    var toggle := studio.bar.find_child("PhotoLens", true, false) as CheckButton
    var ok: bool = studio.state == studio.EDITING and (toggle != null) == Lens.available()
    for enabled in ([false, true] if toggle else [false]):
        if toggle:
            toggle.button_pressed = enabled
        studio._photo()
        var img := await _frame(3)
        ok = ok and studio.state == studio.PHOTO and not studio.bar.visible
        ok = ok and (studio.stage.camera.attributes != null) == enabled
        if img.save_png(out.path_join("preview-on.png" if enabled else "preview-off.png")) != OK:
            ok = false
        studio._tap(Vector2.ZERO)
    studio._finish_edit(false)
    ok = ok and studio.stage.camera.attributes == null and studio.state == studio.PAUSED
    print("PHOTO method=",method," native_option=",toggle != null," restored=",studio.stage.camera.attributes == null," passed=",ok)
    studio.free()
    quit(int(not ok))
