extends RefCounted
## Park-specific vertical motion. The stock planar drive model still handles run-ups and landings.
## Decks 0..2 are the stunt-area ramps (SITE.RAMPS), then the Cargo Crossover approach and landing
## ramps (SITE.CARGO_RAMPS): the jump over the tunnel lands on the roof or on the landing ramp,
## which is one descending deck (level over the roof, then sloping down to the road).
const SITE = preload("res://scripts/park/park_site.gd")
const GRAVITY := 9.81
const MAX_LIFT := 5.0
const STUNT_GAIN := 0.82
const STUNT_ALIGN := 0.72

var deck := -1
var height := 0.0
var pitch := 0.0
var vertical_speed := 0.0
var airborne := false
var launches := 0
var landings := 0
## Set when a Cargo Crossover jump came down short (into the gap or against the roof's edge). The
## Park controller consumes it and puts the car back on the run-up.
var failed := false
var failures := 0

func reset() -> void:
    deck = -1
    height = 0.0
    pitch = 0.0
    vertical_speed = 0.0
    airborne = false

## Returns true if the normal ground traction step should be skipped this tick.
func advance(model: NitroDriveModel, dt: float) -> bool:
    if not airborne:
        return false
    model.position += model.velocity * dt
    height += vertical_speed * dt - 0.5 * GRAVITY * dt * dt
    vertical_speed -= GRAVITY * dt
    var flight_pitch := atan2(vertical_speed, maxf(model.speed_mps(), 5.0))
    pitch = lerpf(pitch, clampf(flight_pitch * 0.55, -0.24, 0.29), 1.0 - exp(-7.0 * dt))
    if _cargo_flight(model):
        return true
    if height <= 0.0:
        reset()
        landings += 1
    return true

## The crossover jump: land on the roof or the landing ramp; short of the roof, start again.
func _cargo_flight(model: NitroDriveModel) -> bool:
    var p := model.position
    if not SITE.CARGO_JUMP_ZONE.has_point(p):
        return false
    var ramp: Dictionary = SITE.CARGO_RAMPS[SITE.CARGO_LANDING]
    var dir: Vector2 = ramp.dir
    var rel: Vector2 = p - ramp.start
    var progress := rel.dot(dir)
    var run := float(ramp.run)
    if progress >= 0.0 and progress < run and absf(rel.dot(Vector2(-dir.y, dir.x))) < float(ramp.width) * 0.5:
        var surface := SITE.cargo_ramp_height(ramp, progress)
        if height <= surface:
            if height < surface - 0.75 and progress < 2.5:
                _fail()   # came in under the roof's edge: the car would hit its face
                return true
            airborne = false
            deck = SITE.RAMPS.size() + SITE.CARGO_LANDING
            height = surface
            vertical_speed = 0.0
            pitch = _descending_pitch(ramp, progress)
            landings += 1
            return true
    elif SITE.CARGO_TUNNEL.has_point(p) and height < SITE.CARGO_ROOF_TOP + 0.05:
        _fail()   # beside the rails on the roof's edge
        return true
    if SITE.CARGO_GAP.has_point(p) and height <= 0.05:
        _fail()
        return true
    return false

func _fail() -> void:
    reset()
    failed = true
    failures += 1

func ground_step(previous: Vector2, model: NitroDriveModel) -> void:
    if airborne:
        return
    var near_cargo := SITE.CARGO_JUMP_ZONE.has_point(model.position)
    if not near_cargo and not SITE.STUNT.grow(5.0).has_point(model.position):
        return
    if deck < 0:
        deck = _approached_deck(previous, model)
        if deck < 0:
            return
    var ramp: Dictionary = SITE.ramp(deck)
    var dir: Vector2 = ramp.get("dir", SITE.RAMP_DIR)
    var rel: Vector2 = model.position - Vector2(ramp.start)
    var across: float = absf(rel.dot(Vector2(-dir.y, dir.x)))
    var progress: float = rel.dot(dir)
    var run := float(ramp.run)
    var rise := float(ramp.rise)
    if bool(ramp.get("descending", false)):
        # Roof and landing ramp: down to the road, or back over the roof's edge into the gap.
        if progress >= run:
            reset()
        elif progress < 0.0:
            _launch(model, 0.0)
        else:
            height = SITE.cargo_ramp_height(ramp, progress)
            pitch = _descending_pitch(ramp, progress)
        return
    if progress < -4.2:
        reset()
        return
    if progress >= run:
        height = rise
        var forward_speed := maxf(1.0, model.velocity.dot(dir))
        var reach: float = float(ramp.reach) if ramp.has("reach") else minf(float(ramp.landing.size.y) - 4.0, SITE.MAX_JUMP_M)
        # At road speed, cap airtime to the clear run-out (never beyond the reach).
        var time_budget: float = reach / forward_speed
        var lift_budget := maxf(0.0, (0.5 * GRAVITY * time_budget * time_budget - height) / time_budget)
        var gain := float(ramp.get("gain", STUNT_GAIN))
        if ramp.has("align"):
            # The cargo ramp is railed: the car leaves along the run, never sideways over the yard.
            model.velocity = dir * forward_speed
        _launch(model, minf(forward_speed * rise / run * gain, minf(MAX_LIFT, lift_budget)))
        return
    if across > float(ramp.width) * 0.5 - 0.42:
        if height > 0.12:
            _launch(model, 0.0)
        else:
            reset()
        return
    height = clampf(progress / run, 0.0, 1.0) * rise
    pitch = atan(rise / run) * smoothstep(0.0, 1.7, progress)

## Nose-down pitch on a descending deck: level on its flat part, easing in and out of the slope.
func _descending_pitch(ramp: Dictionary, progress: float) -> float:
    var flat := float(ramp.get("flat", 0.0))
    var run := float(ramp.run)
    var slope := atan(float(ramp.rise) / (run - flat))
    return -slope * smoothstep(-0.6, 0.9, progress - flat) * smoothstep(0.0, 1.2, run - progress)

func _approached_deck(previous: Vector2, model: NitroDriveModel) -> int:
    var count := SITE.RAMPS.size() + SITE.CARGO_RAMPS.size()
    for i in count:
        var ramp: Dictionary = SITE.ramp(i)
        if bool(ramp.get("descending", false)):
            continue   # never mounted from the ground: it is a solid block from the wrong side
        var dir: Vector2 = ramp.get("dir", SITE.RAMP_DIR)
        if model.velocity.dot(dir) < 0.45 or model.forward().dot(dir) < float(ramp.get("align", STUNT_ALIGN)):
            continue
        var rel: Vector2 = model.position - Vector2(ramp.start)
        var progress := rel.dot(dir)
        if progress >= -4.0 and progress < 0.35 and (previous - Vector2(ramp.start)).dot(dir) <= 0.35 and \
                absf(rel.dot(Vector2(-dir.y, dir.x))) < float(ramp.width) * 0.5 - 0.85:
            return i
    return -1

func _launch(model: NitroDriveModel, lift: float) -> void:
    vertical_speed = maxf(0.0, lift)
    airborne = true
    model.yaw_rate = 0.0
    model.slide_hold = 0.0
    launches += 1
