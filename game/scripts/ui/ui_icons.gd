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
    # v0.1.65 UI/UX 2.0 navigation and data icons (original 24-unit drawings, same rasteriser).
    "garage": [false, "M3 10.5 12 4l9 6.5V20H3zM7 20v-6.5h10V20M7 16.2h10M7 18.2h10"],
    "tracks": [false, "M5 20.5c1.8-4.6 13.5-1.8 13.8-7.6.2-3.4-3.8-3.9-7.3-4.4C8.4 8 6.6 6.8 8 3.5"],
    "people": [true, "M9 11a3.2 3.2 0 1 0 0-6.4 3.2 3.2 0 0 0 0 6.4zM2.5 19.5c0-3.6 2.9-6 6.5-6s6.5 2.4 6.5 6zM16.5 10.5a2.6 2.6 0 1 0 0-5.2 2.6 2.6 0 0 0 0 5.2zM16.8 12.6c2.9.2 4.9 2.4 4.9 5.4h-4.6c-.1-2.1-.9-3.9-2.3-5.1.6-.2 1.3-.3 2-.3z"],
    "terminal": [false, "M6 2.7h12a3.3 3.3 0 0 1 3.3 3.3v12a3.3 3.3 0 0 1-3.3 3.3H6a3.3 3.3 0 0 1-3.3-3.3V6A3.3 3.3 0 0 1 6 2.7zM7.3 9.6l2.3 2.4-2.3 2.4M13.2 14.4h3.5"],
    "wrench": [false, "M14.5 3.5a4.5 4.5 0 0 0-4.3 5.9L3.5 16.1l2.4 2.4 6.7-6.7a4.5 4.5 0 0 0 5.9-4.3l-2.6 2.6-2.5-.6-.6-2.5z"],
    "gear": [false, "M12 15.2a3.2 3.2 0 1 0 0-6.4 3.2 3.2 0 0 0 0 6.4zM10.2 3.2h3.6l.5 2.3 1.6.9 2.2-.8 1.8 3.1-1.8 1.5v1.6l1.8 1.5-1.8 3.1-2.2-.8-1.6.9-.5 2.3h-3.6l-.5-2.3-1.6-.9-2.2.8-1.8-3.1 1.8-1.5v-1.6L3.9 8.7l1.8-3.1 2.2.8 1.6-.9z"],
    "car": [false, "M2.8 15.6v-3.1l2.3-.9 2.4-3.8c.3-.5.8-.8 1.4-.8h5.5c.6 0 1.1.3 1.5.7l3 3.4 2.4.7c.6.2.9.7.9 1.3v2.5h-1.6M8.2 15.6h7.4M5.9 17.6a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM17.9 17.6a2 2 0 1 0 0-4 2 2 0 0 0 0 4z"],
    "drift": [false, "M5.5 15.6v-2.8l2-.8 2.1-3.4c.3-.4.7-.7 1.2-.7h4.8c.5 0 1 .2 1.3.6l2.6 3 2.1.6c.5.2.8.6.8 1.1v2.4h-1.4M10.2 15.6h6.4M8.3 17.4a1.8 1.8 0 1 0 0-3.6 1.8 1.8 0 0 0 0 3.6zM18.7 17.4a1.8 1.8 0 1 0 0-3.6 1.8 1.8 0 0 0 0 3.6zM1.5 9.5h4.2M1 12.5h3M2.5 18.5c2.2.9 4 .9 5.6.4"],
    "cone": [false, "M9.6 4h4.8l4 15H5.6zM7.8 11h8.4M6.7 15.4h10.6M3.5 19.5h17"],
    "trophy": [false, "M7 4h10v5a5 5 0 0 1-10 0zM7 6H4v1.5A3.5 3.5 0 0 0 7.5 11M17 6h3v1.5a3.5 3.5 0 0 1-3.5 3.5M12 14v3.2M9.2 17.2h5.6v3.3H9.2z"],
    "timer": [false, "M12 21a7.5 7.5 0 1 0 0-15 7.5 7.5 0 0 0 0 15zM12 9.5v4l2.6 1.6M9.5 2.5h5M12 2.5V6"],
    "flag": [false, "M5 21V3.8M5 4.2h12.5l-2.6 4.4 2.6 4.4H5M9 4.2v8.8M13 4.2v8.8"],
    "user": [true, "M12 12a4.2 4.2 0 1 0 0-8.4 4.2 4.2 0 0 0 0 8.4zM4 20.5c0-4.2 3.6-7 8-7s8 2.8 8 7z"],
    "trash": [false, "M4.5 6.5h15M9.5 6.5V4h5v2.5M6.5 6.5l1 13.5h9l1-13.5M10 10v7M14 10v7"],
    "plus": [false, "M12 5v14M5 12h14"],
    "lan": [false, "M2.5 9a14 14 0 0 1 19 0M5.5 12.5a9.5 9.5 0 0 1 13 0M8.6 15.8a5 5 0 0 1 6.8 0M12 19.4v.2"],
    "sun": [false, "M12 16.5a4.5 4.5 0 1 0 0-9 4.5 4.5 0 0 0 0 9zM12 2v2.5M12 19.5V22M2 12h2.5M19.5 12H22M4.9 4.9l1.8 1.8M17.3 17.3l1.8 1.8M4.9 19.1l1.8-1.8M17.3 6.7l1.8-1.8"],
    "paint": [false, "M4 20.2c2 0 3.6-1.2 3.6-3.2 0-1.3 1-2.3 2.3-2.3s2.2 1 2.2 2.3c0 2.2-2.8 3.2-8.1 3.2zM11.5 13.3l8-8.8 1.1 1.1-8 8.7"],
    "wheel": [false, "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM12 3v6M12 15v6M3.5 9.2l5.7 1.9M14.8 12.9l5.7 1.9M5.6 18.6l4.6-3.8M13.8 9.2l4.6-3.8"],
    "stats": [false, "M5 19.5v-6M10 19.5v-10M15 19.5V12M20 19.5V5"],
    "weight": [false, "M6.8 8.5h10.4l3 11.5H3.8zM9.5 8.5a2.5 2.5 0 1 1 5 0"],
    "info": [false, "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 11v6M12 7.6v.2"],
    "lock": [false, "M6 11h12v9H6zM8.5 11V8a3.5 3.5 0 0 1 7 0v3"],
    "exit": [false, "M14 4h5v16h-5M10 8l-4 4 4 4M6 12h10"],
    "loop": [false, "M8 6h8a6 6 0 0 1 0 12H8A6 6 0 0 1 8 6z"],
    "route": [false, "M5 19.5a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM19 8.5a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM6.6 16 9.5 12h5.2l2.8-3.8"],
    "lights": [false, "M10 6.5c-3 0-5 2.4-5 5.5s2 5.5 5 5.5zM13.5 8h7M13.5 12h7M13.5 16h7"],
    "speaker": [false, "M4 9.5h3.5L12 5.5v13l-4.5-4H4zM15.5 9a4.2 4.2 0 0 1 0 6M18 6.5a7.8 7.8 0 0 1 0 11"],
    "monitor": [false, "M3 5h18v11H3zM9 20h6M12 16v4"],
    "rename": [false, "M4 20l1.1-4.4L16.2 4.5l3.3 3.3L8.4 18.9zM13 20h7"],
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
