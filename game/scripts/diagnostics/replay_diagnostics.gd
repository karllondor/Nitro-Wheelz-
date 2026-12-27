extends Node
## The Studio calls BlackBox once after building its controls. This adapter
## exists only for an active QA recorder and never opens a replay file.
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
const Take = preload("res://scripts/replay/replay_take.gd")
const Director = preload("res://scripts/replay/replay_director.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")
const PLAYBACK := ["entering","paused","hiding","playing","editing","photo","closed"]
const SEASONS := ["spring","summer","autumn","winter"]
var studio
var box
var report: Button
var _contact := -1
var _start_pos := Vector2.ZERO
var _hold_timer: Timer
var _held := false
var _previous_mode: ProcessMode
var _mouse_mode: Input.MouseMode
var _has_car_swap := false
var _displayed: Variant = null
var _season: Variant = null

func _ready() -> void:
    studio = get_parent()
    box = get_node("/root/BlackBox")
    _has_car_swap = "variant" in studio.stage
    var conditions: Variant = studio.current_take.meta.get("conditions")
    if conditions is Dictionary and conditions.get("season") is String:
        var season: String = conditions.season.to_lower()
        _season = season if season in SEASONS else null
    # Follow the toolbar's slide/visibility without changing its minimum size.
    var anchor := Node2D.new()
    studio.bar.add_child(anchor)
    var layout := Tokens.layout(get_viewport())
    # Studio 2.1 already provides the paused action. Reuse its connected
    # button, keeping a single action and the original transport panel height.
    for child in studio.bar.rows.get_children():
        if child is Button and child.text == "REPORT BUG":
            report = child
            studio.bar.rows.remove_child(report)
            break
    if report == null:
        report = UI.button("REPORT BUG", box.report_bug, layout)
    report.name = "REPORT BUG"
    report.accessibility_name = report.text
    report.tooltip_text = "During playback, hold the lower-left corner or press F8 / LB"
    report.accessibility_description = report.tooltip_text
    anchor.add_child(report)
    var hint := UI.label("While playing\nhold lower left", "NWSmall")
    anchor.add_child(hint)
    var place := func():
        var unit: float = studio.layout_unit
        studio.bar._style_shot(report)
        report.custom_minimum_size = Vector2(104,44) * unit
        hint.add_theme_font_override("font", Tokens.FONT_SEMI)
        hint.add_theme_font_size_override("font_size", maxi(12, roundi(12 * unit)))
        hint.add_theme_color_override("font_outline_color", Tokens.CARBON)
        hint.add_theme_constant_override("outline_size", maxi(2,roundi(2 * unit)))
        report.reset_size()
        hint.reset_size()
        var gap: float = 5.0 * studio.layout_unit
        report.position = Vector2(0, -report.size.y - gap)
        hint.position = Vector2(report.size.x + gap,report.position.y + (report.size.y - hint.size.y) * 0.5)
    studio.bar.resized.connect(place)
    place.call()
    _hold_timer = Timer.new()
    _hold_timer.one_shot = true
    _hold_timer.wait_time = 0.65
    _hold_timer.ignore_time_scale = true
    add_child(_hold_timer)
    _hold_timer.timeout.connect(_long_press)

func _long_press() -> void:
    if _contact != -1 and studio.state == studio.PLAYING and not _held:
        _contact = -1
        box.report_bug()

func _input(event: InputEvent) -> void:
    if _held or studio.state not in [studio.PAUSED,studio.PLAYING]:
        return
    if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8
        or event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_LEFT_SHOULDER):
        get_viewport().set_input_as_handled()
        box.report_bug()
        return
    if studio.state != studio.PLAYING or event.device == InputEvent.DEVICE_ID_EMULATION:
        return
    if event is InputEventScreenTouch or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        var id: int = event.index if event is InputEventScreenTouch else -2
        var safe := NitroHudStyle.safe_play_rect(get_viewport())
        var target := Rect2(safe.position + Vector2(0,safe.size.y*0.75),safe.size*0.25)
        if event.pressed and _contact == -1 and target.has_point(event.position):
            _contact = id
            _start_pos = event.position
            _hold_timer.start()
        else:
            _cancel_hold()
    elif _contact != -1 and (event is InputEventScreenDrag or event is InputEventMouseMotion):
        if _start_pos.distance_to(event.position) > 12 * studio.layout_unit:
            _cancel_hold()

func _cancel_hold() -> void:
    _contact = -1
    _hold_timer.stop()

func hold() -> void:
    if _held:
        return
    _cancel_hold()
    _held = true
    _mouse_mode = Input.mouse_mode
    _previous_mode = studio.process_mode
    studio.mouse_down = false
    studio.fingers.clear()
    studio.stage.audio.pause_audio(true)
    studio.process_mode = Node.PROCESS_MODE_DISABLED
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func release() -> void:
    if not _held:
        return
    _held = false
    studio.process_mode = _previous_mode
    Input.mouse_mode = _mouse_mode
    if studio.state == studio.PLAYING:
        studio.stage.audio.pause_audio(false)

func set_presentation(displayed: String, season: String) -> void:
    _displayed = displayed if displayed in Cars.ORDER else null
    _season = season if season in SEASONS else null

func context() -> Dictionary:
    var stage = studio.stage
    var take = studio.current_take
    var original: Variant = take.meta.get("car")
    if original not in Cars.ORDER:
        original = null
    var displayed: Variant = _displayed if _displayed != null else original
    if _has_car_swap:
        displayed = stage.variant if stage.variant in Cars.ORDER else null
    var flags := int(stage.row[Take.FLAGS])
    var visual: Dictionary = take.visual_state(studio.seconds)
    var mode: int = stage.director.mode
    var active_cam: int = stage.director.active
    var manual: bool = studio.state in [studio.EDITING, studio.PHOTO]
    var vp := get_viewport()
    var env = stage.environment
    return {"state":{"scene":"studio","playback":PLAYBACK[studio.state],
        "track":box._stock_paths.get(stage.track.track_data_path, "custom"),
        "profile_option":env._bound_option, "resolved_profile":env._cfg.get("resolved_id"),
        "atlas_requested_px":env._cfg.get("atlas_requested_px"),"atlas_submitted_px":env._cfg.get("atlas_submitted_px"),
        "shadow_enabled":env._sun.shadow_enabled if is_instance_valid(env._sun) else null},
        "viewport_configured":{"scale_3d":vp.scaling_3d_scale,"msaa":vp.msaa_3d},
        "replay":{"format_version":take.format_version, "playback_s":studio.seconds,"speed":studio.rate,
        "camera_mode":"Manual" if manual else Director.NAMES[mode],
        "active_camera":"Manual" if manual else Director.NAMES[active_cam],
        "original_vehicle_id":original,"displayed_vehicle_id":displayed,
        "season":_season,"time_of_day":int(visual.preset),
        "effects":{"visible":stage.effects.visible,"smoke":bool(flags & Take.SMOKE),"skid":bool(flags & Take.SKID),
        "clouds":bool(visual.clouds),"lamp_bits":int(stage.row[Take.LAMPS]),"reverse":stage.reversed}}}

func reset_camera() -> void:
    var stage = studio.stage
    if studio.state in [studio.EDITING,studio.PHOTO]:
        studio._reset_camera()
    else:
        stage.director.mode = Director.AUTO
        stage.director.frame(studio.seconds, stage.row)
        studio._sync()
    stage.camera.make_current()

func refresh_quality() -> void:
    var stage = studio.stage
    stage.environment.bind(stage.track)
    stage.display(studio.seconds)
    if studio.state in [studio.EDITING,studio.PHOTO]:
        studio._edit_frame()

func reload_studio() -> Error:
    # Keep the in-memory take and the owner's library/results return callback.
    var replacement = load("res://scenes/replay/studio.tscn").instantiate()
    replacement.current_take = studio.current_take
    replacement.saved_file = studio.saved_file
    replacement.race = studio.race
    var parent = studio.get_parent()
    for binding in studio.returned.get_connections():
        studio.returned.disconnect(binding.callable)
        replacement.returned.connect(binding.callable, binding.flags)
    release()
    studio._close()
    parent.add_child(replacement)
    return OK
