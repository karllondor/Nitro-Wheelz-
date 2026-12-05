extends "res://tests/task02b_bridge_capture.gd"
## Run in a disposable user profile. Same real Touge bridge, RYU, lens, and
## HIGH profile on both revisions. VISTA=1 captures the open Fuji horizon.
## The optional diagnostic cameras leave the three production lenses untouched.
func _run() -> void:
    var vista := OS.get_environment("VISTA") == "1"
    var fixture := "res://tracks/fuji_speedway_short.json" if vista else OS.get_environment("FIXTURE")
    if not FileAccess.file_exists(fixture) or out.is_empty() or DisplayServer.get_name() == "headless":
        printerr("Set FIXTURE and OUT_DIR and use a rendering display")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    seed(1)
    var clouds_option := OS.get_environment("CLOUDS_ENABLED")
    if clouds_option in ["0", "1"]:
        DEV.set_value("developer", "atmosphere_clouds", clouds_option == "1")
    DEV.set_value("developer", "tree_shadows", true)
    DEV.set_render_quality(DEV.RENDER_QUALITY_NAMES.find("HIGH"))
    ProjectSettings.set_setting("nitro/selected_track", fixture)
    ProjectSettings.set_setting("nitro/car_variant", "blue")
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    _freeze_animation(race)
    var track: NitroDriftTrack = race.track
    road_centre = true
    station = 822.019679 if vista else 315.379
    var idx := track.arc_lengths.bsearch(station - 0.01)
    if (not vista and track.terrain.road["class"][idx] != 4) or race.car_root.variant != "blue":
        printerr("Unexpected bridge or vehicle")
        quit(1)
        return
    manifest = {"adapter": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(),
        "revision": OS.get_environment("REVISION"), "quality": race.race_environment.describe(), "station_m": station, "cases": {}}
    var weather: Node = race.track.get_node_or_null("Race atmosphere")
    if weather != null:
        manifest["animated_clouds"] = weather.visible
    for mode in 3:
        race.set_camera_mode(mode, false)
        for preset in TIME.LABELS.size():
            race._apply_time_of_day(preset)
            sun = race.race_environment._sun
            _park_at_kerb(station)
            var key: String = race.CAMERA_NAMES[mode].to_lower().replace(" ", "-") + "-" + TIME.LABELS[preset].to_lower().replace(" ", "-")
            var state := _sun_info(root.get_camera_3d())
            if not vista:
                state["timing"] = await _measure()
            state["allocator_bytes"] = OS.get_static_memory_usage()
            manifest.cases[key] = state
            if weather != null and weather.visible:
                weather.set_process(false)
                weather.set_phase(12.0)
            await _shot(key)
            if not vista and mode == 0 and preset == TIME.Preset.DAY:
                sun.shadow_enabled = false
                await _shot("overhead-without-directional-shadows")
                sun.shadow_enabled = true
            if weather != null and weather.visible:
                weather.set_process(true)
            print("CAPTURE ", key)
    race._apply_time_of_day(TIME.Preset.GOLDEN_HOUR)
    sun = race.race_environment._sun
    if weather != null and weather.visible:
        weather.set_process(false)
        weather.set_phase(12.0)
    if not vista:
        var p := track.centerline[idx]
        await _lower_view(track, idx, track.heights[idx] - track.terrain.field.height_at(p.x, p.y))
    var diagnostic := Camera3D.new()
    race.add_child(diagnostic)
    diagnostic.global_position = race.car_root.global_position + Vector3.UP * 3.0
    diagnostic.make_current()
    for preset in TIME.LABELS.size():
        race._apply_time_of_day(preset)
        sun = race.race_environment._sun
        diagnostic.look_at(diagnostic.global_position + sun.global_basis.z + Vector3.DOWN * 0.32)
        await _shot("sky-" + TIME.LABELS[preset].to_lower().replace(" ", "-"))
        if vista and preset == TIME.Preset.DAWN and OS.get_environment("PAINT_CONTROL") == "1":
            var paint := track.get_node("Road paint") as MeshInstance3D
            paint.hide()
            await _shot("dawn-without-event-paint")
            paint.show()
            await _shot("dawn-restored-paint")
    if OS.get_environment("CLOUD_MINUTE") == "1":
        race._apply_time_of_day(TIME.Preset.DAY)
        sun = race.race_environment._sun
        diagnostic.look_at(diagnostic.global_position + Vector3(-1, 0.22, 0.4))
        if weather != null and weather.visible:
            weather.set_phase(0.0)
            weather.set_process(true)
        var start := Time.get_ticks_msec()
        for seconds in [0, 15, 30, 45, 60]:
            while Time.get_ticks_msec() - start < seconds * 1000:
                await process_frame
            await _shot("cloud-%02d" % seconds)
            if race.race_environment.has_method("atmosphere_state"):
                poses["cloud-%02d" % seconds]["weather"] = race.race_environment.atmosphere_state()
    _write_capture()
