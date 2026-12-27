extends Control
class_name NitroRaceDesktopActions
## Clickable Web race controls. Native PC uses the race keyboard/gamepad bindings.

const STYLE = preload("res://scripts/ui/hud_style.gd")
const ICONS = preload("res://scripts/ui/ui_icons.gd")

signal camera_requested
signal pause_requested

var camera_button: Button
var pause_button: Button

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    if STYLE.platform_profile() != "web":
        return
    STYLE.ensure_settings()
    camera_button = _make_button("Camera", "CAMERA", "C: switch camera")
    pause_button = _make_button("Pause", "PAUSE", "Esc: pause game")
    camera_button.pressed.connect(func() -> void: camera_requested.emit())
    pause_button.pressed.connect(func() -> void: pause_requested.emit())
    get_viewport().size_changed.connect(_refresh_geometry)
    _refresh_geometry()

func _make_button(node_name: String, label: String, hint: String) -> Button:
    var button := Button.new()
    button.name = node_name
    button.text = label
    button.tooltip_text = hint
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    # Keyboard players use C and Esc during a race; Space / Enter must never click these by accident.
    button.focus_mode = Control.FOCUS_NONE
    add_child(button)
    return button

func _refresh_geometry() -> void:
    if camera_button == null or pause_button == null:
        return
    var m: Dictionary = STYLE.live_metrics(get_viewport())
    var camera_r: Rect2 = m["camera"]
    var pause_r: Rect2 = m["pause"]
    camera_button.position = camera_r.position
    camera_button.size = camera_r.size
    pause_button.position = pause_r.position
    pause_button.size = pause_r.size
    var u: float = float(m["unit"])
    var z: float = STYLE.stretch_scale(get_viewport())
    for entry in [[camera_button,"camera"],[pause_button,"pause"]]:
        var button: Button = entry[0]
        NWTheme.style_button(button, u, "", maxi(9, int(15.0 * u)), true)
        ICONS.apply(button,str(entry[1]),17.0*u,z)
