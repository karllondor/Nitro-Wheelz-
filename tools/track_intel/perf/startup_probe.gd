extends SceneTree
## #164 REF LAB 1.6 start-up probe (owner 2026-12-16: "trochę przycina na początku ... trasa powinna się załadować
## zanim skończymy ładowanie"). RENDERED run (xvfb + opengl3), the hub's DRIVE path: settings, change scene to the
## reference race. Measures (wall clock, this machine, not a phone):
##   * load_ms: change of scene -> the moment the player can drive (1.6: the session's ready_to_drive; 1.5: session built)
##   * frames in the first --seconds after that moment while a scripted driver pulls away (throttle + pure pursuit):
##     max frame, frames over 50 / 100 ms, mean.
##   xvfb-run -a -s "-screen 0 540x960x24" godot --path game --rendering-driver opengl3 --resolution 540x960 \
##       --script <abs>/tools/track_intel/perf/startup_probe.gd -- [--tracks REF-01,REF-05] [--seconds 6] [--out file]
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"

func _arg(n: String, fallback := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(n)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
	_run.call_deferred()

func _drivable(race, session) -> bool:
	if session == null or not session.built:
		return false
	var r = session.get("ready_to_drive")
	return true if r == null else bool(r)

func _steer(v: float) -> void:
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	if v > 0.001:
		Input.action_press("steer_right", clampf(v, 0.0, 1.0))
	elif v < -0.001:
		Input.action_press("steer_left", clampf(-v, 0.0, 1.0))

func _pursuit(race) -> void:
	var tr = race.track
	var m = race.model
	var i: int = int(tr.sample_info(m.position)["index"])
	var j: int = mini(i + 8, tr.centerline.size() - 1)
	var fwd := Vector2(sin(m.heading), -cos(m.heading))
	var to: Vector2 = (tr.centerline[j] - m.position).normalized()
	_steer(clampf(atan2(fwd.cross(to), fwd.dot(to)) * 2.0, -1.0, 1.0))
	Input.action_press("throttle", 0.8 if m.speed_mps() < 14.0 else 0.0)

func _run() -> void:
	var seconds := float(_arg("--seconds", "6"))
	var want := _arg("--tracks", "REF-01,REF-05").split(",")
	var out := []
	# the engine's own first frames (hub, fonts) are not part of the measurement: load the hub once
	change_scene_to_file("res://scenes/labs/nti_ref_lab_hub.tscn")
	await scene_changed
	for k in 30:
		await process_frame
	for t in HUB.TRACKS:
		if not want.has(str(t["ref"])):
			continue
		ProjectSettings.set_setting("nitro/selected_track", t["path"])
		ProjectSettings.set_setting("nitro/car_variant", _arg("--car", "a86_kitsune"))
		ProjectSettings.set_setting("nitro/ref_lab/recorder", true)
		ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
		print("STARTUP_MARK load ", t["ref"])
		var t0 := Time.get_ticks_usec()
		var hub = current_scene
		if hub != null and hub.has_method("drive"):
			hub.cfg["track"] = HUB.TRACKS.find(t)
			hub.cfg["car"] = _arg("--car", "a86_kitsune")
			hub.cfg["recorder"] = true
			hub.drive()
		else:
			change_scene_to_file(RACE_SCENE)
		await scene_changed
		var race = current_scene
		var session = race.get_node_or_null("NTI reference session")
		var pre_frames := PackedFloat32Array()
		var last := Time.get_ticks_usec()
		while not _drivable(race, session):
			await process_frame
			var now := Time.get_ticks_usec()
			pre_frames.append((now - last) / 1000.0)
			last = now
			if (now - t0) > 120_000_000:
				break
		var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
		print("STARTUP_MARK drivable ", t["ref"])
		var frames := PackedFloat32Array()
		last = Time.get_ticks_usec()
		var t1 := last
		while Time.get_ticks_usec() - t1 < int(seconds * 1e6):
			_pursuit(race)
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append((now - last) / 1000.0)
			last = now
		for a in ["throttle", "steer_left", "steer_right"]:
			Input.action_release(a)
		print("STARTUP_MARK end ", t["ref"])
		var sorted := frames.duplicate()
		sorted.sort()
		var over50 := 0
		var over100 := 0
		var sum := 0.0
		for f in frames:
			sum += f
			over50 += int(f > 50.0)
			over100 += int(f > 100.0)
		var at := 0
		for k in frames.size():
			if frames[k] > frames[at]:
				at = k
		var t_at := 0.0
		for k in at:
			t_at += frames[k]
		var first := []
		for k in mini(12, frames.size()):
			first.append(snappedf(frames[k], 0.1))
		var row := {"ref": t["ref"], "load_ms": snappedf(load_ms, 1.0), "frames": frames.size(),
			"mean_ms": snappedf(sum / maxf(1.0, frames.size()), 0.01), "median_ms": snappedf(sorted[sorted.size() / 2], 0.01),
			"max_ms": snappedf(sorted[sorted.size() - 1], 0.1), "max_at_frame": at, "max_at_s": snappedf(t_at / 1000.0, 0.01), "over_50ms": over50, "over_100ms": over100,
			"first_12_frames_ms": first, "max_loading_frame_ms": snappedf(Array(pre_frames).max() if pre_frames.size() > 0 else 0.0, 0.1),
			"car_moved_m": snappedf(race.model.position.distance_to(race.track.start_position()), 0.1),
			"warmup": session.get("warmup") if session.get("warmup") != null else {},
			"handoff_left_open": root.get_node_or_null("Ref LAB loading handoff") != null}
		print("STARTUP ", JSON.stringify(row))
		out.append(row)
		change_scene_to_file("res://scenes/labs/nti_ref_lab_hub.tscn")
		await scene_changed
		for k in 20:
			await process_frame
	var path := _arg("--out", "")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"probe": "ref-lab-startup-1", "renderer": RenderingServer.get_current_rendering_driver_name(),
			"gpu": RenderingServer.get_video_adapter_name(), "seconds": seconds, "tracks": out}, " "))
		f.close()
	print("STARTUP PROBE DONE")
	quit(0)
