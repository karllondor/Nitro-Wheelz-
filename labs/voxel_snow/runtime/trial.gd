extends Node
## Deterministic contact replay for A/B work. Interactive input uses NitroDriveModel.
const WARMUP := 45
const DT := 1.0 / 120.0
var lab
var frame := 0
var tick := 0
var last_us := 0
var frame_us := PackedInt64Array()
var edit_us := PackedInt64Array()
var elapsed_start := 0
var limit := 480
var soak := 0.0
var capture_dir := ""
var cuts_at_start := 0
var deposits_at_start := 0
var width_samples := PackedFloat64Array()
var problems := PackedStringArray()

func start(scene) -> void:
    lab = scene
    lab.hud.hide()
    limit = int(lab.args.get("frames", "480"))
    soak = float(lab.args.get("seconds", "0"))
    capture_dir = str(lab.args.get("capture", ""))
    if lab.args.has("check"):
        call_deferred("_check")
        set_process(false)
        return
    if capture_dir != "":
        DirAccess.make_dir_recursive_absolute(capture_dir)
    _trajectory(0)
    lab.previous.clear()
    lab._pose(0)
    lab._camera(1, true)

func _trajectory(index: int) -> void:
    var t := float(index) * DT
    var a := t * 0.86
    var rx: float = lab.COURSE_X + 1.7 * sin(t * 0.49)
    var rz: float = lab.COURSE_Z + 1.4 * sin(t * 0.31)
    lab.model.position = lab.snow.CENTRE + Vector2(rx * cos(a), rz * sin(a))
    lab.model.velocity = Vector2(-rx * 0.86 * sin(a) + 0.833 * cos(t * 0.49) * cos(a),
            rz * 0.86 * cos(a) + 0.434 * cos(t * 0.31) * sin(a))
    lab.model.heading = atan2(lab.model.velocity.x, -lab.model.velocity.y) + 0.38 + 0.23 * sin(t * 2)
    lab.model.steering_angle = -0.16 * sin(t * 2)

func _process(_delta: float) -> void:
    var now := Time.get_ticks_usec()
    if capture_dir != "":
        _capture_frame()
        return
    if OS.has_feature("android") and lab.args.has("menu_trial") and frame % 120 == 0:
        print("SNOW_BENCH_FRAME ", frame)
    if frame == WARMUP:
        elapsed_start = now
        lab.snow.record = soak <= 0
        cuts_at_start = lab.snow.cuts
        deposits_at_start = lab.snow.deposits
        lab.snow.updates = 0
        print("SNOW_WINDOW_START")
    if frame > WARMUP and soak <= 0:
        frame_us.append(now - last_us)
    last_us = now
    if elapsed_start > 0 and ((soak > 0 and now - elapsed_start >= soak * 1e6) or (soak <= 0 and frame == WARMUP + limit)):
        var result := {
            "renderer":RenderingServer.get_current_rendering_method(),
            "adapter":RenderingServer.get_video_adapter_name(),
            "window_px":str(get_window().size), "logical_viewport":str(get_viewport().get_visible_rect().size),
            "cell_m":lab.snow.cell, "method":lab.snow.method, "collision":lab.snow.collision_trial,
            "wall_s":(now - elapsed_start) / 1e6, "frames":frame - WARMUP, "simulated_s":(frame - WARMUP) / 60.0,
            "frame_us":frame_us, "edits_and_eager_flush_us":edit_us, "mesh_us":lab.snow.rebuild_us,
            "collision_us":lab.snow.collision_us, "edit_to_publish_us":lab.snow.publish_latency_us,
            "edit_to_post_draw_us":lab.snow.draw_latency_us, "rebuilds":lab.snow.updates,
            "owned_tiles":lab.snow.volumes.size(), "tile_limit":lab.snow.meshes.size(),
            "cuts":lab.snow.cuts - cuts_at_start, "deposits":lab.snow.deposits - deposits_at_start,
            "wheel_contact_steps":Array(lab.wheel_count), "dirty_at_end":lab.snow.dirty.size(),
            "objects":Performance.get_monitor(Performance.OBJECT_COUNT)}
        _save(result)
        print("SNOW_WINDOW_END")
        if lab.args.has("menu_trial"):
            lab.finish_menu_trial(result)
        else:
            get_tree().quit(0)
        set_process(false)
        return
    if soak > 0 and frame % 900 == 0:
        print("SOAK frames=%d tiles=%d objects=%d" % [frame, lab.snow.volumes.size(), Performance.get_monitor(Performance.OBJECT_COUNT)])
    var started := Time.get_ticks_usec()
    for i in 2:
        tick += 1
        _trajectory(tick)
        lab._pose(DT)
    if frame >= WARMUP and soak <= 0:
        edit_us.append(Time.get_ticks_usec() - started)
    lab.snow.flush()
    lab._camera(1.0 / 60.0)
    frame += 1

func _save(result: Dictionary) -> void:
    var path := str(lab.args.get("out", "user://voxel-result.json"))
    var out := FileAccess.open(path, FileAccess.WRITE)
    if out == null:
        push_error("Cannot save " + path)
        get_tree().quit(2)
        return
    out.store_string(JSON.stringify(result))

func _fixed_camera() -> void:
    var focus: Vector3 = Vector3(7.5, 0.1, lab.snow.CENTRE.y + 2.8)
    lab.camera.position = focus + Vector3(6.4, 4.9, 6.8)
    lab.camera.look_at(focus)

func _capture_frame() -> void:
    var clip: bool = lab.args.has("clip")
    if frame == 0:
        lab.previous.clear()
        if clip:
            lab.reset_car()
        else:
            _fixed_camera()
    if frame >= 12:
        for i in 4:
            tick += 1
            if clip:
                # A physical throttle, turn-in and handbrake flick at the snow pad.
                Input.action_press("throttle", 0.87)
                if tick > 125:
                    Input.action_press("steer_right", 0.82 if tick < 265 else 0.5)
                if tick >= 148 and tick <= 185:
                    Input.action_press("handbrake")
                else:
                    Input.action_release("handbrake")
                lab.drive(DT)
            else:
                _trajectory(tick)
                lab._pose(DT)
        lab.snow.flush()
        if clip:
            lab._camera(1.0 / 30)
    if not clip and frame == 8:
        _shot.call_deferred("02-fresh")
    if not clip and frame == 49:
        _shot.call_deferred("03-ruts")
    if not clip and frame == 54:
        lab.camera.position = Vector3(11, 1.5, lab.snow.CENTRE.y + 7)
        lab.camera.look_at(Vector3(7.6, 0.06, lab.snow.CENTRE.y + 2.2))
    if not clip and frame == 60:
        _shot.call_deferred("04-berm")
    if clip and frame == 70:
        _shot.call_deferred("05-handbrake")
    if frame == (179 if clip else 65):
        print("CAPTURE wheels=", lab.wheel_count, " cuts=", lab.snow.cuts, " deposits=", lab.snow.deposits)
        get_tree().quit()
    frame += 1

func _shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var path := capture_dir.path_join(label + ".png")
    if get_viewport().get_texture().get_image().save_png(path) != OK:
        push_error("capture failed: " + path)

func _expect(ok: bool, message: String) -> void:
    if not ok:
        problems.append(message)

func _check() -> void:
    var snow = lab.snow
    var centre := Vector2i(snow.cells * 4, snow.cells * 4)
    var origin: Vector2 = snow.CORNER + Vector2(centre) * snow.cell
    _expect(is_equal_approx(snow.sample_height(centre), snow.FRESH), "initial surface")
    for i in 5:
        # Different subcell registrations of the same straight tyre. Width at
        # half-depth uses linear crossings of the native SDF on both sides.
        var pos := origin + Vector2(i * 0.2 * snow.cell, i * 1.28)
        snow.stamp(pos - Vector2(0,0.45), pos + Vector2(0,0.45), Vector2.RIGHT, 1)
        snow.flush()
        var row := roundi((pos.y - snow.CORNER.y) / snow.cell)
        var half_depth: float = snow.FRESH - 0.065
        var crossings := PackedFloat64Array()
        for x in range(centre.x - 8, centre.x + 8):
            var left: float = snow.sample_height(Vector2i(x, row))
            var right: float = snow.sample_height(Vector2i(x + 1, row))
            if (left < half_depth) != (right < half_depth):
                crossings.append((x + inverse_lerp(left, right, half_depth)) * snow.cell)
        width_samples.append(crossings[1]-crossings[0] if crossings.size() == 2 else 0.0)
    _expect(snow.sample_height(centre) < 0.0, "asphalt exposure")
    _expect(snow.deposits > 0, "snow displaced")
    # Compare duplicate seam samples with their canonical owner.
    for key in snow.volumes:
        for x in range(-snow.low_pad, snow.cells + snow.high_pad):
            var p: Vector2i = key * snow.cells + Vector2i(x, 0)
            var h: float = -snow.volumes[key].get_voxel_f(x + snow.low_pad, snow.low_pad + 1, snow.low_pad, snow.SDF) * snow.cell
            _expect(absf(h - snow.sample_height(p)) < 0.0001, "seam")
    var kept: float = snow.sample_height(centre)
    lab.reset_car()
    var distance_start: Vector2 = lab.model.position
    Input.action_press("throttle")
    for i in 220:
        if i == 118:
            Input.action_press("steer_right", 0.78)
            Input.action_press("handbrake")
        if i == 148:
            Input.action_release("handbrake")
        lab.drive(DT)
        snow.flush()
    _expect(lab.model.position.distance_to(distance_start) > 3, "input drive")
    _expect(Array(lab.wheel_count).min() > 0, "all four hubs edit")
    _expect(is_equal_approx(kept, snow.sample_height(centre)), "rut survives leaving/reset")
    _expect(snow.dirty.is_empty() and snow.volumes.size() <= snow.meshes.size(), "bounded buffers")
    var result := {"cell_m":snow.cell, "tyre_m":snow.tyre_width, "half_depth_width_m":Array(width_samples),
        "issues":Array(problems), "wheels":Array(lab.wheel_count), "cut_height_m":kept, "tiles":snow.volumes.size()}
    _save(result)
    print("SNOW_CHECK ", JSON.stringify(result))
    get_tree().quit(0 if problems.is_empty() else 1)
