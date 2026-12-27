extends Node2D
## Fixed instrument print and moving readout have separate CanvasItem draw lists.
## The scale and its numbers are only rebuilt on resize.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const Paint = preload("res://scripts/ui/v2/hud/instrument_paint.gd")
const START := PI * 0.75
const SWEEP := PI * 1.5

var radius := 0.0
var _fraction := -1.0
var _speed := ""
var _angle := ""
var _mode := ""
var _gear := ""
var _readout := Node2D.new()

func _ready() -> void:
    add_child(_readout)
    _readout.draw.connect(_draw_readout)

func update_dial(centre: Vector2, r: float, fraction: float, speed_text: String, angle_text: String, camera: String, gear: String = "") -> void:
    position = centre
    var resized := not is_equal_approx(r, radius)
    if resized:
        radius = r
        queue_redraw()
    if resized or absf(fraction - _fraction) > 0.0004 or speed_text != _speed or angle_text != _angle or camera != _mode or gear != _gear:
        _fraction = fraction
        _speed = speed_text
        _angle = angle_text
        _mode = camera
        _gear = gear
        _readout.queue_redraw()

func _draw() -> void:
    var r := radius
    if r <= 0.0:
        return
    draw_circle(Vector2.ZERO, r, Color(T.CARBON, 0.90), true, -1.0, true)
    draw_arc(Vector2.ZERO, r * 0.908, START, START + SWEEP, 72, Color("#59463A"), r * 0.045, true)
    for k in 21:
        var theta := START + SWEEP * k / 20.0
        var dir := Vector2.from_angle(theta)
        var major := k % 4 == 0
        draw_line(dir * r * (0.77 if major else 0.82), dir * r * 0.87,
            T.TEXT if major else T.MUTED, maxf(1.0, r * (0.020 if major else 0.011)), true)
        if major:
            var mark := Rect2(dir * r * 0.67 - Vector2(r * 0.15, r * 0.085), Vector2(r * 0.30, r * 0.17))
            Paint.label(self, mark, str(k * 10), r * 0.115, T.MUTED, HORIZONTAL_ALIGNMENT_CENTER, false)

func _draw_readout() -> void:
    var r := radius
    if r <= 0.0:
        return
    var a := START + SWEEP * clampf(_fraction, 0.0, 1.0)
    if a > START + 0.002:
        _readout.draw_arc(Vector2.ZERO, r * 0.908, START, a, maxi(4, ceili(64 * _fraction)), T.ACTION, r * 0.047, true)
    var direction := Vector2.from_angle(a)
    var side := direction.orthogonal() * r * 0.038
    _readout.draw_colored_polygon(PackedVector2Array([direction * r * 0.96 + side,
            direction * r * 0.96 - side, direction * r * 0.72]), T.TEXT)
    Paint.label(_readout, Rect2(-r*0.64,-r*0.52,r*1.28,r*0.18), _mode, r*0.126, T.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
    Paint.label(_readout, Rect2(-r*0.74,-r*0.34,r*1.48,r*0.70), _speed, r*0.59, T.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    Paint.label(_readout, Rect2(-r*0.52,r*0.30,r*1.04,r*0.18), "KM/H", r*0.15, T.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
    var bar := Rect2(-r*0.57,r*0.57,r*1.14,r*0.26)
    Paint.label(_readout, bar, _angle, r*0.180, T.ACTION_HOT, HORIZONTAL_ALIGNMENT_CENTER)
    if not _gear.is_empty():
        var badge := Rect2(r*0.38,r*0.28,r*0.23,r*0.23)
        _readout.draw_rect(badge,Color(T.CARBON,0.92))
        _readout.draw_rect(badge,Color(T.MUTED,0.65),false,1.0)
        Paint.label(_readout,badge,_gear,r*0.19,T.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
