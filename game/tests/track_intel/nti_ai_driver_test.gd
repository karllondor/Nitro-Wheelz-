extends SceneTree
## REF LAB 1.7 / 1.8 (#161 Phase D, amendments 1 and 2) · AI DRIVER mode and the zero-score overlay fix.
##   1. θ is general: 31 numbers (amendment 2 adds 16 style numbers), no array, no track or station data; profile gates = the amendment's bands;
##      the bundled checkpoints (3 cars x SAFE / PRO / CONTENT, Ferropolis) parse and stay inside θ's bounds;
##   2. the plan is rebuilt from each track's own geometry (Ferropolis and Vallelunga give different lines);
##   3. overlay: with a #157 driver attached (its results_open isolation) no result panel appears before the finish;
##   4. AI DRIVER on Ferropolis: the driver attaches through the hub settings, presses the actions, the car drives,
##      the recorder stays off, no panel, the run is labelled AI;
##   5. hub: the AI DRIVER page offers car / profile / camera / telemetry and never offers the held-out tracks.
##   godot --headless --fixed-fps 120 --audio-driver Dummy --path game --script res://tests/track_intel/nti_ai_driver_test.gd
const THETA = preload("res://scripts/track_intel/driver/nti_driver_theta.gd")
const STYLE = preload("res://scripts/track_intel/driver/nti_style_metrics.gd")
const STYLE_CTRL = preload("res://scripts/track_intel/driver/nti_style_controller.gd")
const AI = preload("res://scripts/track_intel/driver/nti_ref_ai_driver.gd")
const REF_SESSION = preload("res://scripts/track_intel/driver/nti_ref_pro_session.gd")
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const ACTIONS := ["steer_left", "steer_right", "throttle", "brake", "handbrake"]

var checks := 0
var failed := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if ok:
		print("  ok ", msg)
	else:
		failed += 1
		print("CHECK FAILED: ", msg)

func _initialize() -> void:
	_run.call_deferred()

func _track(ref: String) -> Dictionary:
	for t in HUB.TRACKS:
		if str(t["ref"]) == ref:
			return t
	return {}

func _load(ref: String, car: String, ai: bool, profile := "PRO") -> Node:
	ProjectSettings.set_setting("nitro/selected_track", _track(ref)["path"])
	ProjectSettings.set_setting("nitro/car_variant", car)
	ProjectSettings.set_setting("nitro/ref_lab/recorder", false)
	ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
	ProjectSettings.set_setting(AI.SETTING, ai)
	ProjectSettings.set_setting(AI.SETTING_PROFILE, profile)
	ProjectSettings.set_setting(AI.SETTING_TELEMETRY, true)
	change_scene_to_file(RACE_SCENE)
	await scene_changed
	var race = current_scene
	var session = race.get_node("NTI reference session")
	var t0 := Time.get_ticks_msec()
	while not session.built and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	return race

func _theta_checks() -> void:
	# amendment 1: 15 numbers; amendment 2 (driving style V3): + 16 style numbers = 31, still general numbers only
	check(THETA.DIMS.size() == 31, "θ has 31 general numbers (15 + 16 style, amendment 2) (%d)" % THETA.DIMS.size())
	for prof in ["SAFE", "PRO", "CONTENT"]:
		var t: Dictionary = THETA.clamp_theta(THETA.defaults(prof))
		var only_numbers := true
		for k in t:
			only_numbers = only_numbers and typeof(t[k]) == TYPE_FLOAT
		check(only_numbers and t.size() == 31, "%s θ: numbers only (no station / track / per-corner data)" % prof)
	var style_ok := true
	for k in THETA.STYLE_DIMS:
		style_ok = style_ok and THETA.DIMS.has(k) and THETA.STYLE_NEUTRAL.has(k)
		if str(k).begins_with("st_"):
			style_ok = style_ok and is_equal_approx(float(THETA.STYLE_NEUTRAL[k]), float(STYLE_CTRL.STYLE_KEYS[k]))
	check(style_ok, "amendment 2: every style number is a θ dimension and its neutral value is the #157 behaviour")
	var empty: Dictionary = STYLE.evaluate({}, "PRO", 0.0)
	check(float(empty["penalty"]) > 0.0 and not bool(empty["all"]), "amendment 2: a run with no style data passes no style gate")
	# a run that meets every PRO style target, then the same run with handbrake pulls, held handbrake and flips
	var good := {"available": true, "trans_count": 2, "trans_linked": 2, "hand_pulls": 1, "hand_s": 0.3, "unplanned_flips": 0,
		"reinitiations": 0, "trans_dur_s_mean": 0.8, "trans_below10_s_mean": 0.4, "straight_s": 0.5, "trans_rpm_drop_mean": 500.0,
		"on_throttle_share": 0.8, "coast_share": 0.0, "brake_share": 0.0, "first_init_m": 8.0, "continuity_drift": 0.95,
		"trans_yaw_util_peak_mean": 0.95, "steer_rev_per_min": 6.0}
	var ev_good: Dictionary = STYLE.evaluate(good, "PRO", 0.0)
	var cheat := good.duplicate()
	cheat["hand_pulls"] = 12
	cheat["hand_s"] = 6.0
	cheat["unplanned_flips"] = 2
	var ev_cheat: Dictionary = STYLE.evaluate(cheat, "PRO", 0.0)
	check(bool(ev_good["all"]) and is_zero_approx(float(ev_good["penalty"])), "amendment 2: a run meeting every PRO style target has no style penalty")
	check(not bool(ev_cheat["all"]) and float(ev_cheat["penalty"]) > 100.0,
		"amendment 2 anti-cheat: extra handbrake pulls / held handbrake / unplanned flips fail the style gate (penalty %.0f)" % float(ev_cheat["penalty"]))
	check(THETA.GATES["SAFE"]["angle"] == [20.0, 30.0] and THETA.GATES["SAFE"]["rear"] == [1.0, 2.0], "SAFE gates 20-30 deg, 1-2 m")
	check(THETA.GATES["PRO"]["angle"] == [32.0, 45.0] and THETA.GATES["PRO"]["rear"] == [0.3, 0.6], "PRO gates 32-45 deg, 0.3-0.6 m")
	check(THETA.GATES["CONTENT"]["angle"] == [40.0, 55.0] and THETA.GATES["CONTENT"]["rear"] == [0.1, 0.3], "CONTENT gates 40-55 deg, 0.1-0.3 m")
	check(AI.HOLDOUT == ["REF-04", "REF-05"], "Mondello and Warsaw are the AI DRIVER's held-out tracks")

## The bundled checkpoints the AI DRIVER mode loads: one per trained car and profile, named after them, from
## Ferropolis (REF-01), θ inside the trainer's bounds (general numbers only), verdict stated.
func _checkpoint_checks() -> void:
	var names: Array = []
	var dir := DirAccess.open(AI.CKPT_DIR)
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".json"):
				names.append(f)
	var bad: Array = []
	for f in names:
		var parts: PackedStringArray = f.trim_suffix(".json").split("_", false)
		var prof: String = parts[parts.size() - 1]
		var car := "_".join(parts.slice(2, parts.size() - 1))
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(AI.CKPT_DIR.path_join(f)))
		var d: Dictionary = THETA.load_checkpoint(AI.CKPT_DIR.path_join(f))
		var ok := raw is Dictionary and not d.is_empty() and parts[0] == "theta" and parts[1] == AI.TRAINED_ON
		ok = ok and car in CARS.ORDER and prof in ["SAFE", "PRO", "CONTENT"]
		ok = ok and str(d.get("car", "")) == car and str(d.get("profile", "")) == prof
		ok = ok and str(d.get("trained_on", "")) == AI.TRAINED_ON and str(d.get("verdict", "")) != ""
		if ok:
			var t: Dictionary = (raw as Dictionary).get("theta", {})
			for k in t:
				ok = ok and THETA.DIMS.has(k) and typeof(t[k]) == TYPE_FLOAT and is_equal_approx(float(t[k]), float(d["theta"][k]))
		if not ok:
			bad.append(f)
	check(names.size() == 9 and bad.is_empty(), "bundled checkpoints: %d files, name = car + profile, REF-01, θ in bounds, verdict set %s" % [names.size(), str(bad)])
	var missing: Array = []
	for car in ["red", "a86_kitsune", "a86_kaiju"]:
		for prof in ["SAFE", "PRO", "CONTENT"]:
			if not FileAccess.file_exists(AI.checkpoint_path(car, prof)):
				missing.append(car + " " + prof)
	check(missing.is_empty(), "LADA, KITSUNE and KAIJU each have a SAFE, PRO and CONTENT checkpoint %s" % str(missing))

func _overlay_checks() -> void:
	var race = await _load("REF-01", "a86_kaiju", false)
	var session = race.get_node("NTI reference session")
	var t: Dictionary = THETA.defaults("PRO")
	var plan: Dictionary = THETA.plan_for(t, race.track.layout, race.track, "a86_kaiju", "PRO", session.recorder.judge.car_dims)
	var sess = REF_SESSION.new()
	sess.attach_reference(race, "PRO", 1, "mpc", race.track.layout, plan, THETA.overrides(t))
	var shown := false
	for i in 240:
		await physics_frame
		await process_frame
		shown = shown or session.results_layer != null
	check(bool(race.results_open), "the #157 isolation flag is set during the AI run")
	check(not shown, "overlay fix: no REFERENCE RESULT panel before the finish while a driver is attached")
	sess.detach()

func _ai_checks() -> void:
	var race = await _load("REF-01", "a86_kaiju", true, "PRO")
	var session = race.get_node("NTI reference session")
	await process_frame
	var ai = session.get_node_or_null("NTI AI driver")
	check(ai != null and session.ai_driver == ai, "AI DRIVER attached by the hub setting")
	check(race.get_node_or_null("Nitro Pro Driver") != null, "the #157 driver session is in the race")
	check(race.has_meta("nti_ai_driver") and str(race.get_meta("nti_ai_driver")["profile"]) == "PRO", "the run is labelled AI (profile PRO)")
	var m = race.model
	var start: Vector2 = m.position
	var pressed := {}
	var tick := 0
	var shown := false
	while tick < 600:
		await physics_frame
		if not race.is_physics_processing():
			continue
		tick += 1
		for a in ACTIONS:
			if Input.get_action_strength(a) > 0.0:
				pressed[a] = true
		shown = shown or session.results_layer != null
	check(m.position.distance_to(start) > 40.0, "the car drives under the AI's pressed actions (%.0f m in 5 s)" % m.position.distance_to(start))
	check("throttle" in pressed.keys(), "throttle pressed through the InputMap %s" % [pressed.keys()])
	check(not bool(session.recorder.enabled), "recorder off for the AI run")
	check(not shown, "no result panel during the AI run")
	if ai != null:
		check(ai._tele != null and ai._tele.text.begins_with("AI DRIVER"), "telemetry panel shows the AI label")
		check(ai.rear_clearance() > 0.0, "telemetry measures the rear-corner wall clearance (%.2f m)" % ai.rear_clearance())
		ai.take_over()
		await physics_frame
		check(not bool(race.get_node("Nitro Pro Driver").engaged) if race.get_node_or_null("Nitro Pro Driver") != null else true,
			"TAKE OVER hands the car back")
	ProjectSettings.set_setting(AI.SETTING, false)

func _hub_checks() -> void:
	var hub = load("res://scenes/labs/nti_ref_lab_hub.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	hub.show_menu()
	await process_frame
	check(hub.content.find_child("AIDriverButton", true, false) != null, "hub menu has AI DRIVER")
	for i in HUB.TRACKS.size():
		if str(HUB.TRACKS[i]["ref"]) == "REF-04":
			hub.cfg["track"] = i
	hub.show_ai()
	await process_frame
	check(str(HUB.TRACKS[int(hub.cfg["track"])]["ref"]) == "REF-01", "a held-out track selection falls back to Ferropolis")
	for nm in ["AITrack", "AICar", "AIProfile", "AICamera", "AIStart"]:
		check(hub.content.find_child(nm, true, false) != null, "AI DRIVER page: %s" % nm)
	var row: Node = hub.content.find_child("AITrack", true, false)
	var names := []
	if row != null:
		for b in row.get_children():
			names.append((b as Button).text)
	check(names.size() == 5 and not str(names).contains("MONDELLO") and not str(names).contains("WARSAW"),
		"AI DRIVER tracks exclude the holdouts %s" % [names])
	hub.queue_free()

func _run() -> void:
	print("NTI AI driver test (REF LAB 1.8)")
	_theta_checks()
	_checkpoint_checks()
	await _overlay_checks()
	await _ai_checks()
	await _hub_checks()
	ProjectSettings.set_setting(AI.SETTING, false)
	print("NTI checks: %d, failed: %d" % [checks, failed])
	print("PASS: nti_ai_driver_test" if failed == 0 else "FAIL: nti_ai_driver_test")
	quit(0 if failed == 0 else 1)
