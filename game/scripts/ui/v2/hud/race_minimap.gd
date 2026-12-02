extends Node2D
## Fixed glass and arrow with a separately redrawn heading-up road ribbon.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const MapProjection = preload("res://scripts/ui/v2/hud/track_map_projection.gd")
const GLASS := Color(0.075,0.068,0.125,0.83)
const RIBBON := Color("#e0dce9")
const INK := Color("#262331")
var _arrow_shape := PackedVector2Array([Vector2(0,-1), Vector2(0.72,0.81), Vector2(0,0.48), Vector2(-0.72,0.81)])

var frame := Rect2()
var paths: Array[PackedVector2Array] = []
var road := Node2D.new()
var start := Vector2.ZERO
var finish := Vector2.ZERO
var start_direction := Vector2.UP
var finish_direction := Vector2.UP
var loop := true
var start_fraction := -1.0
var finish_fraction := -1.0
var radius := 0.0
var arrow := Node2D.new()

func _ready() -> void:
    add_child(road)
    road.draw.connect(_draw_road)
    add_child(arrow)
    arrow.draw.connect(_draw_arrow)

func _draw() -> void:
    if radius <= 0:
        return
    var c := frame.get_center()
    var r := radius
    draw_circle(c,r,GLASS,true,-1,true)
    for k in range(-3,4):
        var col := Color(0.82,0.81,0.93,0.12 if k == 0 else 0.078)
        var a := Vector2(k*0.19,-1.0)
        var b := Vector2(k*0.36,1.0)
        var span := MapProjection.clip_segment(a,b,0.985)
        if span.x>=0:
            draw_line(c+a.lerp(b,span.x)*r,c+a.lerp(b,span.y)*r,col,r*0.012,true)
        var y := k*0.255/(1.0-k*0.060)
        var extent := sqrt(maxf(0,0.97-y*y))
        draw_line(c+Vector2(-extent,y)*r,c+Vector2(extent,y)*r,col,r*0.012,true)

func _draw_road() -> void:
    var r := radius
    if r <= 0:
        return
    var c := frame.get_center()
    for path in paths:
        if path.size()<2:
            continue
        _perspective_ribbon(path,c,r)
    if not loop and start.distance_to(c)<r*0.88:
        var across := start_direction.orthogonal()*r*0.075
        road.draw_line(start-across,start+across,INK,r*0.066,true)
        road.draw_line(start-across,start+across,T.TEXT,r*0.038,true)
    if finish.distance_to(c)<r*0.82:
        _draw_finish(r)

## Joined triangle strip: the same road widens toward the front of the glass.
func _perspective_ribbon(path: PackedVector2Array, c: Vector2, r: float) -> void:
    var vertices := PackedVector2Array()
    var colours := PackedColorArray()
    var indices := PackedInt32Array()
    vertices.resize(path.size()*4)
    colours.resize(vertices.size())
    indices.resize((path.size()-1)*18)
    var feather := r*0.014
    for i in path.size():
        var tangent := path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]
        var y := (path[i].y-c.y)/r
        var half_width := r*lerpf(0.026,0.062,clampf((y+1)*0.5,0,1))
        var normal := tangent.normalized().orthogonal()
        var silver := RIBBON.lerp(Color("#ac86d9"),smoothstep(0.53,0.93,-y))
        var vertex := i*4
        for k in 4:
            var sign_side := -1.0 if k<2 else 1.0
            var edge := k==0 or k==3
            var offset := path[i]-c+normal*sign_side*(half_width+feather if edge else half_width)
            vertices[vertex+k] = c+offset.limit_length(r*0.986)
            colours[vertex+k] = Color(silver,0.0 if edge else 1.0)
        if i>0:
            for k in 3:
                var j := vertex+k
                var n := (i-1)*18+k*6
                indices[n] = j-4
                indices[n+1] = j-3
                indices[n+2] = j
                indices[n+3] = j
                indices[n+4] = j-3
                indices[n+5] = j+1
    RenderingServer.canvas_item_add_triangle_array(road.get_canvas_item(),indices,vertices,colours)

func _draw_finish(r: float) -> void:
    var cell := r*0.057
    road.draw_set_transform(finish,finish_direction.angle()+PI/2)
    var flag := Rect2(-2.5*cell,-cell,5*cell,2*cell)
    road.draw_rect(flag.grow(cell*0.18),INK)
    road.draw_rect(flag,T.TEXT)
    for row in 2:
        for col in range(row%2,5,2):
            road.draw_rect(Rect2(flag.position+Vector2(col,row)*cell,Vector2.ONE*cell),INK)
    road.draw_set_transform(Vector2.ZERO)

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
