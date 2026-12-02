extends Node2D
## North-up race map. The face and course share a retained draw list. Movement
## only changes the active section and the transform of the printed arrow.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const Paint = preload("res://scripts/ui/v2/hud/instrument_paint.gd")
const GLASS := Color(0.075,0.068,0.125,0.83)
const RIBBON := Color("#e0dce9")
const INK := Color("#262331")
var _arrow_shape := PackedVector2Array([Vector2(0,-1), Vector2(0.72,0.81), Vector2(0,0.48), Vector2(-0.72,0.81)])

var frame := Rect2()
var route := PackedVector2Array()
var start := Vector2.ZERO
var finish := Vector2.ZERO
var start_direction := Vector2.UP
var finish_direction := Vector2.UP
var loop := true
var start_fraction := -1.0
var finish_fraction := -1.0
var radius := 0.0
var active := Node2D.new()
var arrow := Node2D.new()
var section := PackedVector2Array()

func _ready() -> void:
    add_child(active)
    active.draw.connect(_draw_section)
    add_child(arrow)
    arrow.draw.connect(_draw_arrow)

func _draw() -> void:
    if route.size() < 2:
        return
    var c := frame.get_center()
    var r := radius
    draw_circle(c,r,GLASS,true,-1,true)
    for k in range(-3,4):
        var offset := r*k*0.265
        var extent := sqrt(r*r-offset*offset)-r*0.018
        var grid := Color(0.82,0.81,0.93,0.12 if k == 0 else 0.075)
        draw_line(c+Vector2(offset,-extent),c+Vector2(offset,extent),grid,r*0.009,true)
        draw_line(c+Vector2(-extent,offset),c+Vector2(extent,offset),grid,r*0.009,true)
    draw_arc(c,r,0,TAU,96,Color(0.89,0.86,0.95,0.84),r*0.014,true)
    draw_arc(c,r-r*0.025,-PI*0.52,-PI*0.21,18,Color(T.BRAND_SOFT,0.46),r*0.018,true)
    draw_polyline(route,Color(INK,0.95),r*0.105,true)
    draw_polyline(route,RIBBON,r*0.077,true)
    draw_polyline(route,Color("#bbb7c7"),r*0.046,true)
    if not loop:
        var across := start_direction.orthogonal()*r*0.075
        draw_line(start-across,start+across,INK,r*0.066,true)
        draw_line(start-across,start+across,T.TEXT,r*0.038,true)
    _draw_finish(r)
    _draw_north(c+r*Vector2(-0.60,-0.77),r*0.184)

func _draw_finish(r: float) -> void:
    var cell := r*0.057
    draw_set_transform(finish,finish_direction.angle()+PI/2)
    var flag := Rect2(-2.5*cell,-cell,5*cell,2*cell)
    draw_rect(flag.grow(cell*0.18),INK)
    draw_rect(flag,T.TEXT)
    for row in 2:
        for col in range(row%2,5,2):
            draw_rect(Rect2(flag.position+Vector2(col,row)*cell,Vector2.ONE*cell),INK)
    draw_set_transform(Vector2.ZERO)

func _draw_north(c: Vector2, r: float) -> void:
    draw_circle(c,r,Color("#24212f"),true,-1,true)
    draw_arc(c,r,0,TAU,48,Color(0.90,0.88,0.95,0.86),r*0.069,true)
    Paint.label(self,Rect2(c+Vector2(-r,-r*0.95),Vector2(2*r,r*0.79)),"N",r*0.72,T.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
    var needle := PackedVector2Array([c+Vector2(0,-0.23)*r,c+Vector2(0.36,0.64)*r,
        c+Vector2(0,0.42)*r,c+Vector2(-0.36,0.64)*r])
    draw_colored_polygon(needle,T.TEXT)

func _draw_section() -> void:
    if section.size() > 1:
        active.draw_polyline(section,T.ACTION,radius*0.082,true)

func _draw_arrow() -> void:
    if radius <= 0.0:
        return
    for layer in [[1.12,INK],[0.98,T.ACTION],[0.75,Color("#fff5d7")],[0.50,Color("#ffad28")]]:
        var factor: float = layer[0]
        var points := _arrow_shape.duplicate()
        for i in points.size():
            points[i] *= radius*0.159*factor
        arrow.draw_colored_polygon(points,layer[1])
        points.append(points[0])
        arrow.draw_polyline(points,layer[1],maxf(0.65,radius*0.009),true)
