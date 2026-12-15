extends SceneTree
## #164 REF LAB 1.5 performance probe (owner: "przycina klatka po klatce" on Warsaw and Mondello).
## Drives each reference track headless with the LAB scripted test driver (pure pursuit, the same one the
## reference test uses) and records, per physics frame, the engine's physics-process time and the
## main-loop process time, plus the union true-depth query count. Not a benchmark of the phone: it
## shows WHERE and HOW MUCH CPU each tick costs relative to the other tracks.
##   godot --headless --fixed-fps 120 --path game --script ../tools/track_intel/perf/perf_probe.gd -- [--tracks a,b] [--seconds 60] [--out file]
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"

func _arg(n: String, fallback := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(n)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
	_run.call_deferred()

func _paths() -> Array:
	var out := []
	var want := _arg("--tracks", "")
	for t in HUB.TRACKS:
		for key in ["path", "v11", "v13"]:
			if not t.has(key):
				continue
			var label := "%s %s" % [t["ref"], key if key != "path" else "live"]
			if want == "" or want.split(",").has(str(t["ref"])) or want.split(",").has(label.replace(" ", ":")):
				out.append({"label": label, "path": t[key]})
	return out

func _run() -> void:
	var seconds := float(_arg("--seconds", "60"))
	var report := []
	for tr in _paths():
		ProjectSettings.set_setting("nitro/selected_track", tr["path"])
		ProjectSettings.set_setting("nitro/car_variant", _arg("--car", "a86_kitsune"))
		ProjectSettings.set_setting("nitro/ref_lab/recorder", _arg("--recorder", "1") == "1")
		ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
		change_scene_to_file(RACE_SCENE)
		await scene_changed
		var race = current_scene
		while not race.venue_ready:
			await process_frame
		var session = race.get_node("NTI reference session")
		while not session.built:
			await process_frame
		var track = race.track
		var q0: int = int(track.get("true_depth_queries")) if track.get("true_depth_queries") != null else 0
		var phys := PackedFloat32Array()
		var proc := PackedFloat32Array()
		var worst := []
		var clr := PackedFloat32Array()
		var cmin := PackedFloat32Array()
		var mismatch := 0
		var dc := PackedFloat32Array()
		var prim := PackedFloat32Array()
		var objs := PackedFloat32Array()
		var body := PackedFloat32Array()
		for k in 240:                      # warm-up: lazy builds and shader compiles are not driving cost
			await physics_frame
			_autopilot(race)
		var f0: int = Engine.get_physics_frames()
		var last_us: int = Time.get_ticks_usec()
		while Engine.get_physics_frames() - f0 < int(seconds * 120.0):
			await physics_frame
			var now_us: int = Time.get_ticks_usec()
			var p_ms: float = float(now_us - last_us) / 1000.0     # wall time of one whole frame (1 physics step)
			_autopilot(race)
			var m = race.model
			# the two per-tick track queries, timed in isolation at the car's real pose
			var t0: int = Time.get_ticks_usec()
			var hint: int = int(track.sample_info(m.position)["index"])
			var fwd := Vector2(sin(m.heading), -cos(m.heading))
			var rgt := Vector2(cos(m.heading), sin(m.heading))
			var pts := PackedVector2Array()
			var old_min := INF
			for o in track.BODY_PROBES:
				pts.append(m.position + fwd * (o.x * track.body_half_length) + rgt * (o.y * track.body_half_width))
				old_min = minf(old_min, track.wall_clearance(pts[pts.size() - 1], hint))
			var t1: int = Time.get_ticks_usec()
			var new_min: float = track.wall_clearance_min(pts, hint) if track.has_method("wall_clearance_min") else old_min
			var t1b: int = Time.get_ticks_usec()
			cmin.append(float(t1b - t1) / 1000.0)
			if (new_min <= 0.03) != (old_min <= 0.03):
				mismatch += 1                  # contact flag differs (1.5 boundary distance vs the 1.4 search)
			t1 = Time.get_ticks_usec()
			track.resolve_body(m.position, m.heading, m.velocity)
			var t2: int = Time.get_ticks_usec()
			clr.append(float(t1 - t0) / 1000.0)
			body.append(float(t2 - t1) / 1000.0)
			var r_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			phys.append(p_ms)
			proc.append(r_ms)
			dc.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			prim.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			objs.append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
			worst.append([p_ms, m.position])
			last_us = Time.get_ticks_usec()
			if race.finished:
				break
		_release_all()
		var q1: int = int(track.get("true_depth_queries")) if track.get("true_depth_queries") != null else 0
		worst.sort_custom(func(a, b): return a[0] > b[0])
		var sp := phys.duplicate(); sp.sort()
		var sr := proc.duplicate(); sr.sort()
		var n := sp.size()
		var sc := clr.duplicate(); sc.sort()
		var sm := cmin.duplicate(); sm.sort()
		var sb := body.duplicate(); sb.sort()
		dc.sort(); prim.sort(); objs.sort()
		var row := {"draw_calls_p50": dc[n / 2], "draw_calls_max": dc[n - 1], "primitives_p50": prim[n / 2], "primitives_max": prim[n - 1],
			"objects_p50": objs[n / 2], "objects_max": objs[n - 1], "track": tr["label"], "frames": n, "union": bool(track.get("physical_union")),
			"clearance10_p50_ms": sc[n / 2], "clearance10_max_ms": sc[n - 1], "clearance10_mean_ms": _mean(sc),
			"clearance_min_p50_ms": sm[n / 2], "clearance_min_max_ms": sm[n - 1], "clearance_min_mean_ms": _mean(sm), "contact_flag_flips": mismatch, "resolve_body_p50_ms": sb[n / 2], "resolve_body_max_ms": sb[n - 1],
			"frame_p50_ms": sp[n / 2], "frame_p99_ms": sp[int(n * 0.99)], "frame_max_ms": sp[n - 1],
			"frame_mean_ms": _mean(sp), "frames_over_33ms": _over(sp, 33.3), "proc_p50_ms": sr[n / 2], "proc_p99_ms": sr[int(n * 0.99)],
			"true_depth_queries": q1 - q0, "true_depth_per_frame": float(q1 - q0) / maxf(1.0, n),
			"worst_at": [snappedf(worst[0][1].x, 0.1), snappedf(worst[0][1].y, 0.1)]}
		report.append(row)
		print("PERF %s" % JSON.stringify(row))
	var out := _arg("--out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(report, "  "))
	quit(0)

func _over(a: PackedFloat32Array, lim: float) -> int:
	var c := 0
	for v in a:
		if v > lim:
			c += 1
	return c

func _mean(a: PackedFloat32Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(1.0, a.size())

func _set_steer(v: float) -> void:
	if v >= 0.0:
		Input.action_release("steer_left")
		if v > 0.001:
			Input.action_press("steer_right", clampf(v, 0.0, 1.0))
		else:
			Input.action_release("steer_right")
	else:
		Input.action_release("steer_right")
		Input.action_press("steer_left", clampf(-v, 0.0, 1.0))

func _release_all() -> void:
	for a in ["steer_left", "steer_right", "throttle", "brake", "handbrake"]:
		Input.action_release(a)

## LAB scripted test driver (copy of the reference test's pure pursuit): not Owner driving, not training.
func _autopilot(race) -> void:
	var tr = race.track
	var m = race.model
	var info: Dictionary = tr.sample_info(m.position)
	var i: int = int(info["index"])
	var arc: PackedFloat32Array = tr.arc_lengths
	var v: float = m.speed_mps()
	var look := 5.0 + 0.5 * v
	var j := i
	while j < tr.centerline.size() - 1 and arc[j] - arc[i] < look:
		j += 1
	var target: Vector2 = tr.centerline[j]
	var fwd: Vector2 = Vector2(sin(m.heading), -cos(m.heading))
	var to: Vector2 = (target - m.position).normalized()
	var err: float = atan2(fwd.x * to.y - fwd.y * to.x, fwd.dot(to))
	_set_steer(clampf(err * 2.2, -1.0, 1.0))
	var k := i
	var turn := 0.0
	while k < tr.centerline.size() - 2 and arc[k] - arc[i] < 30.0:
		var a: Vector2 = (tr.centerline[k + 1] - tr.centerline[k]).normalized()
		var b: Vector2 = (tr.centerline[k + 2] - tr.centerline[k + 1]).normalized()
		turn += absf(atan2(a.x * b.y - a.y * b.x, a.dot(b)))
		k += 1
	var v_cap := clampf(16.0 - turn * 6.0, 7.0, 16.0)
	if v < v_cap:
		Input.action_press("throttle", 0.55)
		Input.action_release("brake")
	elif v > v_cap + 2.0:
		Input.action_release("throttle")
		Input.action_press("brake", 0.5)
	else:
		Input.action_release("throttle")
		Input.action_release("brake")
