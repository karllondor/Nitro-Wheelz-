extends RefCounted
## #164 REF LAB 1.9 · PHYSICS EXPERIMENT 1.0 (#161 / #157) - the PHYSICS LAB variant catalogue (LAB package only).
##
## Production physics are NOT changed: drive_model.gd, car profiles, car_catalog.gd and race.gd stay byte-identical.
## A variant is applied to ONE live drive model (the LAB race's car, or a measurement tool's model) after the game
## configured it the normal way (car_catalog.configure_model). Every variant only uses what the production model
## already has:
##   * B / C / D  the yaw-rate ceiling of drive_model.gd _yaw_rate_limit(), through the LAB subclass
##                nti_lab_drive_model.gd (a limit, never a force or an impulse);
##   * E .. I     existing tunable parameters of drive_model.gd (TUNABLE / OPTIONAL_SLIDE_TUNABLES), one group per
##                variant, scaled from the car's own value (conservative "1", aggressive "2");
##   * J          a combination, chosen from the measured A..I evidence (see J_NOTE).
## Things the model does NOT have (a load-transfer state, a steering-response parameter, an input filter) are not
## invented: those variants are absent and the reason is in MISSING.
## The variant applies identically to the owner, the AI DRIVER and the AI's predictor (same model, same numbers).

const DRIVE_SCRIPT := "res://scripts/driving/drive_model.gd"
const LAB_MODEL = preload("res://scripts/track_intel/physics/nti_lab_drive_model.gd")
const SETTING := "nitro/ref_lab/physics"
const SETTING_TELEMETRY := "nitro/ref_lab/physics_telemetry"
const VERSION := "nti-physics-lab-1"
const STOCK := "A"

## kind: "ceiling" (LAB subclass) | "scale" (existing parameters x factor) | "set" (existing parameter = value)
## Order = the order in the PHYSICS LAB (basic A..D first, ADVANCED after).
const VARIANTS := {
    "A": {"label": "STOCK", "group": "basic", "desc": "Production physics, unchanged (REF LAB 1.8 baseline).", "ceiling": 1.0, "adaptive": 0.0},
    "B": {"label": "SPORT +15%", "group": "basic", "desc": "Yaw-rate ceiling x1.15 at every speed.", "ceiling": 1.15, "adaptive": 0.0},
    "C": {"label": "EXTREME +30%", "group": "basic", "desc": "Yaw-rate ceiling x1.30 at every speed.", "ceiling": 1.30, "adaptive": 0.0},
    "D": {"label": "ADAPTIVE", "group": "basic", "desc": "Up to +30% yaw ceiling only during a deliberate change of drift direction (steer reversal + drift in progress), toward the new direction, ramped in 0.12 s / out 0.25 s, max 0.9 s, 0.6 s refractory.", "ceiling": 1.0, "adaptive": 0.30},
    "E1": {"label": "STEER LOCK +15%", "group": "advanced", "family": "E STEERING", "desc": "Front-wheel lock at speed x1.15 (steer_lock_mid_deg, steer_lock_high_deg). Lock at rest unchanged.", "scale": {"steer_lock_mid_deg": 1.15, "steer_lock_high_deg": 1.15}},
    "E2": {"label": "STEER LOCK +30%", "group": "advanced", "family": "E STEERING", "desc": "Front-wheel lock at speed x1.30 (steer_lock_mid_deg, steer_lock_high_deg). Lock at rest unchanged.", "scale": {"steer_lock_mid_deg": 1.30, "steer_lock_high_deg": 1.30}},
    "F1": {"label": "ENTRY KICK +25%", "group": "advanced", "family": "F ENTRY TRANSIENT", "desc": "Power-on entry yaw term x1.25 (power_entry_kick). The model has no load-transfer state; this is its only throttle-transient yaw term.", "scale": {"power_entry_kick": 1.25}},
    "F2": {"label": "ENTRY KICK +50%", "group": "advanced", "family": "F ENTRY TRANSIENT", "desc": "Power-on entry yaw term x1.50 (power_entry_kick).", "scale": {"power_entry_kick": 1.50}},
    "G1": {"label": "INERTIA -13%", "group": "advanced", "family": "G ANGULAR INERTIA", "desc": "Yaw torque gain x1.15 (yaw_torque_gain = 1 / yaw inertia): the same tyre forces turn the car 15% faster.", "scale": {"yaw_torque_gain": 1.15}},
    "G2": {"label": "INERTIA -23%", "group": "advanced", "family": "G ANGULAR INERTIA", "desc": "Yaw torque gain x1.30 (yaw_torque_gain).", "scale": {"yaw_torque_gain": 1.30}},
    "G3": {"label": "YAW DAMPING -25%", "group": "advanced", "family": "G ANGULAR DAMPING", "desc": "Yaw damping x0.75 (yaw_damping): less resistance to rotation.", "scale": {"yaw_damping": 0.75}},
    "G4": {"label": "YAW DAMPING -50%", "group": "advanced", "family": "G ANGULAR DAMPING", "desc": "Yaw damping x0.50 (yaw_damping).", "scale": {"yaw_damping": 0.50}},
    "H1": {"label": "CS ASSIST -25%", "group": "advanced", "family": "H DRIFT STABILISATION", "desc": "Automatic countersteer assist x0.75 (countersteer_assist).", "scale": {"countersteer_assist": 0.75}},
    "H2": {"label": "CS ASSIST -50%", "group": "advanced", "family": "H DRIFT STABILISATION", "desc": "Automatic countersteer assist x0.50 (countersteer_assist).", "scale": {"countersteer_assist": 0.50}},
    "H3": {"label": "REGRIP SLOWER +50%", "group": "advanced", "family": "H DRIFT STABILISATION", "desc": "Rear re-grip time x1.5 (reattach_seconds): the slide is kept longer, recovery is slower.", "scale": {"reattach_seconds": 1.5}},
    "I1": {"label": "SLIDE DRIVE 96%", "group": "advanced", "family": "I THROTTLE / MOMENTUM", "desc": "Drive force kept while sliding 0.96 (slide_drive_factor; KAIJU 0.92). A power change in a slide - measured on purpose.", "set": {"slide_drive_factor": 0.96}},
    "I2": {"label": "SLIDE DRIVE 100%", "group": "advanced", "family": "I THROTTLE / MOMENTUM", "desc": "Full drive force while sliding (slide_drive_factor 1.0). A power change in a slide - measured on purpose.", "set": {"slide_drive_factor": 1.0}},
    "I3": {"label": "LIFT DECEL -50%", "group": "advanced", "family": "I THROTTLE / MOMENTUM", "desc": "Engine braking on lift-off x0.5 (engine_brake_decel; KAIJU 1.6 m/s2).", "scale": {"engine_brake_decel": 0.5}},
}
## J COMBINED, chosen from the A..I evidence (docs/dev/track_intel/physics/PHYSICS_EXPERIMENT_1_RESULTS.md) by the rule
## fixed before J was run: (1) every variant that shortened the identical-input swing (open loop) by >= 10 % with less
## over-rotation than C -> D only; (2) plus at most one E..I group that kept the STOCK clean-run count in the frozen-
## driver closed loop and lowered its straightening time -> E2 (front lock at speed +30 %: steering authority to catch the
## faster swing). No maximum is stacked: no static ceiling (B / C), no inertia / damping / assist / power change.
const J_NOTE := "D ADAPTIVE transition ceiling + E2 front lock at speed +30 %: the faster swing of D with more steering authority to catch it."
const J := {"label": "COMBINED D+E2", "group": "advanced", "family": "J COMBINED", "desc": J_NOTE, "ceiling": 1.0, "adaptive": 0.30,
    "scale": {"steer_lock_mid_deg": 1.30, "steer_lock_high_deg": 1.30}}

## What the owner asked for that the production model does not contain (reported, not invented).
const MISSING := {
    "steering_response": "drive_model.gd steers the front wheels toward the goal at fixed 18 rad/s (23 rad/s back toward centre): literals in step(), not parameters; full lock is reached in ~0.02-0.03 s, so it is not a limit at 120 Hz.",
    "input_smoothing": "No input filter between the InputMap actions and drive_model.step() in the race; the touch joystick is read as is.",
    "weight_transfer": "No load-transfer state: axle grips are constants; the only load-like terms are the brake literal (rear cap x(1 - 0.30 brake)) and the power-on entry kick (power_entry_kick, variant F).",
    "recovery_assist": "Hands-off recovery torque (2.7 x travel direction) and hands-off extra damping (0.6) are literals in step(), not parameters.",
}

static func order() -> Array:
    var out: Array = VARIANTS.keys()
    out.append("J")
    return out

static func info(id: String) -> Dictionary:
    if id == "J":
        return J
    return VARIANTS.get(id, VARIANTS[STOCK])

static func valid(id: String) -> String:
    return id if (VARIANTS.has(id) or id == "J") else STOCK

static func current() -> String:
    return valid(str(ProjectSettings.get_setting(SETTING, STOCK)))

static func select(id: String) -> void:
    ProjectSettings.set_setting(SETTING, valid(id))

static func reset_to_stock() -> void:
    select(STOCK)

static func telemetry_on() -> bool:
    return bool(ProjectSettings.get_setting(SETTING_TELEMETRY, false))

static func label(id: String) -> String:
    var v := valid(id)
    return "%s %s" % [v, str(info(v)["label"])]

static func is_lab_model(model: Object) -> bool:
    return model != null and model.get_script() == LAB_MODEL

## Apply a variant to a configured drive model. Returns the report of what changed (empty "changed" for STOCK).
## A model that runs the winter surface script (SnowDrive) or any script other than drive_model.gd is left
## unchanged for the ceiling variants (reported); tunable variants work on every model.
static func apply(model: Object, id: String) -> Dictionary:
    var v := valid(id)
    var d: Dictionary = info(v)
    var rep := {"variant": v, "label": str(d["label"]), "version": VERSION, "changed": [], "note": ""}
    if model == null:
        rep["note"] = "no model"
        return rep
    var ceiling: float = float(d.get("ceiling", 1.0))
    var adaptive: float = float(d.get("adaptive", 0.0))
    for k in d.get("scale", {}):
        var before: float = float(model.get(k))
        var after: float = before * float(d["scale"][k])
        model.set(k, after)
        rep["changed"].append({"param": k, "from": snappedf(before, 0.0001), "to": snappedf(after, 0.0001)})
    for k in d.get("set", {}):
        var b2: float = float(model.get(k))
        model.set(k, float(d["set"][k]))
        rep["changed"].append({"param": k, "from": snappedf(b2, 0.0001), "to": float(d["set"][k])})
    if ceiling != 1.0 or adaptive > 0.0:
        var base_script: Script = model.get_script()
        if base_script == null or (base_script.resource_path != DRIVE_SCRIPT and base_script != LAB_MODEL):
            rep["note"] = "yaw-ceiling variant not applied: the car runs %s" % (base_script.resource_path if base_script != null else "no script")
        else:
            if base_script != LAB_MODEL:
                _swap_to_lab(model)
            model.set("lab_variant", v)
            model.set("yaw_ceiling_scale", ceiling)
            model.set("adaptive_gain", adaptive)
            if ceiling != 1.0:
                rep["changed"].append({"param": "yaw ceiling scale", "from": 1.0, "to": ceiling})
            if adaptive > 0.0:
                rep["changed"].append({"param": "adaptive transition yaw ceiling (max)", "from": 1.0, "to": 1.0 + adaptive})
    return rep

## Object.set_script() rebuilds the script instance: keep every script property of the configured car
## (handling, REAL POWER drivetrain, state) and put it back on the LAB subclass.
static func _swap_to_lab(model: Object) -> void:
    var keep := {}
    for p in model.get_property_list():
        if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
            keep[str(p["name"])] = model.get(str(p["name"]))
    model.set_script(LAB_MODEL)
    for k in keep:
        model.set(k, keep[k])

## Recordings made under one variant are never replayed (inputs re-simulated) under another one.
static func playback_allowed(recorded_variant: String, active_variant: String) -> bool:
    return valid(recorded_variant) == valid(active_variant)

## The compact technical panel: one line per changed parameter.
static func tech_lines(rep: Dictionary) -> PackedStringArray:
    var out := PackedStringArray()
    for c in rep.get("changed", []):
        out.append("%s  %s -> %s" % [str(c["param"]), str(c["from"]), str(c["to"])])
    if out.is_empty():
        out.append("production physics (nothing changed)")
    return out
