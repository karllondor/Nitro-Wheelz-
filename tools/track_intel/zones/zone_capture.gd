extends SceneTree
## #164 REF LAB 1.5: every zone of a reference track as the game draws it, rendered (not headless):
## a straight-down view centred on the zone and a driver's-eye view from 25 m before it.
##   xvfb-run -a -s "-screen 0 960x720x24" godot --path game --rendering-driver opengl3 --resolution 960x720 \
##     --script <abs>/tools/track_intel/zones/zone_capture.gd -- --track REF-05 --out <dir> [--tag before]
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")

func _initialize() -> void:
	_run.call_deferred()

func _arg(n: String, fallback := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(n)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _shot(path: String) -> void:
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _run() -> void:
	var ref := _arg("--track", "REF-05")
	var out := _arg("--out", "user://zones")
	var tag := _arg("--tag", "")
	DirAccess.make_dir_recursive_absolute(out)
	for t in HUB.TRACKS:
		if t["ref"] == ref:
			ProjectSettings.set_setting("nitro/selected_track", t["path"])
	ProjectSettings.set_setting("nitro/ref_lab/recorder", false)
	change_scene_to_file("res://scenes/labs/nti_ref_race.tscn")
	await scene_changed
	var race = current_scene
	while not race.venue_ready:
		await process_frame
	var session = race.get_node("NTI reference session")
	while not session.built:
		await process_frame
	for k in 20:
		await process_frame
	var layout = race.track.layout
	print("ZONE_RULE %s %s" % [layout.get("zone_rule"), JSON.stringify(session.get("zone_changes"))])
	session.set_process(false)          # keep the per-frame emphasis from re-fading the zone being shown
	for ml in session._mark_labels:
		(ml["label"] as Label3D).visible = false
	var cam := Camera3D.new()
	race.add_child(cam)
	cam.far = 600.0
	for z in layout.zones:
		var s_mid: float = (float(z["s0"]) + float(z["s1"])) * 0.5 if z["kind"] == "OZ" else float(z["s"])
		var c: Vector2 = layout.point_at(s_mid, 0.0)
		# light the zone as "next" so it is drawn at full strength
		for zn in session._zone_nodes:
			var mat := (zn["mesh"] as MeshInstance3D).material_override as StandardMaterial3D
			mat.albedo_color.a = 1.0 if zn["id"] == z["id"] else 0.25
			(zn["label"] as Label3D).visible = zn["id"] == z["id"]
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(46.0, float(z["s1"]) - float(z["s0"]) + 24.0) if z["kind"] == "OZ" else 40.0
		cam.global_position = Vector3(c.x, 120.0, c.y)
		cam.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		cam.make_current()
		await _shot(out.path_join("%s_%s_top%s.png" % [ref, z["id"], ("_" + tag) if tag != "" else ""]))
		var s_eye: float = maxf(0.0, (float(z["s0"]) if z["kind"] == "OZ" else float(z["s"])) - 25.0)
		var eye: Vector2 = layout.point_at(s_eye, 0.0)
		var look: Vector2 = layout.point_at(s_mid, 0.0)
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 70.0
		cam.global_position = Vector3(eye.x, 5.0, eye.y)
		cam.look_at(Vector3(look.x, 0.0, look.y), Vector3.UP)
		await _shot(out.path_join("%s_%s_eye%s.png" % [ref, z["id"], ("_" + tag) if tag != "" else ""]))
	quit()
