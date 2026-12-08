extends "res://tests/task_c_shadow_capture.gd"
## Isolate native effects in the live Harbor environment. Profiles in the game stay unchanged.
func _run() -> void:
    var method := RenderingServer.get_current_rendering_method()
    if out.is_empty() or method != OS.get_environment("EXPECT_METHOD") or DisplayServer.get_name() == "headless":
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    seed(89)
    DEV.set_render_quality(DEV.RENDER_QUALITY_NAMES.find("LOW"))
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/harbor_drift_lab.json")
    ProjectSettings.set_setting("nitro/car_variant","red")
    race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    _freeze_animation(race)
    race.set_camera_mode(1,false)
    race._apply_time_of_day(TIME.Preset.GOLDEN_HOUR)
    var atmosphere: Node = race.track.get_node("Race atmosphere")
    atmosphere.set_replay_controlled(true)
    atmosphere.set_phase(12.0)
    sun = race.race_environment._sun
    road_centre = true
    _park_at_kerb(78.0)
    var environment: Environment = race.race_environment._world.environment
    var options := ["baseline","baseline-repeat","msaa_2x","scale_075","reflection_probe"]
    if method != "gl_compatibility":
        options.append("fxaa")
    if method == "forward_plus":
        options.append_array(["taa","ssao_enabled","ssil_enabled","ssr_enabled","sdfgi_enabled","volumetric_fog_enabled"])
    var times := {}
    for option in options:
        var probe: ReflectionProbe
        var previous: Variant
        match option:
            "msaa_2x": root.msaa_3d = Viewport.MSAA_2X
            "scale_075": root.scaling_3d_scale = 0.75
            "fxaa": root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
            "taa": root.use_taa = true
            "reflection_probe":
                probe = ReflectionProbe.new()
                probe.size = Vector3(65,24,65)
                race.add_child(probe)
                probe.global_position = race.car_root.global_position + Vector3.UP * 2.0
            _:
                if option.ends_with("_enabled"):
                    previous = environment.get(option)
                    environment.set(option,true)
        for i in 12:
            await RenderingServer.frame_post_draw
        times[option] = await _measure()
        await _shot(option)
        if probe:
            probe.free()
        if option.ends_with("_enabled"):
            environment.set(option,previous)
        root.msaa_3d = Viewport.MSAA_DISABLED
        root.scaling_3d_scale = 1.0
        root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
        root.use_taa = false
    var file := FileAccess.open(out.path_join("effects.json"),FileAccess.WRITE)
    file.store_string(JSON.stringify({"method":method,"timing":times,"poses":poses},"  "))
    file.close()
    print("EFFECTS method=",method," cases=",times.size())
    quit(int(io_error))
