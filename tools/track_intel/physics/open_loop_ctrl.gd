extends "res://scripts/track_intel/driver/nti_style_controller.gd"
## PHYSICS EXPERIMENT 1.0 · TEST 1 OPEN LOOP helper (measurement only, never in the app).
## mode "record": drives exactly like the V3 style controller and keeps every output (exact floats) and the car state
## after... no - BEFORE each tick (the state the inputs were chosen for).
## mode "replay": returns the recorded outputs tick by tick, whatever the car does (open loop). The route hint is
## kept up to date so the #157 session's bookkeeping works; nothing else of the policy runs.

var mode := "record"
var log_u: Array = []           # Vector4 per controller tick
var replay_u: Array = []

func tick(model: NitroDriveModel, dt: float, clock: float) -> Vector4:
	if mode == "replay":
		tick_count += 1
		var loc := route.locate(model.position, hint, 24)
		hint = int(loc.x)
		s_now = loc.z
		n_now = loc.w
		var i: int = tick_count - 1
		return replay_u[i] if i < replay_u.size() else Vector4(0.0, 0.0, 0.0, 0.0)
	var u := super.tick(model, dt, clock)
	log_u.append(u)
	return u
