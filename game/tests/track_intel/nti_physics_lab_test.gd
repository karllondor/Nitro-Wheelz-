extends SceneTree
## REF LAB 1.9 (#164 / #161 / #157) · PHYSICS EXPERIMENT 1.0 - the PHYSICS LAB.
##   1. catalogue: A STOCK changes nothing; every other variant changes exactly the parameters it lists (all other
##      production parameters of the configured car stay equal); the ceiling variants keep every property through
##      the script swap; B / C scale the production yaw ceiling by exactly 1.15 / 1.30 at every speed;
##   2. physics honesty: below the ceiling a C car and a STOCK car step identically (a limit, not a force); D never
##      opens on a grip slalom or a held drift, opens on a change of drift direction, cannot be kept open by an
##      oscillating stick; same inputs = same trace (deterministic);
##   3. the AI's predictor mirrors the race car's variant (and stays the plain production model on STOCK);
##   4. LAB race: the selected variant is applied to the race car, shown on the card, written into the run manifest
##      (top level always; the hashed physics config only for a non-STOCK variant); playback guard;
##   5. hub: PHYSICS LAB page (A-D, ADVANCED E-J, RESET TO STOCK, technical panel, telemetry OFF by default),
##      heading REF LAB 1.9, the active variant shown on the menu, DRIVE and AI DRIVER pages.
##   godot --headless --fixed-fps 120 --audio-driver Dummy --path game --script res://tests/track_intel/nti_physics_lab_test.gd
const PHYS = preload("res://scripts/track_intel/physics/nti_lab_physics.gd")
const LAB_MODEL = preload("res://scripts/track_intel/physics/nti_lab_drive_model.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const STYLE_CTRL = preload("res://scripts/track_intel/driver/nti_style_controller.gd")
const AI = preload("res://scripts/track_intel/driver/nti_ref_ai_driver.gd")
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const DT := 1.0 / 240.0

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

func _car(variant := "a86_kaiju"):
	var m = NitroDriveModel.new()
	CARS.configure_model(m, variant)
	return m

func _params(m) -> Dictionary:
	var d := {}
	for k in NitroDriveModel.TUNABLE + NitroDriveModel.OPTIONAL_SLIDE_TUNABLES:
		d[k] = float(m.get(k))
	d["drag_knee_mps"] = float(m.drag_knee_mps)
	d["drag_high_scale"] = float(m.drag_high_scale)
	return d

func _catalogue_checks() -> void:
	var a = _car()
	var rep: Dictionary = PHYS.apply(a, "A")
	check(rep["changed"].is_empty() and a.get_script() != LAB_MODEL and _params(a) == _params(_car()), "A STOCK changes nothing (same script, same numbers)")
	check(PHYS.order().size() == 19 and PHYS.order()[0] == "A" and PHYS.order()[-1] == "J", "catalogue: A-D + 14 advanced + J (%d)" % PHYS.order().size())
	for id in PHYS.order():
		var base = _car()
		var before := _params(base)
		var r: Dictionary = PHYS.apply(base, id)
		var after := _params(base)
		var d: Dictionary = PHYS.info(id)
		var listed: Array = (d.get("scale", {}) as Dictionary).keys() + (d.get("set", {}) as Dictionary).keys()
		var ok := true
		for k in before:
			if listed.has(k):
				ok = ok and not is_equal_approx(before[k], after[k])
			else:
				ok = ok and before[k] == after[k]
		var ceiling: bool = float(d.get("ceiling", 1.0)) != 1.0 or float(d.get("adaptive", 0.0)) > 0.0
		ok = ok and (base.get_script() == LAB_MODEL) == ceiling
		ok = ok and str(r["variant"]) == id and str(r.get("note", "")) == ""
		check(ok, "%s %s: changes only %s%s" % [id, d["label"], listed, " + yaw ceiling (LAB subclass)" if ceiling else ""])
	# no variant touches grip or engine power except I (power in a slide, declared) - the hidden-change guard
	var grip_power := ["front_grip", "rear_grip", "rear_slide_grip", "handbrake_grip", "drive_accel", "top_speed_mps", "brake_accel"]
	var hidden := []
	for id in PHYS.order():
		var d2: Dictionary = PHYS.info(id)
		for k in (d2.get("scale", {}) as Dictionary).keys() + (d2.get("set", {}) as Dictionary).keys():
			if grip_power.has(k):
				hidden.append("%s:%s" % [id, k])
	check(hidden.is_empty(), "no variant changes tyre grip, drive force, brake or top speed %s" % [hidden])
	# the script swap keeps every property of the configured car (handling + state)
	var s = _car()
	s.reset(Vector2(3, 4), 0.7)
	s.velocity = Vector2(5, -12)
	s.yaw_rate = 0.4
	var keep := _params(s)
	PHYS.apply(s, "C")
	check(s.get_script() == LAB_MODEL and _params(s) == keep and s.position == Vector2(3, 4) and is_equal_approx(s.heading, 0.7)
		and s.velocity == Vector2(5, -12) and is_equal_approx(s.yaw_rate, 0.4) and s is NitroDriveModel, "script swap keeps every handling number and the state")
	# B / C: exactly x1.15 / x1.30 of the production ceiling at every speed and slide
	var ref = _car()
	var ok_bc := true
	for id in ["B", "C"]:
		var m = _car()
		PHYS.apply(m, id)
		var f: float = 1.15 if id == "B" else 1.30
		for v in [2.0, 6.0, 12.0, 20.0, 30.0, 45.0]:
			for sl in [0.0, 0.5, 1.0]:
				ok_bc = ok_bc and is_equal_approx(m._yaw_rate_limit(v, sl), ref._yaw_rate_limit(v, sl) * f)
	check(ok_bc, "B / C ceiling = production ceiling x1.15 / x1.30 (2-45 m/s, slide 0-1)")
	# J COMBINED = D (adaptive ceiling, no static scale) + E2 (front lock at speed x1.30), nothing else
	var j = _car()
	PHYS.apply(j, "J")
	check(j.get_script() == LAB_MODEL and is_equal_approx(j.yaw_ceiling_scale, 1.0) and is_equal_approx(j.adaptive_gain, 0.30)
		and is_equal_approx(j.steer_lock_mid_deg, ref.steer_lock_mid_deg * 1.30) and is_equal_approx(j.steer_lock_high_deg, ref.steer_lock_high_deg * 1.30)
		and is_equal_approx(j.steer_lock_rest_deg, ref.steer_lock_rest_deg) and is_equal_approx(j._yaw_rate_limit(20.0, 0.5), ref._yaw_rate_limit(20.0, 0.5)),
		"J COMBINED = D adaptive +30% (gate closed: production ceiling) + E2 lock at speed x1.30, lock at rest unchanged")
	check(PHYS.playback_allowed("C", "C") and not PHYS.playback_allowed("C", "A") and not PHYS.playback_allowed("A", "D"),
		"playback guard: a recording replays only under its own variant")

## Drive a model through a scripted input sequence: [[seconds, steer, gas, brake, handbrake], ...]
func _drive(m, seq: Array, v0 := 22.0) -> Dictionary:
	m.reset(Vector2.ZERO, 0.0)
	m.velocity = Vector2(0, -v0)
	var trace := []
	var max_yaw := 0.0
	var max_gate := 0.0
	for seg in seq:
		var n: int = int(round(float(seg[0]) / DT))
		for i in n:
			var st: float = float(seg[1])
			if seg.size() > 5:
				st = float(seg[1]) * (1.0 if (i / int(seg[5])) % 2 == 0 else -1.0)    # oscillating stick
			m.step(DT, st, float(seg[2]), float(seg[3]), float(seg[4]))
			max_yaw = maxf(max_yaw, absf(m.yaw_rate))
			if m.get("gate") != null:
				max_gate = maxf(max_gate, float(m.gate))
			if i % 24 == 0:
				trace.append([snappedf(m.position.x, 0.0001), snappedf(m.position.y, 0.0001), snappedf(m.heading, 0.0001)])
	return {"hash": JSON.stringify(trace).sha256_text(), "max_yaw": max_yaw, "max_gate": max_gate,
		"episodes": int(m.get("episodes")) if m.get("episodes") != null else 0, "drift": m.drift_angle}

func _honesty_checks() -> void:
	# gentle grip driving: the ceiling never binds, so C (a limit) changes nothing
	var gentle := [[1.0, 0.0, 0.5, 0.0, 0.0], [1.5, 0.15, 0.4, 0.0, 0.0], [1.5, -0.15, 0.4, 0.0, 0.0]]
	var s: Dictionary = _drive(_car(), gentle)
	var cm = _car()
	PHYS.apply(cm, "C")
	var c: Dictionary = _drive(cm, gentle)
	check(s["hash"] == c["hash"], "below the ceiling C steps exactly like STOCK (a limit, never a force)")
	# a full drift entry and change of direction: the extra room is used only when the tyres demand it
	# 65 km/h: DRIFT pull to the right, hold it on part throttle, lift and steer full left through the change
	var swing := [[0.3, 0.0, 0.4, 0.0, 0.0], [0.3, 1.0, 0.0, 0.0, 1.0], [1.4, 0.5, 0.3, 0.0, 0.0], [1.2, -1.0, 0.0, 0.0, 0.0], [1.0, -0.5, 0.3, 0.0, 0.0]]
	var s2: Dictionary = _drive(_car(), swing, 18.0)
	var cm2 = _car()
	PHYS.apply(cm2, "C")
	var c2: Dictionary = _drive(cm2, swing, 18.0)
	check(float(c2["max_yaw"]) > float(s2["max_yaw"]) + 0.01, "C: identical aggressive inputs use more yaw (%.0f vs %.0f deg/s)" % [rad_to_deg(c2["max_yaw"]), rad_to_deg(s2["max_yaw"])])
	# D on a grip slalom (no drift): never opens
	var dm = _car()
	PHYS.apply(dm, "D")
	var sl: Dictionary = _drive(dm, [[0.6, 0.0, 0.5, 0.0, 0.0], [3.0, 0.7, 0.4, 0.0, 0.0, 60]], 18.0)
	check(int(sl["episodes"]) == 0 and float(sl["max_gate"]) == 0.0, "D: a grip slalom at 65 km/h never opens the gate (%d episodes)" % int(sl["episodes"]))
	# D on a held drift (no change of direction): never opens
	var dm2 = _car()
	PHYS.apply(dm2, "D")
	var held: Dictionary = _drive(dm2, [[0.5, 0.0, 0.6, 0.0, 0.0], [0.35, 1.0, 0.0, 0.0, 1.0], [3.0, 0.6, 0.85, 0.0, 0.0]])
	check(int(held["episodes"]) == 0 and absf(float(held["drift"])) > 10.0, "D: a held drift (%.0f deg) never opens the gate" % float(held["drift"]))
	# D on a change of direction: opens once, and the extra room is used
	var dm3 = _car()
	PHYS.apply(dm3, "D")
	var dd: Dictionary = _drive(dm3, swing, 18.0)
	check(int(dd["episodes"]) == 1 and float(dd["max_gate"]) > 0.99, "D: a change of drift direction opens the gate once (%d)" % int(dd["episodes"]))
	check(int(dm3.boosted_ticks) > 0 and float(dd["max_yaw"]) > float(s2["max_yaw"]), "D: the extra yaw room is used in the swing (%d sub-steps)" % int(dm3.boosted_ticks))
	# D with an oscillating stick inside a drift: bounded by the refractory / repeat rule
	var dm4 = _car()
	PHYS.apply(dm4, "D")
	var osc: Dictionary = _drive(dm4, [[0.5, 0.0, 0.6, 0.0, 0.0], [0.35, 1.0, 0.0, 0.0, 1.0], [1.2, 0.6, 0.85, 0.0, 0.0], [4.0, 1.0, 0.7, 0.0, 0.0, 30]])
	check(int(osc["episodes"]) <= 4, "D: 4 s of an oscillating stick (8 reversals/s) opens at most 4 episodes (%d)" % int(osc["episodes"]))
	# deterministic
	var dm5 = _car()
	PHYS.apply(dm5, "D")
	check(_drive(dm5, swing, 18.0)["hash"] == dd["hash"], "D: same inputs, same trace")

func _load(car: String, variant: String, ai: bool) -> Node:
	ProjectSettings.set_setting("nitro/selected_track", HUB.TRACKS[5]["path"])
	ProjectSettings.set_setting("nitro/car_variant", car)
	ProjectSettings.set_setting("nitro/ref_lab/recorder", false)
	ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
	ProjectSettings.set_setting(AI.SETTING, ai)
	ProjectSettings.set_setting(AI.SETTING_PROFILE, "PRO")
	PHYS.select(variant)
	change_scene_to_file(RACE_SCENE)
	await scene_changed
	var race = current_scene
	var session = race.get_node("NTI reference session")
	var t0 := Time.get_ticks_msec()
	while not session.built and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	return race

func _race_checks() -> void:
	check(str(HUB.TRACKS[5]["ref"]) == "REF-01", "race checks run on Ferropolis (REF-01)")
	var race = await _load("a86_kaiju", "A", false)
	var session = race.get_node("NTI reference session")
	await process_frame
	check(race.model.get_script() != LAB_MODEL and str(session.physics_lab["variant"]) == "A", "STOCK race: the production model, nothing applied")
	var man_a: Dictionary = session.recorder._manifest("TEST", {}, {}, "")
	check(str(man_a["physics_lab"]["variant"]) == "A" and not (man_a["physics_config"] as Dictionary).has("physics_lab"),
		"STOCK manifest: variant A recorded, hashed physics config unchanged")
	session._update_hud()
	check(session.phys_label.text.begins_with("PHYSICS A STOCK"), "race card shows the variant (%s)" % session.phys_label.text)
	race = await _load("a86_kaiju", "C", false)
	session = race.get_node("NTI reference session")
	await process_frame
	check(race.model.get_script() == LAB_MODEL and is_equal_approx(float(race.model.yaw_ceiling_scale), 1.30), "C race: the race car runs the LAB ceiling x1.30")
	var man_c: Dictionary = session.recorder._manifest("TEST", {}, {}, "")
	check(str(man_c["physics_lab"]["variant"]) == "C" and str(man_c["physics_config"]["physics_lab"]["variant"]) == "C"
		and str(man_c["physics_config_sha256"]) != str(man_a["physics_config_sha256"]), "C manifest: variant in the run and in the hashed physics config")
	session._update_hud()
	check(session.phys_label.text.begins_with("PHYSICS C EXTREME +30%"), "race card shows C (%s)" % session.phys_label.text)
	# AI DRIVER on D: the driver's predictor mirrors the car
	race = await _load("a86_kaiju", "D", true)
	session = race.get_node("NTI reference session")
	for i in 30:
		await physics_frame
	var ai = session.get_node_or_null("NTI AI driver")
	var sim = ai.drv.ctrl.sim if ai != null and ai.drv != null and ai.drv.ctrl != null else null
	check(sim != null and sim.get_script() == LAB_MODEL and is_equal_approx(float(sim.adaptive_gain), 0.30) and race.model.get_script() == LAB_MODEL,
		"AI DRIVER on D: race car and the driver's predictor both run D")
	if ai != null:
		ai.take_over()
	ProjectSettings.set_setting(AI.SETTING, false)
	# STOCK AI: plain production predictor
	race = await _load("a86_kaiju", "A", true)
	session = race.get_node("NTI reference session")
	for i in 30:
		await physics_frame
	ai = session.get_node_or_null("NTI AI driver")
	sim = ai.drv.ctrl.sim if ai != null and ai.drv != null and ai.drv.ctrl != null else null
	check(sim != null and sim.get_script() != LAB_MODEL, "AI DRIVER on STOCK: the production predictor")
	if ai != null:
		ai.take_over()
	ProjectSettings.set_setting(AI.SETTING, false)
	PHYS.reset_to_stock()

func _hub_checks() -> void:
	PHYS.reset_to_stock()
	ProjectSettings.set_setting(PHYS.SETTING_TELEMETRY, false)
	change_scene_to_file("res://scenes/labs/nti_ref_lab_hub.tscn")
	await scene_changed
	var hub = current_scene
	await process_frame
	hub.show_menu()
	var head := str(hub.content.get_child(0).find_children("*", "Label", true, false).map(func(l): return l.text))
	check(head.contains("REF LAB 1.9"), "hub heading REF LAB 1.9")
	check(hub.content.find_child("PhysicsLabButton", true, false) != null and hub.content.find_child("PhysicsBadge", true, false) != null,
		"menu: PHYSICS LAB entry and the active-variant badge")
	hub.show_physics()
	for nm in ["PhysicsBasic", "PhysicsAdvancedToggle", "PhysicsReset", "PhysicsTechLines", "PhysicsDrive", "PhysicsAI"]:
		check(hub.content.find_child(nm, true, false) != null, "PHYSICS LAB page: %s" % nm)
	var basic: Node = hub.content.find_child("PhysicsBasic", true, false)
	check(basic != null and basic.get_child_count() == 4 and (basic.get_child(0) as Button).text == "A STOCK", "basic selector A-D, STOCK first")
	check(not PHYS.telemetry_on() and not bool(hub.cfg["phys_tel"]), "physics telemetry OFF by default")
	(basic.get_child(2) as Button).emit_signal("pressed")
	check(PHYS.current() == "C", "selecting C sets the variant")
	var tech: Label = hub.content.find_child("PhysicsTechLines", true, false)
	check(tech != null and tech.text.contains("yaw ceiling scale") and tech.text.contains("1.3"), "technical panel lists the changed parameter (%s)" % (tech.text if tech != null else ""))
	(hub.content.find_child("PhysicsAdvancedToggle", true, false) as Button).emit_signal("pressed")
	var adv: Node = hub.content.find_child("PhysicsAdvanced", true, false)
	check(adv != null and adv.get_child_count() == 15, "ADVANCED selector E1-I3 + J (%d)" % (adv.get_child_count() if adv != null else 0))
	(adv.get_child(4) as Button).emit_signal("pressed")
	check(PHYS.current() == "G1", "advanced selection G1")
	var tech2: Label = hub.content.find_child("PhysicsTechLines", true, false)
	check(tech2 != null and tech2.text.contains("yaw_torque_gain"), "technical panel G1: %s" % (tech2.text if tech2 != null else ""))
	(hub.content.find_child("PhysicsReset", true, false) as Button).emit_signal("pressed")
	check(PHYS.current() == "A", "RESET TO STOCK")
	PHYS.select("B")
	hub.show_ai()
	var badge: Label = hub.content.find_child("PhysicsBadge", true, false)
	check(badge != null and badge.text.contains("B SPORT +15%"), "AI DRIVER page shows the active variant (%s)" % (badge.text if badge != null else ""))
	hub.show_pack()
	badge = hub.content.find_child("PhysicsBadge", true, false)
	check(badge != null and badge.text.contains("B SPORT"), "DRIVE page shows the active variant")
	PHYS.reset_to_stock()

func _run() -> void:
	print("NTI physics LAB test (REF LAB 1.9)")
	_catalogue_checks()
	_honesty_checks()
	await _race_checks()
	await _hub_checks()
	PHYS.reset_to_stock()
	print("NTI checks: %d, failed: %d" % [checks, failed])
	print("PASS: nti_physics_lab_test" if failed == 0 else "FAIL: nti_physics_lab_test")
	quit(0 if failed == 0 else 1)
