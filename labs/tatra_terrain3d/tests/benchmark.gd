extends Node
## Two fixed 120 Hz production driving ticks per rendered frame. Measure wall
## time between presented renderer callbacks; a slow host does not alter poses.
const WARMUP := 30
const SAMPLES := 120
const STEP := 1.0 / 120.0
const ADAPTER = preload("res://lab/terrain_adapter.gd")

func ray(space: PhysicsDirectSpaceState3D, x: float, z: float) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(x, 1500, z), Vector3(x, -1500, z), ADAPTER.COLLISION_LAYER))

func survey(lab) -> Dictionary:
	var world: NitroTerrainWorld = lab.race.track.terrain
	var field := world.field
	var ground = lab.native
	var errors := {"vertices": 0, "vertex_error_m": 0.0, "route_hits": 0, "ray_error_m": 0.0,
		"max_ground_above_road_m": 0.0, "max_grade_pct": 0.0}
	var track = lab.race.track
	var space := world.get_world_3d().direct_space_state
	for i in track.centerline.size():
		var p: Vector2 = track.centerline[i]
		var next: int = (i + 1) % track.centerline.size()
		var distance := p.distance_to(track.centerline[next])
		var dy: float = track.heights[next] - track.heights[i]
		errors.max_grade_pct = maxf(errors.max_grade_pct, 100.0 * absf(dy) / maxf(distance, 0.01))
		if ground != null:
			var hit := ray(space, p.x, p.y)
			if not hit.is_empty():
				errors.route_hits += 1
				var y: float = hit.position.y
				errors.ray_error_m = maxf(errors.ray_error_m, absf(y - field.height_at(p.x, p.y)))
				errors.max_ground_above_road_m = maxf(errors.max_ground_above_road_m, y - track.heights[i])
	if ground != null:
		for z in field.nz:
			for x in field.nx:
				var v := Vector3(x * field.STEP - field.HALF_X, 0, z * field.STEP - field.HALF_Z)
				var h: float = ground.data.get_height(v)
				if is_finite(h):
					errors.vertices += 1
					errors.vertex_error_m = maxf(errors.vertex_error_m, absf(h - field.height[z * field.nx + x]))
		errors.regions = ground.data.get_region_count()
		errors.padded_hole = ground.data.get_control_hole(Vector3(-600, 0, -700)) and ray(space, -600.25, -700.25).is_empty()
	errors.route_samples = track.centerline.size()
	errors.expected_vertices = field.nx * field.nz
	return errors

func run(lab) -> void:
	var race = lab.race
	race.set_physics_process(false)
	race.set_process(false)
	var initial: Vector2 = race.model.position
	var failures: Array[String] = []
	await get_tree().physics_frame
	var geometry := survey(lab)
	if lab.native != null and (geometry.vertices != geometry.expected_vertices or
			geometry.vertex_error_m > 0.001 or geometry.route_hits != geometry.route_samples or geometry.ray_error_m > 0.25 or geometry.max_ground_above_road_m > 0.02 or not geometry.padded_hole):
		failures.append("native height/coverage/hole")
	var frames := PackedFloat64Array()
	var draw_calls := PackedInt32Array()
	var primitives := PackedInt32Array()
	var peak_car_gap := 0.0
	var clock := 0
	var poses := PackedFloat32Array()
	Input.action_press("throttle")
	for frame in WARMUP + SAMPLES:
		for tick in 2:
			race._physics_process(STEP)
		race._process(2.0 * STEP)
		var p: Vector2 = race.model.position
		poses.append_array([p.x, p.y, race.car_y, race.model.heading])
		peak_car_gap = maxf(peak_car_gap, absf(race.car_y - race.track.road_height_at(p)))
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if frame >= WARMUP:
			frames.append((now - clock) / 1000.0)
			draw_calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		clock = now
		await get_tree().process_frame
	Input.action_release("throttle")
	var moved := initial.distance_to(race.model.position)
	if moved < 1.0 or peak_car_gap > 0.02:
		failures.append("production car motion/road alignment")
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(poses.to_byte_array())
	var viewport := get_viewport()
	var variant := "native" if lab.native != null else "original"
	var out := OS.get_environment("TATRA_EVIDENCE")
	var raw_frames := Array(frames)
	frames.sort()
	draw_calls.sort()
	primitives.sort()
	var metrics := {"variant": variant, "fixture_sha256": FileAccess.get_sha256(lab.FIXTURE),
		"engine": Engine.get_version_info().string, "os": OS.get_name(), "arch": Engine.get_architecture_name(),
		"method": RenderingServer.get_current_rendering_method(), "gpu": RenderingServer.get_video_adapter_name(),
		"viewport": [int(viewport.size.x), int(viewport.size.y)], "scale": viewport.scaling_3d_scale,
		"msaa": viewport.msaa_3d, "quality": NitroDevSettings.render_quality(), "camera": race.camera_mode,
		"car": NitroCarCatalog.selected(), "time": race.time_of_day, "warmup": WARMUP, "samples": SAMPLES,
		"p50_ms": frames[ceili(SAMPLES * 0.50) - 1], "p95_ms": frames[ceili(SAMPLES * 0.95) - 1],
		"fps": SAMPLES * 1000.0 / frames_sum(frames), "draw_calls_p50": draw_calls[SAMPLES / 2],
		"primitives_p50": primitives[SAMPLES / 2], "load_ms": lab.build_ms, "conversion_ms": lab.convert_ms,
		"moved_m": moved, "peak_car_road_gap_m": peak_car_gap, "poses_sha256": digest.finish().hex_encode(),
		"camera_transform": str(viewport.get_camera_3d().global_transform), "geometry": geometry,
		"failures": failures}
	if lab.native != null:
		metrics["portal_open_restore"] = await portal_probe(lab)
		if not metrics.portal_open_restore:
			failures.append("native hole open/restore")
	if out != "":
		var path := out.path_join(variant)
		var image := viewport.get_texture().get_image()
		if image.save_png(path + ".png") != OK:
			failures.append("capture write")
		await overview(lab, path)
		metrics["frames_ms"] = raw_frames
		var file := FileAccess.open(path + ".json", FileAccess.WRITE)
		if file == null:
			failures.append("metrics write")
		else:
			file.store_line(JSON.stringify(metrics, "\t"))
			file.close()
		metrics.erase("frames_ms")
	var report := JSON.stringify(metrics)
	if OS.get_name() == "Android":
		# Godot's Android logger truncates long lines at about 1 KiB.
		for offset in range(0, report.length(), 400):
			print("TATRA_PART ", report.substr(offset, 400))
		print("TATRA_END")
	else:
		print("TATRA_RESULT ", report)
	lab.return_to_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.has_feature("web"):
		# Keep the page and its audio context alive at the selector after a trial.
		queue_free()
		return
	get_tree().quit(0 if failures.is_empty() else 1)

func portal_probe(lab) -> bool:
	# Change one off-road 8 m square only after the drive, then restore it.
	var ground = lab.native
	var space = lab.race.get_world_3d().direct_space_state
	var x := 402.5
	var z := 350.5
	var before := ray(space, x, z)
	if before.is_empty():
		return false
	var opened := false
	for make_hole in [true, false]:
		for px in range(398, 408, 2):
			for pz in range(346, 356, 2):
				ground.data.set_control_hole(Vector3(px, 0, pz), make_hole)
		ground.data.update_maps(ClassDB.class_get_integer_constant("Terrain3DRegion", "TYPE_CONTROL"))
		ADAPTER.rebuild_collision(ground)
		await get_tree().physics_frame
		if make_hole:
			opened = ray(space, x, z).is_empty()
	var after := ray(space, x, z)
	return opened and not after.is_empty() and absf(after.position.y - before.position.y) < 0.005

func overview(lab, path: String) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	# Same surveyed viewpoint over the opposite side of the loop in both runs.
	for canvas in lab.race.find_children("*", "CanvasLayer", true, false):
		canvas.visible = false
	camera.position = Vector3(180, 255, 100)
	camera.look_at(Vector3(-115, 80, -180))
	for frame in 5:
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path + "-overview.png")

func frames_sum(frames: PackedFloat64Array) -> float:
	var total := 0.0
	for ms in frames:
		total += ms
	return total
