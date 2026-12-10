extends Node
## Run recording_test first in the same disposable profile. Exercises routed
## viewport input, the real slide tween and serialized data in the native scene.
const Store = preload("res://scripts/replay/replay_store.gd")
const Take = preload("res://scripts/replay/replay_take.gd")
const Director = preload("res://scripts/replay/replay_director.gd")
const Studio = preload("res://scenes/replay/studio.tscn")
var studio
var failures := 0
var trace: Array[String] = []
var output := OS.get_environment("REPLAY_CAPTURE_DIR")
var screenshots := false

func _ready() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error(message)
    else:
        trace.append(message)

func _run() -> void:
    # Export rehearsals add the recording_test output to a disposable PCK.
    if FileAccess.file_exists("res://tests/replay/fixture.nwr") and not FileAccess.file_exists(Store.DIR.path_join(Store.LAST)):
        DirAccess.make_dir_recursive_absolute(Store.DIR)
        var file := FileAccess.open(Store.DIR.path_join(Store.LAST),FileAccess.WRITE)
        file.store_buffer(FileAccess.get_file_as_bytes("res://tests/replay/fixture.nwr"))
        file.close()
    var take := Store.read(Store.LAST)
    if not take:
        push_error(Store.last_error)
        get_tree().quit(1)
        return
    screenshots = not output.is_empty() and DisplayServer.get_name() != "headless"
    if screenshots:
        DirAccess.make_dir_recursive_absolute(output)
    # Photo Pro initializes its local collection once, before byte hashing.
    var presets := preload("res://scripts/replay/replay_camera_presets.gd").new()
    check(presets.open() == OK, "Camera collection persists separately from the replay")
    var fingerprint := _saves()
    studio = Studio.instantiate()
    studio.current_take = take
    get_tree().root.add_child(studio)
    await _settle()
    check(studio.state==studio.PAUSED and studio.seconds==0,"Paused first frame")
    await _snap("paused")
    _check_player_controls()
    _check_panel_margins("paused")
    var original_insets := NWTokens.simulated_insets
    NWTokens.simulated_insets = Vector4(12, 22, 4, 28)
    studio._layout()
    await get_tree().process_frame
    await get_tree().process_frame
    _check_panel_margins("system insets")
    var safe := NitroHudStyle.safe_play_rect(get_viewport())
    var left: Rect2 = studio.hot_zone()
    var right: Rect2 = studio.hot_zone(true)
    check(left.position.is_equal_approx(safe.position) and is_equal_approx(right.end.x,safe.end.x)
        and is_equal_approx(left.position.y,right.position.y) and left.size.is_equal_approx(right.size)
        and left.size.is_equal_approx(safe.size*Vector2(0.27,0.14)), "Both corners follow asymmetric safe insets")
    var start := right.get_center()
    _touch(1,start,true)
    _drag(1,start+Vector2(25,0),Vector2(25,0))
    _touch(1,start,false)
    check(studio.stage.variant == take.meta.car and studio.state == studio.PAUSED,"A drag over the swap corner is ignored")
    NWTokens.simulated_insets = original_insets
    studio._layout()
    await get_tree().process_frame
    await get_tree().process_frame
    _click(studio.bar.picker.get_global_rect().get_center())
    await get_tree().process_frame
    var back_event := InputEventAction.new()
    back_event.action = "ui_cancel"
    back_event.pressed = true
    get_tree().root.push_input(back_event, true)
    await get_tree().process_frame
    check(not studio.bar.camera_list.visible and studio.state == studio.PAUSED, "Back dismisses camera choices before leaving replay")
    var speed_target: Rect2 = studio.bar.speed.get_global_rect()
    # Tap just outside the painted circle but inside the original button.
    var speed_edge := speed_target.position + speed_target.size * Vector2(0.02, 0.5)
    for expected in [2.0, 0.5, 1.0]:
        _click(speed_edge)
        check(studio.rate == expected and studio.state == studio.PAUSED, "Speed cycles from the transparent touch margin while paused")
    var scrub: Rect2 = studio.bar.slider.get_global_rect()
    _check_timeline_edges(scrub)
    _click(scrub.position + scrub.size * Vector2(0.36, 0.5))
    check(studio.state == studio.PAUSED and absf(studio.seconds / take.duration() - 0.36) < 0.025, "Routed timeline click seeks")
    var swap_pose: Transform3D = studio.stage.camera.transform
    var swap_time: float = studio.seconds
    var recorded: String = take.meta.car
    _press("Swap car")
    check(studio.stage.variant != recorded and studio.seconds == swap_time and studio.stage.camera.transform == swap_pose,
        "Visible swap preserves camera and time")
    for i in studio.stage.Cars.ORDER.size()-1:
        _click(studio.hot_zone(true).get_center())
    check(studio.stage.variant == recorded and take.meta.car == recorded, "Right corner wraps to the recorded car")
    await _snap("progress")
    studio.seek(0)
    var free: Vector2 = studio.surface.size*Vector2(0.54,0.26)
    _click(free)
    check(studio.state==studio.HIDING and studio.seconds==0.0,"Viewport Play starts exit with clock frozen")
    if screenshots:
        await get_tree().create_timer(0.11).timeout
    check(studio.bar.play_button.icon == NitroUiIcons.canonical("pause"), "Play switches to the pause glyph during exit")
    await _snap("strip-exiting")
    _click(free) # A second release in the exit transition cannot reverse it.
    var guarded := true
    for i in 100:
        if studio.state==studio.PLAYING:
            break
        guarded = guarded and studio.seconds==0.0
        await get_tree().process_frame
    check(guarded and studio.state==studio.PLAYING and not studio.bar.visible,"Clock held until strip completely gone")
    await _snap("clean")
    var playing_time: float = studio.seconds
    var playing_mode: int = studio.stage.director.mode
    _click(studio.hot_zone(true).get_center())
    check(studio.state == studio.PLAYING and not studio.bar.visible and studio.seconds == playing_time and studio.stage.director.mode == playing_mode,
        "Right corner swaps while the clock and clean camera keep playing")
    var order := PackedInt32Array()
    for i in 10:
        var before: float = studio.seconds
        _click(studio.hot_zone().get_center())
        order.append(studio.stage.director.active)
        check(studio.state==studio.PLAYING and not studio.bar.is_visible_in_tree() and studio.seconds>=before,"Clean switch %d" % (i+1))
        await get_tree().process_frame
    print("CAMERA ORDER ",order)
    check(order[9]==order[0] and Director.DRONE in order and order[0]!=order[1],"Stable camera wrap")
    _click(free)
    var stopped: float = studio.seconds
    await _settle()
    check(studio.state==studio.PAUSED and studio.seconds==stopped and studio.bar.visible,"Tap freezes time during entrance")
    studio.bar.slider.value = 25.5
    _press("Forward 5 seconds")
    check(is_equal_approx(studio.seconds,30.5),"Forward five seconds")
    _press("Rewind 5 seconds")
    check(is_equal_approx(studio.seconds,25.5),"Back five seconds")
    for t in [8.0,4.7,8.0,0.0,take.duration(),5.0]:
        studio.seek(t)
        var row := take.sample(t)
        check(studio.stage.car.position.distance_to(Take.position_of(row))<0.001 and studio.stage.lamps.bits==int(row[Take.LAMPS]) and absf(studio.stage.audio.synth.rpm-row[Take.RPM])<0.01,"Seek restores pose, lamps and RPM at %.2f" % t)
    var mark_count := Take.upper(take.marks,Take.MARK_WIDTH,8.0)
    studio.seek(8.0)
    var triangles: int = studio.stage.effects.ribbons.triangle_count()
    studio.seek(0.0)
    studio.seek(8.0)
    check(mark_count>0 and triangles>0 and studio.stage.effects.ribbons.triangle_count()==triangles,"Repeated seek reconstructs recorded skid geometry once")
    var smoke_index := -1
    for i in take.count():
        if int(take.frames[i*Take.WIDTH+Take.FLAGS]) & Take.SMOKE:
            smoke_index = i
            break
    if smoke_index >= 0:
        studio.seek(take.frames[smoke_index*Take.WIDTH]+0.15)
        var poses := []
        for emitter in studio.stage.effects.emitters:
            poses.append(emitter.global_transform)
        var smoke_t: float = studio.seconds
        studio.seek(0)
        studio.seek(smoke_t)
        var matched := true
        for i in poses.size():
            var emitter: CPUParticles3D = studio.stage.effects.emitters[i]
            matched = matched and emitter.visible and emitter.global_transform.is_equal_approx(poses[i]) and emitter.amount == 36 and is_equal_approx(emitter.lifetime,1.15)
        check(matched,"Seek reconstructs both native live smoke emitters at the same rear hubs")
    studio.seek(5.0)
    await _pick(Director.CHASE)
    check(studio.stage.director.mode==Director.CHASE and studio.bar.mode_label.text=="CHASE","Named CHASE picker and indicator")
    var original: Transform3D = studio.stage.camera.transform
    _press("Manual camera and photo mode")
    await get_tree().process_frame
    await get_tree().process_frame
    _touch(0,free,true)
    _drag(0,free+Vector2(45,12),Vector2(45,12))
    _touch(1,free+Vector2(90,0),true)
    _drag(1,free+Vector2(112,18),Vector2(22,18))
    _touch(1,free+Vector2(112,18),false)
    _touch(0,free+Vector2(45,12),false)
    _click(studio.hot_zone().get_center())
    check(studio.state==studio.EDITING and studio.seconds==5.0 and not studio.stage.camera.transform.is_equal_approx(original),"Orbit, pan, pinch and hot-zone editing lock")
    _check_panel_margins("manual")
    await _snap("manual")
    if screenshots:
        _press("Export PNG")
        await RenderingServer.frame_post_draw
        await get_tree().process_frame
        var dialog := studio.surface.get_node_or_null("PhotoDestination") as FileDialog
        check(dialog != null,"Native photo action opens Save As")
        if dialog:
            var photo := output.path_join("exported-photo.png")
            dialog.current_path = photo
            dialog.get_ok_button().pressed.emit()
            await get_tree().process_frame
            await get_tree().process_frame
            var exported := Image.load_from_file(photo)
            check(exported != null and exported.get_size() == DisplayServer.window_get_size(),"Exported PNG decodes at native viewport size")
    _press("Photo preview")
    check(studio.state==studio.PHOTO and not studio.bar.visible,"Photo hides controls")
    await _snap("photo")
    _click(free)
    check(studio.state==studio.EDITING and studio.seconds==5.0,"Still preview tap returns to edit without time advance")
    var edited: Transform3D = studio.stage.camera.transform
    _press("Apply")
    await get_tree().process_frame
    await get_tree().process_frame
    check(studio.state==studio.PAUSED and edited.is_equal_approx(studio.stage.camera.transform),"Applied framing retained, paused")
    var relative: Transform3D = studio.stage.car_pose().affine_inverse()*edited
    studio.seek(14)
    check((studio.stage.car_pose()*relative).is_equal_approx(studio.stage.camera.transform),"Applied camera follows car after seek")
    _press("Manual camera and photo mode")
    await get_tree().process_frame
    await get_tree().process_frame
    _press("Reset camera")
    _press("Cancel")
    await get_tree().process_frame
    await get_tree().process_frame
    check((studio.stage.car_pose()*relative).is_equal_approx(studio.stage.camera.transform),"Cancel restores previous custom frame")
    await _pick(Director.AUTO)
    _check_auto_framing(minf(60.0, take.duration()))
    var cuts: PackedFloat32Array = studio.stage.director.starts
    var planned: PackedInt32Array = studio.stage.director.cuts
    var distinct := {}
    var valid := true
    for i in cuts.size():
        if cuts[i]>60:
            break
        if i>0:
            valid = valid and cuts[i]-cuts[i-1]>=3.0 and cuts[i]-cuts[i-1]<=5.0 and planned[i]!=planned[i-1]
        distinct[planned[i]] = true
    check(valid and distinct.size()>=4,"60-second AUTO schedule, dwell and variety")
    _check_midshot_obstruction()
    studio.seek(21)
    var pose: Transform3D = studio.stage.camera.transform
    studio.seek(55)
    studio.seek(21)
    check(pose.is_equal_approx(studio.stage.camera.transform),"Deterministic AUTO after reverse seek")
    _press("Save replay")
    var saved: String = studio.saved_file
    _press("Save replay")
    var stored := Store.read(saved)
    check(stored != null and stored.frames == take.frames and studio.saved_file == saved, "Save control retains this take once")
    studio.seek(take.duration())
    _press("Play")
    await _settle()
    check(studio.seconds<2 and studio.state==studio.PLAYING,"Restart at end")
    _click(free)
    await _settle()
    _press("Back")
    await get_tree().process_frame
    await get_tree().process_frame
    check(not is_instance_valid(studio), "Back closes the player")
    check(_saves()==fingerprint,"Non-replay player files byte-identical")
    print("ASSERTIONS ",trace.size()," failures=",failures," AUTO cuts=",cuts," shots=",planned)
    if failures==0:
        print("PASS: replay transport, ten switches, editing, seeking, 60-second director and save isolation")
    if OS.has_feature("web") and failures == 0:
        # Browser exports normally stay alive after Back. Exercise a real
        # destination and let the browser harness close its own page.
        var tree := get_tree()
        tree.scene_changed.connect(func():
            if tree.current_scene.name == "ReplayLibrary":
                print("WEB RETURN replay library ready"), CONNECT_ONE_SHOT)
        tree.change_scene_to_file("res://scenes/replay/library.tscn")
    else:
        get_tree().quit(1 if failures else 0)

func _check_panel_margins(view: String) -> void:
    var safe := NitroHudStyle.safe_play_rect(get_viewport())
    var panel: Rect2 = studio.bar.get_global_rect()
    var content: Rect2 = studio.bar.rows.get_global_rect()
    var inside := Vector4(content.position.x - panel.position.x, content.position.y - panel.position.y,
        panel.end.x - content.end.x, panel.end.y - content.end.y)
    var target: float = 16.0 * studio.layout_unit
    var vertical: float = 6.5 * studio.layout_unit
    check(absf(inside.x - target) <= 1.0 and absf(inside.z - target) <= 1.0
        and absf(inside.y - vertical) <= 1.0 and absf(inside.w - vertical) <= 1.0,
        "Symmetric compact panel padding in " + view)
    var outside := safe.grow(-target + 1.0)
    check(outside.encloses(panel) and absf(safe.end.y - panel.end.y - target) <= 1.0,
        "Panel clears the safe edges in " + view)
    if view == "paused":
        var px := get_viewport().get_screen_transform().get_scale().x
        check(absf(panel.size.y - 155.0 * studio.layout_unit) <= 3.0,
            "Paused panel matches the previous 155-unit height")
        var upper: Rect2 = studio.bar.picker.get_theme_stylebox("normal")._get_draw_rect(studio.bar.picker.get_global_rect())
        var lower: Rect2 = studio.bar.play_button.get_global_rect()
        var top_gap := upper.position.y - panel.position.y
        var bottom_gap := panel.end.y - lower.end.y
        var rail_y: float = studio.bar.slider.get_global_rect().get_center().y
        check(absf(top_gap - 15.7 * studio.layout_unit) <= 1.2 and absf(bottom_gap - 15.5 * studio.layout_unit) <= 1.2,
            "Visible button faces have balanced top and bottom clearance")
        check(absf(rail_y - panel.position.y - 72.5 * studio.layout_unit) <= 1.2,
            "The timeline stays at its original height within the panel")
        print("BUTTON ROWS window=", DisplayServer.window_get_size(), " top_gap_px=", top_gap * px,
            " bottom_gap_px=", bottom_gap * px, " rail_y_px=", rail_y * px)
        print("PANEL window=", DisplayServer.window_get_size(), " height_px=", panel.size.y * px, " padding_px=", inside * px,
            " bottom_inset_px=", (safe.end.y - panel.end.y) * px)

func _check_timeline_edges(scrub: Rect2) -> void:
    var u: float = studio.layout_unit
    var speed: Rect2 = studio.bar.speed.get_global_rect()
    _click(Vector2(speed.get_center().x, scrub.position.y + 2*u))
    check(studio.rate == 2.0 and studio.seconds == 0.0, "Upper button owns its edge next to the timeline")
    _click(speed.get_center())
    _click(speed.get_center())
    var forward: Button = studio.bar.find_child("Forward 5 seconds", true, false)
    _click(Vector2(forward.get_global_rect().get_center().x, scrub.end.y - 2*u))
    check(studio.seconds == 5.0, "Lower button owns its edge next to the timeline")
    _click(Vector2(scrub.position.x + scrub.size.x * 0.45, scrub.position.y + 2*u))
    check(absf(studio.seconds / studio.current_take.duration() - 0.45) < 0.025, "Upper timeline margin seeks between buttons")
    var manual: Button = studio.bar.find_child("Manual camera and photo mode", true, false)
    var rewind_button: Button = studio.bar.find_child("Rewind 5 seconds", true, false)
    var gap_x := (manual.get_global_rect().end.x + rewind_button.get_global_rect().position.x) * 0.5
    _click(Vector2(gap_x, scrub.end.y - 2*u))
    check(absf(studio.seconds / studio.current_take.duration() - (gap_x - scrub.position.x) / scrub.size.x) < 0.025,
        "Lower timeline margin seeks between buttons")

func _check_player_controls() -> void:
    var controls = studio.bar
    var safe := NitroHudStyle.safe_play_rect(get_viewport())
    check(safe.encloses(controls.get_global_rect()), "Player fits the viewport safe area")
    var names := ["Back", "Rewind 5 seconds", "Play", "Forward 5 seconds", "Select camera", "Manual camera and photo mode", "Swap car", "Save replay"]
    var round_vectors := true
    var touch_ok := true
    var min_px := INF
    var scale_x := get_viewport().get_screen_transform().get_scale().x
    for label in names:
        var button: Button = controls.find_child(label, true, false)
        if not button:
            round_vectors = false
            continue
        round_vectors = round_vectors and button.icon is DPITexture and button.text.is_empty() and is_equal_approx(button.size.x, button.size.y)
        min_px = minf(min_px, button.size.x * scale_x)
        touch_ok = touch_ok and button.size.x >= 44.0 * studio.layout_unit - 1.0
    check(round_vectors and controls.play_button.size.x > controls.picker.size.x, "Circular SVG controls with larger Play")
    check(touch_ok and controls.slider.size.y >= 44 * studio.layout_unit - 1.0, "Controls and timeline retain touch area")
    for button: Button in controls.find_children("*", "Button", true, false):
        var full: bool = button == controls.play_button or button.name in [&"Rewind 5 seconds", &"Forward 5 seconds"]
        var rect := Rect2(Vector2.ZERO, button.custom_minimum_size)
        # Camera rows expand to their available width when the picker opens.
        rect.size.x = maxf(rect.size.x, 44.0 * studio.layout_unit)
        var factor := 1.0 if full else 0.9
        var correct_states := true
        for state_name in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
            var style := button.get_theme_stylebox(state_name)
            if style is StyleBoxFlat:
                correct_states = correct_states and full
            else:
                var face: Rect2 = style._get_draw_rect(rect)
                correct_states = correct_states and face.get_center().is_equal_approx(rect.get_center()) and face.size.is_equal_approx(rect.size * factor)
        check(correct_states, "Visible size across button states: " + button.accessibility_name)
    var rail := controls.slider.get_theme_stylebox("grabber_area") as StyleBoxFlat
    check(rail.bg_color == NWTokens.ACTION and rail.get_minimum_size().y <= 4.0 * studio.layout_unit, "Thin Nitro orange progress rail")
    print("PLAYER window=", DisplayServer.window_get_size(), " smallest_button_px=", snappedf(min_px, 0.1), " logical_scale=", studio.layout_unit)

## Check the rendered camera against the intended subject, including the wheel
## and bumper for detail shots. Inspect successive poses within each edit.
func _check_auto_framing(horizon: float) -> void:
    var director = studio.stage.director
    var previous_slot := -1
    var previous_shot := -1
    var previous_pose := Transform3D.IDENTITY
    var unscheduled := 0
    var occluded := 0
    var offscreen := 0
    var max_move := 0.0
    var max_angle := 0.0
    var sampled := roundi(horizon * 30.0)
    for sample_index in sampled:
        var t := sample_index / 30.0
        studio.seek(t)
        var cam: Camera3D = studio.stage.camera
        var car: Transform3D = studio.stage.car_pose()
        var subject: Vector3 = car * Vector3(0, 0.95, 0)
        if director.active == Director.WHEEL:
            subject = car * Vector3(-0.93, 0.48, -1.20)
        elif director.active == Director.BUMPER:
            subject = car * Vector3(0, 0.75, 2.15)
        var view := cam.get_viewport().get_visible_rect()
        if not cam.global_transform.is_finite() or cam.is_position_behind(subject) or not view.has_point(cam.unproject_position(subject)):
            offscreen += 1
        if not director.sight.clear(subject, cam.global_position):
            occluded += 1
        var slot: int = maxi(0, director.starts.bsearch(t, false) - 1)
        if slot == previous_slot:
            if previous_shot != director.active:
                unscheduled += 1
            max_move = maxf(max_move, cam.global_position.distance_to(previous_pose.origin))
            var q := cam.global_basis.get_rotation_quaternion()
            max_angle = maxf(max_angle, rad_to_deg(q.angle_to(previous_pose.basis.get_rotation_quaternion())))
        previous_slot = slot
        previous_shot = director.active
        previous_pose = cam.global_transform
    print("FRAMING samples=", sampled, " offscreen=", offscreen, " blocked=", occluded,
        " unplanned_cuts=", unscheduled, " max_move_m=", max_move, " max_rotation_deg=", max_angle)
    check(offscreen == 0 and occluded == 0, "AUTO focal point stays visible and clears track geometry")
    check(unscheduled == 0 and max_move < 2.0 and max_angle < 15.0, "No sudden camera jumps between scheduled cuts")

func _check_midshot_obstruction() -> void:
    var director = studio.stage.director
    # A small mesh at the camera eye one quarter into the opening Trackside shot.
    # The initial, midpoint and final views are all clear of it.
    var probe: float = lerpf(director.starts[0], director.starts[1], 0.25)
    studio.seek(probe)
    var blocker := MeshInstance3D.new()
    blocker.name = "Replay QA portal"
    var box := BoxMesh.new()
    box.size = Vector3.ONE * 0.8
    blocker.mesh = box
    studio.stage.track.add_child(blocker)
    var subject: Vector3 = studio.stage.car_pose() * Vector3(0,0.95,0)
    blocker.global_position = subject.lerp(studio.stage.camera.global_position,0.72)
    var with_blocker := Director.new()
    with_blocker.setup(studio.stage.camera, studio.stage.track, studio.current_take)
    check(with_blocker.cuts[0] != director.cuts[0], "Mid-shot obstruction rejects the entire candidate cut")
    var safe_shot := true
    for tick in range(ceili(with_blocker.starts[1] * 30.0)):
        var t := tick / 30.0
        with_blocker.frame(t, studio.current_take.sample(t))
        safe_shot = safe_shot and with_blocker.active == with_blocker.cuts[0] and not with_blocker.used_fallback
    check(safe_shot, "Replacement shot stays clear through the obstructed interval")
    print("OBSTACLE initial=", Director.NAMES[director.cuts[0]], " replacement=", Director.NAMES[with_blocker.cuts[0]], " at_s=", snappedf(probe,0.001))
    blocker.free()

func _settle() -> void:
    await get_tree().create_timer(0.29).timeout
    await get_tree().process_frame

func _pick(id: int) -> void:
    _click(studio.bar.picker.get_global_rect().get_center())
    await get_tree().process_frame
    await get_tree().process_frame
    check(studio.bar.camera_list.visible, "Circular camera control opens the picker")
    if id == Director.CHASE:
        _check_panel_margins("camera list")
        await _snap("camera-list")
    var shot: Button = studio.bar.shots[id]
    studio.bar.camera_list.ensure_control_visible(shot)
    await get_tree().process_frame
    await get_tree().process_frame
    _click(shot.get_global_rect().get_center())
    await get_tree().process_frame
    await get_tree().process_frame
    check(studio.stage.director.mode == id, "Picked shot ID %d" % id)
    check(not studio.bar.camera_list.visible and studio.state == studio.PAUSED, "Named selection closes the picker and stays paused")

func _press(caption: String) -> void:
    for button: Button in studio.bar.find_children("*","Button",true,false):
        if button.accessibility_name==caption and button.is_visible_in_tree():
            _click(button.get_global_rect().get_center())
            return
    check(false,"Missing control "+caption)

func _click(at: Vector2) -> void:
    for down in [true,false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.position = at
        event.pressed = down
        get_tree().root.push_input(event,true)

func _touch(index: int, at: Vector2, down: bool) -> void:
    var event := InputEventScreenTouch.new()
    event.index = index
    event.position = at
    event.pressed = down
    get_tree().root.push_input(event,true)

func _drag(index: int, at: Vector2, delta: Vector2) -> void:
    var event := InputEventScreenDrag.new()
    event.index = index
    event.position = at
    event.relative = delta
    get_tree().root.push_input(event,true)

func _snap(label: String) -> void:
    if screenshots:
        await RenderingServer.frame_post_draw
        get_tree().root.get_texture().get_image().save_png(output.path_join(label+".png"))

func _saves() -> Dictionary:
    var hashes := {}
    for file in DirAccess.get_files_at("user://"):
        hashes[file] = FileAccess.get_sha256("user://".path_join(file))
    return hashes
