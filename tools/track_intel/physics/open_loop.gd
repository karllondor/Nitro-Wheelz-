extends SceneTree
## PHYSICS EXPERIMENT 1.0 (#164 / #161 / #157) · TEST 1 OPEN LOOP - identical control inputs through every variant.
##  1. RECORD: the frozen V3 checkpoint drives Ferropolis under A STOCK in the real LAB race (as ref_train.gd theta
##     mode); every controller output (exact floats), every input the race read (NitroProInput.read()) and the car
##     state after every tick are kept. Its trace hash must equal the checkpoint's (the record is the V3 run).
##  2. RACE REPLAY: the same outputs, tick by tick, replayed in the real race for each variant (walls, judge). A
##     replays to the same hash (validation); other variants show where identical inputs take the car.
##  3. WINDOW REPLAY: around every change of drift direction of the record, the pure production model (+ the
##     variant) is put in the recorded car state 1.2 s before the angle crosses zero and fed the recorded inputs for
##     3.0 s (2 sub-steps per tick, as race.gd). A must reproduce the recorded trajectory (validation). No walls.
##   godot --headless --fixed-fps 120 --audio-driver Dummy --path game --script res://../tools/track_intel/physics/open_loop.gd -- \
##       --car a86_kaiju --profile PRO --seed 1 --variants A,B,C,D --out <dir>
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const THETA = preload("res://scripts/track_intel/driver/nti_driver_theta.gd")
const REF_SESSION = preload("res://scripts/track_intel/driver/nti_ref_pro_session.gd")
const PHYS = preload("res://scripts/track_intel/physics/nti_lab_physics.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const OLC = preload("res://../tools/track_intel/physics/open_loop_ctrl.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const CK_DIR := "res://../docs/dev/track_intel/driver/runs/REF-01-v3/checkpoints"
const STATE := ["position", "velocity", "heading", "yaw_rate", "rear_traction", "slide_hold", "drift_angle", "steering_angle",
	"handbrake_previously_held", "handbrake_flick_window", "external_accel", "entry_grip", "drive_grip", "_reverse_drive_engaged"]

var out := ""

func _arg(n: String, fallback := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(n)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
	_go.call_deferred()

func _load(car: String, variant: String) -> Node:
	ProjectSettings.set_setting("nitro/selected_track", HUB.TRACKS[5]["path"])   # REF-01 Ferropolis
	ProjectSettings.set_setting("nitro/car_variant", car)
	ProjectSettings.set_setting("nitro/ref_lab/recorder", false)
	ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
	PHYS.select(variant)
	change_scene_to_file(RACE_SCENE)
	await scene_changed
	var race = current_scene
	var session = race.get_node("NTI reference session")
	var t0 := Time.get_ticks_msec()
	while not session.built and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	return race

## Attach the V3 driver exactly as ref_train.gd _run_theta, then swap in the open-loop controller (set up identically).
func _attach(race, car: String, ck: Dictionary, seed_v: int, mode: String, replay: Array):
	var layout = race.track.layout
	var dims: Dictionary = race.get_node("NTI reference session").recorder.judge.car_dims
	var plan: Dictionary = THETA.plan_with_skill(ck["theta"], ck.get("skill", {}), layout, race.track, car, str(ck["profile"]), dims)
	var sess = REF_SESSION.new()
	sess.attach_reference(race, "PRO", seed_v, "mpc", layout, plan, THETA.overrides(ck["theta"]))
	var c = OLC.new()
	c.setup(sess.route, sess.plan, sess.variant, sess.profile, seed_v, sess.strategy, race.model)
	if sess.profile_overrides.has("horizon_s"):
		c.horizon = clampi(int(round(float(sess.profile_overrides["horizon_s"]) / c.dt_pred)), 12, 96)
	c.reset_hint(race.model)
	c.mode = mode
	c.replay_u = replay
	sess.ctrl = c
	return sess

func _state(m) -> Dictionary:
	var d := {}
	for k in STATE:
		d[k] = m.get(k)
	return d

func _drive(race, sess, keep_states: bool) -> Dictionary:
	var m = race.model
	var track = race.track
	var judge = race.get_node("NTI reference session").recorder.judge
	var rows := []
	var states := []
	var inputs := []
	var hash_rows := []
	var tick := 0
	var t := 0.0
	var wall0: int = int(race.wall_collision_count)
	var first_contact := -1.0
	var first_contact_s := -1.0
	var spin := false
	var stuck := 0.0
	while t < 150.0:
		await physics_frame
		if not race.is_physics_processing():
			continue
		t += 1.0 / 120.0
		tick += 1
		var u: Vector4 = NitroProInput.read()
		var sf: float = clampf((1.0 - float(m.rear_traction)) / maxf(1e-3, 1.0 - float(m.rear_slide_grip)), 0.0, 1.0)
		var stock_c: float = m.stock_ceiling(m.speed_mps(), sf) if m.has_method("stock_ceiling") else m._yaw_rate_limit(m.speed_mps(), sf)
		var var_c: float = float(m.last_ceiling) if m.get("last_ceiling") != null else stock_c
		var contact: bool = int(race.wall_collision_count) > wall0
		if contact and first_contact < 0.0:
			first_contact = t
			first_contact_s = judge.s
		rows.append([tick, snappedf(judge.s, 0.01), snappedf(m.drift_angle, 0.01), snappedf(m.speed_mps(), 0.001), snappedf(rad_to_deg(m.yaw_rate), 0.01),
			snappedf(rad_to_deg(var_c), 0.01), snappedf(rad_to_deg(stock_c), 0.01), snappedf(m.position.x, 0.001), snappedf(m.position.y, 0.001),
			int(race.wall_collision_count) - wall0, snappedf(u.x, 0.0001), snappedf(u.y, 0.0001), snappedf(u.z, 0.0001), snappedf(u.w, 0.0001),
			float(m.get("gate")) if m.get("gate") != null else 0.0])
		if keep_states:
			states.append(_state(m))
			inputs.append(u)
		if tick % 12 == 0:
			hash_rows.append([snappedf(m.position.x, 0.001), snappedf(m.position.y, 0.001), snappedf(m.drift_angle, 0.01)])
		if absf(m.drift_angle) >= 115.0:
			spin = true
			break
		stuck = stuck + 1.0 / 120.0 if m.speed_mps() < 1.0 and race.race_started else 0.0
		if stuck > 3.0 or race.finished:
			break
	return {"rows": rows, "states": states, "inputs": inputs, "hash": JSON.stringify(hash_rows).sha256_text(), "finished": bool(race.finished),
		"spin": spin, "stuck": stuck > 3.0, "wall_contacts": int(race.wall_collision_count) - wall0, "first_contact_t": first_contact,
		"first_contact_s": first_contact_s, "sim_s": t}

## Pure-model replay of a window: state at tick k0 (post-tick state of k0-1), inputs of ticks k0..k0+n-1.
func _window(car: String, variant: String, states: Array, inputs: Array, k0: int, n: int) -> Array:
	var m = NitroDriveModel.new()
	CARS.configure_model(m, car)
	PHYS.apply(m, variant)
	var s0: Dictionary = states[k0 - 1]
	for k in STATE:
		m.set(k, s0[k])
	var out_rows := []
	var dt := 1.0 / 120.0
	for i in n:
		var k: int = k0 + i
		if k >= inputs.size():
			break
		var st: Dictionary = states[k]
		m.entry_grip = st["entry_grip"]
		m.drive_grip = st["drive_grip"]
		m.external_accel = st["external_accel"]
		var u: Vector4 = inputs[k]
		m.step(dt * 0.5, u.x, u.y, u.z, u.w)
		m.step(dt * 0.5, u.x, u.y, u.z, u.w)
		var sf: float = clampf((1.0 - float(m.rear_traction)) / maxf(1e-3, 1.0 - float(m.rear_slide_grip)), 0.0, 1.0)
		var stock_c: float = m.stock_ceiling(m.speed_mps(), sf) if m.has_method("stock_ceiling") else m._yaw_rate_limit(m.speed_mps(), sf)
		out_rows.append([k + 1, snappedf(m.drift_angle, 0.01), snappedf(m.speed_mps(), 0.001), snappedf(rad_to_deg(m.yaw_rate), 0.01),
			snappedf(rad_to_deg(stock_c), 0.01), snappedf(m.position.x, 0.0001), snappedf(m.position.y, 0.0001), snappedf(m.heading, 0.0001),
			float(m.get("gate")) if m.get("gate") != null else 0.0])
	return out_rows

func _save(name: String, d: Variant) -> void:
	var f := FileAccess.open(out.path_join(name), FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()

func _go() -> void:
	out = _arg("--out", "")
	DirAccess.make_dir_recursive_absolute(out)
	var car := _arg("--car", "a86_kaiju")
	var prof := _arg("--profile", "PRO")
	var seed_v := int(_arg("--seed", "1"))
	var variants := _arg("--variants", "A,B,C,D").split(",")
	var ck: Dictionary = THETA.load_checkpoint(ProjectSettings.globalize_path(CK_DIR).path_join("theta_REF-01_%s_%s.json" % [car, prof]))
	# 1. record (A STOCK)
	var race = await _load(car, "A")
	var sess = _attach(race, car, ck, seed_v, "record", [])
	var rec: Dictionary = await _drive(race, sess, true)
	var u_log: Array = sess.ctrl.log_u.duplicate()
	sess.detach()
	var ck_hash := str(ck.get("hash", ""))
	print("RECORD %s %s s%d hash %s (checkpoint %s, %s) ticks %d ctrl %d contacts %d" % [car, prof, seed_v, rec["hash"].substr(0, 16),
		ck_hash.substr(0, 16), "MATCH" if rec["hash"] == ck_hash else "differs (seed %d)" % seed_v, rec["rows"].size(), u_log.size(), rec["wall_contacts"]])
	var summary := {"car": car, "profile": prof, "seed": seed_v, "record_hash": rec["hash"], "checkpoint_hash": ck_hash,
		"record_contacts": rec["wall_contacts"], "race": {}, "windows": []}
	_save("rec_rows_%s_%s_s%d.json" % [car, prof, seed_v], rec["rows"])
	# 2. race replay per variant
	for v in variants:
		race = await _load(car, v)
		sess = _attach(race, car, ck, seed_v, "replay", u_log)
		var rr: Dictionary = await _drive(race, sess, false)
		sess.detach()
		summary["race"][v] = {"hash": rr["hash"], "same_as_record": rr["hash"] == rec["hash"], "finished": rr["finished"], "spin": rr["spin"],
			"stuck": rr["stuck"], "wall_contacts": rr["wall_contacts"], "first_contact_t": rr["first_contact_t"], "first_contact_s": rr["first_contact_s"],
			"sim_s": rr["sim_s"]}
		_save("race_rows_%s_%s_s%d_%s.json" % [car, prof, seed_v, v], rr["rows"])
		print("RACE REPLAY %s: hash %s%s contacts %d first contact %.2f s at s=%.0f m%s" % [v, rr["hash"].substr(0, 16), " (= record)" if rr["hash"] == rec["hash"] else "",
			rr["wall_contacts"], rr["first_contact_t"], rr["first_contact_s"], " SPIN" if rr["spin"] else ""])
	# 3. window replays around every change of drift direction (|angle| >= 10 deg on both sides within 2 s)
	var rows: Array = rec["rows"]
	var crossings := []
	for i in range(1, rows.size()):
		var a0: float = rows[i - 1][2]
		var a1: float = rows[i][2]
		if signf(a0) != signf(a1) and a0 != 0.0:
			var before := 0.0
			var after := 0.0
			for j in range(maxi(0, i - 240), i):
				before = maxf(before, absf(rows[j][2]) if signf(rows[j][2]) == signf(a0) else 0.0)
			for j in range(i, mini(rows.size(), i + 240)):
				after = maxf(after, absf(rows[j][2]) if signf(rows[j][2]) == signf(a1) else 0.0)
			if before >= 10.0 and after >= 10.0 and (crossings.is_empty() or i - int(crossings[-1]) > 240):
				crossings.append(i)
	for ci in crossings:
		var k0: int = maxi(1, int(ci) - 144)
		var w := {"cross_tick": ci, "s": rows[ci][1], "k0": k0, "variants": {}}
		for v in variants:
			w["variants"][v] = _window(car, v, rec["states"], rec["inputs"], k0, 360)
		# validation: A reproduces the recorded positions
		var err := 0.0
		var wa: Array = w["variants"]["A"] if w["variants"].has("A") else []
		for i in wa.size():
			var rr2: Array = rows[int(wa[i][0]) - 1]
			err = maxf(err, Vector2(float(wa[i][5]) - float(rr2[7]), float(wa[i][6]) - float(rr2[8])).length())
		w["a_max_pos_err_m"] = snappedf(err, 0.0001)
		print("WINDOW at s=%.0f m (tick %d): A replay max position error vs record %.4f m" % [float(rows[ci][1]), int(ci), err])
		summary["windows"].append(w)
	_save("open_loop_%s_%s_s%d.json" % [car, prof, seed_v], summary)
	print("OPEN LOOP DONE")
	PHYS.reset_to_stock()
	quit(0)
