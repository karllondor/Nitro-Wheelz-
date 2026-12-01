extends "res://tests/capture_rendering_quality.gd"
## Use the integrated race, 01B parking stations and normal camera fits.
## Run with QUICK=1 and an isolated user directory. See the 01E handoff.
const SAMPLES := 24
const SETTLE := 6
var view_key := ""

func _run() -> void:
    if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility" or OS.get_environment("QUICK") != "1":
        printerr("Use a rendering Compatibility display and QUICK=1.")
        quit(1)
        return
    seed(1)
    await super._run()

func _overrides() -> void:
    super._overrides()
    # Independent image-cost experiment on the 4096 reference. Never qualify
    # an adapter, modify a saved trial or override the directional atlas here.
    if OS.get_environment("SS_SCALE") in ["1.5", "2.0"]:
        root.scaling_3d_scale = float(OS.get_environment("SS_SCALE"))
        manifest["test_only_render_scale"] = root.scaling_3d_scale

func _far(_key: String, _mode: int) -> void:
    pass # The Park has no kerb station. Keep the production shadow fit throughout.

func _pair(key: String) -> void:
    view_key = key
    var car: Node3D = race.car_root
    var camera := root.get_camera_3d()
    var car_start := car.position
    var cam_start := camera.position
    var forward := -car.basis.z.slide(Vector3.UP).normalized()
    var casters := {}
    for node in car.find_children("*", "GeometryInstance3D", true, false):
        if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.is_visible_in_tree():
            casters[node] = node.cast_shadow
    var steps := 9 if key == OS.get_environment("MOTION_VIEW") else 1
    for i in steps:
        var shift := forward * 0.04 * i
        car.position = car_start + shift
        camera.position = cam_start + shift
        var stem := "%s-%02d" % [key, i]
        _save(await _frame(2), stem + "-lit")
        for node in casters:
            if casters[node] == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
                node.hide()
            else:
                node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _save(await _frame(2), stem + "-clear")
        for node in casters:
            node.cast_shadow = casters[node]
            node.show()
    car.position = car_start
    camera.position = cam_start

func _bench() -> Dictionary:
    var model: NitroDriveModel = race.model
    var origin := model.position
    var heading := model.heading
    var wheel_angles: Array = []
    for wheel in race.car_root.rolling_wheels:
        wheel_angles.append(wheel.rotation)
    var still := await _batch(false)
    model.reset(origin, heading)
    model.velocity = model.forward() * 8.0
    var moving := await _batch(true)
    _save(await _frame(1), view_key + "-drive-end")
    moving["end_position"] = [model.position.x, model.position.y]
    moving["end_heading"] = model.heading
    model.reset(origin, heading)
    race.car_y = race.track.road_height_at(origin)
    race._update_visuals()
    for i in wheel_angles.size():
        race.car_root.rolling_wheels[i].rotation = wheel_angles[i]
    race._snap_cameras()
    return {"stationary": still, "driving": moving}

func _batch(drive: bool) -> Dictionary:
    var vp := root.get_viewport_rid()
    var rows: Array = []
    for i in SETTLE:
        await RenderingServer.frame_post_draw
    var previous := Time.get_ticks_usec()
    for i in SAMPLES:
        if drive:
            # Four 240 Hz model substeps per rendered pose. Exercise steering and
            # wheel roll on the real car, following the road height and camera rig.
            for j in 4:
                race.model.step(1.0 / 240.0, 0.18, 0.65, 0.0, 0.0)
            race.car_y = race.track.road_height_at(race.model.position)
            race._update_visuals()
            race._snap_cameras()
        await RenderingServer.frame_post_draw
        var now := Time.get_ticks_usec()
        var row := [(now - previous) / 1000.0]
        previous = now
        for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
            row.append(RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
            row.append(RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
        rows.append(row)
    return {"columns": ["interval_ms","visible_draws","visible_primitives","shadow_draws","shadow_primitives"],
        "samples": rows, "texture_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
        "video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}
