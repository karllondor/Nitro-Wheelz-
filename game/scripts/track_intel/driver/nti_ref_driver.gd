extends Node
## #161 Phase D (REF LAB 1.6) · the PRO driver at the wheel of the REAL reference race.
##
## A node in the race scene that, every physics tick BEFORE the race steps (process_physics_priority -20), reads
## what a driver sees (the car's post-state of the last tick) and answers with the player's four inputs through
## the game's own InputMap actions - steer_left / steer_right / throttle / brake / handbrake, analog strengths,
## exactly what a gamepad presses. The race then reads them like any player input (race.gd _physics_process) and
## steps the unchanged drive model, walls and judge. Nothing else is written: no position, velocity, angle, score.
##
## The line it drives is a PLAN (nti_ref_plan.gd): the official reference line with the lateral offsets and the
## speed scale it learned in practice runs. The controller is the Academy drift controller (nti_drift_controller.gd)
## with the car's calibrated gains, plus a speed plan over the whole line (nti_pro_controller.gd).

const CTRL = preload("res://scripts/track_intel/driver/nti_pro_controller.gd")
const ACTIONS := ["steer_left", "steer_right", "throttle", "brake", "handbrake"]

var race: Node = null
var ctl = null
var active := false
var last_input := {}
var ticks := 0
var trace: Array = []           # 30 Hz: t, x, z, heading, angle, speed, steer, gas, brake, hand, s, lat
var trace_every := 4
var on_tick: Callable           # optional: called after the inputs are set (telemetry / practice learning)

func _init() -> void:
    name = "NTI PRO driver"
    process_physics_priority = -20

## plan: {"points": PackedVector2Array, "profile": String, "beta_deg": float, "gains": Dictionary, "speed_scale": float}
func setup(p_race: Node, plan: Dictionary) -> void:
    race = p_race
    ctl = CTRL.new()
    ctl.set_profile(str(plan.get("profile", "PRO")))
    ctl.gains = (plan.get("gains", CTRL.DEFAULT_GAINS) as Dictionary).duplicate()
    if plan.has("alat_scale"):
        ctl.gains["alat"] = float(ctl.gains.get("alat", 6.5)) * float(plan["alat_scale"])
    ctl.beta_target_deg = float(plan.get("beta_deg", ctl.profile["beta_deg"]))
    if plan.has("speed_scale"):
        ctl.set_speed_scale(plan["speed_scale"])
    if plan.has("drift_k0"):
        ctl.set_drift_window(int(plan["drift_k0"]), int(plan.get("drift_k1", 1 << 30)))
    if plan.has("sigma"):
        ctl.set_direction(plan["sigma"], plan.get("oz", PackedByteArray()))
    ctl.set_path(plan["points"], false)
    active = true

func release() -> void:
    for a in ACTIONS:
        Input.action_release(a)

func _exit_tree() -> void:
    if active:
        release()

func _physics_process(dt: float) -> void:
    if not active or race == null or not is_instance_valid(race):
        return
    if not race.venue_ready or race.paused or race.finished or not race.is_physics_processing():
        release()
        return
    var u: Dictionary = ctl.update(race.model, dt)
    var steer: float = clampf(float(u.steer), -1.0, 1.0)
    Input.action_release("steer_left")
    Input.action_release("steer_right")
    if steer > 0.0005:
        Input.action_press("steer_right", steer)
    elif steer < -0.0005:
        Input.action_press("steer_left", -steer)
    for pair in [["throttle", u.gas], ["brake", u.brake], ["handbrake", u.handbrake]]:
        if float(pair[1]) > 0.0005:
            Input.action_press(pair[0], clampf(float(pair[1]), 0.0, 1.0))
        else:
            Input.action_release(pair[0])
    last_input = u
    if ticks % trace_every == 0:
        var m = race.model
        trace.append([ticks, snappedf(m.position.x, 0.001), snappedf(m.position.y, 0.001), snappedf(m.heading, 0.0001),
            snappedf(m.drift_angle, 0.01), snappedf(m.speed_mps(), 0.001), snappedf(steer, 0.0001), snappedf(float(u.gas), 0.0001),
            snappedf(float(u.brake), 0.0001), snappedf(float(u.handbrake), 0.0001), snappedf(float(ctl.last.get("s", 0.0)), 0.01),
            snappedf(float(ctl.last.get("lat", 0.0)), 0.001)])
    ticks += 1
    if on_tick.is_valid():
        on_tick.call(u)
