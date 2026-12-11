extends RefCounted
class_name NitroProController
## NITRO PRO DRIVER LAB (#157): the ONE shared driver. It only ever outputs the four real
## driving inputs (steer -1..1, gas 0..1, brake 0..1, handbrake 0..1); the race applies them
## through its normal InputMap path and the unchanged NitroDriveModel / wall contact code.
##
## One closed-loop driving policy (grip: pure pursuit on the planned line + speed control;
## drift: initiation by DRIFT (handbrake) or power-over, angle hold by steering/throttle, path
## correction, transitions) is shared by both strategies:
##  "feedback" - lightweight baseline: the policy with its default parameters, no prediction.
##  "mpc"      - anticipatory policy search: every few ticks a set of parameter variants of the
##               SAME policy (line offset, speed scale, angle offset, steering/throttle bias,
##               initiation style) is rolled out closed-loop for 1.2 s on a PRIVATE copy of the
##               car's own drive model, scored against the plan and the boundaries, and the best
##               variant drives until the next decision. The copy never touches the real car: it
##               is the driver's mental model, not an assist force.
## Shared safety layer: a spin, a stall or reverse travel switches to RECOVERY (countersteer,
## lift, reverse out if stuck). Every recovery is logged; a recovered run is never a showcase.

const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const P = preload("pro_profiles.gd")
const VERSION := "pd-controller-1.1"

var route: NitroProRoute
var plan: NitroProPlan
var profile: Dictionary
var caps: Dictionary
var strategy := "mpc"
var sim: NitroDriveModel
var hint := 0
var s_now := 0.0
var n_now := 0.0
var started := false
var tick_count := 0
var replan_every := 6
## Prediction: 1.2 s at 1/30 s steps (the drive model integrates the same to ~0.15 m over 1.3 s
## at 1/30 s as at the race's 1/240 s substeps - measured, see docs/dev/pro_driver/ARCHITECTURE.md).
var horizon := 36
var dt_pred := 1.0 / 30.0
var _force_replan := true
var _th := PackedFloat32Array()
## Policy parameters: [offset (grip: line offset m; drift: speed offset m/s), v_scale,
## beta_off_deg, steer_bias, gas_bias, init_power(0/1)]
const P_NOMINAL := [0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var params: PackedFloat32Array = PackedFloat32Array(P_NOMINAL)
var out_steer := 0.0
var out_gas := 0.0
var out_brake := 0.0
var out_hand := 0.0
var rng := RandomNumberGenerator.new()
var noise_amp := 0.0
var _ns := 0.0
var _ng := 0.0
var launch_delay := 0.0
var state := "launch"          # launch | drive | recover | done
var recover_reason := ""
var recoveries: Array[Dictionary] = []
var _recover_clock := 0.0
var _stall_clock := 0.0
var _reversing := false
var stats := {"replans": 0, "plan_us_total": 0, "plan_us_max": 0, "rollouts": 0, "ticks": 0,
    "tick_us_total": 0, "tick_us_max": 0}
var _tick_us := PackedInt32Array()
var last_cost := 0.0
## False if the race car runs a model the predictor cannot mirror (e.g. REAL POWER drivetrain).
var predictor_exact := true

func setup(r: NitroProRoute, p: NitroProPlan, variant: String, prof: Dictionary, seed_value: int, strat := "mpc",
        source: NitroDriveModel = null) -> void:
    route = r
    plan = p
    profile = prof
    caps = p.caps
    strategy = strat
    sim = NitroDriveModel.new()
    CARS.configure_model(sim, variant)
    if source != null:
        # The driver's mental model uses the race car's own numbers (read, never written).
        for k in NitroDriveModel.TUNABLE:
            sim.set(k, source.get(k))
        predictor_exact = source.real == null and source.get_script() == sim.get_script()
    _th.resize(r.n)
    for k in r.n:
        _th[k] = atan2(r.tx[k], -r.ty[k])
    rng.seed = seed_value
    # Seeded, documented imperfection: launch reaction and small hand noise (not physics).
    launch_delay = 0.0 if seed_value == 0 else rng.randf_range(0.05, 0.35)
    noise_amp = 0.0 if seed_value == 0 else 0.018

func reset_hint(model: NitroDriveModel) -> void:
    var loc := route.locate_global(model.position)
    hint = int(loc.x)
    s_now = loc.z
    n_now = loc.w

## One 120 Hz tick: returns Vector4(steer, gas, brake, handbrake) for the real input actions.
func tick(model: NitroDriveModel, dt: float, clock: float) -> Vector4:
    var t0 := Time.get_ticks_usec()
    tick_count += 1
    var loc := route.locate(model.position, hint, 24)
    if absf(loc.w) > 60.0:
        loc = route.locate_global(model.position)
    hint = int(loc.x)
    s_now = loc.z
    n_now = loc.w
    var u := Vector4.ZERO
    if state == "launch":
        if clock >= launch_delay:
            state = "drive"
        else:
            u = Vector4(0, 0, 0, 0)
    if state == "drive" and _needs_recovery(model, dt):
        state = "recover"
        _recover_clock = 0.0
        recoveries.append({"t": snappedf(clock, 0.01), "s": snappedf(s_now, 0.1), "reason": recover_reason,
            "speed_kmh": snappedf(model.speed_kmh(), 0.1), "drift_deg": snappedf(model.drift_angle, 0.1)})
    if state == "recover":
        u = _recover(model, dt)
    elif state == "drive":
        if strategy == "mpc":
            if tick_count % replan_every == 0 or _force_replan:
                _replan(model)
            u = _execute(model, dt)
        else:
            u = _slew(_feedback(model), dt)
    # Seeded hand noise (Ornstein-Uhlenbeck), applied to the command like a human tremor.
    if noise_amp > 0.0 and state == "drive":
        _ns += (-_ns * 3.0) * dt + noise_amp * sqrt(dt) * rng.randfn() * 6.0
        _ng += (-_ng * 3.0) * dt + noise_amp * sqrt(dt) * rng.randfn() * 8.0
        u.x = clampf(u.x + _ns, -1.0, 1.0)
        u.y = clampf(u.y + _ng * (1.0 if u.y > 0.05 else 0.0), 0.0, 1.0)
    var used := Time.get_ticks_usec() - t0
    stats.ticks += 1
    stats.tick_us_total += used
    stats.tick_us_max = maxi(int(stats.tick_us_max), used)
    _tick_us.append(used)
    return u

func tick_p95_us() -> float:
    if _tick_us.is_empty():
        return 0.0
    var sorted := _tick_us.duplicate()
    sorted.sort()
    return float(sorted[mini(sorted.size() - 1, int(floor(sorted.size() * 0.95)))])

# ------------------------------------------------------------------ safety / recovery

var _blocked := 0.0
var _rev_hold := 0.0

func _needs_recovery(model: NitroDriveModel, dt: float) -> bool:
    var fwd := model.signed_forward_speed_mps()
    if model.speed_mps() < 1.0:
        _stall_clock += dt
    else:
        _stall_clock = 0.0
    if absf(model.drift_angle) > float(profile.beta_abort):
        recover_reason = "spin_angle"
        return true
    if fwd < -0.5:
        recover_reason = "reverse_travel"
        return true
    if _stall_clock > 1.6 and started:
        recover_reason = "stalled"
        return true
    if not started and _stall_clock > 4.0:
        recover_reason = "no_launch"
        return true
    started = started or model.speed_mps() > 3.0
    return false

func _recover(model: NitroDriveModel, dt: float) -> Vector4:
    _recover_clock += dt
    var v := model.velocity
    var f := model.forward()
    var steer := 0.0
    var gas := 0.0
    var brake := 0.0
    var fwd := model.signed_forward_speed_mps()
    # Where to go: a point on the planned line 8 m ahead.
    var aim := plan.line_point(hint + int(round(8.0 / route.step_m())))
    var to := aim - model.position
    var err := atan2(f.x * to.y - f.y * to.x, f.dot(to))
    if absf(model.drift_angle) > 15.0 and model.speed_mps() > 3.0 and fwd > 0.0:
        # Sliding: countersteer toward the direction of travel and lift (the model's own recovery).
        var travel := atan2(v.dot(model.right()), maxf(v.dot(f), 0.5))
        steer = clampf(travel / deg_to_rad(30.0), -1.0, 1.0)
        brake = 0.15 if absf(model.drift_angle) > 50.0 else 0.0
    else:
        # Not sliding: point the car at the line. Reverse out when facing away or nose to a wall.
        var nose_room := _nose_room(model)
        _rev_hold = maxf(0.0, _rev_hold - dt)
        if _rev_hold > 0.0 or _reversing or absf(err) > deg_to_rad(100.0) or nose_room < 1.2:
            _reversing = _reversing and _recover_clock < 4.0 and fwd > -4.0 and (absf(err) > deg_to_rad(60.0) or nose_room < 2.0)
            _reversing = _reversing or _rev_hold > 0.0 or (absf(err) > deg_to_rad(100.0) or nose_room < 1.2)
            _blocked = 0.0
            if fwd > 0.45:
                brake = 0.8      # stop first, then BRAKE selects reverse (real control)
            else:
                brake = 0.45
            steer = clampf(-signf(err) * 1.0, -1.0, 1.0)
        else:
            gas = 0.5 if model.speed_mps() < 6.0 else 0.2
            steer = clampf(err * 2.2, -1.0, 1.0)
            # Throttle on and not moving: the nose is against something the route frame does not
            # describe (a container, a cone, a deck edge). Back out for a moment.
            _blocked = _blocked + dt if fwd < 0.3 else 0.0
            if _blocked > 0.8:
                _rev_hold = 1.6
                _blocked = 0.0
    if (absf(model.drift_angle) < 12.0 and fwd > 3.0 and absf(err) < deg_to_rad(30.0) and _recover_clock > 0.3) \
            or (_recover_clock > 8.0 and _rev_hold <= 0.0):
        state = "drive"
        _reversing = false
        _stall_clock = 0.0
        _force_replan = true
    return _slew(Vector4(steer, gas, brake, 0.0), dt)

## Free distance ahead of the nose toward the nearest boundary (route frame, conservative).
func _nose_room(model: NitroDriveModel) -> float:
    var f := model.forward()
    var rt := route.right(hint)
    var lat := f.dot(rt)
    var nose := model.position + f * float(caps.half_length)
    var loc := route.locate(nose, hint, 6)
    var w := route.walls_at(int(loc.x), loc.y)
    var room := (w.y - loc.w) if lat > 0.0 else (w.x + loc.w)
    return room / maxf(absf(lat), 0.15) - float(caps.half_width)

# ------------------------------------------------------------------ input shaping

func _slew(u: Vector4, dt: float) -> Vector4:
    out_steer = move_toward(out_steer, u.x, float(profile.steer_rate) * dt)
    out_gas = move_toward(out_gas, u.y, float(profile.gas_rate) * dt)
    out_brake = move_toward(out_brake, u.z, 8.0 * dt)
    out_hand = u.w
    return Vector4(out_steer, out_gas, out_brake, out_hand)

# ------------------------------------------------------------------ the shared policy

## Steering lock at a speed (same law as NitroDriveModel, from the car's identified numbers).
func _lock(v: float) -> float:
    if v < 20.0:
        return deg_to_rad(lerpf(float(caps.lock_rest), float(caps.lock_mid), clampf(v / 20.0, 0.0, 1.0)))
    return deg_to_rad(lerpf(float(caps.lock_mid), float(caps.lock_high), clampf((v - 20.0) / 25.0, 0.0, 1.0)))

## The driving policy. m: the car (real or predicted), j/t: its station, prm: parameters.
## Returns raw targets (before the hand-speed limits).
func policy(m: NitroDriveModel, j: int, prm: PackedFloat32Array) -> Vector4:
    var ds := route.step_m()
    var v := m.speed_mps()
    var vel := m.velocity
    var f := m.forward()
    var k_ref := route._idx(j + int(round(maxf(v, 3.0) * 0.25 / ds)))
    var zone := plan.zone[k_ref]
    var br := plan.beta_ref[k_ref]
    var vr := plan.v_ref[k_ref] * prm[1]
    # Pure pursuit on the planned line (+ offset), measured from the TRAVEL direction when moving
    # (in a slide the nose points elsewhere).
    var look := clampf(4.0 + 0.45 * v, 6.0, 28.0)
    var kt := j + int(round(look / ds))
    var ti := route._idx(kt)
    var target := plan.line_point(kt) + Vector2(-route.ty[ti], route.tx[ti]) * prm[0]
    var to := target - m.position
    var dir_v := vel / v if v > 3.0 else f
    var alpha := atan2(dir_v.x * to.y - dir_v.y * to.x, dir_v.dot(to))
    var kappa := 2.0 * sin(alpha) / maxf(to.length(), 1.0)
    var steer := 0.0
    var gas := 0.0
    var brake := 0.0
    var hand := 0.0
    var drift_zone := (zone == NitroProPlan.ZONE_DRIFT or zone == NitroProPlan.ZONE_TRANSITION) and absf(br) > 8.0
    if drift_zone:
        # A linked change of direction is begun early: a slide keeps turning for about half a
        # second after the driver acts, so the swing starts before the plan's sign change.
        var k_fl := route._idx(j + int(round(maxf(v, 3.0) * 0.6 / ds)))
        var br_fl := plan.beta_ref[k_fl]
        if absf(br_fl) > 8.0 and signf(br_fl) != signf(br):
            br = br_fl
    if prm[6] > 0.5:
        drift_zone = false     # release: straighten and take the rest of this bend with grip
    var a := 0.0
    var dirn := 0.0
    if drift_zone:
        dirn = -signf(br)                 # +1: right-hand drift (model angle < 0)
        a = -m.drift_angle * dirn          # angle in the wanted direction (deg)
    # Drift only when fast enough to hold the corner: in this model an established slide runs at
    # a near-constant lateral acceleration, so the drift radius is set by speed (R = v^2 / a).
    var v_init := maxf(float(profile.min_drift_kmh) / 3.6, 0.88 * plan.v_ref[k_ref])
    # An established slide is held only while it still has the speed to follow the bend; a slow
    # slide (radius v^2/a smaller than the road) or one travelling across the road is released.
    var hold_ok := a > 8.0 and v > maxf(float(profile.min_drift_kmh) / 3.6, 0.78 * plan.v_ref[k_ref])
    if hold_ok and v > 3.0:
        var tj := route._idx(j)
        var cross := absf(dir_v.x * route.ty[tj] - dir_v.y * route.tx[tj])
        hold_ok = cross < 0.8 or dir_v.dot(Vector2(route.tx[tj], route.ty[tj])) > 0.6
    if drift_zone and (v > v_init or hold_ok):
        var want := absf(br) + prm[2]
        if a < 0.4 * want and a > -8.0:
            # Initiation: DRIFT (handbrake) flick into the corner, or power-over for strong cars.
            steer = dirn * 0.9
            if prm[5] > 0.5:
                gas = 1.0
            else:
                hand = 1.0 if a < 0.25 * want else 0.0
                gas = 0.0 if hand > 0.0 else 0.85
        elif a <= -8.0:
            # Linked transition: swing the car to the other side (feint), light throttle.
            steer = dirn * 1.0
            gas = 0.35
        else:
            # Hold. Path by speed: the curvature the line needs (pursuit arc from the travel
            # direction) and the lateral acceleration the car is producing give the speed that
            # puts the slide on the line; throttle (and a touch of brake) chase it. Angle trim by
            # steering into the turn / countersteer.
            var a_lat := clampf(absf(m.yaw_rate) * v, 0.6 * float(caps.a_drift), 1.7 * float(caps.a_drift))
            var need := kappa * dirn
            var v_des := sqrt(a_lat / need) if need > 0.004 else v + 4.0
            v_des = clampf(v_des, 0.6 * vr, 1.25 * vr)
            # Path by angle: the slide's lateral acceleration grows with the angle (identified
            # a(beta)), so a car turning tighter than the line sheds angle and one running wide
            # adds it. Bounded so the drift stays a drift.
            var a_need := v * v * need
            var slope := maxf(float(caps.get("a_beta_c1", 0.1)), 0.08)
            var d_beta := clampf((a_need - a_lat) / slope, -14.0, 8.0) * 0.5
            # Speed is the slide's future radius: a car below the planned drift speed would
            # tighten into the inside of the bend, so it sheds angle (less drag, less lateral
            # pull) to carry speed, and never adds angle while it is slow. 1.1: gentler shedding
            # (0.5 deg per km/h, at most 8 deg; was 0.8 / 14) - measured, see TUNING.md.
            var deficit := maxf(0.0, plan.v_ref[k_ref] - v) * 3.6
            if d_beta > 0.0 and v < 0.95 * plan.v_ref[k_ref]:
                d_beta = 0.0
            want = clampf(want + d_beta - minf(8.0, 0.5 * deficit), maxf(12.0, want - 16.0), want + 8.0)
            var e := (want - a) / 10.0
            # Angle trim: into the turn adds angle, countersteer (measured: the fastest way to
            # take angle out in this model) removes it. Monotonic in the angle error.
            steer = clampf(dirn * (0.45 + prm[3] + 0.35 * e), -1.0, 1.0)
            gas = clampf(0.78 + prm[4] + 0.2 * (v_des - v), 0.56, 1.0)
            if e < 0.0:
                # Angle has priority over speed: more throttle would only add angle (power
                # oversteer) and scrub speed on a weak car.
                gas = minf(gas, clampf(0.9 + 0.3 * e + prm[4], 0.56, 1.0))
            if v > v_des + 1.5:
                brake = clampf(0.12 * (v - v_des - 1.5), 0.0, 0.45)
            if e < -1.5:
                gas = 0.45      # far over the angle: lift (the slide decays)
    else:
        # Grip (or too slow to drift): wheel angle from the pursuit curvature, speed control.
        var delta := atan(kappa * float(caps.wheelbase))
        steer = clampf(delta / _lock(v), -1.0, 1.0)
        var ev := vr - v
        if ev > -0.5:
            gas = clampf(0.35 + 0.3 * ev, 0.0, 1.0)
        elif ev < -1.2:
            brake = clampf(-0.25 * (ev + 1.2), 0.0, 1.0)
        var slip := absf(m.drift_angle)
        if slip > 12.0:
            # Leaving a drift: never steer further into the rotation (the wheel near centre lets
            # the model's hands-off alignment straighten the car); countersteer is free. Part
            # throttle below the slide-refresh level so the rear grips again.
            var into := steer * -signf(m.drift_angle)
            if into > 0.3:
                steer = 0.3 * signf(steer)
            # Measured: a fast slide only dies with the throttle nearly closed (strong cars do not
            # recover at all above ~0.3); at low speed some drive keeps the car moving.
            gas = lerpf(0.45, 0.05, clampf((v - 14.0) / 16.0, 0.0, 1.0))
            brake = 0.0
        elif slip > 4.0:
            # Traction control: never feed a slide the plan does not want.
            gas = minf(gas, lerpf(0.55, 0.25, clampf((v - 14.0) / 16.0, 0.0, 1.0)))
        if absf(steer) > 0.5:
            gas = minf(gas, 0.75)       # and never a powered entry from the grip law
    return Vector4(steer, gas, brake, hand)

func _feedback(model: NitroDriveModel) -> Vector4:
    return policy(model, hint, PackedFloat32Array(P_NOMINAL))

func _execute(model: NitroDriveModel, dt: float) -> Vector4:
    return _slew(policy(model, hint, params), dt)

# ------------------------------------------------------------------ anticipatory policy search

func _copy_state(model: NitroDriveModel) -> void:
    sim.position = model.position
    sim.velocity = model.velocity
    sim.heading = model.heading
    sim.yaw_rate = model.yaw_rate
    sim.rear_traction = model.rear_traction
    sim.slide_hold = model.slide_hold
    sim.drift_angle = model.drift_angle
    sim.steering_angle = model.steering_angle
    sim.handbrake_previously_held = model.handbrake_previously_held
    sim.handbrake_flick_window = model.handbrake_flick_window
    sim.external_accel = model.external_accel
    sim.entry_grip = model.entry_grip
    sim.drive_grip = model.drive_grip
    sim.set("_reverse_drive_engaged", model.get("_reverse_drive_engaged"))

## Parameter variants around the current choice (warm start) and the nominal policy.
func _candidates() -> Array[PackedFloat32Array]:
    var out: Array[PackedFloat32Array] = []
    var base := params
    out.append(base)
    if base != PackedFloat32Array(P_NOMINAL):
        out.append(PackedFloat32Array(P_NOMINAL))
    var steps := [[0, 1.2], [0, -1.2], [1, 0.08], [1, -0.08], [2, 6.0], [2, -6.0], [3, 0.15], [3, -0.15],
        [4, 0.12], [4, -0.12]]
    for st in steps:
        var c := base.duplicate()
        var i: int = st[0]
        c[i] = c[i] + float(st[1])
        c[0] = clampf(c[0], -3.0, 3.0)
        c[1] = clampf(c[1], 0.75, 1.15)
        c[2] = clampf(c[2], -12.0, 12.0)
        c[3] = clampf(c[3], -0.35, 0.35)
        c[4] = clampf(c[4], -0.3, 0.2)
        out.append(c)
    var pw := base.duplicate()
    pw[5] = 1.0 - pw[5]
    out.append(pw)
    var rel := base.duplicate()
    rel[6] = 1.0 - rel[6]
    out.append(rel)
    # A cautious variant: slower and closer to the plan.
    out.append(PackedFloat32Array([0.0, 0.85, 0.0, 0.0, -0.1, base[5], 0.0]))
    return out

func _replan(model: NitroDriveModel) -> void:
    var t0 := Time.get_ticks_usec()
    var best_cost := INF
    var best: PackedFloat32Array = params
    var options := _candidates()
    for c in options:
        var cost := _rollout(model, c)
        if c == params:
            cost -= 0.3          # hysteresis: keep a working choice unless another is clearly better
        if cost < best_cost:
            best_cost = cost
            best = c
    stats.rollouts += options.size()
    params = best
    last_cost = best_cost
    _force_replan = false
    var used := Time.get_ticks_usec() - t0
    stats.replans += 1
    stats.plan_us_total += used
    stats.plan_us_max = maxi(int(stats.plan_us_max), used)

func _rollout(model: NitroDriveModel, prm: PackedFloat32Array) -> float:
    _copy_state(model)
    var st := out_steer
    var g := out_gas
    var b := out_brake
    var dt := dt_pred
    var sr := float(profile.steer_rate) * dt
    var gr := float(profile.gas_rate) * dt
    var hl := float(caps.half_length)
    var hw := float(caps.half_width)
    var clear_want := float(profile.clearance_m)
    var paint_want := float(profile.paint_margin_m)
    var w_lat := float(profile.w_lat)
    var w_beta := float(profile.w_beta)
    var w_speed := float(profile.w_speed)
    var w_clear := float(profile.w_clear)
    var abort := float(profile.beta_abort)
    var cargo := route.kind == "cargo"
    var closed := route.closed
    var n_last := route.n - 1
    var cx := route.cx
    var cy := route.cy
    var tx := route.tx
    var ty := route.ty
    var wl := route.wl
    var wr := route.wr
    var lnn := plan.line_n
    var bref_a := plan.beta_ref
    var vref_a := plan.v_ref
    var zone_a := plan.zone
    var v0 := model.speed_mps()
    var j := hint
    var adv := 0
    var t_start := _seg_t(model.position, j)
    var t := t_start
    var cost := 0.0
    var nn := 0.0
    for step in horizon:
        var u := policy(sim, j, prm)
        st = move_toward(st, u.x, sr)
        g = move_toward(g, u.y, gr)
        b = move_toward(b, u.z, 8.0 * dt)
        sim.step(dt, st, g, b, u.w)
        var px := sim.position.x
        var py := sim.position.y
        for _w in 4:
            var nb := j + 1
            if nb > n_last:
                if not closed:
                    break
                nb = 0
            var dx := cx[nb] - cx[j]
            var dy := cy[nb] - cy[j]
            t = ((px - cx[j]) * dx + (py - cy[j]) * dy) / maxf(dx * dx + dy * dy, 1e-6)
            if t > 1.0 and (closed or j < n_last - 1):
                j = nb
                adv += 1
            elif t < 0.0 and (closed or j > 0) and adv > -2:
                j = j - 1 if j > 0 else n_last
                adv -= 1
            else:
                break
        var k := j
        nn = (px - cx[k]) * -ty[k] + (py - cy[k]) * tx[k]
        var v := sim.speed_mps()
        var beta := sim.drift_angle * clampf((v - 3.0) / 3.0, 0.0, 1.0)
        var zone := zone_a[k]
        var e_n := nn - lnn[k]
        var c_step := 0.0
        var dz := zone == NitroProPlan.ZONE_DRIFT or zone == NitroProPlan.ZONE_TRANSITION
        var ae := absf(e_n)
        c_step += w_lat * (0.5 if dz else 1.0) * (ae * ae if ae < 1.5 else 1.5 * (2.0 * ae - 1.5))
        if dz:
            var br := bref_a[k]
            var eb := (beta - br) / 10.0
            var over_angle := absf(beta) > absf(br) and (signf(beta) == signf(br) or absf(br) < 3.0)
            var aeb := absf(eb)
            c_step += w_beta * (eb * eb if over_angle or aeb < 1.5 else 1.5 * (2.0 * aeb - 1.5))
        else:
            var over := maxf(0.0, absf(beta) - 7.0) / 10.0
            c_step += 1.6 * over * over
        var margin := absf(beta) - (abort - 15.0)
        if margin > 0.0:
            c_step += 6.0 * (margin / 15.0) * (margin / 15.0)
        var ev := (v - vref_a[k]) / 4.0
        c_step += w_speed * ev * ev * (3.0 if ev > 0.0 else 1.0)
        var rel := angle_difference(_th[k], sim.heading)
        var ext := hl * absf(sin(rel)) + hw * absf(cos(rel))
        var clear := minf(wl[k] + nn - ext, wr[k] - nn - ext)
        if clear < 0.03:
            return cost + 4000.0 + 400.0 * float(horizon - step)
        if clear < clear_want:
            var q := (clear_want - clear) / clear_want
            c_step += w_clear * q * q
        if cargo:
            var pw := minf(route.pl[k] + nn, route.pr[k] - nn)
            if pw < paint_want:
                var q2 := paint_want - pw
                c_step += 30.0 * q2 * q2
            if zone == NitroProPlan.ZONE_JUMP:
                c_step += 25.0 * rel * rel
        if absf(sim.drift_angle) > abort or sim.signed_forward_speed_mps() < -0.3 or (v0 > 4.0 and v < 1.0):
            return cost + 3000.0 + 300.0 * float(horizon - step)
        cost += c_step * dt
    var lat_v := sim.velocity.dot(Vector2(-ty[j], tx[j]))
    var room := (wr[j] - nn) if lat_v > 0.0 else (wl[j] + nn)
    var ttw := room / maxf(absf(lat_v), 0.01)
    if ttw < 0.7:
        cost += w_clear * 0.08 * (0.7 - ttw) / 0.7
    var progress := (float(adv) + t - t_start) * route.step_m()
    cost -= float(profile.w_prog) * 0.35 * progress
    return cost

func _seg_t(p: Vector2, j: int) -> float:
    var b := route._idx(j + 1)
    var dx := route.cx[b] - route.cx[j]
    var dy := route.cy[b] - route.cy[j]
    return ((p.x - route.cx[j]) * dx + (p.y - route.cy[j]) * dy) / maxf(dx * dx + dy * dy, 1e-6)
