extends SceneTree
## #161 Phase D (REF LAB 1.6) · PRO driver practice and assessment on a reference track, in the REAL race scene.
## Every run: the hub's settings, the real nti_ref_race scene (normal start placement, walls, judge), the driver
## node pressing the InputMap actions (nti_ref_driver.gd). After each tick a post node reads what happened (car
## pose, angle, speed, body clearance to the walls with the track's own geometry, the reference judge).
## Practice = repeat runs; after each run the plan's line moves by the measured target errors (ILC), the official
## targets never move. The old Pro Driver (#157, ba68540, pro_session.gd) can drive the same scene for comparison.
##
##   godot --headless --fixed-fps 120 --audio-driver Dummy --path game --script <abs>/tools/track_intel/driver/ref_train.gd -- \
##       --track REF-01 --cars red,a86_kitsune --mode baseline|practice|assess|old [--runs 12] [--beta 38] [--out dir]
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const DRIVER = preload("res://scripts/track_intel/driver/nti_ref_driver.gd")
const PLAN = preload("res://scripts/track_intel/driver/nti_ref_plan.gd")
const SCORE = preload("res://scripts/track_intel/reference/nti_reference_score.gd")
const CTRL = preload("res://scripts/track_intel/academy/nti_drift_controller.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const MAPS := "res://../docs/dev/track_intel/academy/phase_c/drift_maps.json"
const CAR_KEYS := {"red": "lada_red", "a86_kitsune": "kitsune", "a86_kaiju": "kaiju_before"}
const SPIN_DEG := 115.0
const C_SAFE := 0.20          # body clearance the practice keeps from any wall (m)
const OZ_GAP := 0.45          # rear-bumper gap to the zone edge the practice aims at (judge: <= 0.5 m = full quality)

var out_dir := ""

func _arg(n: String, fallback := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(n)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
	_go.call_deferred()

## Amendment 1 section D: REF-04 Mondello and REF-05 Warsaw are unseen holdouts. No run, no tuning, no
## evaluation on them in this iteration: the trainer refuses them outright.
const HOLDOUT := ["REF-04", "REF-05"]

func _track(ref: String) -> Dictionary:
	if ref in HOLDOUT:
		push_error("%s is a holdout track (amendment 1, section D): refused" % ref)
		print("HOLDOUT REFUSED %s" % ref)
		quit(2)
		return {}
	for t in HUB.TRACKS:
		if str(t["ref"]) == ref:
			return t
	return {}

func _gains(car: String, setup := "stock") -> Dictionary:
	var p := ProjectSettings.globalize_path("res://").path_join("../docs/dev/track_intel/academy/phase_c/drift_maps.json")
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	var key := "%s__%s" % [CAR_KEYS.get(car, car), setup]
	if d is Dictionary and d.get("configs", {}).has(key):
		return (d["configs"][key]["gains"] as Dictionary).duplicate()
	return CTRL.DEFAULT_GAINS.duplicate()

func _load(track: Dictionary, car: String) -> Node:
	ProjectSettings.set_setting("nitro/selected_track", track["path"])
	ProjectSettings.set_setting("nitro/car_variant", car)
	ProjectSettings.set_setting("nitro/ref_lab/recorder", false)
	ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
	# REF LAB 1.9 PHYSICS EXPERIMENT 1.0: the LAB physics variant of this run (A STOCK unless --physics is given)
	ProjectSettings.set_setting("nitro/ref_lab/physics", _arg("--physics", "A"))
	change_scene_to_file(RACE_SCENE)
	await scene_changed
	var race = current_scene
	var session = race.get_node("NTI reference session")
	var t0 := Time.get_ticks_msec()
	while not session.built and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	return race

## The judge's footprint of the loaded car (race scale).
func _dims(race) -> Dictionary:
	return race.get_node("NTI reference session").recorder.judge.car_dims

## One run with a driver already attached (or the old session). Returns the measured result.
func _measure(race, label: String, timeout_s := 150.0, stop_on_contact := false) -> Dictionary:
	var session = race.get_node("NTI reference session")
	var judge = session.recorder.judge
	var track = race.track
	var layout = track.layout
	var m = race.model
	var rows := []               # per tick (post-state): s, d, beta, v, clearance, anchor gaps
	var min_clear := INF
	var min_clear_s := 0.0
	var spin := false
	var stuck_t := 0.0
	var reversed := false
	var t := 0.0
	var wall0: int = int(race.wall_collision_count)
	var hash_rows := []
	var tick := 0
	var contact_end := false
	var started_ms := Time.get_ticks_msec()
	# amendment 2 (V3 style): the game's own engine model (engine_synth.gd: gear table, revs from speed, throttle and
	# tyre slip - the numbers the HUD tachometer and the stock engine sound use) fed with the real inputs, read only
	var eng := NitroEngineSynth.new()
	eng.apply_profile(CARS_T.engine(str(ProjectSettings.get_setting("nitro/car_variant", "red"))))
	while t < timeout_s:
		await physics_frame
		if not race.is_physics_processing():
			continue
		t += 1.0 / 120.0
		tick += 1
		var pos: Vector2 = m.position
		var probes := PackedVector2Array()
		var fwd := Vector2(sin(m.heading), -cos(m.heading))
		var rgt := Vector2(cos(m.heading), sin(m.heading))
		for o in track.BODY_PROBES:
			probes.append(pos + fwd * (o.x * track.body_half_length) + rgt * (o.y * track.body_half_width))
		var hint: int = int(track.sample_info(pos)["index"])
		var clear: float = track.wall_clearance_min(probes, hint)
		var s: float = judge.s
		# amendment 1 (option B): the rear corners and the rear bumper centre to the real wall, per road side
		var fr: Dictionary = layout.frame_at(s)
		var rc_r := 99.0
		var rc_l := 99.0
		for pi in range(probes.size()):
			if track.BODY_PROBES[pi].x > -0.99:
				continue
			var q: Vector2 = probes[pi]
			var qd: float = (q - Vector2(fr["p"])).dot(Vector2(fr["n"]))
			var qc: float = track.wall_clearance_min(PackedVector2Array([q]), hint)
			if qd >= 0.0:
				rc_r = minf(rc_r, qc)
			else:
				rc_l = minf(rc_l, qc)
		if clear < min_clear:
			min_clear = clear
			min_clear_s = s
		var pl := [0.0, 0.0, 0.0]
		if _diag_sess != null and is_instance_valid(_diag_sess) and _diag_sess.plan != null:
			var rk: int = _diag_sess.route.index_of_s(s)
			pl = [_diag_sess.plan.line_n[rk], _diag_sess.plan.beta_ref[rk], _diag_sess.plan.v_ref[rk]]
		# amendment 2: the inputs the race reads (InputMap, as NitroProInput.read() / race.gd), yaw rate, engine revs
		var u_in: Vector4 = NitroProInput.read()
		eng.set_state(m.speed_kmh(), u_in.y, NitroDriveAudio.tyre_slip_from(m.speed_kmh(), m.drift_angle, u_in.w), 1.0 / 120.0)
		rows.append([s, judge.d, m.drift_angle, m.speed_mps(), clear, pos.x, pos.y, m.heading, rc_r, rc_l, pl[0], pl[1], pl[2],
			snappedf(u_in.x, 0.001), snappedf(u_in.y, 0.001), snappedf(u_in.z, 0.001), snappedf(u_in.w, 0.001),
			rad_to_deg(m.yaw_rate), eng.rpm, eng.gear, t, _yaw_ceiling_dps(m), _gate(m), _stock_ceiling_dps(m)])
		if tick % 12 == 0:
			hash_rows.append([snappedf(pos.x, 0.001), snappedf(pos.y, 0.001), snappedf(m.drift_angle, 0.01)])
		if absf(m.drift_angle) >= SPIN_DEG:
			spin = true
			break
		if race.race_started and m.velocity.dot(Vector2(sin(m.heading), -cos(m.heading))) < -0.5:
			reversed = true
		stuck_t = stuck_t + 1.0 / 120.0 if m.speed_mps() < 1.0 and race.race_started else 0.0
		if stuck_t > 3.0 or race.finished:
			break
		if stop_on_contact and (clear <= 0.03 or int(race.wall_collision_count) > wall0):
			contact_end = true
			break
	var rep: Dictionary = SCORE.compute(judge)
	var zones := []
	for i in range(judge.zone_state.size()):
		var st: Dictionary = judge.zone_state[i]
		var z: Dictionary = layout.zones[i]
		zones.append({"id": z["id"], "kind": z["kind"], "entered": st["entered"], "quality": snappedf(float(st["score"]), 0.001),
			"min_edge_m": snappedf(float(st["min_edge_m"]), 0.01) if float(st["min_edge_m"]) < INF else null,
			"min_dist_m": snappedf(float(st["min_dist_m"]), 0.01) if float(st["min_dist_m"]) < INF else null,
			"angle_mean_deg": _zone_angle(rows, z)})
	var r := {"label": label, "finished": bool(race.finished) and judge.finished, "spin": spin, "stuck": stuck_t > 3.0, "contact_end": contact_end,
		"reversed": reversed, "max_abs_angle_deg": _max_angle(rows, layout.scoring_s, layout.finish_s),
		"oz_angle_mean_deg": _oz_angle(rows, layout),
		"sim_s": snappedf(t, 0.01), "wall_s": snappedf((Time.get_ticks_msec() - started_ms) / 1000.0, 0.01),
		"wall_contacts": int(race.wall_collision_count) - wall0, "judge_contacts": int(judge.contacts),
		"min_clearance_m": snappedf(min_clear, 0.01), "min_clearance_s": snappedf(min_clear_s, 0.1),
		"score": rep.get("total", 0.0), "score_status": rep.get("status", ""), "line_pts": rep["line"]["points"],
		"angle_pts": rep["angle"]["points"], "style_pts": rep["style"]["points"], "max_angle_deg": rep["angle"]["max_angle_deg"],
		"scoring_angle_mean_deg": _mean_angle(rows, layout.scoring_s, layout.finish_s),
		"mean_speed_kmh": _mean_speed(rows, layout.scoring_s, layout.finish_s), "zones": zones,
		"hash": JSON.stringify(hash_rows).sha256_text()}
	r["rows"] = rows
	return r

func _zone_angle(rows: Array, z: Dictionary) -> float:
	var a := 0.0
	var n := 0
	var lo: float = float(z["s0"]) if z["kind"] == "OZ" else float(z["s"]) - 6.0
	var hi: float = float(z["s1"]) if z["kind"] == "OZ" else float(z["s"]) + 6.0
	for r in rows:
		if float(r[0]) >= lo and float(r[0]) <= hi:
			a += absf(float(r[2]))
			n += 1
	return snappedf(a / maxf(1.0, n), 0.1)

func _max_angle(rows: Array, lo: float, hi: float) -> float:
	var a := 0.0
	for r in rows:
		if float(r[0]) >= lo and float(r[0]) <= hi:
			a = maxf(a, absf(float(r[2])))
	return snappedf(a, 0.1)

## Mean |angle| over all Outer Zone windows together (every tick inside any OZ window counts once).
func _oz_angle(rows: Array, layout) -> float:
	var a := 0.0
	var n := 0
	for r in rows:
		var s: float = float(r[0])
		for z in layout.zones:
			if z["kind"] == "OZ" and s >= float(z["s0"]) and s <= float(z["s1"]):
				a += absf(float(r[2]))
				n += 1
				break
	return snappedf(a / maxf(1.0, n), 0.1)

## The pre-registered gates (docs/dev/track_intel/driver/PHASE_D_PREREG.md) for one assessed run.
func _gates(r: Dictionary) -> Dictionary:
	var g := {}
	var all_in := true
	for z in r["zones"]:
		all_in = all_in and bool(z["entered"])
	g["S1"] = {"pass": bool(r["finished"]) and all_in, "value": "finished %s, zones entered %s" % [r["finished"], all_in]}
	g["S2"] = {"pass": int(r["wall_contacts"]) == 0 and int(r["judge_contacts"]) == 0,
		"value": "race walls %d, judge contacts %d, min clearance %.2f m" % [r["wall_contacts"], r["judge_contacts"], r["min_clearance_m"]]}
	g["S3"] = {"pass": not bool(r["spin"]) and not bool(r["stuck"]) and not bool(r["reversed"]),
		"value": "spin %s, stop>3s %s, reverse %s" % [r["spin"], r["stuck"], r["reversed"]]}
	var oz_ok := true
	var oz_txt := []
	for z in r["zones"]:
		if z["kind"] != "OZ":
			continue
		var e = z["min_edge_m"]
		var ok: bool = e != null and float(e) <= 0.6 and float(z["quality"]) >= 0.6
		oz_ok = oz_ok and ok
		oz_txt.append("%s %s/%.2f" % [z["id"], "-" if e == null else "%.2f" % float(e), float(z["quality"])])
	var p1: bool = float(r["oz_angle_mean_deg"]) >= 32.0 and float(r["oz_angle_mean_deg"]) <= 45.0 and float(r["max_abs_angle_deg"]) <= 55.0
	g["P1"] = {"pass": p1, "value": "OZ mean %.1f deg, max %.1f deg" % [r["oz_angle_mean_deg"], r["max_abs_angle_deg"]]}
	g["P2"] = {"pass": oz_ok, "value": "min rear-bumper gap m / quality: " + ", ".join(oz_txt)}
	var iz_ok := true
	var iz_txt := []
	for z in r["zones"]:
		if z["kind"] == "OZ":
			continue
		var d = z["min_dist_m"]
		var ok2: bool = d != null and float(d) <= 1.5 and float(z["quality"]) >= 0.6
		iz_ok = iz_ok and ok2
		iz_txt.append("%s %s/%.2f" % [z["id"], "-" if d == null else "%.2f" % float(d), float(z["quality"])])
	g["P3"] = {"pass": iz_ok, "value": "wheel distance m / quality: " + ", ".join(iz_txt)}
	return g

func _mean_angle(rows: Array, lo: float, hi: float) -> float:
	var a := 0.0
	var n := 0
	for r in rows:
		if float(r[0]) >= lo and float(r[0]) <= hi:
			a += absf(float(r[2]))
			n += 1
	return snappedf(a / maxf(1.0, n), 0.1)

func _mean_speed(rows: Array, lo: float, hi: float) -> float:
	var a := 0.0
	var n := 0
	for r in rows:
		if float(r[0]) >= lo and float(r[0]) <= hi:
			a += float(r[3])
			n += 1
	return snappedf(a / maxf(1.0, n) * 3.6, 0.1)

const REF_SESSION = preload("res://scripts/track_intel/driver/nti_ref_pro_session.gd")

## Profile numbers the briefing-aimed #157 controller runs with (reported with every result).
func _mpc_overrides() -> Dictionary:
	return {"clearance_m": float(_arg("--clear", "0.35")), "line_pull": float(_arg("--pull", "0.05"))}

func _run_new(track: Dictionary, car: String, plan: Dictionary, label: String, stop_on_contact := false) -> Dictionary:
	if _arg("--controller", "academy") == "mpc":
		return await _run_mpc(track, car, plan, label, stop_on_contact)
	var race = await _load(track, car)
	var drv = DRIVER.new()
	race.add_child(drv)
	if plan.is_empty():
		pass
	var layout = race.track.layout
	drv.setup(race, PLAN.drive_plan(plan, layout))
	var r: Dictionary = await _measure(race, label, 150.0, stop_on_contact)
	r["race"] = race
	drv.active = false
	drv.release()
	return r

func _run_mpc(track: Dictionary, car: String, plan: Dictionary, label: String, stop_on_contact := false) -> Dictionary:
	var race = await _load(track, car)
	var sess = REF_SESSION.new()
	sess.attach_reference(race, "PRO", 1, "mpc", race.track.layout, plan, _mpc_overrides())
	var r: Dictionary = await _measure(race, label, 150.0, stop_on_contact)
	r["race"] = race
	r["controller"] = "mpc (#157) + briefing plan"
	r["profile_overrides"] = _mpc_overrides()
	sess.detach()
	return r

func _run_old(track: Dictionary, car: String, profile: String, strategy: String) -> Dictionary:
	var race = await _load(track, car)
	var s = load("res://scripts/labs/pro_driver/pro_session.gd").new()
	s.attach(race, profile, 1, strategy)
	var r: Dictionary = await _measure(race, "old %s %s" % [profile, strategy])
	s.detach()
	return r

func _print(r: Dictionary) -> void:
	var z := []
	for q in r["zones"]:
		z.append("%s %.2f%s a%.0f" % [q["id"], q["quality"], "" if q["entered"] else "!", q["angle_mean_deg"]])
	print("RUN %-34s %s t=%.1fs wall=%.1fs contacts %d/%d minclr %.2f@%.0f score %.1f (%s) line %.1f angle %.1f style %.1f | mean angle %.1f max %.1f | %.0f km/h | %s" % [
		r["label"], "FIN" if r["finished"] else ("SPIN" if r["spin"] else ("STUCK" if r["stuck"] else "DNF")), r["sim_s"], r["wall_s"],
		r["wall_contacts"], r["judge_contacts"], r["min_clearance_m"], r["min_clearance_s"], r["score"], r["score_status"], r["line_pts"],
		r["angle_pts"], r["style_pts"], r["scoring_angle_mean_deg"], r["max_angle_deg"], r["mean_speed_kmh"], ", ".join(z)])


## ---------------------------------------------------------------- practice (iterative learning of the line)
const LEAD_M := 4.0
const SMOOTH_M := 4.0
const GAIN := 0.6

func _anchor_sd(layout, judge, pos: Vector2, heading: float, name: String, s_hint: float) -> Vector2:
	var a: Vector2 = judge.body_point(pos, heading, name)
	var sa: float = layout.project_window(a, s_hint - 10.0, s_hint + 10.0)
	var f: Dictionary = layout.frame_at(sa)
	return Vector2(sa, (a - Vector2(f["p"])).dot(Vector2(f["n"])))

## The lateral correction per plan station measured in one run (+ = move the car right). NAN = no data.
func _corrections(plan: Dictionary, race, rows: Array) -> PackedFloat32Array:
	var layout = race.track.layout
	var judge = race.get_node("NTI reference session").recorder.judge
	var n: int = (plan["offsets"] as PackedFloat32Array).size()
	var step: float = float(plan["step_m"])
	var from_s: float = float(plan["from_s"])
	var corr := PackedFloat32Array()
	corr.resize(n)
	corr.fill(NAN)
	var wcount := PackedFloat32Array()
	wcount.resize(n)
	wcount.fill(0.0)
	var csum := PackedFloat32Array()
	csum.resize(n)
	csum.fill(0.0)
	var last_k := -1
	for r in rows:
		var s: float = float(r[0])
		var k: int = int(round((s - from_s) / step))
		if k < 0 or k >= n:
			continue
		last_k = maxi(last_k, k)
		var d: float = float(r[1])
		var clear: float = float(r[4])
		var pos := Vector2(float(r[5]), float(r[6]))
		var heading: float = float(r[7])
		var want := 0.0
		var w := 0.0
		# Outer Zones: the briefing's anchor (rear bumper) to OZ_GAP from the zone edge
		for z in layout.zones:
			if z["kind"] != "OZ":
				continue
			var sa: Vector2 = _anchor_sd(layout, judge, pos, heading, str(z["anchor_point"]), s)
			if sa.x < float(z["s0"]) or sa.x > float(z["s1"]):
				continue
			var side: float = float(z["side"])
			var gap: float = layout.half_width_at(sa.x) - sa.y * side
			want += side * (gap - OZ_GAP)
			w += 1.0
		# Inner Zone / Touch and Go points: the anchor onto the point (lateral part of the error)
		for z in layout.zones:
			if z["kind"] == "OZ":
				continue
			var sa2: Vector2 = _anchor_sd(layout, judge, pos, heading, str(z["anchor_point"]), s)
			if absf(sa2.x - float(z["s"])) > 5.0:
				continue
			var f: Dictionary = layout.frame_at(float(z["s"]))
			var tgt_d: float = (Vector2(z["world"]) - Vector2(f["p"])).dot(Vector2(f["n"]))
			var wt: float = 1.0 - absf(sa2.x - float(z["s"])) / 5.0
			want += (tgt_d - sa2.y) * wt
			w += wt
		var c: float = 0.0
		if w > 0.0:
			c = want / w
		# walls first: keep C_SAFE of body clearance (push away from the nearer side)
		if clear < C_SAFE + 0.15:
			var away: float = -signf(d) if absf(d) > 0.3 else 0.0
			var need: float = (C_SAFE + 0.25 - clear)
			if signf(c) == -away or w == 0.0:
				c = away * need
			else:
				c = c + away * need
		csum[k] += c
		wcount[k] += 1.0
	for k in range(n):
		if wcount[k] > 0.0:
			corr[k] = csum[k] / wcount[k]
	return corr

## Smooth (gaussian over SMOOTH_M), apply LEAD_M earlier, gain; stations without data keep their offset.
func _learn(plan: Dictionary, corr: PackedFloat32Array) -> float:
	var offs: PackedFloat32Array = plan["offsets"]
	var n: int = offs.size()
	var step: float = float(plan["step_m"])
	var rad: int = int(ceil(2.5 * SMOOTH_M / step))
	var lead: int = int(round(LEAD_M / step))
	var sm := PackedFloat32Array()
	sm.resize(n)
	for k in range(n):
		var acc := 0.0
		var ws := 0.0
		for j in range(maxi(0, k - rad), mini(n, k + rad + 1)):
			if is_nan(corr[j]):
				continue
			var x: float = float(j - k) * step / SMOOTH_M
			var w: float = exp(-0.5 * x * x)
			acc += corr[j] * w
			ws += w
		sm[k] = acc / ws if ws > 0.2 else NAN
	var moved := 0.0
	for k in range(n):
		var src: int = mini(n - 1, k + lead)
		if is_nan(sm[src]):
			continue
		var dlt: float = GAIN * sm[src]
		offs[k] = clampf(offs[k] + dlt, -10.0, 10.0)
		moved = maxf(moved, absf(dlt))
	plan["offsets"] = offs
	return moved

func _practice(track: Dictionary, car: String, budget: int, beta: float, setup: String) -> Dictionary:
	var race0 = await _load(track, car)
	var plan: Dictionary = PLAN.blank(race0.track.layout, race0.track, car, setup, "PRO", beta, _gains(car, setup))
	PLAN.apply_zone_line(plan, race0.track.layout, _dims(race0))
	# --start-plan: continue an earlier practice series from its saved plan; --first numbers the runs on
	# (the 40-run budget counts every practice run of the car + setup)
	var first: int = int(_arg("--first", "1"))
	if _arg("--start-plan", "") != "":
		plan = PLAN.from_json(FileAccess.get_file_as_string(_arg("--start-plan", "")))
		budget = mini(budget, 40 - (first - 1))
	var runs := []
	var best := {}
	var clean := {}
	for k in range(budget):
		# drive exactly what would be saved: the plan goes through its JSON form (offsets rounded to 1 mm)
		# before every run, so a frozen plan file reproduces its practice run bit for bit
		plan = PLAN.from_json(PLAN.to_json(plan))
		var driven: String = PLAN.to_json(plan)      # the plan this run drives (saved before learning changes it)
		var r: Dictionary = await _run_new(track, car, plan, "practice %02d %s" % [first + k, car], true)
		var race = r["race"]
		r["car"] = car
		r["practice"] = first + k
		r["reach_s"] = snappedf(float(r["rows"].back()[0]) if not r["rows"].is_empty() else 0.0, 0.1)
		# clean = the safety gates S1-S3 of the pre-registration (finish, all zones, no contact, no spin/stop/reverse)
		var g: Dictionary = _gates(r)
		var clean_run: bool = bool(g["S1"]["pass"]) and bool(g["S2"]["pass"]) and bool(g["S3"]["pass"])
		_print(r)
		print("  reach %.0f m%s  hash %s" % [r["reach_s"], "  CLEAN" if clean_run else "", str(r.get("hash", "")).substr(0, 12)])
		if best.is_empty() or float(r["reach_s"]) > float(best.get("reach_s", 0.0)) or (clean_run and float(r["score"]) > float(best.get("score", -1.0))):
			best = {"reach_s": r["reach_s"], "score": r["score"], "practice": first + k, "plan": driven}
		if r["spin"] or r["contact_end"] or r["stuck"]:
			# slow down before where it went wrong (the 40 m before it), 6 % per failure
			var s_bad: float = float(r["reach_s"])
			var sc: PackedFloat32Array = plan["speed_scale"]
			for j in range(sc.size()):
				var sj: float = PLAN.station(plan, j)
				if sj > s_bad - 40.0 and sj <= s_bad + 3.0:
					sc[j] = maxf(0.55, sc[j] * 0.94)
			plan["speed_scale"] = sc
		var corr := _corrections(plan, race, r["rows"])
		var moved := _learn(plan, corr)
		print("  learned: max move %.2f m, speed scale min %.2f" % [moved, Array(plan["speed_scale"]).min()])
		r.erase("rows")
		r.erase("race")
		runs.append(r)
		if clean_run and clean.is_empty():
			clean = {"practice": first + k, "plan": driven}
			break                     # protocol: the plan is frozen after the first clean full run
	var frozen: String = clean.get("plan", best.get("plan", ""))
	if out_dir != "":
		var f := FileAccess.open(out_dir.path_join("plan_%s_%s_%s.json" % [track["ref"], car, setup]), FileAccess.WRITE)
		f.store_string(frozen)
		f.close()
	return {"runs": runs, "frozen": frozen}

## Per-tick telemetry of a run (s, d, angle, speed, body clearance, x, y, heading) for the trace figures.
func _dump_rows(name: String, rows: Array) -> void:
	if out_dir == "":
		return
	var f := FileAccess.open(out_dir.path_join(name), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()


## ---------------------------------------------------------------- amendment 1: general training (θ)
## PHASE_D_PREREG_AMENDMENT_1.md: no per-station memory; a (1+1)-ES over the 13 general numbers of
## nti_driver_theta.gd; every candidate is one full run (seed 1, no stop at contact); the best checkpoint is
## kept, regressions rejected, every run logged; a checkpoint that passes every gate of its profile gets the
## acceptance check (seeds 2, 3 and seed 1 again from fresh loads); passing it stops that profile early.
const THETA = preload("res://scripts/track_intel/driver/nti_driver_theta.gd")
const RPLAN_T = preload("res://scripts/track_intel/driver/nti_ref_plan.gd")
const CARS_T = preload("res://scripts/vehicles/car_catalog.gd")
const STYLE = preload("res://scripts/track_intel/driver/nti_style_metrics.gd")
const CONT_DEG := 15.0
var _last_transitions := []
var _diag_sess = null          # the driver session of the run being measured (planned line / angle / speed per tick)
var _last_layout = null

var _hist_path := ""
var _run_no := 0
var _stage := ""

func _run_theta(track: Dictionary, car: String, theta: Dictionary, profile: String, seed_v: int, label: String, skill := {}) -> Dictionary:
	var race = await _load(track, car)
	var layout = race.track.layout
	var plan: Dictionary = THETA.plan_with_skill(theta, skill, layout, race.track, car, profile, _dims(race))
	_last_transitions = RPLAN_T.direction(plan, layout, float(layout.scoring_s), float(layout.finish_s))["transitions"]
	_last_layout = layout
	var sess = REF_SESSION.new()
	sess.attach_reference(race, "PRO", seed_v, "mpc", layout, plan, THETA.overrides(theta))
	_diag_sess = sess
	var r: Dictionary = await _measure(race, label, 150.0, false)
	_diag_sess = null
	sess.detach()
	r["physics_lab"] = race.get_meta("nti_physics_lab", {}) if race.has_meta("nti_physics_lab") else {"variant": "A"}
	if race.model.get("episodes") != null:
		r["physics_lab"]["gate_episodes"] = int(race.model.episodes)
		r["physics_lab"]["boosted_substeps"] = int(race.model.boosted_ticks)
	r["car"] = car
	r["seed"] = seed_v
	r["profile"] = profile
	r["theta"] = theta.duplicate()
	r["skill"] = skill.duplicate(true)
	r["track"] = track["ref"]
	_metrics_v2(r, layout)
	r["style"] = STYLE.compute(r["rows"], layout)
	r["gates_v2"] = _gates_v2(r, profile)
	r["style_eval"] = STYLE.evaluate(r["style"], profile, float(r["angle_rate_rms"]))
	r["fitness_v2"] = _fitness(r, profile)
	r["fitness"] = _fitness_v3(r, profile)
	return r

## Amendment 2 (V3): lexicographic. A collision-free run (S1-S3) always ranks above any run with a contact, spin or
## DNF; among collision-free runs amendment 1's quality terms minus the personality's weighted style penalty.
## Invalid runs keep amendment 1's fitness (at most about -50).
func _fitness_v3(r: Dictionary, profile: String) -> float:
	if not _valid(r["gates_v2"]):
		return float(r["fitness_v2"])
	return snappedf(1000.0 + float(r["fitness_v2"]) - float(STYLE.STYLE_WEIGHT[profile]) * float(r["style_eval"]["penalty"]), 0.01)

func _style_all(r: Dictionary) -> bool:
	return bool(r.get("style_eval", {}).get("all", false))

## Amendment-1 measures from the per-tick rows: rear-corner wall gap per OZ (option B), OZ entry / exit speed,
## drift continuity, angle-rate RMS, progress through the scoring section.
func _metrics_v2(r: Dictionary, layout) -> void:
	var rows: Array = r["rows"]
	var s0: float = float(layout.scoring_s)
	var s1: float = float(layout.finish_s)
	var reach := 0.0
	var cont := 0
	var nsc := 0
	var rate2 := 0.0
	var prev_b = null
	for row in rows:
		var s: float = float(row[0])
		reach = maxf(reach, s)
		if s >= s0 and s <= s1:
			nsc += 1
			if absf(float(row[2])) >= CONT_DEG:
				cont += 1
			if prev_b != null:
				var db: float = (float(row[2]) - float(prev_b)) * 120.0
				rate2 += db * db
			prev_b = row[2]
	# contact / near-miss episodes (amendment 1a): first tick of each run of ticks with clearance <= 0.03 / < 0.10
	var events := []
	var in_c := false
	var in_n := false
	var c_ticks := 0
	for row in rows:
		var cl: float = float(row[4])
		if cl <= 0.03:
			c_ticks += 1
			if not in_c:
				events.append([float(row[0]), "contact"])
			in_c = true
		else:
			in_c = false
		if cl < 0.10 and cl > 0.03:
			if not in_n and not in_c:
				events.append([float(row[0]), "near"])
			in_n = true
		elif cl >= 0.10:
			in_n = false
	r["events"] = events
	r["contact_s"] = snappedf(float(c_ticks) / 120.0, 0.01)
	r["reach_s"] = snappedf(reach, 0.1)
	r["progress"] = snappedf(clampf((reach - s0) / maxf(1.0, s1 - s0), 0.0, 1.0), 0.001)
	r["continuity"] = snappedf(float(cont) / maxf(1.0, nsc), 0.001)
	r["angle_rate_rms"] = snappedf(sqrt(rate2 / maxf(1.0, nsc)), 0.1)
	var ent := []
	var ext := []
	for z in r["zones"]:
		if z["kind"] != "OZ":
			continue
		var lz: Dictionary = {}
		for q in layout.zones:
			if q["id"] == z["id"]:
				lz = q
		var side: float = float(lz["side"])
		var gap := INF
		var v_in = null
		var v_out = null
		for row in rows:
			var s: float = float(row[0])
			if s < float(lz["s0"]) or s > float(lz["s1"]):
				continue
			gap = minf(gap, float(row[8]) if side > 0.0 else float(row[9]))
			if v_in == null:
				v_in = float(row[3]) * 3.6
			v_out = float(row[3]) * 3.6
		z["rear_wall_m"] = snappedf(gap, 0.01) if gap < 90.0 else null
		z["entry_kmh"] = snappedf(v_in, 0.1) if v_in != null else null
		z["exit_kmh"] = snappedf(v_out, 0.1) if v_out != null else null
		if v_in != null:
			ent.append(v_in)
			ext.append(v_out)
	r["oz_entry_kmh_mean"] = snappedf(_avg(ent), 0.1)
	r["oz_exit_kmh_mean"] = snappedf(_avg(ext), 0.1)

func _avg(a: Array) -> float:
	var t := 0.0
	for v in a:
		t += float(v)
	return t / maxf(1.0, a.size())

## Amendment-1 gates of one run for a profile (section B).
func _gates_v2(r: Dictionary, profile: String) -> Dictionary:
	var gp: Dictionary = THETA.GATES[profile]
	var g := _gates(r)
	var out := {"S1": g["S1"], "S2": g["S2"], "S3": g["S3"]}
	var a: float = float(r["oz_angle_mean_deg"])
	out["A1"] = {"pass": a >= float(gp["angle"][0]) and a <= float(gp["angle"][1]), "value": "OZ mean %.1f deg (band %s)" % [a, str(gp["angle"])]}
	out["A2"] = {"pass": float(r["max_abs_angle_deg"]) <= float(gp["max_angle"]), "value": "max %.1f deg (cap %.0f)" % [r["max_abs_angle_deg"], gp["max_angle"]]}
	var rok := true
	var rt := []
	for z in r["zones"]:
		if z["kind"] != "OZ":
			continue
		var w = z.get("rear_wall_m")
		var ok: bool = w != null and float(w) >= float(gp["rear"][0]) and float(w) <= float(gp["rear"][1])
		rok = rok and ok
		rt.append("%s %s" % [z["id"], "-" if w == null else "%.2f" % float(w)])
	out["R"] = {"pass": rok, "value": "rear corner to wall m (band %s): %s" % [str(gp["rear"]), ", ".join(rt)]}
	out["Z"] = g["P3"]
	return out

func _gates_all(gv: Dictionary) -> bool:
	for k in gv:
		if not bool(gv[k]["pass"]):
			return false
	return true

func _valid(gv: Dictionary) -> bool:
	return bool(gv["S1"]["pass"]) and bool(gv["S2"]["pass"]) and bool(gv["S3"]["pass"])

## The search fitness (amendment 1, section C). It steers the search only; acceptance is by the gates.
func _fitness(r: Dictionary, profile: String) -> float:
	var gv: Dictionary = r["gates_v2"]
	if not _valid(gv):
		return snappedf(-100.0 + 50.0 * float(r["progress"]) - 3.0 * float(int(r["wall_contacts"]) + int(r["judge_contacts"]))
			- 20.0 * float(r.get("contact_s", 0.0)), 0.01)
	var gp: Dictionary = THETA.GATES[profile]
	var f := 100.0
	var a: float = float(r["oz_angle_mean_deg"])
	f -= 2.0 * (maxf(0.0, float(gp["angle"][0]) - a) + maxf(0.0, a - float(gp["angle"][1])))
	f -= 1.0 * maxf(0.0, float(r["max_abs_angle_deg"]) - float(gp["max_angle"]))
	var dsum := 0.0
	var nz := 0
	var qsum := 0.0
	var izq := 1.0
	for z in r["zones"]:
		if z["kind"] == "OZ":
			var w = z.get("rear_wall_m")
			var wv: float = 3.0 if w == null else float(w)
			dsum += maxf(0.0, float(gp["rear"][0]) - wv) + maxf(0.0, wv - float(gp["rear"][1]))
			qsum += float(z["quality"])
			nz += 1
		else:
			izq = minf(izq, float(z["quality"]))
	f -= 40.0 * dsum / maxf(1.0, nz)
	f -= 10.0 * (1.0 - izq) + 10.0 * (1.0 - qsum / maxf(1.0, nz))
	f -= 10.0 * (1.0 - float(r["continuity"]))
	f -= 0.05 * maxf(0.0, float(r["angle_rate_rms"]) - 40.0)
	f += 0.1 * float(r["mean_speed_kmh"]) + 0.3 * float(r["score"])
	return snappedf(f, 0.01)

func _mutate(rng: RandomNumberGenerator, t: Dictionary, mult: float, style_focus := false) -> Dictionary:
	var keys: Array = THETA.DIMS.keys()
	var o: Dictionary = t.duplicate()
	var changed := 0
	for k in keys:
		# amendment 2: the style dimensions mutate with p 0.20, amendment 1's with p 0.07
		var pm: float = (0.20 if k in THETA.STYLE_DIMS else 0.07) if style_focus else 0.35
		if rng.randf() < pm:
			o[k] = float(o[k]) + rng.randfn(0.0, float(THETA.DIMS[k][2]) * mult)
			changed += 1
	if changed == 0:
		var k2: String = keys[rng.randi_range(0, keys.size() - 1)]
		o[k2] = float(o[k2]) + rng.randfn(0.0, float(THETA.DIMS[k2][2]) * mult)
	return THETA.clamp_theta(o)

func _slim(r: Dictionary) -> Dictionary:
	var zs := []
	for z in r["zones"]:
		var q := {"id": z["id"], "q": z["quality"]}
		if z["kind"] == "OZ":
			q["rear_wall_m"] = z.get("rear_wall_m")
			q["edge_m"] = z["min_edge_m"]
			q["angle"] = z["angle_mean_deg"]
			q["in_kmh"] = z.get("entry_kmh")
			q["out_kmh"] = z.get("exit_kmh")
		else:
			q["dist_m"] = z["min_dist_m"]
		zs.append(q)
	var gp := {}
	for k in r["gates_v2"]:
		gp[k] = bool(r["gates_v2"][k]["pass"])
	return {"run": _run_no, "car": r["car"], "track": r["track"], "profile": r["profile"], "seed": r["seed"], "theta": r["theta"],
		"fitness": r["fitness"], "gates": gp, "finished": r["finished"], "spin": r["spin"], "reversed": r["reversed"],
		"wall_contacts": r["wall_contacts"], "judge_contacts": r["judge_contacts"], "min_clearance_m": r["min_clearance_m"],
		"min_clearance_s": r["min_clearance_s"], "reach_s": r["reach_s"], "oz_angle_mean_deg": r["oz_angle_mean_deg"],
		"max_abs_angle_deg": r["max_abs_angle_deg"], "continuity": r["continuity"], "angle_rate_rms": r["angle_rate_rms"],
		"mean_speed_kmh": r["mean_speed_kmh"], "oz_entry_kmh_mean": r["oz_entry_kmh_mean"], "oz_exit_kmh_mean": r["oz_exit_kmh_mean"],
		"score": r["score"], "sim_s": r["sim_s"], "wall_s": r["wall_s"], "zones": zs, "hash": r["hash"],
		"contact_s": r.get("contact_s", 0.0), "events": r.get("events", []), "skill": r.get("skill", {}), "stage": _stage,
		"style": r.get("style", {}), "fitness_v2": r.get("fitness_v2", null), "style_penalty": r.get("style_eval", {}).get("penalty"),
		"style_all": r.get("style_eval", {}).get("all", false), "style_gates": _gate_bools(r.get("style_eval", {}).get("gates", {})),
		"physics_lab": r.get("physics_lab", {"variant": "A"})}

func _gate_bools(g: Dictionary) -> Dictionary:
	var o := {}
	for k in g:
		o[k] = bool(g[k]["pass"])
	return o

func _log(r: Dictionary, kind: String, decision: String) -> Dictionary:
	var e := _slim(r)
	e["kind"] = kind
	e["decision"] = decision
	if _hist_path != "":
		var f := FileAccess.open(_hist_path, FileAccess.READ_WRITE if FileAccess.file_exists(_hist_path) else FileAccess.WRITE)
		f.seek_end()
		f.store_line(JSON.stringify(e))
		f.close()
	var fails := []
	for k in e["gates"]:
		if not e["gates"][k]:
			fails.append(k)
	var rw := []
	for z in e["zones"]:
		if z.has("rear_wall_m"):
			rw.append("-" if z["rear_wall_m"] == null else "%.2f" % float(z["rear_wall_m"]))
	print("T%03d %-8s %-7s s%d %-9s fit %7.2f | %s c%d/%d reach %.0f | OZ %.1f max %.1f | rear %s | cont %.2f rate %.0f | %.0f km/h in %.0f out %.0f | score %.1f | fail %s | %s" % [
		_run_no, r["car"], r["profile"], r["seed"], kind, r["fitness"], "FIN" if r["finished"] else ("SPIN" if r["spin"] else "DNF"),
		r["wall_contacts"], r["judge_contacts"], r["reach_s"], r["oz_angle_mean_deg"], r["max_abs_angle_deg"], " ".join(rw),
		r["continuity"], r["angle_rate_rms"], r["mean_speed_kmh"], r["oz_entry_kmh_mean"], r["oz_exit_kmh_mean"], r["score"],
		",".join(fails) if not fails.is_empty() else "none", decision])
	var st: Dictionary = r.get("style", {})
	if r.has("style_eval"):
		var sf := []
		for k in r["style_eval"]["gates"]:
			if not bool(r["style_eval"]["gates"][k]["pass"]):
				sf.append(k)
		print("     v3 | fitness_v2 %.2f style penalty %.2f | style %s" % [float(r["fitness_v2"]), float(r["style_eval"]["penalty"]),
			"ALL PASS" if sf.is_empty() else "miss " + ",".join(sf)])
	if bool(st.get("available", false)) and st.has("trans_linked"):
		print("     style | trans %d/%d dur %s s yaw pk %s mean %s dps <10deg %s s rpm drop %s | straight %.2f s (%d) gas %.2f on %.2f coast %.2f brake %.2f | rpm %.0f min %.0f | init1 %s m reinit %d | hb %d (%.2f s) rev/min %.1f flips %d" % [
			st["trans_linked"], st["trans_count"], _f(st.get("trans_dur_s_mean")), _f(st.get("trans_yaw_peak_dps_mean")),
			_f(st.get("trans_yaw_mean_dps_mean")), _f(st.get("trans_below10_s_mean")), _f(st.get("trans_rpm_drop_mean")),
			st["straight_s"], st["straight_episodes"], st["gas_mean"], st["on_throttle_share"], st["coast_share"], st["brake_share"],
			st["rpm_mean"], st["rpm_min"], _f(st.get("first_init_m")), st["reinitiations"], st["hand_pulls"], st["hand_s"],
			st["steer_rev_per_min"], st["unplanned_flips"]])
	return e

## amendment 2: the production model's own yaw-rate ceiling at this speed and slide (drive_model.gd _yaw_rate_limit,
## a pure function; read only), deg/s
func _yaw_ceiling_dps(m) -> float:
	var sf: float = clampf((1.0 - float(m.rear_traction)) / maxf(1e-3, 1.0 - float(m.rear_slide_grip)), 0.0, 1.0)
	return rad_to_deg(float(m._yaw_rate_limit(m.speed_mps(), sf)))

## REF LAB 1.9 PHYSICS EXPERIMENT 1.0: the adaptive gate (variant D; 0 otherwise) and the PRODUCTION ceiling (no
## LAB scale, no gate) at this speed / slide, deg/s - rows columns 22 and 23 (appended; earlier columns unchanged)
func _gate(m) -> float:
	return float(m.get("gate")) if m.get("gate") != null else 0.0

func _stock_ceiling_dps(m) -> float:
	var sf: float = clampf((1.0 - float(m.rear_traction)) / maxf(1e-3, 1.0 - float(m.rear_slide_grip)), 0.0, 1.0)
	if m.has_method("stock_ceiling"):
		return rad_to_deg(float(m.stock_ceiling(m.speed_mps(), sf)))
	return rad_to_deg(float(m._yaw_rate_limit(m.speed_mps(), sf)))

func _f(v) -> String:
	return "-" if v == null else "%.2f" % float(v)

## the gates of a history entry (name -> bool)
func _gates_all_slim(g: Dictionary) -> bool:
	for k in g:
		if not bool(g[k]):
			return false
	return true

func _save_ckpt(track: Dictionary, car: String, profile: String, best: Dictionary, verdict: String, acc: Array) -> void:
	if out_dir == "":
		return
	var d := {"version": THETA.VERSION, "car": car, "profile": profile, "label": THETA.LABELS[profile], "trained_on": track["ref"],
		"setup": "stock", "controller": "#157 MPC policy + V3 style numbers (nti_style_controller.gd) + briefing zone line (nti_ref_pro_session.gd)", "theta": best["theta"],
		"skill": best.get("skill", {}), "fitness": best["fitness"], "verdict": verdict, "checkpoint_run": best["run"],
		"seed": best["seed"], "hash": best["hash"], "metrics": best, "acceptance": acc}
	var f := FileAccess.open(out_dir.path_join("theta_%s_%s_%s.json" % [track["ref"], car, profile]), FileAccess.WRITE)
	f.store_string(JSON.stringify(d, " "))
	f.close()

## Amendment 1a. Per profile, two alternating stages inside the same budget:
##   SKILL: θ fixed (the checkpoint's), the skill table learns from each run's contacts (slower / wider in the
##          road-shape bins that led to them) until a run is valid (S1-S3), at most SKILL_MAX runs in a row;
##   ES:    the skill table fixed, (1+1)-ES on θ; a candidate replaces the checkpoint if its fitness is not lower
##          (equal = neutral move; lower = regression, rejected). After ES_STALL invalid candidates in a row it
##          goes back to SKILL from the checkpoint.
const SKILL_MAX := 20
const ES_STALL := 10
## amendment 2: the style probes, run once per profile right after its first collision-free run (the v2 checkpoint),
## one family of the owner's V3 objectives each, then one run combining every probe that raised the fitness; ES after.
## "+key" adds to the current value, "key" sets it.
const PROBES := [
	{"trans_lead_m": 8.0, "trans_len_m": 4.0, "trans_hold_m": 12.0, "trans_speed": 1.0, "st_swing": 1.0}, # early swing, slide held
	{"trans_hold_m": 12.0, "trans_speed": 1.0},                                 # keep the slide through a change of direction
	{"st_trans_gas": 0.7},                                                      # throttle in the swing
	{"+entry_s": 0.25, "st_entry_lead_s": 0.2},                                 # earlier initiation
	{"link_s": 2.5, "exit_lead_s": 0.3},                                        # link the corners
	{"st_hold_gas": 0.86, "st_gas_floor": 0.66, "st_brake": 0.5, "w_speed": 0.5}, # throttle commitment, no needless braking
	{"+beta_deg": 5.0, "st_hold_gas": 0.84},                                    # more angle, held on the throttle
	{"st_flick_s": 0.25, "st_flick_amp": 0.5},                                  # Scandinavian flick available
	{"st_init_gas": 0.6},                                                       # throttle with the DRIFT pull
]

func _apply_probe(t: Dictionary, pr: Dictionary) -> Dictionary:
	var o: Dictionary = t.duplicate()
	for k in pr:
		if str(k).begins_with("+"):
			var kk: String = str(k).substr(1)
			o[kk] = float(o[kk]) + float(pr[k])
		else:
			o[k] = float(pr[k])
	return THETA.clamp_theta(o)

func _train(track: Dictionary, car: String) -> Array:
	var profiles: PackedStringArray = _arg("--profiles", "PRO,SAFE,CONTENT").split(",")
	var shares: PackedStringArray = _arg("--shares", "100,40,40").split(",")
	var budget_total: int = int(_arg("--budget", "180"))
	var used: int = int(_arg("--used", "0"))           # runs of this car already spent (amendment 1 stage 1a)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_arg("--es-seed", "162")) * 1000 + ["red", "a86_kitsune", "a86_kaiju"].find(car)
	var carry := 0
	var best_by := {}
	var summary := []
	var amend2 := _arg("--amend", "1") == "2"
	for pi in range(profiles.size()):
		var prof: String = profiles[pi]
		var allowed: int = mini(int(shares[pi]) + carry, budget_total - used)
		var start: Dictionary = THETA.defaults(prof)
		var skill: Dictionary = THETA.skill_default()
		if amend2 and _arg("--start-dir", "") != "":
			# amendment 2: every profile starts from its own v2 checkpoint (the BEFORE), neutral style numbers
			var ck2: Dictionary = THETA.load_checkpoint(_arg("--start-dir", "").path_join("theta_%s_%s_%s.json" % [track["ref"], car, prof]))
			start = ck2.get("theta", start)
			skill = (ck2.get("skill", skill) as Dictionary).duplicate(true)
			if skill.is_empty():
				skill = THETA.skill_default()
		elif _arg("--theta0", "") != "" and pi == 0:
			var ck0: Dictionary = THETA.load_checkpoint(_arg("--theta0", ""))
			start = ck0.get("theta", start)
		elif not amend2 and best_by.has("PRO") and prof != "PRO" and not (best_by["PRO"] as Dictionary).is_empty():
			# warm start: the best PRO θ and its skill table, with this profile's own angle and wall targets
			start = (best_by["PRO"]["theta"] as Dictionary).duplicate()
			skill = (best_by["PRO"]["skill"] as Dictionary).duplicate(true)
			var dflt: Dictionary = THETA.defaults(prof)
			for k in ["beta_deg", "rear_gap_m", "clearance_m"]:
				start[k] = dflt[k]
		start = THETA.clamp_theta(start)
		var best := {}
		var best_fit := -INF
		var mult := 1.0
		var n := 0
		var accepted := false
		var acc_log := []
		var tried_accept := {}
		var acc_best := {}            # amendment 2: the best run that passed the acceptance check (style + S1-S3)
		var acc_best_fit := -INF
		var acc_best_log := []
		var acc_best_verdict := ""
		var stage := "ES" if _arg("--no-skill", "") == "1" else "SKILL"
		var stage_n := 0
		var stall := 0
		var cur_theta: Dictionary = start
		var probe_i := -1             # amendment 2: -1 = not started, 0..PROBES.size() = next probe, then the combination
		var probe_base := {}
		var probe_base_fit := 0.0
		var probe_gain := []
		var cur_probe := -1
		print("PROFILE %s %s: up to %d runs (car total used %d / %d)" % [car, prof, allowed, used, budget_total])
		while n < allowed and not accepted:
			var cand: Dictionary
			var cand_skill: Dictionary
			if stage == "SKILL":
				cand = cur_theta
				cand_skill = skill.duplicate(true)
			elif best.is_empty():
				cand = cur_theta
				cand_skill = skill.duplicate(true)
			elif amend2 and probe_i >= 0 and probe_i <= PROBES.size():
				cand_skill = (probe_base["skill"] as Dictionary).duplicate(true)
				if probe_i < PROBES.size():
					cand = _apply_probe(probe_base["theta"], PROBES[probe_i])
					cur_probe = probe_i
				else:
					cand = (probe_base["theta"] as Dictionary).duplicate()
					var used_p := []
					for pi2 in range(probe_gain.size()):
						if float(probe_gain[pi2]) > 0.0:
							cand = _apply_probe(cand, PROBES[pi2])
							used_p.append(pi2 + 1)
					cur_probe = 100
					if used_p.size() < 2:
						# nothing to combine (0 or 1 improving probe): straight to ES
						probe_i = PROBES.size() + 1
						cand = _mutate(rng, best["theta"], mult, true)
						cand_skill = (best["skill"] as Dictionary).duplicate(true)
						cur_probe = -1
					else:
						print("  probes combined: %s" % str(used_p))
				probe_i += 1
			else:
				cand = _mutate(rng, best["theta"], mult, amend2)
				cand_skill = (best["skill"] as Dictionary).duplicate(true)
			_stage = stage
			_run_no += 1
			n += 1
			stage_n += 1
			var r: Dictionary = await _run_theta(track, car, cand, prof, 1, "train %s %s" % [car, prof], cand_skill)
			var better: bool = float(r["fitness"]) >= best_fit if stage == "ES" else float(r["fitness"]) > best_fit
			var kind: String = stage.to_lower()
			if cur_probe >= 0:
				kind = "probe%d" % (cur_probe + 1) if cur_probe < 100 else "probe+"
				if cur_probe < 100:
					probe_gain.append(float(r["fitness"]) - probe_base_fit)
				cur_probe = -1
			var e: Dictionary = _log(r, kind, "NEW BEST" if better else "rejected (regression)")
			if better:
				_dump_rows("rows_best_%s_%s.json" % [car, prof], r["rows"])
			if better:
				best = e
				best_fit = float(r["fitness"])
				if stage == "ES":
					mult = minf(3.0, mult * 1.25)
				_save_ckpt(track, car, prof, best, "CANDIDATE", [])
			elif stage == "ES":
				mult = maxf(0.2, mult * 0.946)
			var valid: bool = _valid(r["gates_v2"])
			if amend2 and probe_i < 0 and valid and not best.is_empty():
				# the first collision-free run of this profile: the probes start from it
				probe_i = 0
				probe_base = best.duplicate(true)
				probe_base_fit = best_fit
			if stage == "SKILL":
				if valid:
					stage = "ES"
					stage_n = 0
					stall = 0
				else:
					var changed: int = THETA.skill_learn(skill, _last_layout, _last_transitions, r["events"])
					var mean_out: Array = THETA.skill_learn_bias(skill, _last_layout, _last_transitions, r["rows"],
						float(_last_layout.scoring_s), float(_last_layout.finish_s))
					print("  skill: outward error by bin %s -> bias %s" % [str(mean_out), str((skill["bias"] as Array).map(func(v): return snappedf(v, 0.01)))])
					print("  skill: %d bins changed, speed %s, margin %s" % [changed, str((skill["speed"] as Array).map(func(v): return snappedf(v, 0.01))),
						str((skill["margin"] as Array).map(func(v): return snappedf(v, 0.01)))])
					if stage_n >= SKILL_MAX:
						stage = "ES"
						stage_n = 0
						stall = 0
			else:
				stall = 0 if valid else stall + 1
				if stall >= ES_STALL and _arg("--no-skill", "") != "1":
					stage = "SKILL"
					stage_n = 0
					cur_theta = best["theta"]
					skill = (best["skill"] as Dictionary).duplicate(true)
			# amendment 1e: every run that passes all gates of its profile goes to the acceptance check, best or
			# not (acceptance is decided by the gates, never by the fitness)
			var trigger: bool = (_valid(r["gates_v2"]) and _style_all(r)) if amend2 else _gates_all(r["gates_v2"])
			if trigger and not tried_accept.has(e["hash"]) and n + 3 <= allowed:
				tried_accept[e["hash"]] = true
				var all_ok := true
				var prof_ok: bool = _gates_all(r["gates_v2"])
				var fits := [float(r["fitness"])]
				acc_log = [{"seed": 1, "run": e["run"], "pass": true, "hash": e["hash"], "fitness": e["fitness"]}]
				_stage = "ACCEPT"
				for sd in [2, 3, 1]:
					_run_no += 1
					n += 1
					var ra: Dictionary = await _run_theta(track, car, cand, prof, sd, "accept %s %s s%d" % [car, prof, sd], cand_skill)
					var ok: bool = (_valid(ra["gates_v2"]) and _style_all(ra)) if amend2 else _gates_all(ra["gates_v2"])
					prof_ok = prof_ok and _gates_all(ra["gates_v2"])
					if sd == 1:
						ok = ok and ra["hash"] == r["hash"]
					all_ok = all_ok and ok
					fits.append(float(ra["fitness"]))
					var ea: Dictionary = _log(ra, "accept", "PASS" if ok else "FAIL")
					acc_log.append({"seed": sd, "run": ea["run"], "pass": ok, "hash": ea["hash"], "fitness": ea["fitness"],
						"gates": ea["gates"]})
				if all_ok and amend2:
					# amendment 2: style + zero collisions held on seeds 1-3; the profile stops only when the profile
					# gates (A1, A2, R, Z) held as well; the checkpoint is the best accepted run by its worst seed
					var vd: String = ("ACCEPTED " + prof) if prof_ok else ("%s STYLE, NOT %s" % [prof, prof])
					if fits.min() > acc_best_fit:
						acc_best = e.duplicate(true)
						acc_best_fit = fits.min()
						acc_best["fitness"] = snappedf(acc_best_fit, 0.01)
						acc_best_log = acc_log.duplicate(true)
						acc_best_verdict = vd
						_save_ckpt(track, car, prof, acc_best, vd, acc_best_log)
					print("%s %s %s at car run %d (worst-seed fitness %.2f)" % [vd, car, prof, _run_no, fits.min()])
					accepted = prof_ok
				elif all_ok:
					accepted = true
					best = e
					_save_ckpt(track, car, prof, best, "ACCEPTED " + prof, acc_log)
					print("ACCEPTED %s %s at car run %d" % [car, prof, _run_no])
				if not all_ok and better:
					# robust fitness: the checkpoint is only as good as its worst seed
					best_fit = fits.min()
					best["fitness"] = snappedf(best_fit, 0.01)
					_save_ckpt(track, car, prof, best, "CANDIDATE (acceptance failed)", acc_log)
		used += n
		carry = allowed - n
		best_by[prof] = best
		var clean: bool = not best.is_empty() and bool(best["gates"]["S1"]) and bool(best["gates"]["S2"]) and bool(best["gates"]["S3"])
		var verdict: String = "ACCEPTED " + prof if accepted else ("CLEAN, NOT " + prof if clean else "FAIL")
		if amend2:
			if not acc_best.is_empty():
				verdict = acc_best_verdict
				best = acc_best
				best_fit = acc_best_fit
				_save_ckpt(track, car, prof, best, verdict, acc_best_log)
			else:
				verdict = ("CLEAN, NOT %s STYLE" % prof) if clean else "FAIL"
				if not best.is_empty():
					_save_ckpt(track, car, prof, best, verdict, acc_log)
		elif not best.is_empty() and not accepted:
			_save_ckpt(track, car, prof, best, verdict, acc_log)
		print("PROFILE DONE %s %s: %s after %d runs, best fitness %.2f (run %s)" % [car, prof, verdict, n, best_fit, str(best.get("run", "-"))])
		summary.append({"car": car, "profile": prof, "runs": n, "verdict": verdict, "best": best, "acceptance": acc_log})
	return summary

func _go() -> void:
	out_dir = _arg("--out", "")
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	var track := _track(_arg("--track", "REF-01"))
	var mode := _arg("--mode", "baseline")
	var cars := _arg("--cars", "red").split(",")
	var results := []
	for car in cars:
		match mode:
			"old":
				for prof in _arg("--profiles", "PRO").split(","):
					var r: Dictionary = await _run_old(track, car, prof, _arg("--strategy", "mpc"))
					r["car"] = car
					_dump_rows("rows_%s_%s_old_%s.json" % [track["ref"], car, prof], r["rows"])
					_print(r)
					results.append(r)
			"practice":
				var res: Dictionary = await _practice(track, car, int(_arg("--runs", "40")), float(_arg("--beta", "38")), _arg("--setup", "stock"))
				results.append_array(res["runs"])
			"assess":
				var plan_path := _arg("--plan", "")
				var plan: Dictionary = PLAN.from_json(FileAccess.get_file_as_string(plan_path))
				var hashes := []
				var verdicts := []
				for k in 3:
					var r: Dictionary = await _run_new(track, car, plan, "assess %d %s" % [k + 1, car])
					r.erase("race")
					if k == 0:
						_dump_rows("rows_%s_%s.json" % [track["ref"], car], r["rows"])
					r["car"] = car
					r["gates"] = _gates(r)
					_print(r)
					hashes.append(r["hash"])
					for gk in ["S1", "S2", "S3", "P1", "P2", "P3"]:
						print("  %s %s  %s" % [gk, "PASS" if r["gates"][gk]["pass"] else "FAIL", r["gates"][gk]["value"]])
					results.append(r)
				var same: bool = hashes.size() == 3 and hashes[0] == hashes[1] and hashes[1] == hashes[2]
				print("  S5 %s  trace hashes %s" % ["PASS" if same else "FAIL", ", ".join(hashes.map(func(h): return str(h).substr(0, 12)))])
				var safe := same
				var pro := same
				for r in results.slice(results.size() - 3):
					for gk in ["S1", "S2", "S3"]:
						safe = safe and bool(r["gates"][gk]["pass"])
					for gk in ["P1", "P2", "P3"]:
						pro = pro and bool(r["gates"][gk]["pass"])
				var verdict: String = "ACCEPTED PRO" if safe and pro else ("CLEAN, NOT PRO" if safe else "FAIL")
				print("VERDICT %s %s (S4 checked by the static scan in the report)" % [car, verdict])
				results.append({"car": car, "verdict": verdict, "s5_same_hash": same, "plan": plan_path})
			"train":
				_hist_path = out_dir.path_join("history_%s_%s.jsonl" % [track["ref"], car]) if out_dir != "" else ""
				_run_no = int(_arg("--first", "0"))
				results.append_array(await _train(track, car))
			"theta":
				# drive one saved checkpoint (or the defaults of --profile) with a seed: transfer / LAB checks
				var ck: Dictionary = THETA.load_checkpoint(_arg("--theta", ""))
				var prof2: String = str(ck.get("profile", _arg("--profile", "PRO")))
				var th: Dictionary = ck.get("theta", THETA.defaults(prof2))
				_hist_path = out_dir.path_join("history_%s_%s.jsonl" % [track["ref"], car]) if out_dir != "" else ""
				if _arg("--first", "") != "":
					_run_no = int(_arg("--first", "0"))
				_stage = "TRANSFER" if track["ref"] != str(ck.get("trained_on", track["ref"])) else "EVAL"
				for sd in _arg("--seeds", "1").split(","):
					_run_no += 1
					var r2: Dictionary = await _run_theta(track, car, th, prof2, int(sd), "theta %s %s" % [car, prof2], ck.get("skill", {}))
					_dump_rows("rows_%s_%s_%s_s%s.json" % [track["ref"], car, prof2, sd], r2["rows"])
					var e2: Dictionary = _log(r2, "eval", "verdict " + ("PASS" if _gates_all(r2["gates_v2"]) else ("CLEAN" if _valid(r2["gates_v2"]) else "FAIL")))
					results.append(e2)
			"accept":
				# amendment 1e: the acceptance check (seeds 2, 3, 1; the seed-1 trace hash must repeat) for one run of
				# the history that passed every gate of its profile but was not the checkpoint. Counted runs.
				var hist: String = _arg("--history", "")
				var want: int = int(_arg("--run", "0"))
				var src := {}
				for line in FileAccess.get_file_as_string(hist).split("\n"):
					if line.strip_edges() == "":
						continue
					var he: Variant = JSON.parse_string(line)
					if he is Dictionary and int(he.get("run", -1)) == want:
						src = he
				if src.is_empty() or not _gates_all_slim(src["gates"]):
					print("ACCEPT REFUSED: run %d not found or not all gates" % want)
					continue
				var prof3: String = str(src["profile"])
				_hist_path = out_dir.path_join("history_%s_%s.jsonl" % [track["ref"], car]) if out_dir != "" else ""
				_run_no = int(_arg("--first", "0"))
				_stage = "ACCEPT"
				var all_ok := true
				var acc_log := [{"seed": 1, "run": want, "pass": true, "hash": src["hash"], "fitness": src["fitness"]}]
				for sd in [2, 3, 1]:
					_run_no += 1
					var ra: Dictionary = await _run_theta(track, car, THETA.clamp_theta(src["theta"]), prof3, sd, "accept %s %s s%d" % [car, prof3, sd], src.get("skill", {}))
					var ok: bool = _gates_all(ra["gates_v2"])
					if sd == 1:
						ok = ok and ra["hash"] == src["hash"]
					all_ok = all_ok and ok
					var ea: Dictionary = _log(ra, "accept", "PASS" if ok else "FAIL")
					acc_log.append({"seed": sd, "run": ea["run"], "pass": ok, "hash": ea["hash"], "fitness": ea["fitness"], "gates": ea["gates"]})
				print("%s %s %s run %d: %s" % ["ACCEPTED" if all_ok else "ACCEPTANCE FAILED", car, prof3, want, JSON.stringify(acc_log)])
				var keep := src.duplicate(true)
				keep["theta"] = THETA.clamp_theta(src["theta"])
				_save_ckpt(track, car, prof3, keep, ("ACCEPTED " + prof3) if all_ok else "CANDIDATE (acceptance failed)", acc_log)
			"baseline":
				var race = await _load(track, car)
				var plan: Dictionary = PLAN.blank(race.track.layout, race.track, car, "stock", "PRO", float(_arg("--beta", "38")), _gains(car))
				PLAN.apply_zone_line(plan, race.track.layout, _dims(race))
				var r: Dictionary = await _run_new(track, car, plan, "new PRO base %s" % car)
				r.erase("race")
				r["car"] = car
				_dump_rows("rows_%s_%s_baseline.json" % [track["ref"], car], r["rows"])
				_print(r)
				results.append(r)
	if out_dir != "":
		var slim := []
		for r in results:
			var s: Dictionary = r.duplicate()
			s.erase("rows")
			slim.append(s)
		var f := FileAccess.open(out_dir.path_join("ref_train_%s.json" % mode), FileAccess.WRITE)
		f.store_string(JSON.stringify(slim, " "))
		f.close()
	print("REF TRAIN DONE")
	quit(0)
