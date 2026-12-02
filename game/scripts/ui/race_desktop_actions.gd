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

## Glass buttons in the HUD language (accent edge, Exo 2, translucent) sized from the live desktop metrics, so they are the
## same real size on every window of one height and always match the hit rectangles the metrics describe.
func _style_button(button: Button, u: float) -> void:
    for state in ["normal","hover","pressed"]:
        var face := StyleBoxFlat.new()
        face.bg_color = Color(0.065,0.067,0.105,0.77) if state == "normal" else Color(0.21,0.16,0.25,0.91)
        face.set_corner_radius_all(maxi(2,roundi(8*u)))
        face.content_margin_left = 8.0*u
        face.content_margin_right = 8.0*u
        face.content_margin_top = 2.0*u
        face.content_margin_bottom = 2.0*u
        button.add_theme_stylebox_override(state,face)
    button.add_theme_font_override("font",STYLE.BOLD)
    button.add_theme_font_size_override("font_size",maxi(9,int(15.0*u)))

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
        _style_button(button,u)
        ICONS.apply(button,str(entry[1]),17.0*u,z)
