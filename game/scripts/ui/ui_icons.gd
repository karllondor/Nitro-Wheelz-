extends RefCounted
class_name NitroUiIcons
## Native SVG imports from NW-ICON-REF-1.0. Preloads retain the vector sources in exported builds.
## Use canonical() for literal filenames (especially the outline "star"). Other APIs accept legacy aliases.

const VECTORS := {
    "auto-smooth": preload("res://assets/ui/v2/icons/auto-smooth.svg"),
    "back": preload("res://assets/ui/v2/icons/back.svg"),
    "bolt": preload("res://assets/ui/v2/icons/bolt.svg"),
    "builder": preload("res://assets/ui/v2/icons/builder.svg"),
    "camera": preload("res://assets/ui/v2/icons/camera.svg"),
    "car": preload("res://assets/ui/v2/icons/car.svg"),
    "check": preload("res://assets/ui/v2/icons/check.svg"),
    "chevron-down": preload("res://assets/ui/v2/icons/chevron-down.svg"),
    "chevron-right": preload("res://assets/ui/v2/icons/chevron-right.svg"),
    "close": preload("res://assets/ui/v2/icons/close.svg"),
    "controller": preload("res://assets/ui/v2/icons/controller.svg"),
    "copy": preload("res://assets/ui/v2/icons/copy.svg"),
    "dawn": preload("res://assets/ui/v2/icons/dawn.svg"),
    "day": preload("res://assets/ui/v2/icons/day.svg"),
    "details": preload("res://assets/ui/v2/icons/details.svg"),
    "diagnostics": preload("res://assets/ui/v2/icons/diagnostics.svg"),
    "draw": preload("res://assets/ui/v2/icons/draw.svg"),
    "drift": preload("res://assets/ui/v2/icons/drift.svg"),
    "edit": preload("res://assets/ui/v2/icons/edit.svg"),
    "erase": preload("res://assets/ui/v2/icons/erase.svg"),
    "exit": preload("res://assets/ui/v2/icons/exit.svg"),
    "filter": preload("res://assets/ui/v2/icons/filter.svg"),
    "fit": preload("res://assets/ui/v2/icons/fit.svg"),
    "folder": preload("res://assets/ui/v2/icons/folder.svg"),
    "forward": preload("res://assets/ui/v2/icons/forward.svg"),
    "garage": preload("res://assets/ui/v2/icons/garage.svg"),
    "generate": preload("res://assets/ui/v2/icons/generate.svg"),
    "golden-hour": preload("res://assets/ui/v2/icons/golden-hour.svg"),
    "graphics": preload("res://assets/ui/v2/icons/graphics.svg"),
    "grid": preload("res://assets/ui/v2/icons/grid.svg"),
    "hair": preload("res://assets/ui/v2/icons/hair.svg"),
    "help": preload("res://assets/ui/v2/icons/help.svg"),
    "image": preload("res://assets/ui/v2/icons/image.svg"),
    "info": preload("res://assets/ui/v2/icons/info.svg"),
    "lan": preload("res://assets/ui/v2/icons/lan.svg"),
    "leader": preload("res://assets/ui/v2/icons/leader.svg"),
    "lights": preload("res://assets/ui/v2/icons/lights.svg"),
    "lock": preload("res://assets/ui/v2/icons/lock.svg"),
    "loop": preload("res://assets/ui/v2/icons/loop.svg"),
    "map": preload("res://assets/ui/v2/icons/map.svg"),
    "minus": preload("res://assets/ui/v2/icons/minus.svg"),
    "monitor": preload("res://assets/ui/v2/icons/monitor.svg"),
    "multiplayer": preload("res://assets/ui/v2/icons/multiplayer.svg"),
    "mute": preload("res://assets/ui/v2/icons/mute.svg"),
    "new": preload("res://assets/ui/v2/icons/new.svg"),
    "night": preload("res://assets/ui/v2/icons/night.svg"),
    "node-add": preload("res://assets/ui/v2/icons/node-add.svg"),
    "node-remove": preload("res://assets/ui/v2/icons/node-remove.svg"),
    "nodes": preload("res://assets/ui/v2/icons/nodes.svg"),
    "open": preload("res://assets/ui/v2/icons/open.svg"),
    "paint": preload("res://assets/ui/v2/icons/paint.svg"),
    "pan": preload("res://assets/ui/v2/icons/pan.svg"),
    "park": preload("res://assets/ui/v2/icons/park.svg"),
    "pause": preload("res://assets/ui/v2/icons/pause.svg"),
    "play": preload("res://assets/ui/v2/icons/play.svg"),
    "plus": preload("res://assets/ui/v2/icons/plus.svg"),
    "rank": preload("res://assets/ui/v2/icons/rank.svg"),
    "ready": preload("res://assets/ui/v2/icons/ready.svg"),
    "redo": preload("res://assets/ui/v2/icons/redo.svg"),
    "rename": preload("res://assets/ui/v2/icons/rename.svg"),
    "reset": preload("res://assets/ui/v2/icons/reset.svg"),
    "restart": preload("res://assets/ui/v2/icons/restart.svg"),
    "reverse": preload("res://assets/ui/v2/icons/reverse.svg"),
    "route": preload("res://assets/ui/v2/icons/route.svg"),
    "save": preload("res://assets/ui/v2/icons/save.svg"),
    "save-as": preload("res://assets/ui/v2/icons/save-as.svg"),
    "search": preload("res://assets/ui/v2/icons/search.svg"),
    "settings": preload("res://assets/ui/v2/icons/settings.svg"),
    "shirt": preload("res://assets/ui/v2/icons/shirt.svg"),
    "skin": preload("res://assets/ui/v2/icons/skin.svg"),
    "speaker": preload("res://assets/ui/v2/icons/speaker.svg"),
    "star": preload("res://assets/ui/v2/icons/star.svg"),
    "star-filled": preload("res://assets/ui/v2/icons/star-filled.svg"),
    "start-flag": preload("res://assets/ui/v2/icons/start-flag.svg"),
    "stats": preload("res://assets/ui/v2/icons/stats.svg"),
    "style": preload("res://assets/ui/v2/icons/style.svg"),
    "terminal": preload("res://assets/ui/v2/icons/terminal.svg"),
    "terrain": preload("res://assets/ui/v2/icons/terrain.svg"),
    "tiles": preload("res://assets/ui/v2/icons/tiles.svg"),
    "timer": preload("res://assets/ui/v2/icons/timer.svg"),
    "tools": preload("res://assets/ui/v2/icons/tools.svg"),
    "tracks": preload("res://assets/ui/v2/icons/tracks.svg"),
    "trash": preload("res://assets/ui/v2/icons/trash.svg"),
    "trophy": preload("res://assets/ui/v2/icons/trophy.svg"),
    "undo": preload("res://assets/ui/v2/icons/undo.svg"),
    "user": preload("res://assets/ui/v2/icons/user.svg"),
    "vehicle": preload("res://assets/ui/v2/icons/vehicle.svg"),
    "visibility": preload("res://assets/ui/v2/icons/visibility.svg"),
    "warning": preload("res://assets/ui/v2/icons/warning.svg"),
    "weight": preload("res://assets/ui/v2/icons/weight.svg"),
    "wheel": preload("res://assets/ui/v2/icons/wheel.svg"),
    "zoom-in": preload("res://assets/ui/v2/icons/zoom-in.svg"),
    "zoom-out": preload("res://assets/ui/v2/icons/zoom-out.svg"),
}

const ALIASES := {
    "chevron_down": "chevron-down",
    "chevron_right": "chevron-right",
    "clear": "trash",
    "code": "terminal",
    "cone": "park",
    "flag": "start-flag",
    "gear": "settings",
    "help_icon": "help",
    "people": "multiplayer",
    "refresh": "restart",
    "star": "star-filled",
    "star_outline": "star",
    "sun": "day",
    "wrench": "tools",
}

# Limit transient resolution and tint combinations during desktop window resizing.
const CACHE_LIMIT := 384
static var _cache: Dictionary = {}

static func names() -> PackedStringArray:
    return PackedStringArray(VECTORS.keys())

static func canonical(name: String) -> DPITexture:
    return VECTORS.get(name) as DPITexture

static func svg(icon: String) -> String:
    var vector := canonical(ALIASES.get(icon, icon))
    return vector.get_source() if vector != null else ""

## Raster size is in physical pixels. Canonical name, size and tint share the same bounded cache.
static func texture(icon: String, px: float, z: float = 1.0, colour: Color = Color.WHITE) -> Texture2D:
    return raster(ALIASES.get(icon, icon), px, z, colour)

static func raster(name: String, px: float, z: float = 1.0, colour: Color = Color.WHITE) -> Texture2D:
    var vector := canonical(name)
    if vector == null:
        return null
    var side := clampi(roundi(px * maxf(z, 0.5)), 8, 512)
    var key := "%s|%d|%s" % [name, side, colour.to_html(true)]
    if _cache.has(key):
        return _cache[key]
    var image := Image.new()
    var scale := float(side) / maxf(vector.get_width(), vector.get_height())
    if image.load_svg_from_string(vector.get_source(), scale) != OK or image.is_empty():
        return null
    if colour != Color.WHITE:
        image.convert(Image.FORMAT_RGBA8)
        for y in image.get_height():
            for x in image.get_width():
                var pixel := image.get_pixel(x, y)
                image.set_pixel(x, y, Color(colour, pixel.a * colour.a))
    var result := ImageTexture.create_from_image(image)
    if _cache.size() >= CACHE_LIMIT:
        _cache.erase(_cache.keys()[0])
    _cache[key] = result
    return result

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
