extends RefCounted
## Native HUD chrome. Keep one slanted face per instrument layer and interface scale.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const SLANT = preload("res://scripts/ui/v2/nw_slant_box.gd")

var face := SLANT.new()
var _unit: float = -1.0

func panel(ci: CanvasItem, r: Rect2, u: float, accent: Color, alpha: float = 1.0) -> void:
    if not is_equal_approx(u, _unit):
        _unit = u
        face.slant = T.LEAN_CARD
        face.slant_max = 9.0 * u
        face.inset = maxf(1.0, 1.25 * u)
        face.edge_w = maxf(0.8, u)
    face.fill_top = Color(T.GRAPHITE, 0.94 * alpha)
    face.fill_mid = Color(T.PANEL, 0.91 * alpha)
    face.fill_bottom = Color(T.CARBON, 0.93 * alpha)
    face.edge = Color(T.MUTED, 0.42 * alpha)
    ci.draw_style_box(face, r)
    var inner := face.face_rect(r)
    var run := face.run(inner)
    ci.draw_line(inner.position + Vector2(run + u, u),
        inner.position + Vector2(run + minf(r.size.x * 0.23, 50.0 * u), u),
        Color(accent, alpha), maxf(1.5, 2.4 * u), true)

## Fit both width and font line height. The baseline uses real Exo 2 metrics.
static func label(ci: CanvasItem, r: Rect2, caption: String, target: float, colour: Color,
        align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, bold: bool = true, outline: int = 0) -> void:
    if r.size.x < 1.0 or r.size.y < 1.0 or caption.is_empty():
        return
    var font: Font = T.FONT_BOLD if bold else T.FONT_SEMI
    var px := maxi(1, floori(target))
    var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
    var height := font.get_height(px)
    px = maxi(1, floori(px * minf(1.0, minf(r.size.x / maxf(width, 1.0), r.size.y / maxf(height, 1.0)))))
    var baseline := r.position.y + (r.size.y - font.get_height(px)) * 0.5 + font.get_ascent(px)
    if outline > 0:
        ci.draw_string_outline(font,Vector2(r.position.x,baseline),caption,align,r.size.x,px,outline,Color(0.055,0.05,0.085,colour.a))
    ci.draw_string(font, Vector2(r.position.x, baseline), caption, align, r.size.x, px, colour)
