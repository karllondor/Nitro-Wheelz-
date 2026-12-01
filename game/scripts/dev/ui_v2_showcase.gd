extends Control
## Standalone development scene. Does not route into gameplay, use saved
## settings, alter a version or enable any future feature.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const TH = preload("res://scripts/ui/v2/nw_theme.gd")
const L = preload("res://scripts/ui/v2/nw_layout.gd")
const C = preload("res://scripts/ui/v2/nw_components.gd")
const MODAL = preload("res://scripts/ui/v2/nw_confirm.gd")
const SCROLL = preload("res://scripts/ui/touch_scroll.gd")
const LOGO = preload("res://assets/brand/nitro_wheelz_logo.svg")

var metrics: Dictionary = {}
var _profile: String = ""
var _scale: float = 1.0
var _reduced_motion: bool = false
var _resize_queued: bool = false
var _margin: MarginContainer
var _scroll: ScrollContainer
var _grid: GridContainer
var _status: Label
var _dimensions: Label
var _demo: VBoxContainer
var _logo: TextureRect
var _actions: Array[Control] = []
var _swatches: Array[ColorRect] = []
var _first: Button
var _tween: Tween
var _modal: MODAL
var _activation_count: int = 0

func _ready() -> void:
    _build()
    get_viewport().size_changed.connect(_schedule_layout)
    _layout()
    if not bool(metrics["touch"]):
        _first.grab_focus.call_deferred()

func _build() -> void:
    var backdrop := ColorRect.new()
    backdrop.color = T.CARBON
    backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(backdrop)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _margin = MarginContainer.new()
    add_child(_margin)
    _margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _scroll = SCROLL.new()
    _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    _scroll.follow_focus = true
    _margin.add_child(_scroll)
    var root := VBoxContainer.new()
    root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _scroll.add_child(root)
    var header := HBoxContainer.new()
    root.add_child(header)
    _logo = TextureRect.new()
    _logo.texture = LOGO
    _logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    header.add_child(_logo)
    var heading := VBoxContainer.new()
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(heading)
    heading.add_child(C.label("UI SHOWCASE",TH.TITLE))
    heading.add_child(C.label("UNDERGROUND MOTORSPORT  /  FOUNDATION 01",TH.MUTED))
    _dimensions = C.label("",TH.MUTED)
    root.add_child(_dimensions)
    _status = C.label("Ready. All actions are preview-only.",TH.MUTED)
    root.add_child(_status)
    _grid = GridContainer.new()
    _grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    root.add_child(_grid)
    var controls: VBoxContainer = C.card(_grid,"01  BUTTONS & FOCUS")
    _first = _add_button(controls,"DRIFT NOW","primary","play")
    _first.pressed.connect(func(): _activated("Primary"))
    var secondary := _add_button(controls,"GARAGE","default","forward")
    secondary.pressed.connect(func(): _activated("Secondary"))
    var selected := _add_button(controls,"SELECTED: ON")
    selected.toggle_mode = true
    selected.button_pressed = true
    selected.toggled.connect(func(on: bool):
        selected.text = "SELECTED: ON" if on else "SELECTED: OFF"
        _activated("Toggle"))
    _add_button(controls,"UNAVAILABLE","default","close","Future feature is disabled.")
    controls.add_child(C.label("UNAVAILABLE: future feature, not implemented.",TH.MUTED))
    var danger := _add_button(controls,"DELETE EXAMPLE","danger","close")
    danger.pressed.connect(_open_demo_modal)
    controls.add_child(C.label("Tab / arrows / controller D-pad: focus. Enter / A or tap: select.",TH.MUTED))

    var settings := C.card(_grid,"02  RESPONSIVE CONTROLS")
    settings.add_child(C.label("Preview layout profile",TH.MUTED))
    var selector := OptionButton.new()
    for item in ["AUTO","PC","WEB","MOBILE"]:
        selector.add_item(item)
    settings.add_child(selector)
    _actions.append(selector)
    selector.item_selected.connect(func(index: int):
        _profile = "" if index == 0 else selector.get_item_text(index).to_lower()
        _schedule_layout())
    settings.add_child(C.label("Preview UI scale",TH.MUTED))
    var scale_select := OptionButton.new()
    for item in ["80%","100%","120%"]:
        scale_select.add_item(item)
    scale_select.select(1)
    settings.add_child(scale_select)
    _actions.append(scale_select)
    scale_select.item_selected.connect(func(index: int):
        _scale = [0.8,1.0,1.2][index]
        _schedule_layout())
    var motion := _add_button(settings,"REDUCED MOTION: OFF")
    motion.toggle_mode = true
    motion.toggled.connect(func(on: bool):
        _reduced_motion = on
        motion.text = "REDUCED MOTION: ON" if on else "REDUCED MOTION: OFF")
    var slider_label := C.label("Sample slider: 45%",TH.MUTED)
    settings.add_child(slider_label)
    var slider := HSlider.new()
    slider.min_value = 0
    slider.max_value = 100
    slider.step = 5
    slider.value = 45
    slider.focus_mode = Control.FOCUS_ALL
    settings.add_child(slider)
    _actions.append(slider)
    slider.value_changed.connect(func(value: float): slider_label.text = "Sample slider: %d%%" % roundi(value))
    var name_field := LineEdit.new()
    name_field.placeholder_text = "Preview text (not saved)"
    name_field.max_length = 42
    settings.add_child(name_field)
    _actions.append(name_field)

    var palette := C.card(_grid,"03  DESIGN TOKENS")
    for pair in [["Carbon",T.CARBON],["Graphite",T.GRAPHITE],["Nitro Purple",T.BRAND],
            ["Action Orange",T.ACTION],["Reward Gold",T.REWARD],["Danger Red",T.DANGER]]:
        var line := HBoxContainer.new()
        palette.add_child(line)
        var sw := ColorRect.new()
        var swatch_color: Color = pair[1]
        sw.color = swatch_color
        sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
        line.add_child(sw)
        _swatches.append(sw)
        line.add_child(C.label("%s  #%s" % [pair[0],swatch_color.to_html(false).to_upper()],TH.MUTED))
    _demo = C.card(_grid,"04  PANELS & MOTION")
    _demo.add_child(C.label("CURRENT DRIFT",TH.MUTED))
    _demo.add_child(C.label("1,280  x2.4",TH.DATA))
    _demo.add_child(C.label("BANKED  +3,072",TH.REWARD))
    _demo.add_child(C.label("CHAIN LOST  /  WALL",TH.WARNING))
    _demo.add_child(C.label("Sample telemetry only. Real HUD and handbrake unchanged.",TH.MUTED))
    var animate := _add_button(_demo,"PREVIEW TRANSITION","default","restart")
    animate.pressed.connect(func():
        if _tween != null and _tween.is_valid():
            _tween.kill()
        _tween = C.reveal(_demo,_reduced_motion)
        _activated("Transition"))
    root.add_child(C.label("Native Godot Controls / no screen-sized textures / no save writes by this scene.",TH.MUTED))
    for action in _actions:
        action.focus_entered.connect(func():
            if action is Button:
                _status.text = "Focus: "+(action as Button).text
            else:
                _status.text = "Focus: "+action.get_class())

func _add_button(parent: VBoxContainer, title: String, role: String = "default",
        icon_name: String = "", disabled_reason: String = "") -> Button:
    var button: Button = C.button(title,role,icon_name,disabled_reason)
    parent.add_child(button)
    _actions.append(button)
    return button

func _activated(action: String) -> void:
    _activation_count += 1
    _status.text = "%s / preview activations: %d" % [action,_activation_count]

func _schedule_layout() -> void:
    if _resize_queued:
        return
    _resize_queued = true
    call_deferred("_layout")

func _layout() -> void:
    _resize_queued = false
    if not is_inside_tree():
        return
    # Rebuild visual resource only when dimensions/profile/scale change,
    # never recreate controls or reset selection/scroll on resize.
    if is_instance_valid(_modal):
        _modal.cancel()
    metrics = L.current(self,_profile,_scale)
    var unit: float = metrics["unit"]
    theme = TH.build(unit)
    var edge: Vector4 = metrics["edge"]
    for pair in [["left",edge.x],["top",edge.y],["right",edge.z],["bottom",edge.w]]:
        _margin.add_theme_constant_override("margin_"+str(pair[0]),roundi(float(pair[1])))
    _scroll.set("unit",unit)
    _grid.columns = int(metrics["columns"])
    _logo.custom_minimum_size = Vector2(140,79)*unit
    for action in _actions:
        C.fit_action(action,metrics)
    for sw in _swatches:
        sw.custom_minimum_size = Vector2(44,24)*unit
    _dimensions.text = "%s  |  %s canvas  |  %d columns  |  target %.0f real px (density estimate)" % [
        str(metrics["profile"]).to_upper(),str(metrics["window_pixels"]),_grid.columns,
        float(metrics["row"])*float(metrics["stretch"])]
    C.tab_order(_actions)

func _open_demo_modal() -> void:
    if is_instance_valid(_modal):
        return
    _modal = MODAL.new()
    add_child(_modal)
    _modal.setup(_margin,metrics,"CONFIRM EXAMPLE","This is a preview. No track, save or game data will be deleted.","CONFIRM")
    _modal.resolved.connect(func(accepted: bool):
        _modal = null
        _activated("Confirmed example" if accepted else "Canceled example"))
