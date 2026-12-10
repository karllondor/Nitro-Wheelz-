extends CanvasLayer
## Race-owned layer. The gesture is absent from the replay scene, loading,
## finish and pause. Only presses inside the open sheet belong to the panel.
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")
const Themes = preload("res://scripts/ui/v2/nw_theme.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Scroll = preload("res://scripts/ui/touch_scroll.gd")
const Dev = preload("res://scripts/dev_settings.gd")
const Env = preload("res://scripts/lighting/race_environment.gd")
const Comparison = preload("res://scripts/audio/engine_comparison.gd")
const Spatial = preload("res://scripts/audio/spatial_audio.gd")
const Drive = preload("res://scripts/audio/drive_audio.gd")
const HOLD_MS := 800
const PAD := -4
const NONE := -3
const MOUSE := -2

var race
var audio: Comparison
var box
var sheet: PanelContainer
var body: VBoxContainer
var status: Label
var page := "AUDIO"
var layout: Dictionary
var corner: Rect2:
    get: return Style.corner_zone(get_viewport(), true)
var _finger := NONE
var _origin := Vector2.ZERO
var _deadline := 0
var _voices := {}
var _modes: Array = []
var _record: Button
var _play: Button
var _level: OptionButton
var _audio_status: Label
var _native: CheckButton
var _status_wait := 0.0
var _live: Button
var _outputs: Array = []
var _output_status: Label
var _doppler: CheckButton
var _faders: Array = []


func _ready() -> void:
    name = "Developer quick access"
    layer = 21
    race = get_parent()
    audio = race.sfx.comparison
    box = get_node("/root/BlackBox")
    audio.changed.connect(_refresh_audio)
    get_viewport().size_changed.connect(_resize)
    set_process(false)
    _resize()

func _resize() -> void:
    layout = Tokens.layout(get_viewport())
    if sheet != null:
        _build()

func _available() -> bool:
    return visible and not race.paused and not race.finished and not box.capture_pending and not is_instance_valid(box.panel) and (race.park == null or not race.park.freezes()) and (race.net == null or not race.net.freezes())

func blocks_drive_press(pos: Vector2) -> bool:
    return sheet != null and sheet.get_global_rect().has_point(pos)

func _input(event: InputEvent) -> void:
    if sheet != null and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("game_pause")):
        cancel()
        get_viewport().set_input_as_handled()
        return
    if event.device == InputEvent.DEVICE_ID_EMULATION or not _available():
        return
    if event is InputEventKey and event.keycode == KEY_F9 and event.pressed and not event.echo:
        if sheet == null:
            open()
        else:
            close()
        get_viewport().set_input_as_handled()
    elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_STICK:
        if event.pressed and sheet == null and _finger == NONE:
            _begin_hold(PAD)
        elif not event.pressed and _finger == PAD:
            _cancel_hold()
        get_viewport().set_input_as_handled()
    elif event is InputEventScreenTouch:
        _press(event.index, event.position, event.pressed, event.canceled)
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        _press(MOUSE, event.position, event.pressed, event.canceled)
    elif event is InputEventScreenDrag:
        _drag(event.index, event.position)
    elif event is InputEventMouseMotion:
        _drag(MOUSE, event.position)

func _press(index: int, pos: Vector2, down: bool, canceled: bool) -> void:
    if not down and index == _finger:
        _cancel_hold()
        get_viewport().set_input_as_handled()
    elif down and not canceled and sheet == null and _finger == NONE and corner.has_point(pos):
        if priority_action(pos) != "":
            return
        _origin = pos
        _begin_hold(index)
        get_viewport().set_input_as_handled()

func priority_action(pos: Vector2) -> String:
    var targets := Style.live_metrics(get_viewport())
    for action: String in ["camera", "pause"]:
        if Rect2(targets[action]).has_point(pos):
            return action.to_upper()
    return ""

func diagnostic_zones() -> Dictionary:
    if sheet != null or not _available():
        return {}
    var targets := Style.live_metrics(get_viewport())
    return {"DEV HOLD": corner, "CAMERA": corner.intersection(targets.camera),
            "PAUSE": corner.intersection(targets.pause)}

func _begin_hold(index: int) -> void:
    _finger = index
    _deadline = Time.get_ticks_msec() + HOLD_MS
    set_process(true)

func _drag(index: int, pos: Vector2) -> void:
    if index == _finger and (not corner.has_point(pos) or priority_action(pos) != "" or pos.distance_to(_origin) > 16.0 * float(layout.u)):
        _cancel_hold()

func _process(delta: float) -> void:
    if sheet != null:
        if is_instance_valid(_audio_status):
            _status_wait -= delta
            if _status_wait <= 0.0:
                _status_wait = 0.10
                _audio_status.text = audio.diagnostics()
                if is_instance_valid(_output_status):
                    _output_status.text = race.sfx.output_label()
        return
    if not _available():
        _cancel_hold()
    elif Time.get_ticks_msec() >= _deadline:
        set_process(false)
        open()

func _cancel_hold() -> void:
    _finger = NONE
    set_process(sheet != null)

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
        _cancel_hold()

func open() -> void:
    if not _available() or sheet != null:
        return
    page = "AUDIO"
    add_to_group("nitro_modal")
    _build()
    set_process(true)

func cancel() -> void:
    if page in ["FULL", "ELEVATION"]:
        _page("BLACK BOX")
    else:
        close()

func close() -> void:
    _cancel_hold()
    if is_in_group("nitro_modal"):
        remove_from_group("nitro_modal")
    _discard_sheet()
    set_process(false)

func _discard_sheet() -> void:
    _voices.clear()
    _outputs.clear()
    _faders.clear()
    _output_status = null
    _audio_status = null
    if sheet != null:
        remove_child(sheet)
        sheet.queue_free()
        sheet = null

func _page(id: String) -> void:
    page = id
    _build()

func _button(parent: Container, label: String, action: Callable) -> Button:
    var b := UI.button(label, action, layout)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(b)
    return b

func _row(parent: Container) -> HBoxContainer:
    var row := UI.hbox(5.0 * float(layout.u))
    parent.add_child(row)
    return row

func _build() -> void:
    _discard_sheet()
    var full := page in ["FULL", "ELEVATION"]
    var safe := Style.safe_play_rect(get_viewport())
    var u := float(layout.u)
    sheet = UI.panel("NWGlass", "Dev Quick Panel")
    sheet.theme = Themes.build(u, layout.mobile)
    add_child(sheet)
    var width := safe.size.x if layout.mobile or full else minf(safe.size.x, 500 * u)
    sheet.position = Vector2(safe.end.x - width, safe.position.y)
    sheet.size = Vector2(width, safe.size.y if full else minf(safe.size.y * (0.46 if layout.mobile else 0.76), 590*u))
    var stack := UI.vbox(6*u)
    sheet.add_child(stack)
    var header := _row(stack)
    var title := UI.label("FULL DEVELOPER MODE" if full else "DEV QUICK PANEL", "NWSection")
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var back := _button(header, "BACK" if full else "CLOSE", cancel)
    back.size_flags_horizontal = Control.SIZE_SHRINK_END
    if full:
        var developer: Control = load("res://scripts/ui/v2/nw_developer_panel.gd").new()
        developer.touch_diagnostics_changed.connect(race.set_touch_diagnostics)
        developer.theme = sheet.theme
        stack.add_child(developer)
        if page == "ELEVATION":
            developer.build_elevation(layout)
        else:
            developer.build(layout, "diagnostics", _confirm_leave, _page.bind("ELEVATION"),
                    preload("res://scripts/audio/audio_perf.gd").audio_benchmark)
        back.grab_focus()
        return
    var tabs := _row(stack)
    for id: String in ["AUDIO", "GRAPHICS", "BLACK BOX"]:
        UI.set_selected(_button(tabs, id, _page.bind(id)), page == id, "NWTab")
    var scroll := Scroll.new()
    scroll.unit = u
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    stack.add_child(scroll)
    body = UI.vbox(6*u)
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(body)
    status = UI.label("", "NWSmall", true)
    body.add_child(status)
    match page:
        "AUDIO": _audio()
        "GRAPHICS": _graphics()
        "BLACK BOX": _diagnostics()
    back.grab_focus()

func _audio() -> void:
    var row := _row(body)
    var row2 := _row(body)
    for id: String in Comparison.VOICES:
        # 2.0 on the first row, 2.1 and the two hybrids on the second.
        _voices[id] = _button(row2 if id.ends_with("21") or id.ends_with("HYBRID") else row, Comparison.LABELS[id], audio.select.bind(id))
        _voices[id].name = id
        _voices[id].disabled = not Comparison.available(id)
    var mode_row := _row(body)
    _modes = [_button(mode_row, "ACOUSTIC", audio.set_mode.bind(Comparison.Mode.ACOUSTIC)),
        _button(mode_row, "DYNAMICS", audio.set_mode.bind(Comparison.Mode.DYNAMICS))]
    _native = CheckButton.new()
    _native.text = "NATIVE 2.1 DYNAMICS"
    _native.set_pressed_no_signal(audio.native_dynamics)
    _native.toggled.connect(audio.set_native)
    body.add_child(_native)
    _audio_status = UI.label(audio.diagnostics(), "NWSmall", true)
    body.add_child(_audio_status)
    var source_row := _row(body)
    _live = _button(source_row, "LIVE", audio.listen.bind(Comparison.Source.LIVE))
    _button(source_row, "STARTUP", audio.listen.bind(Comparison.Source.STARTUP))
    _play = _button(source_row, "PLAY TRACE", audio.listen.bind(Comparison.Source.TRACE))
    _record = _button(body, "RECORD TRACE", func(): audio.record(not audio.recording))
    _level = OptionButton.new()
    _level.name = "Comparison level"
    _level.custom_minimum_size.y = layout.target
    for db: int in [0,-3,-6,-9,-12,-15,-18]:
        _level.add_item("%d dB" % db)
    _level.item_selected.connect(func(index: int): audio.set_trim(-3 * index))
    body.add_child(_level)
    _spatial_controls()
    _refresh_audio()

## SPATIAL AUDIO 3.0: LEGACY / SPATIAL output, optional Doppler and the layer mixer (-24..+6 dB, MUTE, SOLO).
## Works with every voice and both ACOUSTIC and DYNAMICS; a voice without separated layers stays LEGACY.
func _spatial_controls() -> void:
    var row := _row(body)
    _outputs = [_button(row, "LEGACY MIX", _set_output.bind(Drive.Output.LEGACY)),
        _button(row, "SPATIAL 3D", _set_output.bind(Drive.Output.SPATIAL))]
    _output_status = UI.label(race.sfx.output_label(), "NWSmall", true)
    body.add_child(_output_status)
    _doppler = CheckButton.new()
    _doppler.text = "DOPPLER  ·  COMPARE"
    _doppler.custom_minimum_size.y = layout.target
    _doppler.set_pressed_no_signal(Spatial.doppler)
    _doppler.toggled.connect(func(on: bool): Spatial.doppler = on)
    body.add_child(_doppler)
    var u := float(layout.u)
    for layer in 5:
        var line := _row(body)
        var caption := UI.label(["ENGINE", "EXHAUST", "INTAKE/TURBO", "TYRES", "COLLISION"][layer], "NWSmall")
        caption.custom_minimum_size.x = 92 * u
        line.add_child(caption)
        var slider := HSlider.new()
        slider.name = "Mix %d" % layer
        slider.min_value = Spatial.MIX_MIN_DB
        slider.max_value = Spatial.MIX_MAX_DB
        slider.step = 1.0
        slider.value = Spatial.mix_db[layer]
        slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        slider.custom_minimum_size.y = layout.target * 0.6
        line.add_child(slider)
        var value := UI.label("", "NWSmall")
        value.custom_minimum_size.x = 50 * u
        line.add_child(value)
        var mute := UI.button("M", func(): Spatial.muted[layer] = not Spatial.muted[layer]; _refresh_mixer(), layout)
        var solo := UI.button("S", func(): Spatial.soloed[layer] = not Spatial.soloed[layer]; _refresh_mixer(), layout)
        line.add_child(mute)
        line.add_child(solo)
        slider.value_changed.connect(func(db: float): Spatial.mix_db[layer] = db; _refresh_mixer())
        _faders.append([slider, value, mute, solo])
    _button(body, "RESET MIX", func(): Spatial.reset_mix(); _refresh_mixer())
    _refresh_mixer()

func _set_output(mode: int) -> void:
    race.sfx.set_output(mode)
    _refresh_audio()

func _refresh_mixer() -> void:
    for layer in _faders.size():
        var f: Array = _faders[layer]
        f[0].set_value_no_signal(Spatial.mix_db[layer])
        f[1].text = "%+d dB" % roundi(Spatial.mix_db[layer])
        UI.set_selected(f[2], Spatial.muted[layer], "NWSegment")
        UI.set_selected(f[3], Spatial.soloed[layer], "NWSegment")

func _refresh_audio() -> void:
    if sheet == null or _voices.is_empty():
        return
    for id in _voices:
        UI.set_selected(_voices[id], audio.selected == id, "NWSegment")
    for i in _modes.size():
        UI.set_selected(_modes[i], audio.mode == i, "NWSegment")
    for i in _level.item_count:
        _level.set_item_text(i, "%s LEVEL    %d dB" % [Comparison.LABELS[audio.selected], -3*i])
    _level.select(roundi(-audio.trim_db / 3))
    _native.disabled = audio.mode != Comparison.Mode.DYNAMICS
    _native.set_pressed_no_signal(audio.native_dynamics)
    var mode := ["Live engine", "Recorded trace", "Startup audition"]
    status.text = "%s   ·   %s   ·   %s" % [race.sfx.synth.layout, mode[audio.source], ["Acoustic comparison", "Dynamics comparison"][audio.mode]]
    if audio.source == Comparison.Source.STARTUP and audio.selected == "STOCK":
        status.text += "   ·   Stock idle fade"
    _record.text = "STOP RECORDING" if audio.recording else ("RECORD NEW TRACE" if not audio.trace.is_empty() else "RECORD TRACE  ·  8 s")
    _play.disabled = audio.recording or audio.trace.is_empty()
    UI.set_selected(_live, audio.source == Comparison.Source.LIVE)
    UI.set_selected(_play, audio.source == Comparison.Source.TRACE)
    for i in _outputs.size():
        UI.set_selected(_outputs[i], Drive.preferred_output == i, "NWSegment")
    if is_instance_valid(_output_status):
        _output_status.text = race.sfx.output_label()

func _graphics() -> void:
    status.text = "Render quality, tree shadows and surface polish apply on the next scene load."
    var quality := OptionButton.new()
    quality.name = "Render Quality"
    quality.fit_to_longest_item = false
    quality.clip_text = true
    quality.custom_minimum_size.y = layout.target
    for id in Env.SHADOW_QUALITY_NAMES.size():
        quality.add_item("RENDER QUALITY   ·   " + str(Env.SHADOW_QUALITY_NAMES[id]))
    quality.select(Env.shadow_quality())
    quality.item_selected.connect(func(id: int):
        _saved(Dev.set_value("developer", "shadow_quality", id))
        quality.select(Env.shadow_quality()))
    body.add_child(quality)
    _switch("ANIMATED CLOUDS  ·  LIVE", Env.animated_clouds_enabled(), race.race_environment.set_animated_clouds_enabled)
    _switch("TREE SHADOWS", Env.tree_shadows(), _preference.bind("tree_shadows"))
    _switch("SURFACE POLISH", Env.surface_polish_enabled(), _preference.bind("surface_polish"))
    _button(body, "RECOVERY", _center.bind("RECOVERY")).disabled = not box.active

func _switch(label: String, value: bool, apply: Callable) -> void:
    var control := CheckButton.new()
    control.text = label
    control.custom_minimum_size.y = layout.target
    control.button_pressed = value
    control.toggled.connect(func(on: bool):
        var err: Error = apply.call(on)
        if err != OK:
            control.set_pressed_no_signal(not on)
        _saved(err))
    body.add_child(control)

func _saved(err: Error) -> void:
    if err != OK:
        status.text = error_string(err)

func _preference(value: bool, key: String) -> Error:
    return Dev.set_value("developer", key, value)

func _diagnostics() -> void:
    status.visible = not box.active
    status.text = "Black Box is available in QA and LAB builds." if not box.active else ""
    _button(body, "REPORT BUG", func(): close(); box.report_bug()).disabled = not box.active
    _button(body, "MARK INCIDENT", func():
        var id: String = box.mark()
        status.text = "Incident saved · " + id if not id.is_empty() else box.reports.problem
        status.show()).disabled = not box.active
    _button(body, "LIVE MONITOR", _center.bind("LIVE MONITOR")).disabled = not box.active
    _button(body, "FULL DEVELOPER MODE", _page.bind("FULL"))

func _center(tab: String) -> void:
    close()
    box.open_center(tab)

func _confirm_leave(path: String) -> void:
    var dialog := ConfirmationDialog.new()
    dialog.dialog_text = "Leave this run and open the developer tool?"
    dialog.confirmed.connect(func(): get_tree().change_scene_to_file(path))
    dialog.canceled.connect(dialog.queue_free)
    sheet.add_child(dialog)
    dialog.popup_centered()
