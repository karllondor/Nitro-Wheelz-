extends RefCounted
## The rendered car is the source of hub placement and tyre dimensions. No scene
## reads or physics raycasts are needed after setup; camera and wheel LOD have no
## effect on the deterministic contact positions.
const Surface = preload("surface.gd")
const Cosmetics = preload("res://scripts/vehicles/car_cosmetics.gd")
const Stunts = preload("res://scripts/park/park_site.gd")
const PERIOD := 1.0 / 20.0
const ROAD_SKIN := 0.05 # shared driving strip and Park pad above their datum
const FRESH := Vector4(0, 0, 1, 0)

# FL, FR, RL, RR. Offsets and dimensions include the actual visual model scale.
var hubs := PackedVector3Array()
var axles := PackedVector3Array()
var radii := PackedFloat32Array()
var half_widths := PackedFloat32Array()
var front_contact := FRESH
var rear_contact := FRESH
var points := PackedVector3Array()
var _world: RefCounted
var _track: Node3D
var _park := false
var _anchors := PackedVector3Array()
var _exposures := PackedFloat32Array()
var _clock := 0.0
var _last_origin := Vector3.INF
var _last_velocity := Vector2.ZERO

func setup(car: Node3D, track: Node3D, world: RefCounted) -> void:
    _track = track
    _world = world
    _park = track is NitroParkTrack
    hubs.resize(4)
    axles.resize(4)
    radii.resize(4)
    half_widths.resize(4)
    points.resize(4)
    _anchors.resize(4)
    _exposures.resize(4)
    var car_axes := car.global_basis.orthonormalized()
    for roll: Node3D in car.rolling_wheels:
        var hub := car_axes.inverse() * (roll.global_position - car.global_position)
        var front := bool(roll.get_meta("front", car.front_wheels.has(roll.get_parent())))
        var left := bool(roll.get_meta("left", hub.x < 0.0))
        var wheel := (0 if front else 2) + (0 if left else 1)
        hubs[wheel] = hub
        axles[wheel] = (car_axes.inverse() * roll.global_basis.x).normalized()
        var dimensions := _dimensions(car, roll, front)
        half_widths[wheel] = dimensions.x * 0.5 * roll.global_basis.x.length()
        radii[wheel] = dimensions.y * roll.global_basis.y.length()
    reset()

func _dimensions(car: Node3D, roll: Node3D, front: bool) -> Vector2:
    if car is NitroGlbCar:
        var radius := float(roll.get_meta("radius"))
        var definition: Dictionary = Cosmetics.wheels()[car.cosmetic.wheel_asset_id]
        var fitments: Dictionary = definition.get("fitments", {})
        if not fitments.is_empty():
            var wanted := str(car.wheel_fitment.get("front" if front else "rear", ""))
            definition = fitments[NitroGlbCar.wheel_fitment_key(definition, wanted, radius)]
        return Vector2(float(definition.tyre_width_m) * radius / float(definition.tyre_radius_m), radius)
    # Original procedural cars have a named rubber surface. Take its section
    # width from its vertices, so projecting rims and brake parts contribute zero.
    var mesh: ArrayMesh = roll.get_child(0).mesh
    var rubber := mesh.surface_find_by_name("rubber")
    var vertices: PackedVector3Array = mesh.surface_get_arrays(rubber)[Mesh.ARRAY_VERTEX]
    var lo := INF
    var hi := -INF
    var radius := 0.0
    for v in vertices:
        lo = minf(lo, v.x)
        hi = maxf(hi, v.x)
        radius = maxf(radius, Vector2(v.y, v.z).length())
    return Vector2(hi - lo, radius)

func reset() -> void:
    _last_origin = Vector3.INF
    _last_velocity = Vector2.ZERO
    _clock = 0.0
    _anchors.fill(Vector3.INF)
    _exposures.fill(0.0)
    front_contact = FRESH
    rear_contact = FRESH

## A single stroke can run right up to an entrance. Find the edge of the
## exposure field before clipping it, including when an entrance is crossed
## between the 20 Hz stamp samples.
func _portal(a: Vector3, b: Vector3, was_exposed: bool) -> Vector3:
    for i in 7:
        var mid := (a + b) * 0.5
        if (_world.exposure(Vector2(mid.x, mid.z), mid.y) > 0.002) == was_exposed:
            a = mid
        else:
            b = mid
    return (a + b) * 0.5

## A pose is unscaled and anchored at the current physical floor, before body
## suspension heave. Return swept impressions for the map/network/replay owner.
func step(model, pose: Transform3D, dt: float, gas: float, brake: float, hand: float,
        airborne: bool, discontinuity := false, road_info: Dictionary = {}) -> Array[Dictionary]:
    var impressions: Array[Dictionary] = []
    if airborne:
        reset()
        return impressions
    var speed: float = model.speed_mps()
    if discontinuity or (_last_origin.is_finite() and _last_origin.distance_to(pose.origin) > maxf(2.5, (speed + 3.0) * dt * 2.0)):
        reset()
    var prime := not _last_origin.is_finite()
    var acceleration := Vector2.ZERO
    if not prime and dt > 0.0:
        acceleration = (Vector2(model.velocity) - _last_velocity) / dt
    var fore_load := clampf(acceleration.dot(model.forward()) / 9.81, -1.3, 1.3) * 0.22
    var lateral_load := clampf(acceleration.dot(model.right()) / 9.81, -1.4, 1.4) * 0.19
    _last_origin = pose.origin
    _last_velocity = model.velocity
    _clock += dt
    var due := _clock >= PERIOD - 0.000001
    if due:
        _clock = maxf(0.0, fmod(_clock + 0.000001, PERIOD) - 0.000001)
    var grade := Vector2.ZERO
    if road_info.has("normal"):
        var floor_normal := Vector3(road_info.normal)
        grade = -Vector2(floor_normal.x, floor_normal.z) / maxf(0.1, floor_normal.y)
    elif not _park and not _track.heights.is_empty():
        if road_info.is_empty():
            road_info = _track.sample_info(Vector2(pose.origin.x, pose.origin.z))
        grade = Vector2(road_info.tangent) * float(_track.grade_from_info(road_info))
    var normal := Vector3(-grade.x, 1.0, -grade.y).normalized()
    var deck: Dictionary = Stunts.ramp(_track.stunt_deck) if _park and _track.stunt_deck >= 0 else {}
    var deck_direction: Vector2 = deck.get("dir", Stunts.RAMP_DIR)
    var wheel_weights := [Vector4.ZERO, Vector4.ZERO]
    for wheel in 4:
        var front := wheel < 2
        var steer: float = model.steering_angle if front else 0.0
        var upright := pose.basis * Basis(Vector3.UP, -steer)
        var axis := (upright * axles[wheel]).normalized()
        var hub := pose * hubs[wheel]
        # Project the road normal into the wheel plane: camber and steering
        # shift the footprint away from the vertical projection of the hub.
        var p := hub - (normal - axis * normal.dot(axis)).normalized() * radii[wheel]
        var offset := Vector2(p.x - pose.origin.x, p.z - pose.origin.z)
        p.y = pose.origin.y + grade.dot(offset) + ROAD_SKIN
        if not deck.is_empty():
            var progress := (Vector2(p.x,p.z) - Vector2(deck.start)).dot(deck_direction)
            p.y = Stunts.ramp_height(deck,progress) + ROAD_SKIN
        var previous := points[wheel]
        points[wheel] = p
        var exposure: float = _world.exposure(Vector2(p.x, p.z), p.y)
        var mix: Vector4 = Surface.DRY
        if exposure > 0.0:
            mix = Surface.DRY.lerp(_world.snow_map.sample(p), exposure)
        wheel_weights[wheel >> 1] += mix * 0.5
        var emerged := exposure > 0.002
        var was_exposed := _exposures[wheel] > 0.002
        _exposures[wheel] = exposure
        if prime:
            _anchors[wheel] = p
            continue
        if emerged and not was_exposed:
            _anchors[wheel] = _portal(previous, p, false)
        if not emerged and not was_exposed:
            _anchors[wheel] = p
            continue
        var end := p
        if not emerged:
            end = _portal(previous, p, true)
        elif not due:
            continue
        var direction := (upright * Vector3.FORWARD).normalized()
        var travel := Vector2(direction.x, direction.z).normalized()
        var patch_velocity := Vector2(model.velocity) + Vector2(-offset.y, offset.x) * float(model.yaw_rate)
        var across := patch_velocity.dot(Vector2(travel.y, -travel.x))
        var lateral := clampf(across / maxf(3.5, speed * 0.60), -1.0, 1.0)
        var slip := absf(lateral)
        var spin := 0.0 if front else float(model.wheel_spin)
        var lockup := maxf(brake, hand if not front else 0.0)
        var load := 1.0 + (fore_load if not front else -fore_load) + (lateral_load if wheel % 2 == 0 else -lateral_load)
        var pressure := clampf(0.52 * load + 0.08 * lockup, 0.22, 1.0)
        var churn := clampf(0.035 + 0.06 * gas + 0.75 * slip + 0.68 * spin + 0.48 * lockup, 0.0, 1.0)
        var start := _anchors[wheel]
        var travel_m := start.distance_to(end)
        # At crawl speed accumulate distance until a quantized step is visible.
        # Stationary powered rear wheel spin can cut a hole in its own track.
        if travel_m < 0.018 and (spin < 0.45 or gas < 0.5):
            if not emerged:
                _anchors[wheel] = end
            continue
        var stamp := PackedInt32Array([roundi(start.x * 100), roundi(start.y * 100), roundi(start.z * 100),
            roundi(end.x * 100), roundi(end.y * 100), roundi(end.z * 100),
            roundi(half_widths[wheel] * 1000), roundi(radii[wheel] * 1000),
            roundi(pressure * 255), roundi(lateral * 127), roundi(churn * 255), roundi(rad_to_deg(atan2(travel.x, travel.y)) * 100)])
        impressions.append({"wheel":wheel, "stamp":stamp, "contact":end, "direction":travel,
            "lateral":lateral, "speed":patch_velocity.length()})
        _anchors[wheel] = end
    front_contact = wheel_weights[0]
    rear_contact = wheel_weights[1]
    return impressions
