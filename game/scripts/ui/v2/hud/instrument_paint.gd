extends RefCounted
## Reusable glass and polished edge in the gameplay HUD. All trim stays in bounds.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
var face := StyleBoxFlat.new()

func panel(ci: CanvasItem, r: Rect2, u: float, accent: Color, alpha: float = 1.0) -> void:
    if not r.has_area():
        return
    var inset := maxf(1.0,u)
    var card := r.grow(-inset)
    var radius := minf(card.size.y*0.22,minf(card.size.x*0.13,16.0*u))
    face.bg_color = Color(0.060,0.066,0.105,0.76*alpha)
    face.border_color = Color(T.MUTED,0.68*alpha)
    face.set_corner_radius_all(maxi(1,roundi(radius)))
    face.set_border_width_all(maxi(1,roundi(u)))
    face.corner_detail = 8
    ci.draw_style_box(face,card)
    # One warm corner curves into the lower rim; a short reflected line catches the upper edge.
    var c := card.end-Vector2.ONE*radius
    var sweep := PackedVector2Array([Vector2(card.end.x,card.end.y-minf(card.size.y*0.53,radius*2.3))])
    for i in 9:
        sweep.append(c+Vector2.from_angle(PI*0.5*i/8.0)*radius)
    sweep.append(Vector2(maxf(card.position.x+radius,card.end.x-minf(card.size.x*0.35,78*u)),card.end.y))
    ci.draw_polyline(sweep,Color(accent,0.20*alpha),3.4*inset,true)
    ci.draw_polyline(sweep,Color(accent,0.88*alpha),1.45*inset,true)
    var x := card.position.x+radius
    ci.draw_line(Vector2(x,card.position.y+inset),Vector2(x+minf(card.size.x*0.31,70*u),card.position.y+inset),
        Color(T.TEXT,0.52*alpha),inset,true)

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
