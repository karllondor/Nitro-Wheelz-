extends Control
class_name NWBackdrop
## UI/UX 2.0 screen backdrop (owner polish 2026-12-01): the APPROVED empty underground-garage plate
## (assets/ui/v2/backdrop/garage_background.png, owner art; no baked car, no UI) cover-fitted behind the menus, with
## cached gradient shades that keep text and buttons readable, plus a few flat angled brand strokes. Drawn once per
## resize: one texture region, a handful of gradient quads and triangles. No shader, no blur, no per-frame work.
## The plate's own lettering is generated art, not the authoritative logo: the menus show the official SVG logo.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const PLATE_PATH: String = "res://assets/ui/v2/backdrop/garage_background.png"
## Where the plate's floor meets the far wall (fraction of the plate height) and where a car stands well on the floor.
const PLATE_FLOOR_Y: float = 0.56
const PLATE_CAR_GROUND: Vector2 = Vector2(0.66, 0.70)

## "main" (desktop hero), "plain" (quiet desktop pages), "mobile" (portrait main: plate above the tiles),
## "mobile_plain" (other portrait pages).
var style: String = "plain"
## Portrait main: the plate fills this rect (the hero stage); empty = full screen.
var plate_area: Rect2 = Rect2()
## Which part of the plate a cover crop keeps (0..1 per axis).
var plate_focus: Vector2 = Vector2(0.62, 0.55)
var plate_texture: Texture2D
static var _glow: GradientTexture2D
static var _plate: Texture2D
static var _fades: Dictionary = {}

func _init(kind: String = "plain") -> void:
    style = kind
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
    resized.connect(queue_redraw)

static func plate() -> Texture2D:
    if _plate == null and ResourceLoader.exists(PLATE_PATH):
        _plate = load(PLATE_PATH)
    return _plate

## The rect the whole plate would occupy when cover-fitted into `area` keeping `focus` (may exceed the area).
static func cover(area: Rect2, focus: Vector2, override_plate: Texture2D = null) -> Rect2:
    var tex: Texture2D = override_plate if override_plate != null else plate()
    var ts: Vector2 = tex.get_size() if tex != null else Vector2(1672.0, 941.0)
    var k: float = maxf(area.size.x / ts.x, area.size.y / ts.y)
    var size: Vector2 = ts * k
    return Rect2(area.position + (area.size - size) * focus, size)

static func hero_rect(box: Rect2, ground: Vector2, car_w: float, stage: Rect2) -> Rect2:
    var bw: float = maxf(box.size.x,0.05)
    var bh: float = maxf(box.size.y,0.05)
    # the hero image is 16:9: the body's height in px for a body width car_w
    var aspect: float = (bh*9.0)/(bw*16.0)
    car_w = minf(car_w,minf(stage.size.x*0.96,stage.size.y*0.94/aspect))
    var car_h: float = car_w*aspect
    var gx: float = clampf(ground.x,stage.position.x+car_w*0.5,maxf(stage.end.x-car_w*0.5,stage.position.x+car_w*0.5))
    var gy: float = clampf(ground.y,stage.position.y+car_h,maxf(stage.end.y,stage.position.y+car_h))
    var img_w: float = car_w/bw
    var img_h: float = img_w*9.0/16.0
    return Rect2(Vector2(gx-car_w*0.5-box.position.x*img_w,gy-(box.position.y+bh)*img_h),Vector2(img_w,img_h))

static func glow_texture() -> GradientTexture2D:
    if _glow == null:
        var g := Gradient.new()
        g.set_color(0, Color(T.BRAND, 0.55))
        g.set_color(1, Color(T.BRAND, 0.0))
        g.add_point(0.45, Color(T.BRAND, 0.16))
        _glow = GradientTexture2D.new()
        _glow.gradient = g
        _glow.fill = GradientTexture2D.FILL_RADIAL
        _glow.fill_from = Vector2(0.5, 0.5)
        _glow.fill_to = Vector2(1.0, 0.5)
        _glow.width = 128
        _glow.height = 128
    return _glow

## A cached 1D fade (carbon, alpha a0 -> a1 along x when horizontal, along y otherwise). Built synchronously as an
## ImageTexture (a GradientTexture2D fills its image deferred: a one-shot canvas draw would get a blank texture).
static func fade(a0: float, a1: float, horizontal: bool) -> Texture2D:
    var key: String = "%.2f_%.2f_%s" % [a0, a1, horizontal]
    if not _fades.has(key):
        var n: int = 64
        var img := Image.create(n if horizontal else 1, 1 if horizontal else n, false, Image.FORMAT_RGBA8)
        for i in range(n):
            var c := Color(T.CARBON, lerpf(a0, a1, float(i) / float(n - 1)))
            img.set_pixel(i if horizontal else 0, 0 if horizontal else i, c)
        _fades[key] = ImageTexture.create_from_image(img)
    return _fades[key]

func _plate_draw(area: Rect2) -> void:
    var tex: Texture2D = plate_texture if plate_texture != null else plate()
    if tex == null or area.size.x < 1.0 or area.size.y < 1.0:
        return
    var full: Rect2 = cover(area, plate_focus, tex)
    var k: float = full.size.x / tex.get_size().x
    var src := Rect2((area.position - full.position) / k, area.size / k)
    draw_texture_rect_region(tex, area, src)

func _draw() -> void:
    var s: Vector2 = size
    draw_rect(Rect2(Vector2.ZERO, s), T.CARBON)
    var mobile: bool = style.begins_with("mobile")
    var full := Rect2(Vector2.ZERO, s)
    match style:
        "main":
            _plate_draw(full)
            # nav side and card band stay readable; the hero area keeps the plate's own light
            draw_texture_rect(fade(0.92, 0.0, true), Rect2(0, 0, s.x * 0.50, s.y), false)
            draw_texture_rect(fade(0.0, 0.80, false), Rect2(0, s.y * 0.62, s.x, s.y * 0.38), false)
            # the header (logo, profile chip) reads over a deeper top shade; it also quiets the plate's generated
            # banner lettering, which is scenery, not the official logo
            draw_texture_rect(fade(0.86, 0.0, false), Rect2(0, 0, s.x, s.y * 0.34), false)
        "mobile":
            var area: Rect2 = plate_area if plate_area.size.y > 1.0 else Rect2(0, 0, s.x, s.y * 0.42)
            area = Rect2(0, 0, s.x, area.end.y)
            _plate_draw(area)
            draw_texture_rect(fade(0.65, 0.0, false), Rect2(0, 0, s.x, area.size.y * 0.22), false)
            draw_texture_rect(fade(0.0, 1.0, false), Rect2(0, area.end.y - area.size.y * 0.30, s.x, area.size.y * 0.30), false)
        "mobile_plain", "plain":
            _plate_draw(full)
            draw_rect(full, Color(T.CARBON, 0.84 if mobile else 0.80))
            var gc: Vector2 = s * (Vector2(0.5, 0.30) if mobile else Vector2(0.55, 0.50))
            var gr: Vector2 = (Vector2(s.x * 0.85, s.y * 0.30) if mobile else Vector2(s.x * 0.45, s.y * 0.6))
            draw_texture_rect(glow_texture(), Rect2(gc - gr, gr * 2.0), false, Color(1, 1, 1, 0.40))
    # angled paint strokes: bottom-left corner, a thin accent at the right edge
    var k2: float = minf(s.x, s.y)
    _stroke(Vector2(-0.02 * s.x, s.y - 0.10 * k2), 0.32 * k2, 0.05 * k2, Color(T.BRAND, 0.50))
    _stroke(Vector2(-0.04 * s.x, s.y - 0.03 * k2), 0.42 * k2, 0.035 * k2, Color(T.BRAND, 0.32))
    _stroke(Vector2(0.01 * s.x, s.y - 0.17 * k2), 0.16 * k2, 0.018 * k2, Color(T.BRAND_SOFT, 0.40))
    if not mobile:
        _stroke(Vector2(s.x - 0.20 * k2, s.y - 0.05 * k2), 0.30 * k2, 0.03 * k2, Color(T.BRAND, 0.36))
    else:
        _stroke(Vector2(s.x - 0.32 * k2, s.y - 0.06 * k2), 0.40 * k2, 0.04 * k2, Color(T.BRAND, 0.36))

## A forward-slanted parallelogram stroke starting at p (bottom-left), length l, thickness t.
func _stroke(p: Vector2, l: float, t: float, colour: Color) -> void:
    var slant: float = t * 1.4
    draw_colored_polygon(PackedVector2Array([p, p + Vector2(l, -t * 0.25), p + Vector2(l + slant, -t * 1.25),
        p + Vector2(slant, -t)]), colour)
