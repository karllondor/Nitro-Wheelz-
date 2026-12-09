extends "res://tests/capture_rendering_quality.gd"
## Compare each production surface to its removal in the same framebuffer.
## A surviving HUD, window, shadow or tyre mark cannot satisfy the paint gate.
const Studio = preload("res://scenes/replay/studio.tscn")
const Take = preload("res://scripts/replay/replay_take.gd")
const Director = preload("res://scripts/replay/replay_director.gd")
const Weather = preload("res://scripts/lighting/race_atmosphere.gd")
var profiles := ["LOW", "HIGH", "LOW"]
var expected_cases := 60
var rows := []
var teardown := []
var failed := false
var invisible := ShaderMaterial.new()

func _run() -> void:
    if DisplayServer.get_name() == "headless":
        printerr("This test requires a real Compatibility framebuffer.")
        quit(1)
        return
    if out.is_empty() and OS.get_name() != "Android":
        printerr("Use OUT_DIR and a disposable XDG_DATA_HOME/XDG_CONFIG_HOME.")
        quit(1)
        return
    if out.is_empty():
        out = OS.get_user_data_dir().path_join("opaque-visibility")
    DirAccess.make_dir_recursive_absolute(out)
    var discard_shader := Shader.new()
    discard_shader.code = "shader_type spatial; void fragment() { discard; }"
    invisible.shader = discard_shader
    var start_msaa := root.msaa_3d
    var start_scale := root.scaling_3d_scale
    for profile in profiles:
        DEV.set_render_quality(DEV.RENDER_QUALITY_NAMES.find(profile))
        ProjectSettings.set_setting("nitro/selected_track", "res://tracks/fuji_speedway_short.json")
        ProjectSettings.set_setting("nitro/car_variant", "blue")
        race = RACE.instantiate()
        root.add_child(race)
        current_scene = race
        race.set_physics_process(false)
        race.set_process(false)
        race.hud.hide()
        race.touch.hide()
        _freeze_animation(race)
        race.set_camera_mode(1, false)
        _park_at_kerb(822.019679)
        race.replay_recorder.begin(race)
        var take = race.replay_recorder.take
        race.replay_recorder._frame(race, 1.0, 0.0, 0.0, 0.0, race.last_progress, 0.0)
        await _matrix("race", race.track, race.car_root, race.race_environment, profile, race._apply_time_of_day)
        race.queue_free()
        await process_frame
        await process_frame
        var studio = Studio.instantiate()
        studio.current_take = take
        root.add_child(studio)
        current_scene = studio
        studio.layer.hide()
        var stage = studio.stage
        stage.director.mode = Director.CHASE
        studio.seek(0.5)
        _freeze_animation(stage)
        await _matrix("studio", stage.track, stage.car, stage.environment, profile, _set_studio_preset.bind(studio))
        studio.queue_free()
        await process_frame
        await process_frame
        await RenderingServer.frame_post_draw
        teardown.append({"profile": profile, "nodes": get_node_count(),
            "resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
            "render_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
            "msaa": root.msaa_3d, "scale": root.scaling_3d_scale})
        if root.msaa_3d != start_msaa or not is_equal_approx(root.scaling_3d_scale, start_scale):
            failed = true
    failed = failed or rows.size() != expected_cases or teardown.size() != profiles.size()
    var report := {"api": RenderingServer.get_video_adapter_api_version(),
        "adapter": RenderingServer.get_video_adapter_name(), "cases": rows, "after_scene_exit": teardown,
        "passed": not failed}
    var f := FileAccess.open(out.path_join("opaque-visibility.json"), FileAccess.WRITE)
    if f == null:
        quit(1)
        return
    f.store_string(JSON.stringify(report, "  ") + "\n")
    f.close()
    print("OPAQUE_VISIBILITY cases=", rows.size(), " passed=", not failed)
    quit(int(failed))

func _set_studio_preset(preset: int, studio) -> void:
    var take: Take = studio.current_take
    for i in range(0, take.visuals.size(), Take.VISUAL_WIDTH):
        take.visuals[i + Take.PRESET] = preset
        take.visuals[i + Take.PHASE] = 12.0
        take.visuals[i + Take.CLOUDS] = 1.0
    studio.seek(0.5)

func _matrix(scene: String, track: Node3D, car: NitroGlbCar, lighting, profile: String, set_preset: Callable) -> void:
    var asphalt: MeshInstance3D = track.get_node("Single continuous driving surface")
    var ground: Array = track.terrain.chunk_nodes.values().filter(func(chunk): return chunk.visible)
    var slots := []
    for mesh: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
        for i in mesh.mesh.get_surface_count():
            if mesh.get_active_material(i) == car.paint_material:
                slots.append([mesh, i, mesh.get_surface_override_material(i)])
    if "--inject-partial-paint" in OS.get_cmdline_user_args():
        # Preserve the original paint shader and all other car materials.
        var partial := Shader.new()
        var fragment := "void fragment() {"
        var source := car.paint_material.shader.code
        if not source.contains(fragment):
            printerr("Partial paint control could not find fragment entry.")
            failed = true
            return
        partial.code = source.replace(fragment, fragment + " if (fract(FRAGCOORD.x / 24.0) > 0.1) { discard; }")
        car.paint_material.shader = partial
    var weather = lighting._atmosphere
    weather.set_clouds_enabled(true)
    weather.set_replay_controlled(true)
    weather.set_phase(12.0)
    var quality: Dictionary = lighting.describe()
    var presets := [TIME.Preset.DAWN, TIME.Preset.DAY, TIME.Preset.GOLDEN_HOUR, TIME.Preset.NIGHT]
    # At fixed LOW atlas/camera/daylight, vary only MSAA, only scale, then both.
    if teardown.is_empty():
        presets.append_array([TIME.Preset.DAY, TIME.Preset.DAY, TIME.Preset.DAY])
    for index in presets.size():
        var preset: int = presets[index]
        if index >= 4:
            root.msaa_3d = Viewport.MSAA_2X if index != 5 else Viewport.MSAA_DISABLED
            root.scaling_3d_scale = 1.0 if index == 4 else 0.75
        set_preset.call(preset)
        weather.set_replay_controlled(true)
        weather.set_phase(12.0)
        var material: ShaderMaterial = weather.material_override
        for projection in [true, false]:
            # Both variants render the identical visible sky from the same noise,
            # seed and clock. Only the daylight receiver/depth path differs.
            material.shader = Weather.CLOUD_SHADER if projection and preset != TIME.Preset.NIGHT else Weather.SKY_ONLY_SHADER
            var missing_road := "--inject-missing-asphalt" in OS.get_cmdline_user_args()
            var original_road_visibility := asphalt.visible
            if missing_road:
                asphalt.hide()
            var normal := await _frame(2)
            var key: String = "%s-%s-%s-%s" % [scene, profile, TIME.LABELS[preset].replace(" ", "-"), "on" if projection else "off"]
            if teardown.is_empty() and index < 4 and normal.save_png(out.path_join(key + ".png")) != OK:
                failed = true
            var surfaces := await _sample_surfaces(normal, asphalt, original_road_visibility and not missing_road, ground, slots)
            asphalt.visible = original_road_visibility
            rows.append({"scene": scene, "profile": profile, "preset": TIME.LABELS[preset],
                "projection_requested": projection, "reads_depth": material.shader == Weather.CLOUD_SHADER,
                "profile_cycle": teardown.size(), "road_px": surfaces.road_px, "ground_px": surfaces.ground_px, "body_paint_px": surfaces.body_paint_px,
                "repeat_px": surfaces.repeat_px, "sample_count": surfaces.sample_count, "msaa": root.msaa_3d, "scale": root.scaling_3d_scale,
                "atlas_submitted": quality.get("atlas_submitted_px"), "near": root.get_camera_3d().near,
                "far": root.get_camera_3d().far, "frame_size": str(normal.get_size())})
            print("OPAQUE_CASE ", key, " road/ground/body/repeat ", [surfaces.road_px, surfaces.ground_px, surfaces.body_paint_px, surfaces.repeat_px])

func _sample_surfaces(normal: Image, asphalt: MeshInstance3D, restore_road: bool, ground: Array, slots: Array) -> Dictionary:
    asphalt.hide()
    var road_px := _changed(normal, await _frame(1))
    asphalt.visible = restore_road
    for chunk in ground:
        chunk.hide()
    var ground_px := _changed(normal, await _frame(1))
    for chunk in ground:
        chunk.show()
    for slot in slots:
        slot[0].set_surface_override_material(slot[1], invisible)
    var body_px := _changed(normal, await _frame(1))
    for slot in slots:
        slot[0].set_surface_override_material(slot[1], slot[2])
    var noise := _changed(normal, await _frame(1))
    # The reference portrait pose had >=18% road, >=14% terrain and >=1.5% paint.
    var samples := ceili(normal.get_width() / 2.0) * ceili(normal.get_height() / 2.0)
    var visible := road_px - noise >= samples * 0.08 and ground_px - noise >= samples * 0.06 \
        and body_px - noise >= samples * 0.008
    failed = failed or not visible
    return {"visible": visible, "road_px": road_px, "ground_px": ground_px, "body_paint_px": body_px,
        "repeat_px": noise, "sample_count": samples}

func _changed(a: Image, b: Image) -> int:
    var n := 0
    # Sample a fixed 2x2 grid, count sampled pixels (not extrapolated area).
    for y in range(0, a.get_height(), 2):
        for x in range(0, a.get_width(), 2):
            var d := a.get_pixel(x, y) - b.get_pixel(x, y)
            if maxf(absf(d.r), maxf(absf(d.g), absf(d.b))) > 4.0 / 255.0:
                n += 1
    return n
