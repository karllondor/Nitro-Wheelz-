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

func _track(ref: String) -> Dictionary:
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
		if clear < min_clear:
			min_clear = clear
			min_clear_s = s
		rows.append([s, judge.d, m.drift_angle, m.speed_mps(), clear, pos.x, pos.y, m.heading])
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
