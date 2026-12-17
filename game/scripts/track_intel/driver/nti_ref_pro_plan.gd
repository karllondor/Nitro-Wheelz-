extends "res://scripts/labs/pro_driver/pro_planner.gd"
## #161 Phase D (REF LAB 1.6) · the #157 Pro Driver's course plan, aimed at the OFFICIAL briefing.
## The #157 planner builds the corridor from the walls and the car's footprint at the planned angle, optimises a
## line inside it and plans the drift angle and speed from the car's own identified drift envelope. It aims the
## line at its own outside-inside-outside guess per corner. Here the aim (target_n) is the briefing's ZONE LINE
## instead (nti_ref_plan.gd: where the car centre must be for the briefing's anchor to meet each official target,
## plus what practice learned), and in the Outer Zone windows the drift is the briefing's direction at the
## profile angle. Everything else (corridor, optimiser, speed, the MPC controller that tracks it) is #157's, unchanged.

const RPLAN = preload("res://scripts/track_intel/driver/nti_ref_plan.gd")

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
