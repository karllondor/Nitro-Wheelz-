extends Control

const T = preload("res://scripts/ui/v2/nw_tokens.gd")

var unit: float
var anchors: PackedVector2Array

func _init(points: PackedVector2Array, u: float, mobile: bool) -> void:
    anchors = points
    unit = u
    custom_minimum_size.y = (178.0 if mobile else 140.0) * unit
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    resized.connect(queue_redraw)

func _draw() -> void:
    var chart := Rect2(Vector2(18, 26) * unit, size - Vector2(36, 58) * unit)
    if chart.size.x <= 0.0 or anchors.size() != 3:
        return
    var font: Font = T.FONT_SEMI
    var font_size := roundi(15.0 * unit)
    var max_angle: float = maxf(45.0, anchors[0].y)
    for level in range(3):
        var y: float = chart.position.y + chart.size.y * level * 0.5
        draw_line(Vector2(chart.position.x, y), Vector2(chart.end.x, y), T.BORDER, unit)
    var trace := PackedVector2Array()
    for anchor in anchors:
        trace.append(Vector2(chart.position.x + chart.size.x * anchor.x / anchors[2].x,
            chart.end.y - chart.size.y * anchor.y / max_angle))
    draw_polyline(trace, T.ACTION, 2.5 * unit, true)
    for i in range(anchors.size()):
        var p: Vector2 = trace[i]
        var speed := "%d km/h" % roundi(anchors[i].x)
        var angle := "%.1f°" % anchors[i].y
        var speed_width: float = font.get_string_size(speed, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
        var angle_width: float = font.get_string_size(angle, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
        draw_circle(p, 3.0 * unit, T.ACTION, true, -1.0, true)
        draw_string(font, Vector2(clampf(p.x - angle_width * 0.5, 0.0, size.x - angle_width), p.y - 9.0 * unit),
            angle, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, T.TEXT)
        draw_string(font, Vector2(clampf(p.x - speed_width * 0.5, 0.0, size.x - speed_width), chart.end.y + 25.0 * unit),
            speed, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, T.MUTED)
