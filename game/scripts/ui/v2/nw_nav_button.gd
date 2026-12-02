extends Button
class_name NWNavButton
## Angled, icon-led navigation tile (UI/UX 2.0 main menu / section rails): a native Button (focus, ui_accept, mouse,
## touch, disabled all stock) whose text stays in Button.text; _draw only adds the slanted divider after the icon and,
## on the primary tile, the >> chevrons. The hit rectangle is the plain Control rect (never shrunk to the skewed art).
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const SLANT = preload("res://scripts/ui/v2/nw_slant_box.gd")

var primary: bool = false
var u: float = 1.0
var illustration: Texture2D

func _init(caption: String = "", is_primary: bool = false, unit: float = 1.0) -> void:
    text = caption
    primary = is_primary
    u = unit
    theme_type_variation = "NWNavPrimary" if is_primary else "NWNav"
    alignment = HORIZONTAL_ALIGNMENT_LEFT
    icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
    # the icon fills icon_max_width (theme) at every window scale, so the divider and the text start are exact
    expand_icon = true
    focus_mode = Control.FOCUS_ALL
    clip_text = true

func _ready() -> void:
    if illustration == null:
        return
    for state in ["normal", "hover", "pressed", "hover_pressed"]:
        var skin: SLANT = get_theme_stylebox(state).duplicate()
        skin.face_art = illustration
        skin.art_strength = 0.86 if state == "hover" else 0.76
        skin.corner_radius = (12.0 if primary else 9.0) * u
        if primary:
            skin.edge = Color("#FFD18C")
            skin.edge_w = maxf(2.0, 2.9 * u)
            skin.glow = Color(1.0, 0.39, 0.08, 0.98 if state == "hover" else 0.90)
        else:
            skin.edge = Color("#7F8595")
        add_theme_stylebox_override(state, skin)

func _draw() -> void:
    var box: StyleBox = get_theme_stylebox("normal")
    var left: float = box.content_margin_left if box != null else 16.0 * u
    var iw: float = float(get_theme_constant("icon_max_width")) if icon != null else 0.0
    var sep: float = float(get_theme_constant("h_separation"))
    var x: float = left + iw + sep * 0.5
    var face: Rect2 = (box as SLANT).face_rect(Rect2(Vector2.ZERO, size)) if box is SLANT else Rect2(Vector2.ZERO, size)
    var h: float = face.size.y
    var col: Color = Color(T.BUTTON_FOCUS if primary and illustration != null else T.TEXT, 0.55 if not disabled else 0.25)
    if icon != null:
        draw_line(Vector2(x + h * 0.12, face.position.y + h * 0.26), Vector2(x - h * 0.06, face.position.y + h * 0.74), col, maxf(1.5, 2.0 * u), true)
    if primary:
        # inside the face: left of the right content margin (the lean and inset live in that margin)
        var right: float = box.content_margin_right if box != null else 16.0 * u
        var a: float = h * 0.12
        var cx: float = size.x - right - a * 1.6
        var cy: float = face.get_center().y
        for i in range(2):
            var ox: float = cx + float(i) * a * 1.1
            draw_polyline(PackedVector2Array([Vector2(ox - a * 0.6, cy - a), Vector2(ox + a * 0.4, cy), Vector2(ox - a * 0.6, cy + a)]),
                T.REWARD if i == 1 else T.TEXT, maxf(2.0, 3.2 * u), true)
