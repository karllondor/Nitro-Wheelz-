extends SceneTree
## #161 Phase D · REF LAB 1.7 content capture of the AI DRIVER mode, the way the owner starts it: the LAB hub
## (nti_ref_lab_hub.tscn) with track / car / profile / camera / telemetry set as on the AI DRIVER page, then the hub's
## own drive_ai() (stock setup, recorder off, the trained checkpoint from res://scripts/track_intel/driver/checkpoints). The driver
## presses the InputMap actions only. Godot Movie Maker, real rendering, the game's own engine and tyre audio.
##   xvfb-run -a -s "-screen 0 1200x2000x24" godot --path <staged LAB tree> --write-movie <out>.avi --fixed-fps 60 \
##       --script <abs>/tools/track_intel/driver/ai_driver_capture.gd -- --track REF-01 --car a86_kaiju \
##       --profile PRO [--camera 1] [--telemetry 1] [--quality HIGH] [--tail 4] [--max-s 150] [--stations 300,575]
## --stations (V3 before/after footage): prints "STATION s=<m> frame=<n>" when the judge's station first reaches each
## value, so two runs are cut at the same track positions (read only; nothing is written to the race).
## --physics <id> (REF LAB 1.9 PHYSICS LAB footage): selects the PHYSICS LAB variant the way the hub's PHYSICS LAB page
## does (ProjectSetting nitro/ref_lab/physics) before the drive; default A STOCK. The race applies it as in the app.
const HUB_SCENE := "res://scenes/labs/nti_ref_lab_hub.tscn"
const DEV = preload("res://scripts/dev_settings.gd")

func _arg(n: String, fallback := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(n)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
	_run.call_deferred()

func _mark(tag: String, extra := "") -> void:
	print("%s frame=%d physics=%d %s" % [tag, Engine.get_frames_drawn(), Engine.get_physics_frames(), extra])

func _run() -> void:
	# offline Movie Maker frames are slow (software GL): AUTO would step down, so the production profile is pinned
	var q := DEV.RENDER_QUALITY_NAMES.find(_arg("--quality", "HIGH"))
	if q >= DEV.RENDER_PROFILE_BASE and q < DEV.RENDER_LAB_BASE:
		DEV.set_render_quality(q)
	ProjectSettings.set_setting("nitro/ref_lab/physics", _arg("--physics", "A"))
	change_scene_to_file(HUB_SCENE)
	await scene_changed
	var hub = current_scene
	var ti := -1
	for i in hub.TRACKS.size():
		if str(hub.TRACKS[i]["ref"]) == _arg("--track", "REF-01"):
			ti = i
	if ti < 0:
		print("ERROR: no track")
		quit(1)
		return
	hub.cfg["track"] = ti
	hub.cfg["car"] = _arg("--car", "a86_kaiju")
	hub.cfg["camera"] = int(_arg("--camera", "1"))
	hub.cfg["ai_profile"] = _arg("--profile", "PRO")
	hub.cfg["ai_telemetry"] = _arg("--telemetry", "1") == "1"
	hub.show_ai()
	for i in 30:
		await process_frame
	_mark("HUB_AI_PAGE", "%s %s %s" % [_arg("--track", "REF-01"), hub.cfg["car"], hub.cfg["ai_profile"]])
	hub.drive_ai()
	await scene_changed
	var race = current_scene
	var session = race.get_node("NTI reference session")
	while not session.built:
		await process_frame
	while session.ai_driver == null:
		await process_frame
	_mark("CLIP_START", "AI DRIVER %s PHYSICS %s" % [JSON.stringify(race.get_meta("nti_ai_driver", {})), JSON.stringify(race.get_meta("nti_physics_lab", {}))])
	var t := 0.0
	var max_s := float(_arg("--max-s", "150"))
	var stations: Array = []
	for v in _arg("--stations", "").split(",", false):
		stations.append(float(v))
	var judge = session.recorder.judge
	while t < max_s and not race.finished:
		await physics_frame
		if race.is_physics_processing():
			t += 1.0 / 120.0
			while not stations.is_empty() and float(judge.s) >= float(stations[0]):
				_mark("STATION", "s=%.0f judge_s=%.2f sim=%.3f" % [float(stations[0]), float(judge.s), t])
				stations.pop_front()
	_mark("FINISH" if race.finished else "TIMEOUT", "sim %.2f s" % t)
	var tail := float(_arg("--tail", "4"))
	var w := 0.0
	while w < tail:
		await process_frame
		w += 1.0 / 60.0
	_mark("CLIP_END")
	quit(0)
