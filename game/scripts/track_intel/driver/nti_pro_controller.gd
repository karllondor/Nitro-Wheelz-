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

const CURV_HALF_M := 12.0       # the digitised reference line wiggles at 3-6 m; +-12 m leaves the real corners
const BRAKE_DECEL := 6.5          # m/s2 the plan assumes when slowing for a corner (brake ~0.4 + drag + scrub)
const DRIFT_DECEL := 3.5          # m/s2 the plan assumes for slowing while sliding
const ACCEL := 4.0                # m/s2 the plan assumes when speeding up
const FULL_ANGLE_R_M := 55.0
const V_MIN := 6.0
const V_MAX := 33.0
const INIT_LOOK_M := 60.0         # the first corner of the drift section: its slowest planned speed ...
const INIT_HOLD_M := 25.0         # ... caps the speed from the initiation point for this far
const INIT_MARGIN := 1.10
const DRIFT_CAP_MS := 1.0          # in a slide: the Academy rule (gas cap 1 m/s over, brake 3 m/s over)
const DRIFT_BRAKE_MS := 3.0

var v_plan := PackedFloat32Array()
var speed_scale := PackedFloat32Array()     # learned per path point (1 = the corner speed of the map)

func set_speed_scale(sc: PackedFloat32Array) -> void:
    speed_scale = sc

## The drift section in path points: before it the car drives on grip to the initiation point (an approach is
## not a drift), from it to the end the run is one continuous drift with transitions (a qualifying run).
var drift_k0 := 0
var k_init := 0                    # where the drift is initiated (>= drift_k0, set in set_path)
var drift_k1 := 1 << 30
const TURN_R_M := 150.0            # tighter than this = a turn the slide follows; wider = a straight
const STRAIGHT_SHARE := 0.6        # share of the angle target held between turns inside the drift section
const FEINT_MIN_M := 12.0
const GRIP_MIN_M := 20.0
const ENTRY_OVER_MS := 2.0
const REENTRY_LEAD_M := 10.0
const GRIP_BETA_DEG := 10.0        # pure-pursuit steering on grip only once the slide is this small

## Drift direction per path point from the briefing (nti_ref_plan.direction): -1 left, +1 right, 0 grip.
var dir_sigma := PackedFloat32Array()
var dir_oz := PackedByteArray()
func set_direction(sig: PackedFloat32Array, oz: PackedByteArray) -> void:
    dir_sigma = sig
    dir_oz = oz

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
    # the initiation point: the first point of the drift section where the line really bends the drift's way
    # (an inner target at the edge is passed on grip; a left drift cannot follow a line that bends right)
    k_init = drift_k0
    if not dir_sigma.is_empty():
        while k_init < mini(n - 1, drift_k1) and not (k_init < dir_sigma.size() and curv[k_init] * dir_sigma[k_init] > 1.0 / TURN_R_M):
            k_init += 1
    # drift direction and angle share: grip before the drift section; inside it every point drifts - in a turn
    # toward the turn, between turns the first half keeps the previous turn's side and the second half swings
    # to the next one (the transition sits in the middle of the straight)
    plan_sigma.resize(n)
    plan_share.resize(n)
    var turn := PackedFloat32Array()
    turn.resize(n)
    for i in range(n):
        turn[i] = signf(curv[i]) if absf(curv[i]) > 1.0 / TURN_R_M else 0.0
    # feints: stretches of FEINT_MIN_M or more where the line turns against the briefing's direction
    var feint := PackedFloat32Array()
    feint.resize(n)
    var i0 := 0
    while i0 < n:
        var opp: bool = i0 < dir_sigma.size() and dir_sigma[i0] != 0.0 and turn[i0] == -dir_sigma[i0]
        if not opp:
            i0 += 1
            continue
        var i1: int = i0
        while i1 + 1 < n and i1 + 1 < dir_sigma.size() and turn[i1 + 1] == turn[i0] and dir_sigma[i1 + 1] == dir_sigma[i0]:
            i1 += 1
        if stations[i1] - stations[i0] >= FEINT_MIN_M:
            for j in range(i0, i1 + 1):
                feint[j] = turn[i0]
        i0 = i1 + 1
    for i in range(n):
        if i < k_init or i > drift_k1:
            plan_sigma[i] = 0.0
            plan_share[i] = 0.0
            continue
        if i < dir_sigma.size() and dir_sigma[i] != 0.0 and feint[i] != 0.0 and not (i < dir_oz.size() and dir_oz[i] == 1):
            # the line bends against the briefing's direction for a while: a feint (drift that way, then back)
            plan_sigma[i] = feint[i]
            plan_share[i] = clampf(absf(curv[i]) * FULL_ANGLE_R_M, STRAIGHT_SHARE, 1.0)
            continue
        if i < dir_sigma.size() and dir_sigma[i] != 0.0:
            # direction from the briefing; angle share: full in an Outer Zone, else how hard the line turns
            # the drift's way (STRAIGHT_SHARE when it does not)
            plan_sigma[i] = dir_sigma[i]
            if i < dir_oz.size() and dir_oz[i] == 1:
                plan_share[i] = 1.0
            elif signf(curv[i]) == dir_sigma[i]:
                plan_share[i] = clampf(absf(curv[i]) * FULL_ANGLE_R_M, STRAIGHT_SHARE, 1.0)
            else:
                plan_share[i] = STRAIGHT_SHARE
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
    # grip stretches: where the line runs straighter than TURN_R_M for GRIP_MIN_M or more outside an Outer Zone,
    # a held slide cannot follow it (the slide's own lateral force bends the car off the line), so the car
    # straightens up there and re-initiates where the line bends again
    var g0 := k_init
    while g0 <= mini(drift_k1, n - 1):
        var straight: bool = turn[g0] == 0.0 and not (g0 < dir_oz.size() and dir_oz[g0] == 1)
        if not straight:
            g0 += 1
            continue
        var g1: int = g0
        while g1 + 1 <= mini(drift_k1, n - 1) and turn[g1 + 1] == 0.0 and not (g1 + 1 < dir_oz.size() and dir_oz[g1 + 1] == 1):
            g1 += 1
        if stations[g1] - stations[g0] >= GRIP_MIN_M:
            for j in range(g0, g1 + 1):
                if stations[g1] - stations[j] >= REENTRY_LEAD_M:     # re-initiate this far before the bend
                    plan_share[j] = 0.0
        g0 = g1 + 1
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
    # initiation and every re-initiation after a grip stretch: the slide starts at about the speed of the corner
    # it is for (not at the approach's grip speed)
    var entries := [k_init]
    for j in range(maxi(k_init + 1, 1), mini(n, drift_k1 + 1)):
        if plan_share[j - 1] == 0.0 and plan_share[j] > 0.0:
            entries.append(j)
    for e in entries:
        if e <= 0 or e >= n:
            continue
        var v_first := V_MAX
        var j2: int = e
        while j2 < n and stations[j2] - stations[e] < INIT_LOOK_M:
            v_first = minf(v_first, v_plan[j2])
            j2 += 1
        var k: int = e
        while k < n and stations[k] - stations[e] < INIT_HOLD_M:
            v_plan[k] = minf(v_plan[k], v_first * INIT_MARGIN)
            k += 1
    for i in range(n - 2, -1, -1):
        var ds: float = stations[i + 1] - stations[i]
        var dec: float = DRIFT_DECEL if plan_share[i] > 0.0 else BRAKE_DECEL     # a slide slows less than grip braking
        v_plan[i] = minf(v_plan[i], sqrt(v_plan[i + 1] * v_plan[i + 1] + 2.0 * dec * ds))
    for i in range(1, n):
        var ds2: float = stations[i] - stations[i - 1]
        v_plan[i] = minf(v_plan[i], sqrt(v_plan[i - 1] * v_plan[i - 1] + 2.0 * ACCEL * ds2))

func _point_ahead(dist: float) -> Vector2:
    var j: int = idx
    var n: int = path.size()
    while j < n - 1 and stations[j] - s < dist:
        j += 1
    return path[j]

func update(model, dt: float) -> Dictionary:
    var u: Dictionary = super.update(model, dt)
    # replace the base speed rule (curvature a few metres ahead) with the plan
    var v: float = model.speed_mps()
    var target: float = v_plan[idx] if idx < v_plan.size() else V_MAX
    var over: float = v - target
    var gas: float = float(u.gas)
    var brake: float = 0.0
    if bool(last.get("entry", false)):
        # the initiation pull is the Academy's (handbrake + full lock + full gas: a power-over), with half gas
        # when the car is already well over the plan
        if over > ENTRY_OVER_MS:
            u.gas = 0.5
        last["v_plan"] = target
        return u
    # grip steering (pure pursuit) on the approach, on grip stretches, and wherever the car is not sliding yet
    # (the drift course loop is tuned for a car that slides)
    var grip: bool = idx < k_init or absf(model.drift_angle) < GRIP_BETA_DEG
    if grip:
        # approach on grip: the gas follows the speed plan, no slide wanted, and the steer is a pure pursuit
        # of the line (the drift course loop is tuned for a sliding car)
        gas = clampf(0.5 + 0.35 * (target - v), 0.0, 1.0)
        u.handbrake = 0.0
        var ld: float = clampf(0.55 * v, 6.0, 18.0)
        var to: Vector2 = _point_ahead(ld) - model.position
        var fwd := Vector2(sin(model.heading), -cos(model.heading))
        var alpha: float = atan2(fwd.cross(to), fwd.dot(to))
        var delta: float = atan(2.0 * float(model.wheelbase) * sin(alpha) / maxf(to.length(), 1.0))
        u.steer = clampf(delta / maxf(model._max_steer_for_speed(v), 0.05), -1.0, 1.0)
    # on the approach the plan is the speed; inside the drift the gas holds the ANGLE (a slide scrubs speed), so
    # the plan only caps it with a margin and brakes for a tighter corner ahead
    var in_drift: bool = idx >= k_init and idx <= drift_k1 and not grip
    if in_drift:
        # the Academy's own speed rule (its calibrated kv / kbrake), against the plan instead of the radius ahead
        if over > DRIFT_CAP_MS:
            gas = minf(gas, maxf(0.0, 1.0 - float(gains["kv"]) * (over - DRIFT_CAP_MS)))
        if over > DRIFT_BRAKE_MS:
            brake = clampf(float(gains["kbrake"]) * (over - DRIFT_BRAKE_MS), 0.0, 1.0)
            gas = 0.0
    else:
        if over > 0.3:
            gas = minf(gas, maxf(0.0, 1.0 - 0.5 * (over - 0.3)))
        if over > 0.8:
            brake = clampf(0.30 * (over - 0.8), 0.0, 0.8)     # 17 m/s2 x brake: 1 m/s over -> ~5 m/s2
            gas = 0.0
    if not bool(last.get("guard", false)) and over < -1.0 and absf(float(last.get("b_target", 0.0))) < 4.0:
        gas = maxf(gas, clampf(-over * 0.25, 0.0, 1.0))      # straight and slow: speed up to the plan
    u.gas = gas
    u.brake = brake
    last["v_plan"] = target
    return u
