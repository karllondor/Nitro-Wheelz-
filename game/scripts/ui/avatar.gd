extends Control
class_name NitroAvatar
## Composited driver artwork. Palette indexes and the four saved styles match NitroDriverProfile.avatar().
const PROFILE = preload("res://scripts/player/driver_profile.gd")

const HAIR_FRONT := [
    '<path fill="url(#hair)" stroke="#211822" stroke-width="1.2" d="M25 40c-4-4-6-10-4-15 2-6 8-8 13-9-4 0-6-2-7-3 14 1 22-8 34-3 10 3 17 12 14 26l-3 12-4-11-6-11c-6 8-15 11-25 11l3-6-9 9-3 10z"/><path fill="HAIR_LIGHT" opacity=".72" d="M24 31c2-8 13-12 24-15 10-4 17 0 19 5-9-5-14-1-23 2-9 2-15 4-20 8z"/>',
    '<path fill="url(#hair)" stroke="#211822" stroke-width="1.2" d="M27 47c-8-5-8-17-3-24 5-8 15-12 25-9 8-5 19-1 24 8 5 8 6 17 2 26l-4-2-4-14c-8-1-14-5-18-12-5 8-11 14-20 18l-2 9z"/><path fill="HAIR_LIGHT" opacity=".73" d="M25 36c2-11 10-18 18-19-6 4-13 10-18 19zm29-20c9-3 19 6 20 18-7-12-11-16-20-18z"/>',
    '<path fill="url(#hair)" stroke="#211822" stroke-width="1.2" d="M25 44c-6-18 3-28 17-31 17-3 31 7 30 23l-3 8-2-11-5-9H36l-7 11-1 9z"/><path fill="HAIR_LIGHT" opacity=".76" d="M28 29c3-9 13-14 24-13-5 1-13 4-18 10z"/>',
    '<path fill="url(#jacket)" stroke="#211822" stroke-width="1.3" d="M24 37c-2-9 4-22 14-25 21-8 36 9 36 25l-10-3z"/><path fill="SHIRT_LIGHT" d="M41 12l5-2 10 22-5 1zm8-2 4 .7 10 21-4-.4z"/><path fill="SHIRT_DARK" stroke="#211822" stroke-width="1.2" d="M24 37c13-9 34-10 50 0l1 5c-20-7-34-6-50 1z"/>',
]
const ART := """<svg xmlns="http://www.w3.org/2000/svg" width="192" height="192" viewBox="0 0 96 96">
<defs>
 <linearGradient id="background" x2="1" y2="1"><stop stop-color="#302643"/><stop offset="1" stop-color="#131523"/></linearGradient>
 <linearGradient id="skin" x2="1" y2="1"><stop stop-color="SKIN_LIGHT"/><stop offset=".58" stop-color="SKIN"/><stop offset="1" stop-color="SKIN_DARK"/></linearGradient>
 <linearGradient id="hair" x2="1" y2="1"><stop stop-color="HAIR_LIGHT"/><stop offset=".56" stop-color="HAIR"/><stop offset="1" stop-color="HAIR_DARK"/></linearGradient>
 <linearGradient id="jacket" x2=".88" y2="1"><stop stop-color="SHIRT_LIGHT"/><stop offset=".55" stop-color="SHIRT"/><stop offset="1" stop-color="SHIRT_DARK"/></linearGradient>
 <clipPath id="frame"><rect x="3" y="3" width="90" height="90" rx="16"/></clipPath>
</defs>
<rect x="1.5" y="1.5" width="93" height="93" rx="17" fill="url(#background)" stroke="#ae78e1" stroke-width="2"/>
<g clip-path="url(#frame)">
 <path fill="#8054b3" opacity=".13" d="M-5 12H45L4 78H-5zm81 19h24L69 93H46z"/>
 <circle cx="50" cy="45" r="33" fill="#a551cd" opacity=".14"/>
 HAIR_BACK
 <path fill="url(#jacket)" stroke="#1c1525" stroke-width="1.5" d="M-2 96c2-15 9-20 23-25l15-6 24 1 18 7c12 4 19 13 21 23z"/>
 <path fill="SKIN_DARK" d="m37 55-2 16 13 9 13-9-3-16z"/>
 <path fill="SKIN" d="m40 61-1 8 10 7 7-6v-8z"/>
 <path fill="SHIRT_DARK" d="M29 71l8-7 11 16 12-15 9 7-6 12-11-3v15h-7V82l-10 2z"/>
 <path fill="none" stroke="SHIRT_LIGHT" stroke-width="1.5" d="m7 86 6-7 14-6m38 0 12 5 11 8M50 83v13"/>
 <path opacity=".78" fill="#eee5f3" d="m67 84 5 1-2 4-5-1zm7 1 5 1-2 4-5-1zm-4 4 5 1-2 4-5-1z"/>
 <path fill="SKIN_DARK" d="M28 43c-9-3-8 10-3 14l5 1zm41 0c9-3 8 10 3 14l-5 1z"/>
 <path fill="url(#skin)" stroke="SKIN_DARK" stroke-width=".8" d="M28 35c3-8 11-13 21-13 12 0 19 6 21 15l-1 14-4 11-10 8-7 2-8-3-9-8-3-10z"/>
 <path fill="SKIN_LIGHT" opacity=".72" d="M30 45l5 7 7 4-3 4-6-4-3-7zm16-1 4 1-1 9-4 1z"/>
 <path fill="SKIN_DARK" opacity=".73" d="M66 42l2 9-4 10-9 7-4 1 9-12zM45 55l4 1 4-1-3 3-4-.3z"/>
 <path fill="BROW" d="M32 41l7-3 6 2-1 2-6-1-6 2zm22-1 6-2 6 3v2l-5-2-6 1z"/>
 <path fill="#f6e2d3" d="M34 46q5-3 10 0-5 4-10 0m21 0q5-3 10 0-5 4-10 0"/>
 <path fill="#26202a" d="M37 46a2 2 0 1 1 4 0 2 2 0 1 1-4 0m21 0a2 2 0 1 1 4 0 2 2 0 1 1-4 0"/>
 <path fill="#faf0df" d="M38 45h1v1h-1zm21 0h1v1h-1z"/>
 <path fill="LIPS" d="m42 62 5-1.5 2 1 2-1 5 1.5-5 2h-4z"/>
 HAIR_FRONT
</g>
</svg>"""

static var _portraits: Dictionary = {}
var look: Dictionary = {"skin": 1, "hair": 1, "shirt": 0, "style": 0}

func _init() -> void:
    clip_contents = true
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    custom_minimum_size = Vector2(64, 64)

func set_look(value: Dictionary) -> void:
    look = value.duplicate()
    queue_redraw()

func _colour(part: String) -> Color:
    var palette: Array[Color] = PROFILE.palette(part)
    return palette[clampi(int(look.get(part, 0)), 0, palette.size() - 1)]

func _portrait() -> Texture2D:
    var skin := _colour("skin")
    var hair := _colour("hair")
    var shirt := _colour("shirt")
    var style: int = clampi(int(look.get("style", 0)), 0, HAIR_FRONT.size() - 1)
    var key: String = "%s%s%s%d" % [skin.to_html(false), hair.to_html(false), shirt.to_html(false), style]
    if _portraits.has(key):
        return _portraits[key]
    var behind: String = '<path fill="url(#hair)" d="M24 37c-7 10-2 19-8 28-4 6-9 12-11 19 9 5 20 0 28-6l11-9 12-1 10 10c9 6 18 8 24 4-2-8-10-13-13-20-5-10 0-18-6-25z"/>' if style == 1 else ""
    var svg: String = ART.replace("HAIR_BACK", behind).replace("HAIR_FRONT", HAIR_FRONT[style])
    var colours := {"SKIN_LIGHT": skin.lightened(0.18), "SKIN_DARK": skin.darkened(0.33), "SKIN": skin,
        "HAIR_LIGHT": hair.lightened(0.26), "HAIR_DARK": hair.darkened(0.40), "HAIR": hair,
        "SHIRT_LIGHT": shirt.lightened(0.28), "SHIRT_DARK": shirt.darkened(0.47), "SHIRT": shirt,
        "BROW": hair.darkened(0.52), "LIPS": skin.lerp(Color("#8a3d48"), 0.64)}
    for token in colours:
        svg = svg.replace(token, "#" + (colours[token] as Color).to_html(false))
    var raster := Image.new()
    if raster.load_svg_from_string(svg) != OK:
        return null
    if _portraits.size() >= 32:
        _portraits.clear()
    var image := ImageTexture.create_from_image(raster)
    _portraits[key] = image
    return image

func _draw() -> void:
    var edge: float = minf(size.x, size.y)
    if edge <= 1.0:
        return
    var picture := _portrait()
    if picture != null:
        var area := Vector2(edge, edge)
        draw_texture_rect(picture, Rect2((size - area) * 0.5, area), false)
