extends SceneTree
## #161 Phase D (amendment 1, owner point 4) · straight-line ACCELERATION of each car on the production drive
## model (NitroDriveModel + car_catalog.configure_model, stock, read-only) against the #157 planner's
## acceleration model (caps.drive * a_drive_scale - rolling - drag(v)) * 0.9. A planner that assumes more
## acceleration than the car has plans speeds the car cannot reach, and the #157 controller only starts a
## drift above 0.88 x the planned speed.
##
##   godot --headless --path game --script <abs>/tools/track_intel/driver/accel_check.gd [-- --out <dir>]
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const PLANNER = preload("res://scripts/labs/pro_driver/pro_planner.gd")
const CAR_LIST := ["red", "a86_kitsune", "a86_kaiju"]
const DT := 1.0 / 60.0
const MARKS := [40.0, 60.0, 80.0, 100.0]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--out")
	var out_dir: String = a[i + 1] if i >= 0 and i + 1 < a.size() else ""
	var rep := {"version": "nti-accel-check-1", "dt": DT, "cars": {}}
	for car in CAR_LIST:
		var caps: Dictionary = PLANNER.car_caps(car)
		var m := NitroDriveModel.new()
		CARS.configure_model(m, car)
		m.reset(Vector2.ZERO, 0.0)
		var t := 0.0
		var dist := 0.0
		var real := {}
		var plan := {}
		var dist_at := {}
		# The planner's own model, integrated the same way (0.9 margin included, a_drive_scale 1).
		var vp := 0.0
		var tp := 0.0
		while t < 30.0:
			m.step(DT, 0.0, 1.0, 0.0, 0.0)
			t += DT
			var v := m.velocity.length() * 3.6
			dist += m.velocity.length() * DT
			for mk in MARKS:
				if v >= mk and not real.has(str(mk)):
					real[str(mk)] = snappedf(t, 0.01)
					dist_at[str(mk)] = snappedf(dist, 0.1)
		while tp < 30.0:
			var acc := maxf(0.5, (float(caps.drive) - float(caps.rolling) - PLANNER.drag_at(caps, vp)) * 0.9)
			vp += acc * DT
			tp += DT
			for mk in MARKS:
				if vp * 3.6 >= mk and not plan.has(str(mk)):
					plan[str(mk)] = snappedf(tp, 0.01)
		var row := {"drive_accel": caps.drive, "top_kmh": snappedf(float(caps.top) * 3.6, 0.1),
			"real_s_to_kmh": real, "planner_s_to_kmh": plan, "real_dist_m_to_kmh": dist_at,
			"real_kmh_after_30s": snappedf(m.velocity.length() * 3.6, 0.1)}
		row["drift_accel"] = _drift_accel(car, caps)
		rep["cars"][car] = row
		print("ACC %-11s drive %.2f top %.0f | real s to 40/60/80/100: %s | planner: %s | 30 s: %.0f km/h" % [car, caps.drive,
			float(caps.top) * 3.6, [real.get("40.0"), real.get("60.0"), real.get("80.0"), real.get("100.0")],
			[plan.get("40.0"), plan.get("60.0"), plan.get("80.0"), plan.get("100.0")], m.velocity.length() * 3.6])
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("accel_check.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(rep, " "))
		f.close()
	print("ACCEL DONE")
	quit(0)

## Forward acceleration a car can keep WHILE holding a drift: flick into a slide at v0, then hold the angle at
## the target with steering feedback and a constant gas; the best dv/dt over a held second (angle within 8 deg
## of the target the whole time) across a small gain/gas grid. Compared with the planner's drift-zone
## assumption 0.6 x (drive - rolling - drag) x 0.9.
func _drift_accel(car: String, caps: Dictionary) -> Array:
	var out := []
	for v0k in [40.0, 55.0, 70.0]:
		for bt in [25.0, 35.0, 45.0]:
			var best := -INF
			var best_g := 0.0
			for g in [1.0, 0.85, 0.7, 0.55]:
				for s0 in [0.15, 0.35, 0.55]:
					for ks in [0.4, 0.8, 1.4]:
						var r: float = _hold_acc(car, v0k / 3.6, bt, s0, ks, g)
						if r > best:
							best = r
							best_g = g
			var v0: float = v0k / 3.6
			var planned: float = maxf(0.5, (float(caps.drive) - float(caps.rolling) - PLANNER.drag_at(caps, v0)) * 0.9) * 0.6
			out.append({"v_kmh": v0k, "beta_deg": bt, "held": best > -INF, "accel_mps2": snappedf(best, 0.01) if best > -INF else null,
				"gas": best_g, "planner_mps2": snappedf(planned, 0.01)})
			print("   DRIFT %-11s v %3.0f beta %2.0f -> %s m/s2 (gas %.2f) | planner %.2f" % [car, v0k, bt,
				"%.2f" % best if best > -INF else "not held", best_g, planned])
	return out

func _hold_acc(car: String, v0: float, bt: float, s0: float, ks: float, g: float) -> float:
	var m := NitroDriveModel.new()
	CARS.configure_model(m, car)
	m.reset(Vector2.ZERO, 0.0)
	m.velocity = Vector2(0.0, -v0)
	for i in 12:
		m.step(DT, -0.9, 0.0, 0.0, 1.0)
	var run := 0
	var v_start := 0.0
	for i in 150:
		var e: float = bt - m.drift_angle
		var us: float = clampf(s0 + ks * e / 10.0, -1.0, 1.0)
		m.step(DT, -us, g, 0.0, 0.0)
		if absf(m.drift_angle) > 100.0 or m.signed_forward_speed_mps() < 1.0:
			return -INF
		if absf(m.drift_angle - bt) <= 8.0:
			if run == 0:
				v_start = m.speed_mps()
			run += 1
			if run >= 60:
				return (m.speed_mps() - v_start) / (float(run - 1) * DT)
		else:
			run = 0
	return -INF
