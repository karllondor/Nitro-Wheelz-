extends "res://scripts/track_intel/academy/nti_drift_controller.gd"
## #161 Phase D (REF LAB 1.6) · PRO controller for the reference tracks.
## The Academy drift controller (same course loop, angle loop, entry and spin guard, same per-car gains) with
## what a real track needs on top:
##   * curvature from the line's heading change over +-CURV_HALF_M (the digitised official line has small
##     wiggles that a 3 m window turns into left-right noise);
##   * a SPEED PLAN over the whole line: corner speed sqrt(alat * R) per station (scaled by what practice
##     learned per station), then a backward pass (brake before the corner, BRAKE_DECEL) and a forward pass
##     (ACCEL); the gas is capped and the brake applied against this plan, not against the curvature a few
##     metres ahead;
##   * the drift-angle target follows how hard the line turns, full from R <= FULL_ANGLE_R_M.
## It still only answers steer / gas / brake / handbrake.

const CURV_HALF_M := 6.0
const BRAKE_DECEL := 6.5          # m/s2 the plan assumes when slowing for a corner (brake ~0.4 + drag + scrub)
const ACCEL := 4.0                # m/s2 the plan assumes when speeding up
const FULL_ANGLE_R_M := 55.0
const V_MIN := 6.0
const V_MAX := 33.0

var v_plan := PackedFloat32Array()
var speed_scale := PackedFloat32Array()     # learned per path point (1 = the corner speed of the map)

func set_speed_scale(sc: PackedFloat32Array) -> void:
    speed_scale = sc

## The drift section in path points: before it the car drives on grip to the initiation point (an approach is
## not a drift), from it to the end the run is one continuous drift with transitions (a qualifying run).
var drift_k0 := 0
var drift_k1 := 1 << 30
const TURN_R_M := 150.0            # tighter than this = a turn the slide follows; wider = a straight
const STRAIGHT_SHARE := 0.6        # share of the angle target held between turns inside the drift section

func set_drift_window(k0: int, k1: int) -> void:
    drift_k0 = k0
    drift_k1 = k1

func set_path(p: PackedVector2Array, is_closed: bool) -> void:
    super.set_path(p, is_closed)
    var n: int = p.size()
    # curvature = heading change over +-CURV_HALF_M of arc
    var raw := PackedFloat32Array()
    raw.resize(n)
    for i in range(n):
        var a: int = i
        var b: int = i
        while a > 0 and stations[i] - stations[a] < CURV_HALF_M:
            a -= 1
        while b < n - 1 and stations[b] - stations[i] < CURV_HALF_M:
            b += 1
        if b - a < 2:
            raw[i] = 0.0
            continue
        var t0: Vector2 = (p[mini(a + 1, n - 1)] - p[a]).normalized()
        var t1: Vector2 = (p[b] - p[maxi(b - 1, 0)]).normalized()
        var span: float = maxf(stations[b] - stations[a], 0.5)
        raw[i] = atan2(t0.cross(t1), t0.dot(t1)) / span
    curv = raw
    # drift direction and angle share: grip before the drift section; inside it every point drifts - in a turn
    # toward the turn, between turns the first half keeps the previous turn's side and the second half swings
    # to the next one (the transition sits in the middle of the straight)
    plan_sigma.resize(n)
    plan_share.resize(n)
    var turn := PackedFloat32Array()
    turn.resize(n)
    for i in range(n):
        turn[i] = signf(curv[i]) if absf(curv[i]) > 1.0 / TURN_R_M else 0.0
    for i in range(n):
        if i < drift_k0 or i > drift_k1:
            plan_sigma[i] = 0.0
            plan_share[i] = 0.0
            continue
        if turn[i] != 0.0:
            plan_sigma[i] = turn[i]
            plan_share[i] = clampf(absf(curv[i]) * FULL_ANGLE_R_M, STRAIGHT_SHARE, 1.0)
            continue
        var a2: int = i
        while a2 > drift_k0 and turn[a2] == 0.0:
            a2 -= 1
        var b2: int = i
        while b2 < mini(n - 1, drift_k1) and turn[b2] == 0.0:
            b2 += 1
        var prev: float = turn[a2]
        var next: float = turn[b2]
        if prev == 0.0:
            prev = next
        if next == 0.0:
            next = prev
        var first_half: bool = (stations[i] - stations[a2]) < 0.5 * (stations[b2] - stations[a2])
        plan_sigma[i] = (prev if first_half else next) if prev != 0.0 else -1.0
        plan_share[i] = STRAIGHT_SHARE
    _speed_plan()

func _speed_plan() -> void:
    var n: int = path.size()
    v_plan = PackedFloat32Array()
    v_plan.resize(n)
    var alat: float = float(gains.get("alat", 6.5))
    for i in range(n):
        var r: float = 1.0 / maxf(absf(curv[i]), 1.0 / 400.0)
        var sc: float = speed_scale[i] if i < speed_scale.size() else 1.0
        v_plan[i] = clampf(sqrt(alat * r) * sc, V_MIN, V_MAX)
    for i in range(n - 2, -1, -1):
        var ds: float = stations[i + 1] - stations[i]
        v_plan[i] = minf(v_plan[i], sqrt(v_plan[i + 1] * v_plan[i + 1] + 2.0 * BRAKE_DECEL * ds))
    for i in range(1, n):
        var ds2: float = stations[i] - stations[i - 1]
        v_plan[i] = minf(v_plan[i], sqrt(v_plan[i - 1] * v_plan[i - 1] + 2.0 * ACCEL * ds2))

func update(model, dt: float) -> Dictionary:
    var u: Dictionary = super.update(model, dt)
    # replace the base speed rule (curvature a few metres ahead) with the plan
    var v: float = model.speed_mps()
    var target: float = v_plan[idx] if idx < v_plan.size() else V_MAX
    var over: float = v - target
    var gas: float = float(u.gas)
    var brake: float = 0.0
    if bool(last.get("entry", false)):
        return u
    if idx < drift_k0:
        # approach on grip: the gas follows the speed plan, no slide wanted
        gas = clampf(0.5 + 0.35 * (target - v), 0.0, 1.0)
        u.handbrake = 0.0
    if over > 0.3:
        gas = minf(gas, maxf(0.0, 1.0 - 0.6 * (over - 0.3)))
    if over > 1.2:
        brake = clampf(0.22 * (over - 1.2), 0.0, 0.8)
        gas = 0.0
    if not bool(last.get("guard", false)) and over < -1.0 and absf(float(last.get("b_target", 0.0))) < 4.0:
        gas = maxf(gas, clampf(-over * 0.25, 0.0, 1.0))      # straight and slow: speed up to the plan
    u.gas = gas
    u.brake = brake
    last["v_plan"] = target
    return u
