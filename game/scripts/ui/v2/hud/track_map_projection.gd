extends RefCounted
## A heading-up perspective projection over the real X/Z track plane.
const PITCH_SCALE := 0.76
const DEPTH := 0.30
var origin := Vector2.ZERO
var axis := Vector2.RIGHT
var extent := 1.0
const CURSOR := Vector2(0, 0.36)

func _ground(p: Vector2) -> Vector2:
    var offset := (p-origin)/extent
    var local := Vector2(offset.dot(axis),offset.dot(Vector2(-axis.y,axis.x)))
    # Bound the near plane outside the visible disc. Distant geometry can
    # never wrap behind the camera and reappear through the front of the map.
    return Vector2(local.x,local.y*PITCH_SCALE)/maxf(0.40,1.0-DEPTH*local.y)

func project(p: Vector2) -> Vector2:
    return CURSOR + _ground(p)

func direction(at: Vector2, forward: Vector2) -> Vector2:
    var delta := _ground(at+forward*extent*0.002)-_ground(at)
    return delta.normalized() if delta.length_squared()>0.0000000001 else Vector2.UP

func pursuit(at: Vector2, forward: Vector2, track_length: float) -> void:
    origin = at
    # The car nose always projects toward screen up, even while reversing.
    axis = Vector2(-forward.y,forward.x)
    extent = clampf(track_length*0.085,20.0,145.0)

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
