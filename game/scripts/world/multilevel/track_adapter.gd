extends RefCounted
const Route = preload("layered_route.gd")
const FLOOR_MASK := 1 << 16
const SOLID_MASK := 1 << 17
const TERRAIN_MASK := 1 << 18
const CAMERA_MASK := FLOOR_MASK | SOLID_MASK | TERRAIN_MASK

var route: Route
var error := ""
var _camera_sphere := SphereShape3D.new()

## Missing metadata selects the original track. An invalid opt-in returns an
## error so the caller can reject it instead of driving it with an XZ fallback.
func configure(saved: Dictionary) -> Error:
    route = null
    error = ""
    if not saved.has("multilevel"):
        return OK
    if not saved.multilevel is Dictionary:
        error = "Expected multilevel object"
        return ERR_INVALID_DATA
    var candidate := Route.new()
    error = candidate.build(saved.multilevel)
    if not error.is_empty():
        return ERR_INVALID_DATA
    route = candidate
    return OK

func sample(world: Vector3, previous := {}, travel_m := 0.0, legacy: Object = null) -> Dictionary:
    if route != null:
        return route.resolve(world, previous, travel_m)
    if legacy != null and error.is_empty():
        return legacy.sample_info(Route.xz(world))
    return {}

## Supply this to the existing drift/event/HUD APIs. Route distance increases
## in the run's selected direction, including for a reverse course.
func race_info(contact: Dictionary, direction: int = 1) -> Dictionary:
    if contact.is_empty() or route == null:
        return contact if error.is_empty() else {}
    var center := route.frame(contact.segment_id, contact.t)
    var progress: float = contact.progress
    if direction < 0:
        progress = fposmod(-progress, 1.0) if route.closed else 1.0 - progress
    return {"point": Route.xz(center.position), "distance": absf(contact.lateral_m),
        "width": route.half_width, "tangent": Route.xz(contact.tangent).normalized() * direction,
        "progress": progress, "index": route.by_id[contact.segment_id].index, "t": contact.t,
        "segment_id": contact.segment_id, "layer_id": contact.layer_id, "road_y": contact.position.y}

## Task 02: physics-frame pivot-to-eye sweep, including the near-plane volume.
## Use a radius enclosing the near-plane corners for the shot's FOV/aspect.
## A blocked pivot invalidates a shot; a partial sweep offers a safe chase eye.
func camera_path(space: PhysicsDirectSpaceState3D, pivot: Vector3, eye: Vector3, radius := 0.35) -> Dictionary:
    _camera_sphere.radius = maxf(radius, 0.05)
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = _camera_sphere
    query.collision_mask = CAMERA_MASK
    query.transform.origin = pivot
    if not space.intersect_shape(query, 1).is_empty():
        return {"clear": false, "usable": false, "eye": pivot}
    query.motion = eye - pivot
    if query.motion.length_squared() < 0.000001:
        return {"clear": true, "usable": true, "eye": pivot}
    var safe := space.cast_motion(query)[0]
    var available := maxf(0.0, safe * query.motion.length() - 0.04)
    return {"clear": safe >= 1, "usable": safe >= 1 or available > 0.5,
        "eye": eye if safe >= 1 else pivot + query.motion.normalized() * available}
