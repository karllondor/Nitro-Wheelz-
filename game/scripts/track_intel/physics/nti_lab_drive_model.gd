extends "res://scripts/driving/drive_model.gd"
## #164 REF LAB 1.9 · PHYSICS EXPERIMENT 1.0 (#161 / #157) - the LAB-only drive model of the yaw-ceiling variants.
##
## The production model (res://scripts/driving/drive_model.gd) is NOT changed. This subclass is put on the LAB
## race's car (nti_lab_physics.gd apply(), Object.set_script with every property kept) only when the owner picks
## B, C or D (or a J combination using them) in the PHYSICS LAB; with A STOCK it is never attached.
##
## The ONE thing it changes is the yaw-rate CEILING of drive_model.gd _yaw_rate_limit():
##   production: clamp((yaw_lateral_budget + slide_yaw_bonus * slide) / max(v, 3), 0.29, 2.25) rad/s
##   here:       production value x yaw_ceiling_scale x (1 + adaptive_gain x gate)
## It is a LIMIT, not a force: the car still yaws only from its tyre forces (yaw_accel = (front - rear lateral)
## x yaw_torque_gain), damping is unchanged, and when the tyre forces do not reach the ceiling nothing differs.
## No heading is set, no impulse, no drift angle, no sideways velocity, no grip or power change.
##
## D ADAPTIVE TRANSITION: gate 0..1, computed before the production step from the real inputs passed to step(),
## the drift (slip) angle and the yaw rate. An episode OPENS when all hold:
##   * intent   - the steer INPUT (|steer| >= REV_IN) points away from the current drift, toward the other side,
##                and the new-side drift is still below DONE_DEG;
##   * change   - an old-side drift of >= OLD_DEG was held within OLD_RECENT_S (a change of direction, not an
##                initiation from grip);
##   * rotating - the yaw rate already has the sign of the steer (the swing has begun; a held drift never opens it);
##   * sliding  - |drift| >= MIN_DRIFT_DEG or rear slide fraction >= MIN_SLIDE, forward speed >= MIN_SPEED (grip
##                driving and straight-line lane changes are never boosted);
##   * no repeat - REFRACTORY_S after the last episode, and the same direction again only after REPEAT_S
##                (an oscillating stick cannot re-open it).
## It stays open while the driver does not steer back (KEEP_BACK), the new drift is below DONE_DEG and speed holds,
## for MAX_EPISODE_S at most. The extra ceiling applies only to yaw in the steered direction (the old rotation never
## gets more room), ramped in over RAMP_IN_S and out over RAMP_OUT_S (no step in the limit).
## Identical for the owner, the AI driver and the AI's predictor (nti_style_controller mirrors this script).

const VERSION := "nti-lab-drive-1"
const MIN_SPEED := 8.0           # m/s (28.8 km/h)
const REV_IN := 0.45             # |steer input| that counts as a demand for the new direction
const OLD_DEG := 15.0            # an old-side drift of at least this angle ...
const OLD_RECENT_S := 1.0        # ... held within this time makes the steer a change of direction (not an initiation)
const REPEAT_S := 2.0            # the same direction may open a new episode only this long after the last one
const KEEP_BACK := 0.20          # an open episode ends when the steer input goes back past this
const MIN_DRIFT_DEG := 6.0
const MIN_SLIDE := 0.25
const DONE_DEG := 22.0           # new-side drift angle at which the change of direction is complete
const MAX_EPISODE_S := 1.20
const REFRACTORY_S := 0.60
const RAMP_IN_S := 0.12
const RAMP_OUT_S := 0.25

var lab_variant := "A"
var yaw_ceiling_scale := 1.0     # B 1.15, C 1.30 (static, every speed: the 0.29 / 2.25 bounds scale too)
var adaptive_gain := 0.0         # D 0.30 (up to +30 % on top of yaw_ceiling_scale while the gate is open)
## gate state (copied into the AI predictor with the car's state)
var gate := 0.0
var gate_target := 0.0
var gate_dir := 0.0              # +1 / -1: the direction the driver steers to (yaw sign that may use the extra room)
var _last_dir := 0.0             # direction of the last episode (0 = none / expired)
var _since_episode := 99.0
var _pos_drift_t := 99.0         # time since drift_angle >= +OLD_DEG (a left-hand drift)
var _neg_drift_t := 99.0         # time since drift_angle <= -OLD_DEG (a right-hand drift)
var _episode_t := 0.0
var _refractory_t := 0.0
var episodes := 0                # gate openings in this model's life (telemetry)
var boosted_ticks := 0           # sub-steps where the boosted ceiling was the binding limit (telemetry)
var _boost_now := 1.0
var last_ceiling := 0.0          # the ceiling of the last sub-step (rad/s), for the HUD / telemetry
var _last_base := 0.0

const GATE_STATE: Array[String] = ["gate", "gate_target", "gate_dir", "_last_dir", "_since_episode", "_pos_drift_t", "_neg_drift_t", "_episode_t",
    "_refractory_t", "episodes", "boosted_ticks", "_boost_now", "last_ceiling", "_last_base"]
const LAB_CONFIG: Array[String] = ["lab_variant", "yaw_ceiling_scale", "adaptive_gain"]

func step(dt: float, steer: float, gas: float, brake: float, handbrake: float) -> void:
    if dt > 0.0 and adaptive_gain > 0.0:
        _update_gate(dt, clampf(steer, -1.0, 1.0))
    super.step(dt, steer, gas, brake, handbrake)
    if _boost_now > 1.0 and absf(yaw_rate) > _last_base + 1.0e-6:
        boosted_ticks += 1     # the extra room was actually used in this sub-step

func _update_gate(dt: float, steer: float) -> void:
    _refractory_t = maxf(0.0, _refractory_t - dt)
    _pos_drift_t = 0.0 if drift_angle >= OLD_DEG else _pos_drift_t + dt
    _neg_drift_t = 0.0 if drift_angle <= -OLD_DEG else _neg_drift_t + dt
    var fwd_speed: float = velocity.dot(forward())
    var slide_fraction: float = clampf((1.0 - rear_traction) / maxf(1.0 - rear_slide_grip, 0.01), 0.0, 1.0)
    var want := 0.0
    var dir := 0.0
    if absf(steer) >= REV_IN:
        dir = signf(steer)
        # drift_angle > 0: velocity right of the nose = a LEFT-hand drift (nose left of travel, yaw < 0 while it is
        # held). Steering RIGHT (dir +1) in it is the change of direction toward a right-hand drift; the new drift is
        # established once drift_angle <= -DONE_DEG. new_side_angle > 0 = already drifting the new way.
        var new_side_angle: float = -drift_angle * dir
        var drifting: bool = absf(drift_angle) >= MIN_DRIFT_DEG or slide_fraction >= MIN_SLIDE
        # intent: the steering INPUT points to the side opposite the current drift (old drift still >= 0 deg or the
        # new one not yet established) ...
        var intent: bool = new_side_angle < DONE_DEG
        # a CHANGE of direction, not an initiation from grip: the old-side drift (>= OLD_DEG) was held within OLD_RECENT_S
        var old_recent: bool = (_pos_drift_t if dir > 0.0 else _neg_drift_t) <= OLD_RECENT_S
        # ... and the car already rotates that way (yaw sign = steer sign: the swing has begun, not a hold)
        var rotating: bool = signf(yaw_rate) == dir and absf(yaw_rate) > 0.05
        if intent and rotating and drifting and fwd_speed >= MIN_SPEED and old_recent:
            want = 1.0
    if gate_target > 0.0:
        # an open episode is kept while the driver does not steer back (steer x dir > -KEEP_BACK), the new drift is
        # not yet established and the car keeps its speed; MAX_EPISODE_S at most
        _episode_t += dt
        var keep: bool = steer * gate_dir > -KEEP_BACK and -drift_angle * gate_dir < DONE_DEG and fwd_speed >= MIN_SPEED
        if not keep or _episode_t >= MAX_EPISODE_S:
            gate_target = 0.0
            _refractory_t = REFRACTORY_S
    elif want > 0.0 and _refractory_t <= 0.0 and _last_dir != dir:
        # a new episode needs the opposite direction of the previous one (a second push the same way, e.g. an
        # oscillating stick, is not a new change of direction) or REPEAT_S since the last one
        gate_target = 1.0
        gate_dir = dir
        _last_dir = dir
        _episode_t = 0.0
        _since_episode = 0.0
        episodes += 1
    _since_episode += dt
    if _since_episode >= REPEAT_S:
        _last_dir = 0.0
    var rate: float = (1.0 / RAMP_IN_S) if gate_target > gate else (1.0 / RAMP_OUT_S)
    gate = move_toward(gate, gate_target, rate * dt)
    if gate <= 0.0 and gate_target <= 0.0:
        gate_dir = 0.0

func _yaw_rate_limit(speed_now: float, slide: float) -> float:
    var base: float = super._yaw_rate_limit(speed_now, slide) * yaw_ceiling_scale
    _boost_now = 1.0
    if adaptive_gain > 0.0 and gate > 0.0 and gate_dir != 0.0 and signf(yaw_rate) == gate_dir:
        # called after the yaw acceleration and damping of this sub-step: yaw_rate is the value about to be clamped
        _boost_now = 1.0 + adaptive_gain * gate
    _last_base = base
    last_ceiling = base * _boost_now
    return last_ceiling

## The production ceiling at this speed / slide (no LAB scale, no gate): for telemetry.
func stock_ceiling(speed_now: float, slide: float) -> float:
    return super._yaw_rate_limit(speed_now, slide)

## Copy the LAB configuration and the gate state of another model (the AI predictor mirrors the race car).
func copy_lab_from(src: Object, with_state := true) -> void:
    for k in LAB_CONFIG:
        set(k, src.get(k))
    if with_state:
        for k in GATE_STATE:
            set(k, src.get(k))
