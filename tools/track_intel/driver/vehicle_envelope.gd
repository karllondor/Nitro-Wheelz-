extends SceneTree
## #161 Phase D (amendment 1, owner point 3) · VEHICLE CONFIGURATION and the DRIFT ENVELOPE, measured on the
## production drive model (NitroDriveModel + car_catalog.configure_model). Nothing in the physics is changed:
## the REF LAB's own setup code paths are used read-only (nti_vehicle_setup.KAIJU_PATCH, nti_ref_stance
## kit_lock_add / grip_factor), exactly as the LAB applies them when its vehicle setup is enabled.
##
## Per car x configuration it reports the effective parameters (steering lock by speed, grips, #149 slide
## terms) and an open-loop steady-drift scan: flick at a speed, hold a constant steer/gas for 3.5 s, keep the
## cases that settle (angle within 5 deg and speed within 12 % over the last second). For every settled drift:
## angle, speed, radius, and whether the front wheels sat on the steering lock. The largest settled angle per
## speed band is the car's open-loop envelope (a driver modulating the inputs can hold a little more; the REF-01
## runs show what the closed-loop driver held).
##
##   godot --headless --path game --script <abs>/tools/track_intel/driver/vehicle_envelope.gd -- --out <dir>
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const SETUP = preload("res://scripts/track_intel/reference/nti_vehicle_setup.gd")
const STANCE = preload("res://scripts/track_intel/reference/nti_ref_stance.gd")

const CAR_LIST := ["red", "a86_kitsune", "a86_kaiju"]
## PHYSICS EXPERIMENT 1.0 (REF LAB 1.9): --physics <id> applies a PHYSICS LAB variant after the setup; --cars / --stock-only
## narrow the scan (defaults = the Phase D report: every car and configuration, A STOCK).
const PHYS = preload("res://scripts/track_intel/physics/nti_lab_physics.gd")
var phys_variant := "A"
const DT := 1.0 / 60.0
const BANDS := [[30.0, 40.0], [40.0, 50.0], [50.0, 60.0], [60.0, 70.0], [70.0, 85.0]]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--out")
	var out_dir: String = a[i + 1] if i >= 0 and i + 1 < a.size() else ""
	var pi := a.find("--physics")
	if pi >= 0 and pi + 1 < a.size():
		phys_variant = a[pi + 1]
	var ci := a.find("--cars")
	var car_list: Array = CAR_LIST if ci < 0 else Array(a[ci + 1].split(","))
	var stock_only := a.has("--stock-only")
	var report := {"version": "nti-vehicle-envelope-1", "dt": DT, "bands_kmh": BANDS, "cars": {}, "physics_lab": phys_variant}
	for car in car_list:
		var configs := [["stock", "standard", {}, false], ["wisefab", "wisefab_angle", {}, false],
			["loose_rear", "standard", {"camber_rear": -7.0, "spacer_mm_front": 20, "camber_front": -3.0}, false]]
		if stock_only:
			configs = [["stock", "standard", {}, false]]
		elif car == "a86_kaiju":
			configs.append(["after_149", "standard", {}, true])
			configs.append(["after_149_wisefab", "wisefab_angle", {}, true])
		var per := {}
		for c in configs:
			var res: Dictionary = _config(car, str(c[0]), str(c[1]), c[2], bool(c[3]))
			per[c[0]] = res
			var env: Array = res["envelope"]
			var txt := []
			for e in env:
				txt.append("%s:%s%s" % [e["band"], "-" if e["max_beta_deg"] == null else "%.0f" % float(e["max_beta_deg"]),
					"L" if e.get("max_on_lock", false) else ""])
			print("ENV %-11s %-18s lock %.1f/%.1f/%.1f@40/60/72  fg %.2f rg %.2f rsg %.2f  settled %d spins %d | %s" % [
				car, c[0], res["lock_deg_at_kmh"]["40"], res["lock_deg_at_kmh"]["60"], res["lock_deg_at_kmh"]["72"],
				res["params"]["front_grip"], res["params"]["rear_grip"], res["params"]["rear_slide_grip"],
				res["settled_cases"], res["spin_cases"], " ".join(txt)])
			var t2 := []
			for e in res["closed_loop_envelope"]:
				t2.append("%s:%s%s" % [e["band"], "-" if e["max_held_target_deg"] == null else "%.0f" % float(e["max_held_target_deg"]), "L" if e["on_lock"] else ""])
			print("    closed-loop held target by speed band: " + " ".join(t2))
		report["cars"][car] = per
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("vehicle_envelope.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(report, " "))
		f.close()
	print("ENVELOPE DONE")
	quit(0)

func _model(car: String, kit: String, stance_over: Dictionary, revised: bool) -> NitroDriveModel:
	var m := NitroDriveModel.new()
	CARS.configure_model(m, car)          # production (the REF LAB setup is not active here)
	# the REF LAB's own setup steps (nti_vehicle_setup.apply), read-only reuse
	m.apply_profile(SETUP.KAIJU_ZERO)
	if revised:
		m.apply_profile(SETUP.KAIJU_PATCH)
	var model_block: Dictionary = CARS.ref_stance_model(car)
	var st: Dictionary = STANCE.defaults(model_block)
	for k in stance_over:
		st[k] = stance_over[k]
	st["steering_kit"] = kit
	var front: float = STANCE.grip_factor("front", st, model_block)
	var rear: float = STANCE.grip_factor("rear", st, model_block)
	m.front_grip *= front
	m.rear_grip *= rear
	m.rear_slide_grip *= rear
	var add: Dictionary = STANCE.kit_lock_add(kit)
	m.steer_lock_rest_deg += float(add["rest"])
	m.steer_lock_mid_deg += float(add["mid"])
	m.steer_lock_high_deg += float(add["high"])
	PHYS.apply(m, phys_variant)
	return m

func _config(car: String, name: String, kit: String, stance_over: Dictionary, revised: bool) -> Dictionary:
	var m0 := _model(car, kit, stance_over, revised)
	var params := {}
	for key in ["front_grip", "rear_grip", "rear_slide_grip", "handbrake_grip", "countersteer_assist", "yaw_lateral_budget",
			"slide_yaw_bonus", "yaw_damping", "drive_accel", "brake_accel", "top_speed_mps", "steer_lock_rest_deg",
			"steer_lock_mid_deg", "steer_lock_high_deg", "slide_drive_accel_limit", "powered_handbrake_grip", "slide_yaw_damping",
			"wheelbase"]:
		params[key] = snappedf(float(m0.get(key)), 0.0001)
	var lock := {}
	for kmh in [0, 20, 40, 50, 60, 72, 90]:
		lock[str(kmh)] = snappedf(rad_to_deg(m0._max_steer_for_speed(float(kmh) / 3.6)), 0.1)
	var cases := []
	var spins := 0
	for v0 in [11.0, 14.0, 17.0, 20.0, 23.0]:
		for st in [0.0, 0.15, 0.3, 0.45, 0.6, 0.8, 1.0]:
			for g in [0.45, 0.6, 0.75, 0.9, 1.0]:
				var r: Dictionary = _hold(car, kit, stance_over, revised, v0, st, g)
				if r.get("spin", false):
					spins += 1
				if r.get("settled", false):
					cases.append(r)
	var env := []
	for b in BANDS:
		var best = null
		var on_lock := false
		var n := 0
		for c in cases:
			if float(c["v_kmh"]) >= float(b[0]) and float(c["v_kmh"]) < float(b[1]):
				n += 1
				if best == null or float(c["beta_deg"]) > float(best):
					best = float(c["beta_deg"])
					on_lock = bool(c["on_lock"])
		env.append({"band": "%d-%d" % [int(b[0]), int(b[1])], "settled": n, "max_beta_deg": best, "max_on_lock": on_lock})
	# closed loop: a simple angle-feedback driver (steer and gas both react to the angle error) tries to HOLD a
	# target angle at each speed; the largest held target per band is the closed-loop envelope of that driver
	var held := []
	for v0 in [11.0, 14.0, 17.0, 20.0]:
		for bt in [25.0, 30.0, 35.0, 40.0, 45.0, 50.0, 55.0]:
			var best_r := {}
			for s0 in [0.3, 0.6]:
				for g0 in [0.55, 0.85]:
					for ks in [0.3, 0.8]:
						for kg in [0.2, 0.6]:
							var r: Dictionary = _hold_cl(car, kit, stance_over, revised, v0, bt, s0, g0, ks, kg)
							if r.get("held", false) and (best_r.is_empty() or float(r["err_deg"]) < float(best_r["err_deg"])):
								best_r = r
			if not best_r.is_empty():
				held.append(best_r)
	var cl_env := []
	for b in BANDS:
		var bestb = null
		var lk := false
		for c in held:
			if float(c["v_kmh"]) >= float(b[0]) and float(c["v_kmh"]) < float(b[1]) and (bestb == null or float(c["target_deg"]) > float(bestb)):
				bestb = float(c["target_deg"])
				lk = bool(c["on_lock"])
		cl_env.append({"band": "%d-%d" % [int(b[0]), int(b[1])], "max_held_target_deg": bestb, "on_lock": lk})
	var lock_frac := 0.0
	for c in cases:
		if bool(c["on_lock"]):
			lock_frac += 1.0
	return {"config": name, "kit": kit, "stance_override": stance_over, "kaiju_149_revised": revised, "params": params,
		"lock_deg_at_kmh": lock, "settled_cases": cases.size(), "spin_cases": spins,
		"settled_on_lock_fraction": snappedf(lock_frac / maxf(1.0, cases.size()), 0.01), "envelope": env, "cases": cases,
		"closed_loop_envelope": cl_env, "closed_loop_held": held}

func _hold_cl(car: String, kit: String, so: Dictionary, revised: bool, v0: float, bt: float, s0: float, g0: float, ks: float, kg: float) -> Dictionary:
	var m := _model(car, kit, so, revised)
	m.reset(Vector2.ZERO, 0.0)
	m.velocity = Vector2(0.0, -v0)
	for i in 12:
		m.step(DT, -0.9, 0.0, 0.0, 1.0)
	var err := 0.0
	var worst := 0.0
	var lockhits := 0
	var vs := 0.0
	var n := 0
	for i in 240:
		var e: float = bt - m.drift_angle
		var us: float = clampf(s0 + ks * e / 10.0, -1.0, 1.0)
		# speed held near the entry speed: less gas above it, a touch of brake well above it
		var ev: float = m.speed_mps() - v0
		var ug: float = clampf(g0 + kg * e / 10.0 - 0.5 * ev / 3.0, 0.0, 1.0)
		var ub: float = clampf(0.5 * (ev - 1.5) / 5.0, 0.0, 0.6)
		m.step(DT, -us, ug, ub, 0.0)
		if absf(m.drift_angle) > 100.0 or m.signed_forward_speed_mps() < 1.0:
			return {"held": false}
		if i >= 150:
			var d: float = absf(m.drift_angle - bt)
			err += d
			worst = maxf(worst, d)
			vs += m.speed_mps()
			n += 1
			if absf(m.steering_angle) >= 0.98 * m._max_steer_for_speed(m.speed_mps()):
				lockhits += 1
	err /= float(n)
	var vm: float = vs / float(n)
	return {"held": err <= 4.0 and worst <= 8.0 and absf(vm - v0) <= 0.15 * v0, "target_deg": bt, "err_deg": snappedf(err, 0.1), "v_kmh": snappedf(vs / float(n) * 3.6, 0.1),
		"on_lock": lockhits >= int(0.5 * n), "gains": [s0, g0, ks, kg]}

## Flick into a left slide at v0, then hold steer st (into the turn; the model's own countersteer assist acts)
## and gas g for 3.5 s.
func _hold(car: String, kit: String, so: Dictionary, revised: bool, v0: float, st: float, g: float) -> Dictionary:
	var m := _model(car, kit, so, revised)
	m.reset(Vector2.ZERO, 0.0)
	m.velocity = Vector2(0.0, -v0)
	for i in 12:
		m.step(DT, -0.9, 0.0, 0.0, 1.0)
	var betas := PackedFloat32Array()
	var speeds := PackedFloat32Array()
	var lockhits := 0
	var yaw_sum := 0.0
	var prev := atan2(m.velocity.x, -m.velocity.y)
	var n := 0
	for i in 210:
		m.step(DT, -st, g, 0.0, 0.0)
		if absf(m.drift_angle) > 100.0 or m.signed_forward_speed_mps() < 1.0:
			return {"spin": true}
		if i >= 150:
			betas.append(absf(m.drift_angle))
			speeds.append(m.speed_mps())
			var vh := atan2(m.velocity.x, -m.velocity.y)
			yaw_sum += absf(angle_difference(prev, vh)) / DT
			prev = vh
			n += 1
			if absf(m.steering_angle) >= 0.98 * m._max_steer_for_speed(m.speed_mps()):
				lockhits += 1
		else:
			prev = atan2(m.velocity.x, -m.velocity.y)
	var bmin: float = Array(betas).min()
	var bmax: float = Array(betas).max()
	var vmin: float = Array(speeds).min()
	var vmax: float = Array(speeds).max()
	var vmean := 0.0
	var bmean := 0.0
	for k in betas.size():
		vmean += speeds[k]
		bmean += betas[k]
	vmean /= float(betas.size())
	bmean /= float(betas.size())
	var settled: bool = bmean >= 10.0 and bmax - bmin <= 5.0 and (vmax - vmin) <= 0.12 * vmean
	var w: float = yaw_sum / maxf(1.0, n)
	return {"settled": settled, "v0": v0, "steer": st, "gas": g, "beta_deg": snappedf(bmean, 0.1), "v_kmh": snappedf(vmean * 3.6, 0.1),
		"radius_m": snappedf(vmean / maxf(w, 1e-3), 0.1), "on_lock": lockhits >= int(0.8 * n),
		"lock_deg": snappedf(rad_to_deg(m._max_steer_for_speed(vmean)), 0.1), "steer_deg": snappedf(rad_to_deg(absf(m.steering_angle)), 0.1)}
