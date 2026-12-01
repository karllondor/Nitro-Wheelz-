extends "res://tests/capture_rendering_quality.gd"
## Reuse the 01B circuits, parking stations, lighting and camera rigs. QUICK=1
## keeps the matrix bounded. At MOTION_VIEW, toggle only the player car's casters
## at each pose to isolate its projected shadow against moving road/paint/trees.
const MOTION_FRAMES := 9
const FRAME_SAMPLES := 24

func _run() -> void:
    if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
        printerr("FAIL: a rendering Compatibility display is required")
        quit(1)
        return
    if OS.get_environment("QUICK") != "1" or OS.get_environment("KERB_ARC_M") == "" or out == "":
        printerr("FAIL: set QUICK=1, KERB_ARC_M and OUT_DIR")
        quit(1)
        return
    # Qualification only accepts production image/light settings and an atlas
    # override. Preserve experimental knobs in the manifest so it can reject them.
    var changes := {}
    for key in ["MSAA", "FILTER", "A16", "ROLL", "SPLITS", "RANGE", "NBIAS", "BIAS",
            "FADE", "BLEND", "MAXD", "TASK01C_NEAR_M"]:
        if OS.get_environment(key) != "":
            changes[key] = OS.get_environment(key)
    manifest["experimental_overrides"] = changes
    manifest["context"] = {"engine": Engine.get_version_info().hash, "os": OS.get_name(),
        "device": OS.get_model_name(), "method": RenderingServer.get_current_rendering_method(),
        "driver": RenderingServer.get_current_rendering_driver_name(),
        "vendor": RenderingServer.get_video_adapter_vendor(), "adapter": RenderingServer.get_video_adapter_name(),
        "api": RenderingServer.get_video_adapter_api_version()}
    await super._run()

## One chase-fit control for the two measured split variants. The far radius, light direction and image
## settings are the same as HIGH. Profile defaults run when this is absent.
func _overrides() -> void:
    super._overrides()
    var atlas_override := OS.get_environment("ATLAS")
    var race_env = race.race_environment
    if atlas_override != "" and race_env._cfg.atlas != int(atlas_override):
        # A controlled trial must use the fit that the selected atlas will use
        # in a race. The parent records the original selection and the override.
        race_env._cfg.atlas = int(atlas_override)
        race_env._fit = {}
    var experiment := OS.get_environment("TASK01C_NEAR_M")
    if experiment == "" or root.get_camera_3d() != race.chase:
        return
    var camera: Camera3D = race.chase
    var view := root.get_visible_rect().size
    var aspect := view.x / view.y
    var env = race.race_environment
    env.fit_shadows(camera, aspect, race.CHASE_FOV_WIDEST, 0.0)
    var rq = preload("res://scripts/lighting/render_quality.gd")
    env._fit.r[0] = rq.slice_radius(camera.near, float(experiment), rq.lens_extent(false, race.CHASE_FOV_WIDEST, aspect))
    env.fit_shadows(camera, aspect, race.CHASE_FOV_WIDEST, 0.0)
    manifest["near_end_at_widest_m"] = float(experiment)

func _pair(key: String) -> void:
    await super._pair(key)
    if key != OS.get_environment("MOTION_VIEW"):
        return
    var walls := {}
    for wall_name in ["Walls from Track DNA edges", "Barrier advertising band"]:
        var wall := race.track.find_child(wall_name, true, false) as GeometryInstance3D
        assert(wall != null)
        walls[wall] = wall.cast_shadow
        wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _save(await _frame(1), key + "-no-barrier-shadow")
    for wall in walls:
        wall.cast_shadow = walls[wall]
    var camera: Camera3D = root.get_camera_3d()
    var car: Node3D = race.car_root
    var car_origin := car.global_position
    var camera_origin := camera.global_position
    var forward := Vector3(-car.global_basis.z.x, 0.0, -car.global_basis.z.z).normalized()
    var casters := {}
    for child in car.find_children("*", "GeometryInstance3D", true, false):
        var geometry := child as GeometryInstance3D
        if geometry.is_visible_in_tree() and geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
            casters[geometry] = geometry.cast_shadow
    assert(not casters.is_empty())
    for i in MOTION_FRAMES:
        var shift := forward * (0.04 * i)
        car.global_position = car_origin + shift
        camera.global_position = camera_origin + shift
        var stem := "%s-drive%02d" % [key, i]
        _save(await _frame(1), stem + "-lit")
        for geometry in casters:
            if casters[geometry] == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
                geometry.hide()
            else:
                geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _save(await _frame(1), stem + "-no-car-shadow")
        for geometry in casters:
            geometry.cast_shadow = casters[geometry]
            if casters[geometry] == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
                geometry.show()
    car.global_position = car_origin
    camera.global_position = camera_origin
    manifest["motion"] = {"view": key, "poses": MOTION_FRAMES, "step_m": 0.04,
        "forward": [forward.x, forward.y, forward.z], "car_casters": casters.size()}

func _bench() -> Dictionary:
    # No readback, tracing of draws, file writes or image analysis in the timed interval.
    for i in 6:
        await process_frame
    var samples: Array[float] = []
    var previous := Time.get_ticks_usec()
    for i in FRAME_SAMPLES:
        await process_frame
        var now := Time.get_ticks_usec()
        samples.append((now - previous) / 1000.0)
        previous = now
    var ordered := samples.duplicate()
    ordered.sort()
    var result := {"frame_ms": samples,
        "frame_ms_median": (ordered[11] + ordered[12]) / 2.0,
        "frame_ms_p90": ordered[ceili(FRAME_SAMPLES * 0.90) - 1],
        "frame_ms_p95": ordered[ceili(FRAME_SAMPLES * 0.95) - 1],
        "video_mem_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
        "texture_mem_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)}
    for pass_name in ["visible", "shadow"]:
        var kind := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE if pass_name == "visible" else RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
        result[pass_name + "_draw_calls"] = RenderingServer.viewport_get_render_info(root.get_viewport_rid(), kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
        result[pass_name + "_primitives"] = RenderingServer.viewport_get_render_info(root.get_viewport_rid(), kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
    return result
