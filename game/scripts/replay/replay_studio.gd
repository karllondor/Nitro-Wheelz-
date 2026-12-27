extends Node3D
const Take = preload("replay_take.gd")
const Store = preload("replay_store.gd")
const Stage = preload("replay_stage.gd")
const Director = preload("replay_director.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Controls = preload("replay_controls.gd")
enum {ENTERING, PAUSED, HIDING, PLAYING, EDITING, PHOTO, CLOSED}
signal returned
var state := ENTERING
var seconds := 0.0
var pending_seek := -1.0
var scrubbing := false
var scrub_updates := 0
var rate := 1.0
var stage: Stage
var layer: CanvasLayer
var surface: Control
var bar: Controls
var diagnostics: CanvasLayer
var exporting := false
var layout_unit := 1.0
var progress := 0.0
var tween: Tween
var fingers := {}
var press_at := Vector2.ZERO
var press_state := CLOSED
var dragged := false
var mouse_down := false
var race
var previous_mode: ProcessMode
var previous_cam: Camera3D
var previous_mouse := Input.MOUSE_MODE_VISIBLE
var hidden: Array[Node] = []
var saved_file := ""
var current_take: Take
var presets := preload("replay_camera_presets.gd").new()
var initial_photo := {}
var initial_lock := {}

## For results, borrow only the finished venue. The held results board is
## restored directly, so returning cannot call the scoring/persistence path.
static func watch_finished(host) -> void:
    if not host.finished or not host.replay_recorder or not host.replay_recorder.completed:
        return
    _watch_host(host,host.replay_recorder.take)

static func watch_park(host) -> void:
    if not host.paused or not host.park or host.net or not host.replay_recorder:
        return
    var snapshot: Take = host.replay_recorder.snapshot()
    if snapshot:
        _watch_host(host,snapshot)

static func _watch_host(host, data: Take) -> void:
    if host.has_node("ReplayStudio"):
        return
    var studio = load("res://scenes/replay/studio.tscn").instantiate()
    studio.name = "ReplayStudio"
    studio.race = host
    studio.current_take = data
    host.add_child(studio)

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    var reason := Stage.availability(current_take)
    if not reason.is_empty():
        var dialog := AcceptDialog.new()
        dialog.dialog_text = reason
        add_child(dialog)
        dialog.close_requested.connect(_close)
        dialog.confirmed.connect(_close)
        dialog.popup_centered()
        return
    layer = CanvasLayer.new()
    surface = Control.new()
    bar = Controls.new()
    previous_mouse = Input.mouse_mode
    previous_cam = get_viewport().get_camera_3d()
    if race:
        previous_mode = race.process_mode
        race.process_mode = Node.PROCESS_MODE_DISABLED
        for child in race.get_children():
            if child is CanvasLayer or child == race.car_root or child == race.skid_node or child == race.winter_fx                     or (child is CPUParticles3D and child in race.tyre_smoke) or (race.park != null and child in [race.park.ghost,race.park.beacon]):
                if child.visible:
                    hidden.append(child)
                    child.hide()
    var loading: NitroBusy
    if get_tree().get_script() == null and DisplayServer.get_name() != "headless":
        loading = NitroBusy.open(self,"LOADING REPLAY",false,true)
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    stage = Stage.new()
    add_child(stage)
    stage.setup(current_take, race.track if race else null, race.race_environment if race else null)
    layer.layer = 50
    add_child(layer)
    layer.add_child(surface)
    surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    surface.mouse_filter = Control.MOUSE_FILTER_STOP
    surface.gui_input.connect(_gesture)
    surface.add_child(bar)
    var preset_error := presets.open()
    bar.build(self)
    diagnostics = NitroTouchDiag.attach(self)
    _sync()
    surface.resized.connect(_layout)
    bar.minimum_size_changed.connect(_place.call_deferred)
    _layout()
    _slide(true)
    var recorder := get_node_or_null("/root/BlackBox")
    if recorder != null and recorder.has_method("bind_replay"):
        recorder.bind_replay(self)
    var entry_notes := PackedStringArray()
    if preset_error != OK:
        entry_notes.append("Camera presets could not be opened · " + error_string(preset_error))
    if current_take.meta.get("conditions",{}).get("season") == "WINTER" and not "winter" in stage.environment:
        entry_notes.append("Winter LAB surface unavailable in this build. Recorded line and wheel motion are preserved.")
    if not Stage.recorded_model_matches(current_take):
        entry_notes.append("Recorded model has changed. Showing the current catalog model.")
    if current_take.meta.get("truncated",false):
        entry_notes.append("First 10 minutes of this run.")
    if race and not race.replay_recorder.storage_notice.is_empty():
        entry_notes.append(race.replay_recorder.storage_notice)
    _notice(" ".join(entry_notes))
    if loading:
        loading.close()

func _layout() -> void:
    var safe := Style.safe_play_rect(get_viewport())
    var portrait := safe.size.y > safe.size.x
    layout_unit = safe.size.x / 360.0 if portrait else minf(safe.size.x / 1000.0, safe.size.y / 660.0)
    bar.apply_scale(layout_unit)
    _place()

func _place() -> void:
    if not bar.is_inside_tree():
        return
    var safe := Style.safe_play_rect(get_viewport())
    var available := safe.grow(-Controls.PANEL_MARGIN * layout_unit)
    var width := minf(available.size.x, 476.0 * layout_unit)
    bar.size = Vector2(width, bar.get_combined_minimum_size().y)
    bar.position = Vector2(available.get_center().x - bar.size.x * 0.5,
        lerpf(surface.size.y + 2, available.end.y - bar.size.y, progress))

func _set_progress(value: float) -> void:
    progress = value
    _place()

func _slide(show_bar: bool) -> void:
    if tween:
        tween.kill()
    state = ENTERING if show_bar else HIDING
    bar.close_picker()
    bar.set_transport_icon(not show_bar)
    bar.show()
    bar.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
    bar.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
    tween = create_tween()
    tween.tween_method(_set_progress,progress,1.0 if show_bar else 0.0,0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if show_bar else Tween.EASE_IN)
    tween.tween_callback(func():
        if show_bar:
            state = PAUSED
            bar.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
            bar.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
        else:
            bar.hide()
            Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
            state = PLAYING
            stage.audio.pause_audio(false)
            stage.audio.activate())

func _notice(message: String) -> void:
    bar.status.text = message
    bar.status.visible = not message.is_empty()

func _sync() -> void:
    bar.elapsed.text = _clock(seconds)
    bar.duration.text = "/ " + _clock(current_take.duration())
    bar.slider.set_value_no_signal(seconds)
    bar.set_mode(stage.director.mode)

static func _clock(t: float) -> String:
    return "%d:%02d" % [int(t)/60,int(t)%60]

func play() -> void:
    if state != PAUSED:
        return
    if pending_seek >= 0.0:
        seek(pending_seek)
    if seconds >= current_take.duration():
        seek(0.0)
    _notice("")
    _slide(false)

func pause() -> void:
    if state != PLAYING:
        return
    Input.mouse_mode = previous_mouse
    stage.audio.pause_audio(true)
    if stage.variant != current_take.meta.car:
        _notice("%s · synthesized engine" % stage.Cars.info(stage.variant).short)
    _sync()
    _slide(true)

func begin_scrub() -> void:
    scrubbing = true
    scrub_updates = 0

func scrub_to(t: float) -> void:
    if scrubbing and state == PAUSED:
        scrub_updates += 1
        bar.elapsed.text = _clock(t)
    else:
        seek(t)

func finish_scrub(changed: bool) -> void:
    scrubbing = false
    if changed and state == PAUSED:
        if scrub_updates <= 1:
            seek(bar.slider.value)
        else:
            pending_seek = bar.slider.value

func seek(t: float) -> void:
    if state != PAUSED:
        return
    pending_seek = -1.0
    seconds = clampf(t,0,current_take.duration())
    stage.display(seconds,true)
    _sync()

func _process(delta: float) -> void:
    if state == PAUSED and not scrubbing and pending_seek >= 0.0:
        if stage.director.prepare_seek(pending_seek):
            seek(pending_seek)
    if state == PLAYING:
        var before := seconds
        seconds = minf(seconds+delta*rate,current_take.duration())
        stage.display(seconds,false,seconds-before)
        if seconds >= current_take.duration():
            pause()

func begin_edit() -> void:
    if state != PAUSED:
        return
    if pending_seek >= 0.0:
        seek(pending_seek)
    _notice("")
    bar.close_picker()
    state = EDITING
    initial_photo = stage.photo_lens.snapshot()
    initial_lock = {
        "active":stage.director.frame_locked, "pose":stage.director.locked_transform,
        "fov":stage.director.locked_fov, "size":stage.director.locked_size,
        "projection":stage.director.locked_projection,
    }
    stage.director.begin_edit(stage.car_pose())
    bar.photo_controls.sync()
    bar.follow.button_pressed = stage.director.relative
    bar.normal.hide()
    bar.edit.show()
    _layout()
    _edit_frame()

func _edit_frame() -> void:
    stage.director.frame(seconds,stage.row,true)
    stage.fit_camera_shadows()
    stage.refresh_snow_view(true)

func _reset_camera() -> void:
    if stage.director.frame_locked:
        return
    stage.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    stage.camera.fov = 50.0
    stage.director.roll = 0.0
    var origin := stage.car_pose().origin
    stage.director.pivot = origin + Vector3.UP
    stage.director.pitch = 0.28
    stage.director.yaw = stage.car.rotation.y+0.48
    stage.director.distance = 8.0
    _edit_frame()

func _finish_edit(apply: bool) -> void:
    if state != EDITING:
        return
    if apply:
        stage.director.apply_edit(stage.car_pose(),bar.follow.button_pressed)
    else:
        stage.director.mode = stage.director.saved_mode
        stage.director.frame_locked = initial_lock.active
        stage.director.locked_transform = initial_lock.pose
        stage.director.locked_fov = initial_lock.fov
        stage.director.locked_size = initial_lock.size
        stage.director.locked_projection = initial_lock.projection
        stage.photo_lens.restore(initial_photo)
        refresh_photo()
    state = PAUSED
    fingers.clear()
    mouse_down = false
    bar.edit.hide()
    bar.normal.show()
    stage.director.frame(seconds,stage.row)
    stage.fit_camera_shadows()
    stage.refresh_snow_view()
    _sync()

func _photo() -> void:
    if state == EDITING:
        state = PHOTO
        if is_instance_valid(diagnostics):
            diagnostics.hide()
        Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
        bar.hide()

func _save() -> void:
    if saved_file.is_empty():
        saved_file = Store.save(current_take)
    _notice("Saved to replay library." if not saved_file.is_empty() else Store.last_error)

func cycle_car() -> void:
    if state not in [PAUSED, PLAYING, EDITING]:
        return
    stage.cycle_car(seconds)
    if state == PAUSED:
        _notice("%s · synthesized engine" % stage.Cars.info(stage.variant).short)

func refresh_photo() -> void:
    stage.refresh_photo(seconds)

func toggle_frame_lock(enabled: bool) -> void:
    if enabled:
        stage.director.freeze_frame()
    else:
        stage.director.frame_locked = false
        var previous_mode: int = stage.director.saved_mode
        stage.director.begin_edit(stage.car_pose())
        stage.director.saved_mode = previous_mode

func seek_photo(t: float) -> void:
    if state != EDITING:
        return
    seconds = clampf(t,0,current_take.duration())
    var view: Transform3D = stage.camera.global_transform
    var projection: int = stage.camera.projection
    var fov: float = stage.camera.fov
    var size: float = stage.camera.size
    stage.display(seconds,true)
    stage.camera.global_transform = view
    stage.camera.projection = projection
    stage.camera.fov = fov
    stage.camera.size = size
    _edit_frame()

func photo_snapshot() -> Dictionary:
    var follow: bool = bar.follow.button_pressed
    var camera: Camera3D = stage.camera
    return {
        "pose":stage.car_pose().affine_inverse()*camera.global_transform if follow else camera.global_transform,
        "relative":follow, "projection":camera.projection, "fov":camera.fov, "size":camera.size,
        "photo":stage.photo_lens.snapshot(),
    }

func use_preset(entry: Dictionary) -> void:
    var camera: Camera3D = stage.camera
    var director: Director = stage.director
    var pose: Transform3D = stage.car_pose()*entry.pose if entry.relative else entry.pose
    director.frame_locked = false
    camera.global_transform = pose
    camera.projection = entry.projection
    camera.fov = entry.fov
    camera.size = entry.size
    var previous_mode := director.saved_mode
    director.begin_edit(stage.car_pose())
    director.saved_mode = previous_mode
    stage.photo_lens.restore(entry.photo)
    bar.follow.set_pressed_no_signal(entry.relative)
    bar._follow_changed(entry.relative)
    bar.photo_controls.sync()
    _edit_frame()
    refresh_photo()

func hot_zone(right := false) -> Rect2:
    return Style.corner_zone(get_viewport(), right)

func diag_touch_zones() -> Dictionary:
    if state in [PLAYING, PAUSED] and not bar.camera_list.visible:
        return {"Camera":hot_zone(), "Swap car":hot_zone(true)}
    return {}

func _tap(at: Vector2) -> void:
    if exporting:
        return
    # Only releases routed to the uncovered surface reach here. Children
    # such as PHOTO and the timeline retain their native GUI hit priority.
    if state in [PLAYING, PAUSED] and not bar.camera_list.visible:
        if hot_zone().has_point(at):
            stage.director.cycle(seconds,stage.row)
            if state == PAUSED:
                stage.fit_camera_shadows()
                _sync()
            return
        if hot_zone(true).has_point(at):
            cycle_car()
            return
    match state:
        PLAYING: pause()
        PAUSED:
            if bar.camera_list.visible:
                bar.close_picker()
            else:
                play()
        PHOTO:
            Input.mouse_mode = previous_mouse
            state = EDITING
            bar.show()
            if is_instance_valid(diagnostics):
                diagnostics.show()

## Capture only the paused viewport at native resolution. Keep the original
## take and its storage directory independent of the user's PNG destination.
func export_photo() -> void:
    if state != EDITING or exporting:
        return
    if DisplayServer.get_name() == "headless":
        _notice("Photo export requires a rendering viewport.")
        return
    exporting = true
    _photo()
    await RenderingServer.frame_post_draw
    var frame := get_viewport().get_texture().get_image()
    exporting = false
    _tap(Vector2.ZERO)
    if frame == null or frame.is_empty():
        _notice("Could not capture the photo.")
        return
    var bytes := frame.save_png_to_buffer()
    var filename := "Nitro-%s-%d.png" % [stage.variant,roundi(seconds*1000)]
    if OS.has_feature("web"):
        JavaScriptBridge.download_buffer(bytes,filename,"image/png")
        return
    exporting = true
    var chosen := func(ok: bool, paths: PackedStringArray, _filter: int):
        exporting = false
        if ok and not paths.is_empty():
            var file := FileAccess.open(paths[0], FileAccess.WRITE)
            var saved := file != null and file.store_buffer(bytes)
            if file:
                file.flush()
                saved = saved and file.get_error() == OK
                file.close()
            _notice("Photo exported." if saved else "Could not write the photo.")
    if OS.get_name() == "Android":
        var err := DisplayServer.file_dialog_show("Export photo","",filename,false,
            DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,["image/png"],chosen)
        if err != OK:
            exporting = false
            _notice("Photo export unavailable · " + error_string(err))
        return
    var dialog := FileDialog.new()
    dialog.name = "PhotoDestination"
    dialog.title = "Export photo"
    dialog.access = FileDialog.ACCESS_FILESYSTEM
    dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
    dialog.filters = PackedStringArray(["*.png ; PNG image"])
    dialog.current_file = filename
    dialog.file_selected.connect(func(path):
        chosen.call(true,PackedStringArray([path]),0)
        dialog.queue_free())
    dialog.canceled.connect(func():
        exporting = false
        dialog.queue_free())
    surface.add_child(dialog)
    dialog.popup_centered_ratio(0.8)

func _gesture(event: InputEvent) -> void:
    if event.device == InputEvent.DEVICE_ID_EMULATION:
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            if fingers.is_empty():
                press_at = event.position
                press_state = state
                dragged = false
            else:
                dragged = true
            fingers[event.index] = event.position
        elif fingers.has(event.index):
            fingers.erase(event.index)
            if fingers.is_empty() and state==press_state and not dragged and not event.canceled and press_at.distance_to(event.position)<12.0:
                _tap(event.position)
        surface.accept_event()
    elif event is InputEventScreenDrag and fingers.has(event.index):
        var old: Vector2 = fingers[event.index]
        fingers[event.index] = event.position
        dragged = dragged or press_at.distance_to(event.position)>8.0
        if state == EDITING and not stage.director.frame_locked:
            if fingers.size() == 1:
                stage.director.orbit(event.position-old)
            elif fingers.size() == 2:
                var keys := fingers.keys()
                var other: Vector2 = fingers[keys[1] if keys[0] == event.index else keys[0]]
                stage.director.pan((event.position-old)*0.5,stage.car.position,surface.size.y)
                stage.director.dolly(maxf(2,old.distance_to(other))/maxf(2,event.position.distance_to(other)))
            _edit_frame()
        surface.accept_event()
    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
            var had_press := mouse_down
            mouse_down = event.pressed
            if event.pressed:
                press_at = event.position
                press_state = state
                dragged = false
            elif had_press and state==press_state and event.button_index == MOUSE_BUTTON_LEFT and not dragged and not event.canceled and press_at.distance_to(event.position)<12.0:
                _tap(event.position)
        elif state == EDITING and event.pressed and not stage.director.frame_locked:
            if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
                stage.director.dolly(0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1)
                _edit_frame()
        surface.accept_event()
    elif event is InputEventMouseMotion and mouse_down:
        dragged = dragged or press_at.distance_to(event.position)>8.0
        if state == EDITING and not stage.director.frame_locked:
            if event.button_mask & MOUSE_BUTTON_MASK_RIGHT or event.shift_pressed:
                stage.director.pan(event.relative,stage.car.position,surface.size.y)
            else:
                stage.director.orbit(event.relative)
            _edit_frame()
        surface.accept_event()

func _input(event: InputEvent) -> void:
    if exporting or (is_instance_valid(bar) and bar.photo_controls.collection.visible):
        return
    var recorder = get_node_or_null("/root/BlackBox")
    if recorder and (recorder.capture_pending or (is_instance_valid(recorder.panel) and recorder.panel.visible)):
        return
    if not is_instance_valid(stage) or not stage.is_inside_tree() or (event is InputEventKey and event.echo):
        return
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        match state:
            PLAYING: pause()
            HIDING: _slide(true)
            PHOTO: _tap(Vector2.ZERO)
            EDITING: _finish_edit(false)
            PAUSED:
                if bar.camera_list.visible:
                    bar.close_picker()
                    bar.picker.grab_focus()
                else:
                    _close()
    elif state == PLAYING and event.is_action_pressed("camera_toggle"):
        stage.director.cycle(seconds,stage.row)
        stage.refresh_snow_view()
        get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and event.keycode == KEY_SPACE and state in [PLAYING,PAUSED]:
        if state == PAUSED:
            play()
        else:
            pause()
        get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
        fingers.clear()
        mouse_down = false
        if state == PLAYING:
            pause()
        elif state == HIDING:
            _slide(true)

func _close() -> void:
    if state == CLOSED:
        return
    state = CLOSED
    if tween:
        tween.kill()
    if is_instance_valid(stage):
        Input.mouse_mode = previous_mouse
    if race and is_instance_valid(stage) and stage.is_inside_tree():
        stage.release_environment()
        race.process_mode = previous_mode
        for node in hidden:
            node.show()
        race.refresh_road_lighting()
    if is_instance_valid(previous_cam):
        previous_cam.make_current()
    returned.emit()
    queue_free()
