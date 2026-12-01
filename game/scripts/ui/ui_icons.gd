extends RefCounted
class_name NitroUiIcons
## v0.1.63: vector icons for the desktop / Web interface. The shipped Exo 2 fonts have no arrows, triangles, stars or
## symbols (U+25C0 ◀ U+25B6 ▶ U+25B8 ▸ U+25BE ▾ U+270E ✎ U+21BB ↻ U+2605 ★ ...), and a Web export has no system font to fall
## back on, so every such character showed as an empty box. Each icon here is a tiny SVG (24 x 24 grid, no font, no
## file: the strings are rasterised on demand with Image.load_svg_from_string, like the time-of-day icons, and cached),
## so it renders identically on Linux, Windows, macOS, Web and Android.
##
## NAMES: back, forward, play, restart, edit, chevron_right, chevron_down, star, star_outline, camera, pause, check,
## close, bolt.
## Use apply(button, "back", px, z) for a Button, texture(...) for a TextureRect / draw_texture_rect, or
## draw(ci, "camera", rect, colour) inside a _draw().

## name -> [filled, path data]. Stroked icons use a round 2-unit line; filled icons are solid shapes.
const SHAPES: Dictionary = {
    "back": [false, "M15 5 8 12l7 7"],
    "forward": [false, "M9 5l7 7-7 7"],
    "play": [true, "M7 4.5v15l12.5-7.5z"],
    "restart": [false, "M20 12a8 8 0 1 1-2.6-5.9M20 4v5.2h-5.2"],
    "edit": [false, "M4 20l1.1-4.4L16.2 4.5l3.3 3.3L8.4 18.9zM14 6.8l3.3 3.3"],
    "chevron_right": [false, "M9 5l7 7-7 7"],
    "chevron_down": [false, "M5 9l7 7 7-7"],
    "star": [true, "M12 2.4l2.95 6.1 6.7.9-4.9 4.65 1.2 6.65L12 17.6l-5.95 3.1 1.2-6.65-4.9-4.65 6.7-.9z"],
    "star_outline": [false, "M12 2.4l2.95 6.1 6.7.9-4.9 4.65 1.2 6.65L12 17.6l-5.95 3.1 1.2-6.65-4.9-4.65 6.7-.9z"],
    "camera": [false, "M3.5 8h3.2l1.6-2.4h7.4L17.3 8h3.2v11.5h-17zM12 16.6a3.6 3.6 0 1 0 0-7.2 3.6 3.6 0 0 0 0 7.2z"],
    "pause": [true, "M6.5 4.5h4v15h-4zM13.5 4.5h4v15h-4z"],
    "check": [false, "M4.5 12.5l5 5 10-11"],
    "close": [false, "M5.5 5.5l13 13M18.5 5.5l-13 13"],
    "bolt": [true, "M13.4 2L5 13.4h5.6L9.6 22 19 10.2h-5.7z"],
}

static var _cache: Dictionary = {}

static func names() -> PackedStringArray:
    return PackedStringArray(SHAPES.keys())

## The SVG document of an icon (white unless a colour is given).
static func svg(icon: String, colour: Color = Color.WHITE) -> String:
    if not SHAPES.has(icon):
        return ""
    var spec: Array = SHAPES[icon]
    var hex: String = "#" + colour.to_html(false)
    var paint: String = ('fill="%s" stroke="%s" stroke-width="0.8" stroke-linejoin="round"' % [hex, hex]) if bool(spec[0]) \
        else ('fill="none" stroke="%s" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"' % hex)
    return '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" %s/></svg>' % [str(spec[1]), paint]

## Rasterised icon `px` UI units wide. `z` is the stretch factor of the window (NitroHudStyle.stretch_scale), so the
## bitmap has one texel per real screen pixel and stays sharp on a 4K display. Cached per name / size / colour.
static func texture(icon: String, px: float, z: float = 1.0, colour: Color = Color.WHITE) -> Texture2D:
    var side: int = clampi(roundi(px * maxf(z, 0.5)), 8, 512)
    var key: String = "%s|%d|%s" % [icon, side, colour.to_html(true)]
    if _cache.has(key):
        return _cache[key]
    var doc: String = svg(icon, colour)
    if doc == "":
        return null
    var image := Image.new()
    if image.load_svg_from_string(doc, float(side) / 24.0) != OK or image.is_empty():
        return null
    var tex: ImageTexture = ImageTexture.create_from_image(image)
    _cache[key] = tex
    return tex

## Puts the icon on a Button next to its (glyph-free) text. The icon follows the font colour states.
static func apply(button: Button, icon: String, px: float, z: float = 1.0, right: bool = false) -> void:
    var tex: Texture2D = texture(icon, px, z)
    if tex == null:
        return
    button.icon = tex
    button.expand_icon = false
    button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
    button.add_theme_constant_override("h_separation", maxi(6, roundi(px * 0.45)))
    button.add_theme_constant_override("icon_max_width", maxi(8, roundi(px)))
    button.add_theme_color_override("icon_normal_color", Color.WHITE)
    button.add_theme_color_override("icon_hover_color", Color.WHITE)
    button.add_theme_color_override("icon_focus_color", Color.WHITE)
    button.add_theme_color_override("icon_pressed_color", Color(1.0, 0.82, 0.92))
    button.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.45))

## A small non-interactive icon (labels, headers).
static func rect(icon: String, px: float, z: float = 1.0, colour: Color = Color.WHITE) -> TextureRect:
    var t := TextureRect.new()
    t.name = "Icon " + icon
    t.texture = texture(icon, px, z, colour)
    t.custom_minimum_size = Vector2(px, px)
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return t

## Draws the icon inside a rectangle of a CanvasItem (HUD, custom controls).
static func draw(ci: CanvasItem, icon: String, target: Rect2, colour: Color = Color.WHITE, z: float = 1.0) -> void:
    var tex: Texture2D = texture(icon, minf(target.size.x, target.size.y), z)
    if tex != null:
        ci.draw_texture_rect(tex, target, false, colour)
