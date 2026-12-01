extends Control
class_name NWBackdrop
## UI/UX 2.0 screen backdrop: carbon base, one cached radial brand glow and a few flat angled "paint stroke" polygons
## (the reference's purple brush marks), drawn once per resize. No shader, no blur, no per-frame work: a handful of
## triangles and one 128 px gradient texture, so it costs nothing next to the 3D budget.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")

## "main" (hero glow right of centre), "garage" (glow centred low), "plain" (quiet pages), "mobile" (portrait).
var style: String = "plain"
static var _glow: GradientTexture2D

func _init(kind: String = "plain") -> void:
    style = kind
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
    resized.connect(queue_redraw)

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

func _draw() -> void:
    var s: Vector2 = size
    draw_rect(Rect2(Vector2.ZERO, s), T.CARBON)
    var mobile: bool = style == "mobile"
    # brand glow behind the hero / subject
    var gc: Vector2 = s * (Vector2(0.62, 0.50) if style == "main" else (Vector2(0.5, 0.30) if mobile else Vector2(0.52, 0.55)))
    var gr: Vector2 = (Vector2(s.x * 0.55, s.y * 0.75) if not mobile else Vector2(s.x * 0.85, s.y * 0.30))
    if style == "plain":
        gr *= 0.8
    draw_texture_rect(glow_texture(), Rect2(gc - gr, gr * 2.0), false, Color(1, 1, 1, 0.75 if style != "plain" else 0.45))
    # lower floor shade (the hero stands on it)
    var floor_top: float = s.y * (0.80 if not mobile else 0.52)
    draw_rect(Rect2(0, floor_top, s.x, s.y - floor_top), Color(0.0, 0.0, 0.0, 0.18))
    # angled paint strokes: bottom-left corner, top band behind the brand, a thin accent at the right edge
    var k: float = minf(s.x, s.y)
    _stroke(Vector2(-0.02 * s.x, s.y - 0.10 * k), 0.32 * k, 0.05 * k, Color(T.BRAND, 0.55))
    _stroke(Vector2(-0.04 * s.x, s.y - 0.03 * k), 0.42 * k, 0.035 * k, Color(T.BRAND, 0.35))
    _stroke(Vector2(0.01 * s.x, s.y - 0.17 * k), 0.16 * k, 0.018 * k, Color(T.BRAND_SOFT, 0.45))
    if not mobile:
        _stroke(Vector2(s.x - 0.20 * k, s.y - 0.05 * k), 0.30 * k, 0.03 * k, Color(T.BRAND, 0.40))
        _stroke(Vector2(s.x * 0.30, 0.0), 0.10 * k, 0.11 * k, Color(T.BRAND, 0.30))
    else:
        _stroke(Vector2(s.x - 0.32 * k, s.y - 0.06 * k), 0.40 * k, 0.04 * k, Color(T.BRAND, 0.40))
        _stroke(Vector2(s.x - 0.22 * k, 0.16 * k), 0.30 * k, 0.03 * k, Color(T.BRAND, 0.35))
    # vignette edges
    var edge := Color(0, 0, 0, 0.32)
    draw_rect(Rect2(0, 0, s.x, s.y * 0.06), edge)
    draw_rect(Rect2(0, s.y * 0.94, s.x, s.y * 0.06), edge)

## A forward-slanted parallelogram stroke starting at p (bottom-left), length l, thickness t.
func _stroke(p: Vector2, l: float, t: float, colour: Color) -> void:
    var slant: float = t * 1.4
    draw_colored_polygon(PackedVector2Array([p, p + Vector2(l, -t * 0.25), p + Vector2(l + slant, -t * 1.25),
        p + Vector2(slant, -t)]), colour)
