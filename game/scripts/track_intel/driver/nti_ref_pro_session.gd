extends "res://scripts/labs/pro_driver/pro_session.gd"
## #161 Phase D (REF LAB 1.6) · the #157 Pro Driver session on a reference track with the briefing-aimed plan
## (nti_ref_pro_plan.gd). The session, input path (InputMap actions only), isolation, safety layer and the MPC
## controller are #157's; only the plan it tracks and a few profile numbers (passed in, reported) differ.

const REF_PRO_PLAN = preload("res://scripts/track_intel/driver/nti_ref_pro_plan.gd")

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
    ctrl = NitroProController.new()
    ctrl.setup(route, plan, variant, profile, seed_value, strategy, race.model)
    ctrl.reset_hint(race.model)
