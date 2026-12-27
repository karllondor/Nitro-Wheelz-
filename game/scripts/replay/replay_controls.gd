extends PanelContainer
## The player owns its presentation. The studio owns time, camera and input state.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const Director = preload("replay_director.gd")
const BACK_FIVE = preload("res://scenes/replay/icons/back-five.svg")
const FORWARD_FIVE = preload("res://scenes/replay/icons/forward-five.svg")
const APERTURE = preload("res://scenes/replay/icons/aperture.svg")
const PANEL_MARGIN := 16.0
const VERTICAL_PADDING := 6.5
const BUTTON_SIZE := 44.0
const PLAY_SIZE := 54.0
const SPEEDS := [0.5, 1.0, 2.0]
const PhotoControls = preload("replay_photo_controls.gd")

# Scale only the painted face. Native buttons keep their full touch and focus targets.
class CompactFace extends StyleBox:
    const FACTOR := 0.9
    var face: StyleBoxFlat

    func _init(source: StyleBoxFlat) -> void:
        face = source

    func _get_draw_rect(rect: Rect2) -> Rect2:
        var extent := rect.size * FACTOR
        return Rect2(rect.get_center() - extent * 0.5, extent)

    func _draw(canvas_item: RID, rect: Rect2) -> void:
        face.draw(canvas_item, _get_draw_rect(rect))

var normal := MarginContainer.new()
var rail_padding := MarginContainer.new()
var button_padding := MarginContainer.new()
var edit := VBoxContainer.new()
var transport: HBoxContainer
var rows := VBoxContainer.new()
var elapsed := Label.new()
var duration := Label.new()
var mode_label := Label.new()
var speed := Button.new()
var picker := Button.new()
var camera_list := ScrollContainer.new()
var camera_grid := GridContainer.new()
var shots: Dictionary[int, Button] = {}
var scale_unit := 1.0
signal camera_chosen(id: int)
var slider := HSlider.new()
var follow := Button.new()
var photo_controls := PhotoControls.new()
var play_button := Button.new()
var status := Label.new()
var hint := Label.new()
var speed_index := 1

func build(studio) -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(rows)
    rows.add_child(camera_list)
    camera_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    camera_list.follow_focus = true
    camera_grid.columns = 2
    camera_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    camera_list.add_child(camera_grid)
    camera_list.hide()
    rows.add_child(normal)
    rows.add_child(edit)
    edit.hide()
    # The slider keeps its full target under the two rows. Only buttons intercept its edges.
    normal.add_child(rail_padding)
    rail_padding.add_child(slider)
    normal.add_child(button_padding)
    button_padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var info := _row(button_padding)
    info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    info.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _action(info, "Back", NitroUiIcons.canonical("back"), studio._close)
    info.add_child(elapsed)
    info.add_child(duration)
    _space(info)
    mode_label.clip_text = true
    mode_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    info.add_child(mode_label)
    _circle(info, picker, "Select camera", NitroUiIcons.canonical("camera"))
    picker.toggle_mode = true
    picker.pressed.connect(_toggle_picker)
    _add_shot(Director.AUTO)
    for id in Director.AUTO_LIBRARY + Director.LEGACY_MANUAL:
        _add_shot(id)
    camera_chosen.connect(func(id):
        studio.stage.director.select_mode(id)
        studio.stage.director.frame(studio.seconds, studio.stage.row)
        studio.stage.fit_camera_shadows()
        set_mode(id))
    speed.text = "1×"
    speed.accessibility_name = "Playback speed, 1×"
    speed.tooltip_text = "Change playback speed"
    speed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    info.add_child(speed)
    speed.pressed.connect(func():
        speed_index = (speed_index + 1) % SPEEDS.size()
        studio.rate = SPEEDS[speed_index]
        speed.text = ["0.5×", "1×", "2×"][speed_index]
        speed.accessibility_name = "Playback speed, " + speed.text)

    slider.max_value = studio.current_take.duration()
    slider.step = 0.001
    slider.accessibility_name = "Replay timeline"
    slider.value_changed.connect(studio.scrub_to)
    slider.drag_started.connect(studio.begin_scrub)
    slider.drag_ended.connect(studio.finish_scrub)

    transport = _row(button_padding)
    transport.size_flags_vertical = Control.SIZE_SHRINK_END
    transport.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _action(transport, "Manual camera and photo mode", APERTURE, studio.begin_edit)
    _space(transport)
    _action(transport, "Rewind 5 seconds", BACK_FIVE, func(): studio.seek(studio.seconds - 5.0))
    _circle(transport, play_button, "Play", NitroUiIcons.canonical("play"))
    play_button.pressed.connect(studio.play)
    _action(transport, "Forward 5 seconds", FORWARD_FIVE, func(): studio.seek(studio.seconds + 5.0))
    _space(transport)
    _action(transport, "Swap car", preload("res://scenes/replay/icons/swap-car.svg"), studio.cycle_car)
    _action(transport, "Save replay", NitroUiIcons.canonical("save"), studio._save)

    var frame_options := _row(edit)
    frame_options.add_child(hint)
    hint.text = "Drag to orbit · Pinch to zoom"
    hint.tooltip_text = "Use two fingers to pan"
    _space(frame_options)
    follow.toggle_mode = true
    follow.button_pressed = true
    follow.accessibility_name = "Follow car"
    follow.tooltip_text = "Toggle car-relative framing"
    follow.toggled.connect(_follow_changed)
    frame_options.add_child(follow)
    _follow_changed(true)
    edit.add_child(photo_controls)
    photo_controls.build(studio)
    var edit_actions := _row(edit)
    _action(edit_actions, "Cancel", NitroUiIcons.canonical("close"), func(): studio._finish_edit(false))
    _space(edit_actions)
    _action(edit_actions, "Reset camera", NitroUiIcons.canonical("reset"), studio._reset_camera)
    _action(edit_actions, "Photo preview", NitroUiIcons.canonical("camera"), studio._photo)
    _space(edit_actions)
    _action(edit_actions, "Apply", NitroUiIcons.canonical("check"), func(): studio._finish_edit(true))
    _action(edit_actions, "Export PNG", NitroUiIcons.canonical("save"), studio.export_photo)
    var recorder = get_node_or_null("/root/BlackBox")
    if recorder and recorder.has_method("report_bug") and recorder.active:
        var report := Button.new()
        report.text = "REPORT BUG"
        report.accessibility_name = report.text
        rows.add_child(report)
        report.pressed.connect(recorder.report_bug)
    rows.add_child(status)
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status.hide()

func _follow_changed(on: bool) -> void:
    follow.text = "Follow car" if on else "World fixed"

func _add_shot(id: int) -> void:
    var shot := Button.new()
    shot.text = Director.NAMES[id]
    shot.accessibility_name = shot.text
    shot.toggle_mode = true
    shot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    shot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    camera_grid.add_child(shot)
    shots[id] = shot
    shot.pressed.connect(func():
        close_picker()
        camera_chosen.emit(id)
        picker.grab_focus())
    _style_shot(shot)

func _toggle_picker() -> void:
    camera_list.visible = picker.button_pressed
    if camera_list.visible:
        for shot in shots.values():
            if shot.button_pressed:
                shot.grab_focus()
                camera_list.ensure_control_visible.call_deferred(shot)
                break

func close_picker() -> void:
    if camera_list.visible:
        camera_list.hide()
        picker.set_pressed_no_signal(false)

func set_mode(id: int) -> void:
    if not shots.has(id):
        _add_shot(id)
    for shot_id in shots:
        shots[shot_id].set_pressed_no_signal(shot_id == id)
    mode_label.text = ("Trackside" if id == Director.TRACKSIDE else Director.NAMES[id]).to_upper()
    picker.accessibility_name = "Select camera, " + Director.NAMES[id]

func set_transport_icon(resuming: bool) -> void:
    play_button.icon = NitroUiIcons.canonical("pause" if resuming else "play")
    play_button.accessibility_name = "Pause" if resuming else "Play"
    play_button.tooltip_text = play_button.accessibility_name

func _row(parent: Control) -> HBoxContainer:
    var row := HBoxContainer.new()
    parent.add_child(row)
    return row

func _space(parent: Control) -> void:
    var space := Control.new()
    space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    space.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(space)

func _action(parent: Control, label: String, icon: Texture2D, callback: Callable) -> void:
    var button := Button.new()
    _circle(parent, button, label, icon)
    button.pressed.connect(callback)

func _circle(parent: Control, button: Button, label: String, icon: Texture2D) -> void:
    button.name = label
    button.accessibility_name = label
    button.tooltip_text = label
    button.icon = icon
    button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    button.focus_mode = Control.FOCUS_ALL
    parent.add_child(button)

static func _box(fill: Color, edge: Color, radius: float, border: float = 0) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = edge
    box.set_corner_radius_all(roundi(radius))
    box.corner_detail = 16
    box.set_border_width_all(roundi(border))
    for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
        box.set_content_margin(side, 0)
    return box

func apply_scale(u: float) -> void:
    scale_unit = u
    var panel := _box(Color("141722f8"), T.BORDER, 16*u, u)
    for side in [SIDE_LEFT, SIDE_RIGHT]:
        panel.set_content_margin(side, roundf(PANEL_MARGIN * u))
    for side in [SIDE_TOP, SIDE_BOTTOM]:
        panel.set_content_margin(side, VERTICAL_PADDING * u)
    add_theme_stylebox_override("panel", panel)
    rows.add_theme_constant_override("separation", 0)
    edit.add_theme_constant_override("separation", 0)
    rail_padding.add_theme_constant_override("margin_top", ceili(BUTTON_SIZE * u))
    rail_padding.add_theme_constant_override("margin_bottom", ceili(PLAY_SIZE * u))
    # The top buttons paint 2.2 units inside their targets. Play fills its target.
    button_padding.add_theme_constant_override("margin_top", roundi(7 * u))
    button_padding.add_theme_constant_override("margin_bottom", roundi(9 * u))
    for row in find_children("*", "HBoxContainer", true, false):
        row.add_theme_constant_override("separation", roundi(4*u))
    transport.add_theme_constant_override("separation", roundi(2*u))
    duration.add_theme_color_override("font_color", T.MUTED)
    mode_label.add_theme_color_override("font_color", T.MUTED)
    mode_label.custom_minimum_size.x = 60*u
    for label in [elapsed, duration, mode_label, status, hint]:
        label.add_theme_font_size_override("font_size", roundi((11 if label == mode_label else 13)*u))
        label.add_theme_font_override("font", T.FONT_BOLD if label == elapsed else T.FONT_SEMI)
    var neutral := _box(T.FACE, Color("464b59"), 32*u, u)
    var hover := _box(Color("353b49"), T.MUTED, 32*u, u)
    var pressed := _box(T.ACTION_FILL, T.ACTION, 32*u, u)
    var accent := _box(T.ACTION, T.ACTION_HOT, 32*u, u)
    var accent_hover := _box(T.ACTION_HOT, T.REWARD, 32*u, u)
    var focus := _box(Color.TRANSPARENT, T.TEXT, 32*u, 2*u)
    focus.draw_center = false
    for item: Button in find_children("*", "Button", true, false):
        if item.get_parent() == camera_grid:
            _style_shot(item)
            continue
        var main := item == play_button
        var chip := item == speed or item == follow
        var diameter := ceilf((PLAY_SIZE if main else BUTTON_SIZE)*u)
        item.custom_minimum_size = Vector2(88*u if item == follow else diameter, diameter)
        item.add_theme_stylebox_override("normal", accent if main else neutral)
        item.add_theme_stylebox_override("hover", accent_hover if main else hover)
        item.add_theme_stylebox_override("pressed", accent_hover if main else pressed)
        item.add_theme_stylebox_override("hover_pressed", accent_hover if main else pressed)
        item.add_theme_stylebox_override("focus", focus)
        var icon_width := 24.0 if main else 21.0
        if not main and item.icon != BACK_FIVE and item.icon != FORWARD_FIVE:
            _compact_faces(item)
            icon_width *= CompactFace.FACTOR
        item.add_theme_constant_override("icon_max_width", roundi(icon_width * u))
        for state_name in ["normal","hover","pressed","hover_pressed","focus"]:
            item.add_theme_color_override("icon_" + state_name + "_color", T.CARBON if main else Color.WHITE)
        if chip:
            item.add_theme_font_override("font", T.FONT_SEMI)
            item.add_theme_font_size_override("font_size", roundi(13*u * CompactFace.FACTOR))
    camera_grid.add_theme_constant_override("h_separation", roundi(4*u))
    camera_grid.add_theme_constant_override("v_separation", roundi(2*u))
    camera_list.custom_minimum_size.y = minf(230*u, get_viewport_rect().size.y*0.40)
    # A fine rail inside a full-height interactive scrub area.
    slider.custom_minimum_size.y = BUTTON_SIZE * u
    var track := _box(Color("505661"), Color.TRANSPARENT, 2*u)
    track.content_margin_top = 1.5*u
    track.content_margin_bottom = 1.5*u
    var played := track.duplicate() as StyleBoxFlat
    played.bg_color = T.ACTION
    slider.add_theme_stylebox_override("slider", track)
    slider.add_theme_stylebox_override("grabber_area", played)
    slider.add_theme_stylebox_override("grabber_area_highlight", played)
    var dot := DPITexture.create_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><circle cx="5" cy="5" r="4.6" fill="#ff8200"/></svg>', u)
    slider.add_theme_icon_override("grabber", dot)
    slider.add_theme_icon_override("grabber_highlight", dot)
    slider.add_theme_stylebox_override("focus", focus)

func _style_shot(shot: Button) -> void:
    var u := scale_unit
    shot.custom_minimum_size = Vector2(0, ceilf(44*u))
    shot.add_theme_font_override("font", T.FONT_SEMI)
    shot.add_theme_font_size_override("font_size", roundi(13*u * CompactFace.FACTOR))
    var selected := _box(T.ACTION_FILL, T.ACTION, 8*u, u)
    shot.add_theme_stylebox_override("normal", _box(T.PANEL, Color.TRANSPARENT, 8*u))
    shot.add_theme_stylebox_override("hover", _box(T.GRAPHITE, T.BORDER, 8*u, u))
    shot.add_theme_stylebox_override("pressed", selected)
    shot.add_theme_stylebox_override("hover_pressed", selected)
    shot.add_theme_color_override("font_pressed_color", T.ACTION_HOT)
    var focus := _box(Color.TRANSPARENT, T.TEXT, 8*u, 2*u)
    focus.draw_center = false
    shot.add_theme_stylebox_override("focus", focus)
    _compact_faces(shot)

func _compact_faces(button: Button) -> void:
    for state_name in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
        var face := button.get_theme_stylebox(state_name) as StyleBoxFlat
        button.add_theme_stylebox_override(state_name, CompactFace.new(face))
