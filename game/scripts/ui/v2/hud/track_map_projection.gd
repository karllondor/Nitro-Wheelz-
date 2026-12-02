extends RefCounted
## A pitched pinhole camera over the real X/Z track plane. Its orientation and
## scale come from the track for the overview and the upcoming road for pursuit.
const PITCH_SCALE := 0.76
const DEPTH := 0.30
var origin := Vector2.ZERO
var axis := Vector2.RIGHT
var extent := 1.0
var bias := Vector2.ZERO
var zoom := 1.0

func _ground(p: Vector2) -> Vector2:
    var offset := (p-origin)/extent
    var local := Vector2(offset.dot(axis),offset.dot(Vector2(-axis.y,axis.x)))
    # Bound the near plane outside the visible disc. Distant geometry can
    # never wrap behind the camera and reappear through the front of the map.
    return Vector2(local.x,local.y*PITCH_SCALE)/maxf(0.40,1.0-DEPTH*local.y)

func project(p: Vector2) -> Vector2:
    return bias + _ground(p)*zoom

func direction(at: Vector2, forward: Vector2) -> Vector2:
    var delta := _ground(at+forward*extent*0.002)-_ground(at)
    return delta.normalized() if delta.length_squared()>0.0000000001 else Vector2.UP

func overview(points: PackedVector2Array, gate: Vector2, road_direction: Vector2) -> void:
    var bounds := Rect2(points[0],Vector2.ZERO)
    for p in points:
        bounds = bounds.expand(p)
    origin = bounds.get_center()
    extent = maxf(0.01,bounds.size.length()*0.5)
    var radial := gate-origin
    axis = (radial if radial.length()>extent*0.08 else road_direction).normalized().rotated(-0.24)
    if axis == Vector2.ZERO:
        axis = Vector2.RIGHT
    var projected := Rect2(_ground(points[0]),Vector2.ZERO)
    for p in points:
        projected = projected.expand(_ground(p))
    var centre := projected.get_center()
    var farthest := 0.0
    for p in points:
        farthest = maxf(farthest,_ground(p).distance_squared_to(centre))
    zoom = 0.80/maxf(sqrt(farthest),0.001)
    bias = -centre*zoom

func pursuit(at: Vector2, forward: Vector2, track_length: float) -> void:
    origin = at
    # Show more of the bend ahead. The arrow is free to yaw inside this
    # road-aligned camera, including countersteer, reversing and a standstill.
    axis = forward.rotated(PI*0.5-0.32).normalized()
    extent = clampf(track_length*0.085,20.0,145.0)
    zoom = 1.0
    bias = Vector2(-0.10,0.32)

## Visible interval of a projected line segment inside the unit disc. The
## quadratic handles segments whose two endpoints both lie outside the rim.
static func clip_segment(a: Vector2, b: Vector2, radius: float) -> Vector2:
    var d := b-a
    var dd := d.length_squared()
    if dd < 0.00000001:
        return Vector2(-1,-1)
    var along := a.dot(d)
    var discriminant := along*along-dd*(a.length_squared()-radius*radius)
    if discriminant <= 0:
        return Vector2(-1,-1)
    var root := sqrt(discriminant)
    var enter := maxf(0,(-along-root)/dd)
    var leave := minf(1,(-along+root)/dd)
    return Vector2(enter,leave) if leave>enter else Vector2(-1,-1)
