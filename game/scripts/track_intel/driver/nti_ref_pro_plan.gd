extends "res://scripts/labs/pro_driver/pro_planner.gd"
## #161 Phase D (REF LAB 1.6) · the #157 Pro Driver's course plan, aimed at the OFFICIAL briefing.
## The #157 planner builds the corridor from the walls and the car's footprint at the planned angle, optimises a
## line inside it and plans the drift angle and speed from the car's own identified drift envelope. It aims the
## line at its own outside-inside-outside guess per corner. Here the aim (target_n) is the briefing's ZONE LINE
## instead (nti_ref_plan.gd: where the car centre must be for the briefing's anchor to meet each official target,
## plus what practice learned), and in the Outer Zone windows the drift is the briefing's direction at the
## profile angle. Everything else (corridor, optimiser, speed, the MPC controller that tracks it) is #157's, unchanged.

const RPLAN = preload("res://scripts/track_intel/driver/nti_ref_plan.gd")
const DACC = preload("res://scripts/track_intel/driver/nti_drift_accel.gd")

var ref_layout
var ref_plan: Dictionary = {}
var ref_dir: Dictionary = {}      # nti_ref_plan.direction() over the plan's stations

func use_reference(layout, plan_dict: Dictionary) -> void:
    ref_layout = layout
    ref_plan = plan_dict

## The plan's station index nearest a route station (or -1 outside the plan).
func _ref_k(k: int) -> int:
    var kk := int(round((route.s_of(k) - float(ref_plan["from_s"])) / float(ref_plan["step_m"])))
    return kk if kk >= 0 and kk < (ref_plan["offsets"] as PackedFloat32Array).size() else -1

func _target_line() -> void:
    super._target_line()
    if ref_layout == null or ref_plan.is_empty():
        return
    var n := route.n
    if target_n.size() != n:
        target_n.resize(n)
    for k in n:
        var kk := _ref_k(k)
        if kk < 0:
            continue
        var s := route.s_of(k)
        var wp: Vector2 = ref_layout.point_at(s, RPLAN.lateral(ref_plan, ref_layout, kk))
        target_n[k] = clampf((wp - route.point(k)).dot(route.right(k)), lo[k], hi[k])

func _drift_reference() -> void:
    super._drift_reference()
    if ref_layout == null or ref_plan.is_empty() or not bool(profile.drift):
        return
    if ref_dir.is_empty():
        ref_dir = RPLAN.direction(ref_plan, ref_layout, float(ref_layout.scoring_s), float(ref_layout.finish_s))
    var sig: PackedFloat32Array = ref_dir["sigma"]
    var oz: PackedByteArray = ref_dir["oz"]
    var hold := float(profile.beta_base)
    for k in route.n:
        var kk := _ref_k(k)
        if kk < 0 or sig[kk] == 0.0:
            continue
        # model sign: drift_angle > 0 in a LEFT drift (briefing direction -1)
        var want := -sig[kk]
        if oz[kk] == 1:
            beta_ref[k] = want * maxf(absf(beta_ref[k]), hold)
            zone[k] = ZONE_DRIFT
        elif zone[k] == ZONE_DRIFT and beta_ref[k] != 0.0 and signf(beta_ref[k]) != want:
            beta_ref[k] = want * absf(beta_ref[k])
    # amendment 1: a direction change is one linear crossover of the angle through zero over +-trans_len_m
    # around the switch station (the plan's transitions), instead of a sign flip at one station
    var tl := float(ref_plan.get("trans_len_m", 0.0))
    if tl <= 0.0:
        return
    for t in ref_dir["transitions"]:
        var ts: float = float(t[0])
        var want_new: float = -float(t[1])
        for k in route.n:
            var s := route.s_of(k)
            if absf(s - ts) >= tl or _ref_k(k) < 0:
                continue
            var mag := maxf(absf(beta_ref[k]), hold)
            beta_ref[k] = want_new * mag * clampf((s - ts) / tl, -1.0, 1.0)
            zone[k] = ZONE_TRANSITION
    # amendment 2 (V3, θ trans_hold_m): a linked change of direction keeps the slide - the old direction's hold angle
    # up to the crossover and the new direction's right after it, for trans_hold_m on each side, instead of a grip
    # gap where the car would straighten and re-initiate (never over another crossover; 0 = #157 / amendment 1)
    var th := float(ref_plan.get("trans_hold_m", 0.0))
    if th <= 0.0:
        return
    for t in ref_dir["transitions"]:
        var ts2: float = float(t[0])
        var want2: float = -float(t[1])
        for k in route.n:
            var d := route.s_of(k) - ts2
            if absf(d) < tl or absf(d) > tl + th or _ref_k(k) < 0 or zone[k] == ZONE_TRANSITION:
                continue
            var sg := want2 if d > 0.0 else -want2
            if signf(beta_ref[k]) == sg and absf(beta_ref[k]) >= hold:
                continue
            beta_ref[k] = sg * hold
            zone[k] = ZONE_DRIFT

## amendment 1a: the skill table's bin of every route station (road shape around it, see nti_driver_theta.gd)
var _bins := PackedInt32Array()

func _ensure_dir() -> void:
    if ref_dir.is_empty() and ref_layout != null and not ref_plan.is_empty():
        ref_dir = RPLAN.direction(ref_plan, ref_layout, float(ref_layout.scoring_s), float(ref_layout.finish_s))

func _skill_bins() -> PackedInt32Array:
    if _bins.size() == route.n:
        return _bins
    _ensure_dir()
    var th = load("res://scripts/track_intel/driver/nti_driver_theta.gd")
    _bins.resize(route.n)
    for k in route.n:
        _bins[k] = th.feature_bin(ref_layout, route.s_of(k), ref_dir.get("transitions", []))
    return _bins

## amendment 1b: the skill table's bias moves the drift line INSIDE by what the car was learned to run wide in
## each road-shape bin (outside = the side the tail points to: model angle > 0 = left drift = outside right).
func _optimise_line(iterations: int) -> void:
    super._optimise_line(iterations)
    if ref_layout == null or not ref_plan.has("skill_bias"):
        return
    var bs: Array = ref_plan["skill_bias"]
    var bins := _skill_bins()
    for k in route.n:
        if absf(beta_ref[k]) < 8.0:
            continue
        line_n[k] = clampf(line_n[k] - signf(beta_ref[k]) * float(bs[bins[k]]), lo[k], hi[k])

## amendment 1a: the skill table's extra wall margin narrows the planned corridor in its bins.
func _corridor(beta_abs: PackedFloat32Array) -> void:
    super._corridor(beta_abs)
    if ref_layout == null or not ref_plan.has("skill_margin"):
        return
    var mg: Array = ref_plan["skill_margin"]
    var bins := _skill_bins()
    for k in route.n:
        var m: float = float(mg[bins[k]])
        if m <= 0.0:
            continue
        var lw := -lo[k] - m
        var rw := hi[k] - m
        if lw + rw < 0.2:
            var mid := (rw - lw) * 0.5
            lw = 0.1 - mid
            rw = 0.1 + mid
        lo[k] = -lw
        hi[k] = rw

## amendment 1 (throttle management): the planned speed through a direction change is scaled by trans_speed
## over the crossover (plus the lead); amendment 1a: then by the skill table's speed factor of each station's
## bin; then made reachable again with the car's braking and drive; amendment 1d: in drift and transition
## stations the drive term blends (θ drift_acc_id, 0..1) from #157's 0.6 x drive to the car's own identified
## in-drift acceleration, and the planned angle is capped at the angle the car can hold without losing speed
## (nti_drift_accel.gd).
func _speed_profile() -> void:
    super._speed_profile()
    var f := float(ref_plan.get("trans_speed", 1.0)) if not ref_plan.is_empty() else 1.0
    var has_skill := ref_plan.has("skill_speed")
    var ida := clampf(float(ref_plan.get("drift_acc_id", 0.0)), 0.0, 1.0) if not ref_plan.is_empty() else 0.0
    if (f == 1.0 or ref_dir.is_empty()) and not has_skill and ida <= 0.0:
        return
    var w := float(ref_plan.get("trans_len_m", 6.0)) + float(ref_plan.get("trans_lead_m", 0.0))
    var n := route.n
    if f != 1.0 and not ref_dir.is_empty():
        for t in ref_dir["transitions"]:
            for k in n:
                if absf(route.s_of(k) - float(t[0])) <= w:
                    v_ref[k] *= f
    if has_skill:
        var sp: Array = ref_plan["skill_speed"]
        var bins := _skill_bins()
        for k in n:
            v_ref[k] *= float(sp[bins[k]])
    if ida > 0.0:
        # amendment 1d: no planned drift angle above what this car can hold without losing speed at the
        # planned speed (nti_drift_accel.sustain_beta, never below 25 deg), blended by drift_acc_id; the
        # corner speed of a capped station follows the lower angle's lateral grip.
        for k in n:
            if not (zone[k] in [ZONE_DRIFT, ZONE_TRANSITION]) or absf(beta_ref[k]) <= 25.0:
                continue
            var b0 := maxf(25.0, DACC.sustain_beta(str(caps.variant), v_ref[k]))
            if absf(beta_ref[k]) > b0:
                var nb := lerpf(absf(beta_ref[k]), b0, ida)
                beta_ref[k] = signf(beta_ref[k]) * nb
                var kap := maxf(absf(line_kappa[k]), 1e-4)
                v_ref[k] = minf(v_ref[k], sqrt(a_at(caps, nb) * float(profile.a_lat_scale) / kap))
    var ds := route.step_m()
    var brake := float(caps.brake) * float(profile.a_brake_scale)
    for i in range(n - 2, -1, -1):
        v_ref[i] = minf(v_ref[i], sqrt(v_ref[i + 1] * v_ref[i + 1] + 2.0 * brake * ds))
    for i in range(1, n):
        var acc := maxf(0.5, (float(caps.drive) * float(profile.a_drive_scale) - float(caps.rolling) - drag_at(caps, v_ref[i - 1])) * 0.9)
        if zone[i] in [ZONE_DRIFT, ZONE_TRANSITION]:
            acc *= 0.6
            # amendment 1d: blend towards the car's own identified in-drift acceleration (never above the
            # generic assumption), so the plan asks only for speeds this car can carry in a slide.
            if ida > 0.0 and absf(beta_ref[i]) >= 8.0:
                acc = lerpf(acc, minf(acc, DACC.accel(str(caps.variant), beta_ref[i], v_ref[i - 1])), ida)
        v_ref[i] = minf(v_ref[i], sqrt(v_ref[i - 1] * v_ref[i - 1] + 2.0 * acc * ds))
