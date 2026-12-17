extends "res://scripts/labs/pro_driver/pro_session.gd"
## #161 Phase D (REF LAB 1.6) · the #157 Pro Driver session on a reference track with the briefing-aimed plan
## (nti_ref_pro_plan.gd). The session, input path (InputMap actions only), isolation, safety layer and the MPC
## controller are #157's; only the plan it tracks and a few profile numbers (passed in, reported) differ.

const REF_PRO_PLAN = preload("res://scripts/track_intel/driver/nti_ref_pro_plan.gd")
## amendment 2 (V3): the #157 policy with θ's style numbers (neutral = #157 exactly)
const STYLE_CTRL = preload("res://scripts/track_intel/driver/nti_style_controller.gd")

var profile_overrides := {}

func attach_reference(race_node: Node, profile_id: String, seed_v: int, strat: String, layout, plan_dict: Dictionary,
        overrides: Dictionary = {}) -> void:
    attach(race_node, profile_id, seed_v, strat)
    profile_overrides = overrides.duplicate()
    for key in overrides:
        profile[key] = overrides[key]
    var p = REF_PRO_PLAN.new()
    p.use_reference(layout, plan_dict)
    plan = p.build(route, variant, profile)
    ctrl = STYLE_CTRL.new()
    ctrl.setup(route, plan, variant, profile, seed_value, strategy, race.model)
    if overrides.has("horizon_s"):
        # amendment 1c: the prediction length is a learned general number (the #157 default is 36 x 1/30 s)
        ctrl.horizon = clampi(int(round(float(overrides["horizon_s"]) / ctrl.dt_pred)), 12, 96)
    ctrl.reset_hint(race.model)

## REF LAB 1.7 AI DRIVER: screen touches (camera / pause buttons, the telemetry panel) are not a takeover there;
## the LAB has its own TAKE OVER button, and keyboard / gamepad input still hands the car back (#157 rule).
var touch_takeover := true

func _input(event: InputEvent) -> void:
    if not touch_takeover and (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton):
        return
    super._input(event)
