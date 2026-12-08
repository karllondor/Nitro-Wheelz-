extends "res://tests/task_c_shadow_capture.gd"
## OUT_DIR and EXPECT_METHOD are required. One process per renderer and resolution.
const HARBOR := "res://tracks/harbor_drift_lab.json"
const Lens := preload("res://scripts/replay/photo_lens.gd")
const TICKS_PER_FRAME := 4
const STEP := 1.0 / 240.0

func _run() -> void:
    var method := RenderingServer.get_current_rendering_method()
    var expected := OS.get_environment("EXPECT_METHOD")
    var device_probe := OS.has_feature("android") and ProjectSettings.has_setting("renderer_lab/benchmark_method")
    if device_probe:
        expected = ProjectSettings.get_setting("renderer_lab/benchmark_method")
        out = OS.get_user_data_dir().path_join("renderer89")
    if DisplayServer.get_name() == "headless" or out.is_empty() or method != expected:
        printerr("FAIL: missing framebuffer, output directory, or renderer mismatch: ", method)
        quit(1)
        return
    if DirAccess.make_dir_recursive_absolute(out) != OK:
        quit(1)
        return
    seed(89)
    DEV.set_render_quality(DEV.RENDER_QUALITY_NAMES.find("LOW"))
    DEV.set_value("developer", "atmosphere_clouds", true)
    ProjectSettings.set_setting("nitro/selected_track", HARBOR)
    ProjectSettings.set_setting("nitro/car_variant", "red")
    var load_start := Time.get_ticks_msec()
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    if not race.track.track_valid or race.track.track_id != "harbor_drift_lab" or race.car_root.variant != "red":
        printerr("FAIL: fixture was not loaded")
        quit(1)
        return
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    _freeze_animation(race)
    road_centre = true
    var weather: Node = race.track.get_node("Race atmosphere")
    weather.set_replay_controlled(true)
    weather.set_phase(12.0)
    await RenderingServer.frame_post_draw
    manifest = {"method": method, "engine": Engine.get_version_info().string, "scene_to_first_draw_ms": Time.get_ticks_msec() - load_start,
        "quality": race.race_environment.describe(), "track_sha256": FileAccess.get_sha256(HARBOR),
        "car": race.car_root.variant, "cases": {}, "pose": {}, "physics_step": STEP, "phase_seconds": 12}
    var bench := device_probe or OS.get_environment("BENCH") == "1"
    for mode in [0, 1]:
        race.set_camera_mode(mode, false)
        for preset in ([TIME.Preset.DAY] if bench else [TIME.Preset.DAWN, TIME.Preset.DAY, TIME.Preset.GOLDEN_HOUR, TIME.Preset.NIGHT]):
            race._apply_time_of_day(preset)
            weather.set_phase(12.0)
            sun = race.race_environment._sun
            _park_at_kerb(78.0)
            var key: String = race.CAMERA_NAMES[mode].to_lower().replace(" ", "-") + "-" + TIME.LABELS[preset].to_lower().replace(" ", "-")
            for i in 5:
                await RenderingServer.frame_post_draw
            if bench:
                for moving in [false, true]:
                    _park_at_kerb(78.0)
                    race.model.velocity = race.model.forward() * (12.0 if moving else 0.0)
                    var name := key + ("-moving" if moving else "-parked")
                    manifest.cases[name] = await _sample(moving)
                    manifest.pose[name] = str(race.car_root.transform)
            else:
                await _shot(key)
                if mode == 1 and preset == TIME.Preset.DAY:
                    var camera := root.get_camera_3d()
                    if Lens.available():
                        Lens.focus(camera, race.car_root.global_position + Vector3.UP * 0.8)
                        for i in 3:
                            await RenderingServer.frame_post_draw
                        await _shot(key + "-dof")
                        camera.attributes = null
                    race.model.velocity = race.model.forward() * 12.0
                    for frame in 24:
                        _move(12)
                        await _shot("lap-%02d" % frame)
    if not bench:
        race._apply_time_of_day(TIME.Preset.GOLDEN_HOUR)
        weather.set_phase(12.0)
        sun = race.race_environment._sun
        var overview := Camera3D.new()
        race.add_child(overview)
        overview.make_current()
        overview.look_at_from_position(Vector3(167, 102, 180), Vector3(-14, 0, -28))
        for i in 4:
            await RenderingServer.frame_post_draw
        await _shot("harbor-overview")
    if device_probe:
        var rendered := root.get_texture().get_image()
        if rendered == null or rendered.is_empty() or rendered.save_png(out.path_join("chase.png")) != OK:
            printerr("FAIL: Android viewport readback failed")
            quit(1)
            return
        rendered.resize(32, 24, Image.INTERPOLATE_NEAREST)
        var colors := {}
        for y in rendered.get_height():
            for x in rendered.get_width():
                colors[rendered.get_pixel(x, y).to_rgba32()] = true
        manifest["viewport_sample_colors"] = colors.size()
    manifest["poses"] = poses
    var f := FileAccess.open(out.path_join("run.json"), FileAccess.WRITE)
    if f == null:
        quit(1)
        return
    f.store_string(JSON.stringify(manifest, "  "))
    f.close()
    print("PASS: matched ", method, " ", root.size, " ", "bench" if bench else "stills")
    quit(int(io_error))

func _move(steps: int) -> void:
    for tick in steps:
        race.model.step(STEP, 0.0, 0.28, 0.0, 0.0)
    race.road_y = race.track.road_height_at(race.model.position)
    race.car_y = race.road_y
    race._update_visuals()
    race._update_camera_view(steps * STEP)

func _sample(moving: bool) -> Dictionary:
    var vp := root.get_viewport_rid()
    RenderingServer.viewport_set_measure_render_time(vp, true)
    for i in 10:
        await RenderingServer.frame_post_draw
    var samples: Array[float] = []
    var previous := Time.get_ticks_usec()
    for i in 60:
        if moving:
            _move(TICKS_PER_FRAME)
        await RenderingServer.frame_post_draw
        var now := Time.get_ticks_usec()
        samples.append((now - previous) * 0.001)
        previous = now
    var result := {"ms": samples, "heap_bytes": OS.get_static_memory_usage(),
        "renderer_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
        "visible_draws": RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
        "visible_primitives": RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
        "last_render_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(vp),
        "last_render_gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(vp)}
    RenderingServer.viewport_set_measure_render_time(vp, false)
    return result
