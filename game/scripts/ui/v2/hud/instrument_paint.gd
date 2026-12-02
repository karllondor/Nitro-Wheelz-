extends RefCounted
## Rounded translucent fill for gameplay instruments.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const GLASS := Color(0.060,0.066,0.105,0.76)
var face := StyleBoxFlat.new()

func panel(ci: CanvasItem, r: Rect2, u: float, alpha: float = 1.0, pc_card: bool = false) -> void:
    if not r.has_area():
        return
    face.bg_color = Color(GLASS,GLASS.a*alpha)
    face.skew = Vector2(0.09,0.0) if pc_card else Vector2.ZERO
    var radius := 9.0*u if pc_card else minf(r.size.y*0.22,minf(r.size.x*0.13,16.0*u))
    face.set_corner_radius_all(maxi(1,roundi(radius)))
    face.corner_detail = 8
    ci.draw_style_box(face,r)

## Fit both width and font line height. The baseline uses real Exo 2 metrics.
static func label(ci: CanvasItem, r: Rect2, caption: String, target: float, colour: Color,
        align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, bold: bool = true, outline: int = 0,
        shadow_offset: Vector2 = Vector2.ZERO) -> void:
    if r.size.x < 1.0 or r.size.y < 1.0 or caption.is_empty():
        return
    var font: Font = T.FONT_BOLD if bold else T.FONT_SEMI
    var px := maxi(1, floori(target))
    var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
    var height := font.get_height(px)
    px = maxi(1, floori(px * minf(1.0, minf(r.size.x / maxf(width, 1.0), r.size.y / maxf(height, 1.0)))))
    var baseline := r.position.y + (r.size.y - font.get_height(px)) * 0.5 + font.get_ascent(px)
    var origin := Vector2(r.position.x,baseline)
    text_run(ci,font,origin,caption,align,r.size.x,px,colour,outline,shadow_offset)

## Draw a measured run. Adjacent runs can share one baseline and font size.
static func text_run(ci: CanvasItem, font: Font, origin: Vector2, caption: String, align: HorizontalAlignment,
        width: float, px: int, colour: Color, outline: int, shadow_offset: Vector2) -> void:
    if shadow_offset != Vector2.ZERO:
        var shadow := origin+shadow_offset
        var spread := maxi(1,roundi(shadow_offset.length()))
        ci.draw_string_outline(font,shadow,caption,align,width,px,spread,Color(0.03,0.025,0.05,colour.a*0.44))
        ci.draw_string(font,shadow,caption,align,width,px,Color(0.03,0.025,0.05,colour.a*0.67))
    if outline > 0:
        ci.draw_string_outline(font,origin,caption,align,width,px,outline,Color(0.055,0.05,0.085,colour.a))
    ci.draw_string(font, origin, caption, align, width, px, colour)
