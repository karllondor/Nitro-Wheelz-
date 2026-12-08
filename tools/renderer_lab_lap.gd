extends "res://tests/task_c_shadow_capture.gd"
## One closed lap using the shipping car model and deterministic centre-line steering.
## One rendered sample for each simulated second. This is a route comparison at 1 Hz.
func _run() -> void:
    var method := RenderingServer.get_current_rendering_method()
    if DisplayServer.get_name() == "headless" or out.is_empty() or method != OS.get_environment("EXPECT_METHOD"):
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    seed(89)
    DEV.set_render_quality(DEV.RENDER_QUALITY_NAMES.find("LOW"))
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/harbor_drift_lab.json")
    ProjectSettings.set_setting("nitro/car_variant", "red")
    race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    _freeze_animation(race)
    race.set_camera_mode(1, false)
    race._apply_time_of_day(TIME.Preset.DAY)
    var atmosphere: Node = race.track.get_node("Race atmosphere")
    atmosphere.set_replay_controlled(true)
    atmosphere.set_phase(12.0)
    sun = race.race_environment._sun
    road_centre = true
    _park_at_kerb(0)
    var prev := 0.0
    var distance := 0.0
    var max_error := 0.0
    var off_road := 0
    var frames := 0
    var steering := 0.0
    var drive := 0.0
    var completed := false
    for tick in 18000:
        if tick % 8 == 0:
            var info: Dictionary = race.track.sample_info(race.model.position)
            var arc: float = info.progress * race.track.length_metres
            distance += wrapf(arc - prev, -race.track.length_metres / 2.0, race.track.length_metres / 2.0)
            prev = arc
            var centre: Vector2 = race.track._road_at_arc(arc).centre
            max_error = maxf(max_error, centre.distance_to(race.model.position))
            if float(info.distance) > float(info.width):
                off_road += 1
            var aim: Vector2 = race.track._road_at_arc(arc + 7.0).centre
            steering = clampf(race.model.forward().angle_to(aim - race.model.position) * 1.75, -1, 1)
            drive = clampf((11.0 - race.model.speed_mps()) * 0.55 + 0.12, -1, 1)
            if distance >= race.track.length_metres:
                completed = true
                break
        race.model.step(1.0/120.0, steering, maxf(0, drive), maxf(0, -drive), 0.0)
        if tick % 120 == 0:
            race.road_y = race.track.road_height_at(race.model.position)
            race.car_y = race.road_y
            race._update_visuals()
            race._snap_cameras()
            await _shot("sample-%03d" % frames)
            frames += 1
    var result := {"method":method, "distance_m":distance, "track_m":race.track.length_metres,
        "completed":completed, "max_offset_m":max_error, "off_road_samples":off_road,
        "poses":poses, "step_hz":120, "sample_hz":1}
    var file := FileAccess.open(out.path_join("lap.json"), FileAccess.WRITE)
    file.store_string(JSON.stringify(result))
    file.close()
    print("LAP method=",method," completed=",completed," distance=",distance," frames=",frames," offset=",max_error)
    quit(int(not completed or io_error))
