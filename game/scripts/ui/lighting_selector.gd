extends HBoxContainer
## Compact exclusive choices shared by setup, lobby and pause.
const STYLE = preload("res://scripts/ui/hud_style.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const ICONS := [
    preload("res://assets/ui/v2/tools/dawn.svg"),
    preload("res://assets/ui/v2/tools/day.svg"),
    preload("res://assets/ui/v2/tools/golden-hour.svg"),
    preload("res://assets/ui/v2/tools/night.svg")
]
var _buttons: Array[Button] = []
var _scale := 1.0
## v0.1.65 UI/UX 2.0: true = shared NWTheme states (orange selection, white focus) instead of the v0.1 glass style.
var v2 := false

func configure(options: Array, selected: int, on_chosen: Callable, ui_scale: float, show_icons := false) -> void:
    _scale = ui_scale
    add_theme_constant_override("separation", roundi(6.0 * ui_scale))
    var group := ButtonGroup.new()
    for index in options.size():
        var button := Button.new()
        button.name = str(options[index])
        button.text = str(options[index])
        button.toggle_mode = true
        button.button_group = group
        button.disabled = not on_chosen.is_valid()
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.custom_minimum_size.y = roundi((57.0 if show_icons else 44.0) * ui_scale)
        button.add_theme_font_override("font", STYLE.BOLD)
        button.add_theme_font_size_override("font_size", roundi(15.0 * ui_scale))
        if show_icons:
            button.icon = ICONS[index]
            button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
            button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
            button.add_theme_constant_override("icon_max_width", roundi(21.0 * ui_scale))
            button.expand_icon = true
        add_child(button)
        _buttons.append(button)
        if on_chosen.is_valid():
            button.pressed.connect(_choose.bind(index, on_chosen))
    select(selected)

func _choose(value: int, on_chosen: Callable) -> void:
    select(value)
    on_chosen.call(value)

func select(value: int) -> void:
    for index in _buttons.size():
        var button := _buttons[index]
        var active := index == value
        button.set_pressed_no_signal(active)
        if v2:
            button.theme_type_variation = "NWSegmentOn" if active else "NWSegment"
            continue
        STYLE.style_button(button, _scale * 0.75, active)
        if button.disabled:
            button.add_theme_color_override("font_disabled_color", STYLE.WHITE if active else STYLE.DIM)
            if active:
                button.add_theme_stylebox_override("disabled", button.get_theme_stylebox("pressed"))
