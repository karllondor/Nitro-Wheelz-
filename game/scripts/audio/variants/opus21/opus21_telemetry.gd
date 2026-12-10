extends RefCounted
## OPUS Engine System 2.1 - the driving state the powertrain reads (one frame per physics tick).
##
## Everything here is READ from the approved drive model; nothing is written back.
##
## Rear tyre capacity (explicit estimate, the game has no wheel rotation):
##   the arcade body grips its whole drive force on a straight (drive_accel x mass), so that force
##   x a margin is the rear tyres' longitudinal capacity at full grip. It is scaled by the game's own
##   rear grip state (rear_traction: 1 grip, rear_slide_grip in a slide, handbrake_grip with the
##   handbrake) and by the friction-circle share the rear LATERAL slip leaves (the rear slip angle
##   through the game's own tyre response, |s| / sqrt(s^2 + 10 deg^2)).
##   The drift angle is NOT used as wheel slip: wheel spin is integrated by the powertrain from the
##   driveline torque against this capacity.

enum { V_FWD, SPEED, GAS, BRAKE, HANDBRAKE, REAR_TRACTION, REAR_LAT_USE, SLIDING, OFFROAD, VALID, SIZE }
const NAMES: PackedStringArray = ["v_fwd","speed","gas","brake","handbrake","rear_traction","rear_lat_use","sliding","offroad","valid"]
const REAR_PEAK_RAD: float = 0.17453292      # the drive model's rear tyre peak angle (10 deg)

static func blank() -> PackedFloat32Array:
    var t := PackedFloat32Array()
    t.resize(SIZE)
    t[REAR_TRACTION] = 1.0
    return t

## Full frame from the drive model after its step (model = NitroDriveModel).
static func capture(model, gas: float, brake: float, handbrake: float, offroad: bool) -> PackedFloat32Array:
    var t := blank()
    var f: Vector2 = model.forward()
    var r: Vector2 = model.right()
    var vel: Vector2 = model.velocity
    var fwd: float = vel.dot(f)
    var side: float = vel.dot(r)
    var rear_side: float = side-float(model.yaw_rate)*float(model.half_wheelbase)
    var rear_slip: float = atan2(rear_side,maxf(absf(fwd),2.0))
    t[V_FWD] = fwd
    t[SPEED] = vel.length()
    t[GAS] = clampf(gas,0.0,1.0)
    t[BRAKE] = clampf(brake,0.0,1.0)
    t[HANDBRAKE] = clampf(handbrake,0.0,1.0)
    t[REAR_TRACTION] = clampf(float(model.rear_traction),0.0,1.0)
    t[REAR_LAT_USE] = absf(rear_slip)/sqrt(rear_slip*rear_slip+REAR_PEAK_RAD*REAR_PEAK_RAD)
    t[SLIDING] = 1.0 if float(model.slide_hold) > 0.0 else 0.0
    t[OFFROAD] = 1.0 if offroad else 0.0
    t[VALID] = 1.0
    return t

## Degraded frame when only (speed, gas, tyre slip) reach the voice: forward speed = speed and the
## drift-angle tyre slip stands in for the rear grip state (marked VALID = 0 in traces).
static func degraded(speed_kmh: float, gas: float, slip: float) -> PackedFloat32Array:
    var t := blank()
    var s: float = clampf(slip,0.0,1.0)
    t[V_FWD] = speed_kmh/3.6
    t[SPEED] = speed_kmh/3.6
    t[GAS] = clampf(gas,0.0,1.0)
    t[REAR_TRACTION] = lerpf(1.0,0.56,clampf(s*2.0,0.0,1.0))
    t[REAR_LAT_USE] = clampf(s*1.4,0.0,0.95)
    t[SLIDING] = 1.0 if s > 0.25 else 0.0
    return t
