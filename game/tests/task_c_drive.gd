extends "res://tests/capture_rendering_quality.gd"
## Gameplay timing with the normal race physics, collision, input and camera
## callbacks enabled. Fixed simulation cadence, uncapped wall-clock workload.
func _run() -> void:
    if DisplayServer.get_name() == "headless" or out.is_empty():
        quit(1)
        return
    var touge := OS.get_environment("TRACK") == "touge"
    var arc := 918.657098650887 if touge else 822.019679314659
    DirAccess.make_dir_recursive_absolute(out)
    DEV.set_value("developer", "shadow_quality", 8)
    DEV.set_value("developer", "tree_shadows", true)
    seed(1)
    var track := "res://tracks/fuji_speedway_short.json"
    if touge:
        OS.set_environment("KERB_ARC_M", str(arc))
        await _build_touge()
        track = TOUGE_PATH
    ProjectSettings.set_setting("nitro/selected_track", track)
    ProjectSettings.set_setting("nitro/car_variant", "blue")
    race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.set_process(false)
    race.set_camera_mode(1 if touge else 0, false)
    race._apply_time_of_day(TIME.Preset.GOLDEN_HOUR if touge else TIME.Preset.DAWN)
    _park_at_kerb(arc)
    var section: Dictionary = race.track._road_at_arc(arc)
    race.model.reset(section.centre, race.model.heading)
    race.road_y = race.track.road_height_at(race.model.position)
    race.car_y = race.road_y
    race.model.velocity = race.model.forward() * (30.0 if touge else 3.0)
    race._update_visuals()
    race._snap_cameras()
    _freeze_animation(race)
    var quality: Dictionary = race.race_environment.describe()
    if quality.get("atlas_submitted_px") != 4096:
        quit(1)
        return
    for i in 8:
        await RenderingServer.frame_post_draw
    Input.action_press("throttle", 0.25)
    race.set_physics_process(true)
    race.set_process(true)
    var viewport := root.get_viewport_rid()
    RenderingServer.viewport_set_measure_render_time(viewport, true)
    var rows := []
    var previous := Time.get_ticks_usec()
    for i in 60:
        await RenderingServer.frame_post_draw
        var now := Time.get_ticks_usec()
        rows.append({"ms": (now - previous) * 0.001, "position": [race.model.position.x, race.model.position.y],
            "speed_mps": race.model.speed_mps(), "visible_draws": RenderingServer.viewport_get_render_info(viewport,
                RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
            "shadow_primitives": RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,
                RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
            "engine_gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(viewport)})
        previous = now
    Input.action_release("throttle")
    RenderingServer.viewport_set_measure_render_time(viewport, false)
    race.set_physics_process(false)
    race.set_process(false)
    var camera := root.get_camera_3d()
    var data := {"quality": quality, "rows": rows, "track": track, "arc_m": arc,
        "wall_collisions": race.wall_collision_count, "camera": str(camera.name), "sun": str(race.race_environment._sun.rotation_degrees)}
    var f := FileAccess.open(out.path_join("drive.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify(data, "  "))
    f.close()
    (await _frame(1)).save_png(out.path_join("finish.png"))
    print("DRIVE ", camera.name, " ", race.model.position, " ", race.model.speed_kmh(), " km/h")
    race.queue_free()
    await process_frame
    await process_frame
    quit()
