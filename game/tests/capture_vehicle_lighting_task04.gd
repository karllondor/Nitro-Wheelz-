extends SceneTree
## Run on a GL display with fixed render quality. Pass an absolute output directory,
## then optionally "probe", "receivers", "rear", "reference", or "perf".
## Add "correction" for the earlier beam or central spot. Use "perf reference"
## for the matched frame-time comparison with both rear lights active.
const LAMPS = preload("res://scripts/lighting/car_lamps.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const NET = preload("res://scripts/net/net_protocol.gd")
const RACE = preload("res://scenes/race.tscn")

var race
var out: String
var failures := 0
var correction := false
enum BeamProfile { STOCK, EARLIER, PUBLISHED, CURRENT }
const BEAM_ENERGY := [15.2, 15.2, 25.8, LAMPS.ENERGY]
const CENTRAL_TAIL := 2.4
const CENTRAL_STOP := 7.2

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    if args.is_empty() or DisplayServer.get_name() == "headless":
        printerr("Provide an output directory and use a GL display.")
        quit(2)
        return
    out = args[0]
    correction = args.has("correction")
    DirAccess.make_dir_recursive_absolute(out)
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting("nitro/selected_track", NET.PARK_PATH)
    if args.has("probe"):
        _launch("white")
        await _probe()
    elif args.has("receivers"):
        _launch("white", "res://tracks/testandori_raceway.json")
        await _receivers()
    elif args.has("perf"):
        _launch("white")
        await _performance(args.has("reference"))
    elif args.has("reference"):
        _launch("white", "res://tracks/testandori_raceway.json")
        await _reference()
    elif args.has("rear"):
        _launch("white")
        await _rear()
        await _stacked_surfaces()
    else:
        var variants := [args[1]] if args.size() == 2 and CARS.ORDER.has(args[1]) else CARS.ORDER
        for variant in variants:
            _launch(variant)
            await _camera_matrix(variant)
            if variant == "white":
                await _rear()
                await _stacked_surfaces()
            race.queue_free()
            await process_frame
    if is_instance_valid(race):
        race.queue_free()
        await process_frame
    quit(0 if failures == 0 else 1)

func _launch(variant: String, track := NET.PARK_PATH) -> void:
    ProjectSettings.set_setting("nitro/car_variant", variant)
    ProjectSettings.set_setting("nitro/selected_track", track)
    race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.touch.hide()
    if race.park != null:
        race.park.air.reset()
        _pose(Vector2(-5.0, 30.0), 0.0)
    race._apply_time_of_day(TIME.Preset.NIGHT)
    # The Task 01 draft can be tested with the same camera and fixed cloud phase.
    var atmosphere: Node = race.track.get_node_or_null("Race atmosphere")
    if atmosphere != null and atmosphere.has_method("set_phase"):
        atmosphere.set_process(false)
        atmosphere.call("set_phase", 0.0)

func _pose(at: Vector2, heading: float) -> void:
    race.model.reset(at, heading)
    race.car_y = race.track.road_height_at(at)
    race._update_visuals()
    race._snap_cameras()

func _camera_matrix(variant: String) -> void:
    for preset in TIME.LABELS.size():
        race._apply_time_of_day(preset)
        for mode in race.CAMERA_NAMES.size():
            race.set_camera_mode(mode, false)
            var key: String = TIME.LABELS[preset].to_lower().replace(" ", "-")
            await _shot("%s-%s-%d" % [variant, key, mode])
    var view := Camera3D.new()
    root.add_child(view)
    view.position = race.car_root.position + Vector3(0.9, 1.7, 5.0)
    view.look_at(race.car_root.position + Vector3(0, 0.55, 0))
    view.make_current()
    race.lamps.set_replay_state(LAMPS.POSITION | LAMPS.BRAKING, true)
    await _shot(variant + "-reverse-fit")
    view.position = race.car_root.position + Vector3(1.0, 1.7, -6.0)
    view.look_at(race.car_root.position + Vector3(0, 0.55, 0))
    await _shot(variant + "-front-fit")
    race.lamps.set_replay_state(LAMPS.POSITION)
    view.queue_free()
    await process_frame

func _beam(radius: float, profile := BeamProfile.CURRENT) -> void:
    var stock := profile == BeamProfile.STOCK
    var earlier := profile != BeamProfile.CURRENT
    for i in race.lamps.spots.size():
        var beam: SpotLight3D = race.lamps.spots[i]
        var side := -1.0 if i == 0 else 1.0
        beam.spot_range = 54.0 if stock else LAMPS.RANGE
        beam.spot_angle = radius
        beam.light_energy = BEAM_ENERGY[profile]
        beam.light_color = Color("#fff4dc") if earlier else LAMPS.BEAM_COLOR
        beam.spot_attenuation = 0.72 if earlier else LAMPS.DISTANCE_ATTENUATION
        beam.spot_angle_attenuation = 0.84 if stock else LAMPS.ANGLE_ATTENUATION
        var tilt := 2.35 if stock else (4.0 if earlier else LAMPS.DOWN_DEGREES)
        var toe := 2.0 if stock else (10.0 if earlier else LAMPS.TOE_DEGREES)
        beam.rotation_degrees = Vector3(-tilt, -side * toe, 0.0)

func _probe() -> void:
    # The unchanged Park environment and asphalt, from a fixed diagnostic view.
    _pose(Vector2(-35.0, 30.0), 0.0)
    var view := Camera3D.new()
    view.projection = Camera3D.PROJECTION_ORTHOGONAL
    view.size = 71.0
    root.add_child(view)
    var origin: Vector3 = race.car_root.global_position
    var center := origin + Vector3(0, 0, -32)
    view.position = center + Vector3.UP * 85.0
    view.look_at(center, Vector3.FORWARD)
    view.make_current()
    race._set_lamp_mode(LAMPS.Mode.OFF)
    var unlit := await _shot("beam-off")
    race._set_lamp_mode(LAMPS.Mode.ON)
    race.lamps.set_rear_spill_enabled(false)
    var profiles := [["18.5", 18.5, BeamProfile.STOCK], ["22.0", 22.0, BeamProfile.CURRENT],
        ["25.0", 25.0, BeamProfile.CURRENT], ["published-22.0", 22.0, BeamProfile.PUBLISHED]]
    if correction:
        profiles[0] = ["previous-22.0", 22.0, BeamProfile.EARLIER]
    for profile in profiles:
        _beam(profile[1], profile[2])
        var lit := await _shot("beam-" + str(profile[0]))
        for distance in [6, 10, 15, 20, 30, 40, 45, 48, 50, 52, 54, 56, 58, 60, 62, 64]:
            var samples := PackedStringArray()
            for x in [-10, -6, -4, -2, 0, 2, 4, 6, 10]:
                var p := view.unproject_position(Vector3(origin.x + x, 0.05, origin.z - distance))
                samples.append("%.1f" % (_delta(lit, unlit, p).get_luminance() * 255.0))
            print("BEAM profile=%s distance=%d xs=-10,-6,-4,-2,0,2,4,6,10 luma8=%s" %
                [profile[0], distance, ",".join(samples)])
    view.queue_free()

func _receivers() -> void:
    race.set_camera_mode(1, false)
    _pose(Vector2(167.3, 11.0), PI)
    race._set_lamp_mode(LAMPS.Mode.OFF)
    await _shot("testandori-off")
    race._set_lamp_mode(LAMPS.Mode.ON)
    race.lamps.set_rear_spill_enabled(false)
    _beam(22.0 if correction else 18.5, BeamProfile.EARLIER if correction else BeamProfile.STOCK)
    await _shot("testandori-before" if correction else "testandori-stock")
    _beam(LAMPS.ANGLE)
    await _shot("testandori-candidate")
    if correction:
        _beam(25.0)
        await _shot("testandori-25")
        _beam(LAMPS.ANGLE)
    race.set_camera_mode(0, false)
    await _shot("testandori-candidate-top")

func _reference() -> void:
    _pose(Vector2(-167.4, 104.0), 0.0)
    for child in race.get_children():
        if child is CanvasLayer:
            child.visible = false
    var origin: Vector3 = race.car_root.global_position
    var view := Camera3D.new()
    view.projection = Camera3D.PROJECTION_ORTHOGONAL
    view.size = 42.0
    root.add_child(view)
    var center := origin + Vector3.FORWARD * 13.0
    view.position = center + Vector3.UP * 85.0
    view.look_at(center, Vector3.FORWARD)
    view.make_current()
    race._set_lamp_mode(LAMPS.Mode.OFF)
    var unlit := await _shot("reference-off")
    race._set_lamp_mode(LAMPS.Mode.ON)
    Input.action_press("brake")
    race._read_lamps()
    if (race.lamps.bits & LAMPS.BRAKING) == 0:
        failures += 1
        printerr("Brake input did not enable STOP in the reference capture.")
    for profile in [["before", 22.0, true], ["22", 22.0, false], ["25", 25.0, false]]:
        _reference_profile(profile[2], profile[1])
        var lit := await _shot("reference-" + str(profile[0]))
        for distance in [5, 6, 10, 20, 30]:
            var values := PackedStringArray()
            for x in [-9, -2, 0, 2, 9]:
                var at: Vector3 = origin + Vector3(x, 0.0, -distance)
                values.append("%.1f" % (_road_delta(lit, unlit, view, at).get_luminance() * 255.0))
            print("REFERENCE %s distance=%d xs=-9,-2,0,2,9 luma8=%s" %
                [profile[0], distance, ",".join(values)])
        for distance in [2.7, 3.1, 3.5, 4.0]:
            var values := PackedStringArray()
            for x in [-0.7, 0.0, 0.7]:
                var at: Vector3 = origin + Vector3(x, 0.0, distance)
                values.append("%.1f" % (_road_delta(lit, unlit, view, at).r * 255.0))
            print("REFERENCE_STOP %s distance=%.1f xs=-0.7,0,0.7 red8=%s" %
                [profile[0], distance, ",".join(values)])
    _reference_profile(false, LAMPS.ANGLE)
    var braking := await _shot("reference-red-stop")
    Input.action_release("brake")
    race._set_lamp_mode(LAMPS.Mode.AUTO)
    var position := await _shot("reference-red-position")
    _check_red_footprint(position, braking, unlit, view, origin)
    Input.action_press("brake")
    race._read_lamps()
    view.projection = Camera3D.PROJECTION_PERSPECTIVE
    view.fov = 48.0
    view.position = origin + Vector3(-9.0, 3.4, 7.2)
    view.look_at(origin + Vector3(0.0, 0.4, -1.6))
    _reference_profile(true, 22.0)
    await _shot("reference-side-before")
    _reference_profile(false, LAMPS.ANGLE)
    await _shot("reference-side-after")
    Input.action_release("brake")
    race._read_lamps()
    await _shot("reference-side-position")
    view.queue_free()

func _check_red_footprint(position: Image, braking: Image, off: Image, view: Camera3D, origin: Vector3) -> void:
    var tail := _reference_red_samples(position, off, view, origin)
    var stop := _reference_red_samples(braking, off, view, origin)
    print("REFERENCE_RED x=-0.7,0,0.7 at 3.1m, center at 4m. Position=%s STOP=%s" % [tail, stop])
    if (minf(tail.x, tail.z) < 25.0 or tail.y >= minf(tail.x, tail.z) * 0.45 or tail.w < 12.0
            or stop.x < tail.x + 12.0 or stop.z < tail.z + 12.0 or stop.w < tail.w + 8.0):
        failures += 1
        printerr("Overhead view should show both position lamps and stronger STOP spill across the asphalt.")

func _reference_red_samples(lit: Image, off: Image, view: Camera3D, origin: Vector3) -> Vector4:
    var values := Vector4.ZERO
    var offsets := [Vector3(-0.7, 0, 3.1), Vector3(0, 0, 3.1), Vector3(0.7, 0, 3.1), Vector3(0, 0, 4.0)]
    for index in offsets.size():
        var delta := _road_delta(lit, off, view, origin + offsets[index])
        values[index] = (delta.r - maxf(delta.g, delta.b)) * 255.0
    return values

func _road_delta(lit: Image, unlit: Image, view: Camera3D, at: Vector3) -> Color:
    at.y = race.track.road_height_at(Vector2(at.x, at.z)) + 0.03
    return _delta(lit, unlit, view.unproject_position(at))

func _reference_profile(before: bool, radius: float) -> void:
    _beam(radius, BeamProfile.PUBLISHED if before else BeamProfile.CURRENT)
    for i in race.lamps.rear_spots.size():
        var spill: SpotLight3D = race.lamps.rear_spots[i]
        var side := -1.0 if i == 0 else 1.0
        var down := 47.0 if before else LAMPS.REAR_DOWN_DEGREES
        var toe := 12.0 if before else LAMPS.REAR_TOE_DEGREES
        spill.rotation_degrees = Vector3(-down, 180.0 + side * toe, 0.0)
        spill.light_energy = 12.0 if before else LAMPS.STOP_ENERGY
        spill.light_color = Color("#ff2437") if before else LAMPS.REAR_COLOR
        spill.spot_angle = 29.0 if before else LAMPS.REAR_ANGLE

func _rear() -> void:
    var view := Camera3D.new()
    root.add_child(view)
    var origin: Vector3 = race.car_root.global_position
    view.position = origin + Vector3(0, 3.3, 8.0)
    view.look_at(origin + Vector3(0, 0.5, 1.4))
    view.make_current()
    race._set_lamp_mode(LAMPS.Mode.OFF)
    var unlit := await _shot("rear-off")
    race._set_lamp_mode(LAMPS.Mode.ON)
    var tail := await _shot("rear-tail")
    var previous_tail: Image
    var previous_stop: Image
    var central: SpotLight3D
    if correction:
        central = _central_spill()
        race.lamps.set_rear_spill_enabled(false)
        central.visible = true
        central.light_energy = CENTRAL_TAIL
        previous_tail = await _shot("rear-previous-tail")
        central.visible = false
        race.lamps.set_rear_spill_enabled(true)
    race.lamps.set_replay_state(LAMPS.POSITION | LAMPS.BRAKING)
    var stop := await _shot("rear-stop")
    if correction:
        race.lamps.set_rear_spill_enabled(false)
        central.visible = true
        central.light_energy = CENTRAL_STOP
        previous_stop = await _shot("rear-previous-stop")
        central.visible = false
        central.queue_free()
        race.lamps.set_rear_spill_enabled(true)
    race.lamps.set_replay_state(LAMPS.POSITION, true)
    await _shot("rear-reverse")
    race.lamps.set_replay_state(LAMPS.POSITION | LAMPS.BRAKING, true)
    await _shot("rear-reverse-stop")
    for distance in [2.8, 3.1, 3.5, 4.0, 5.0]:
        var t := _rear_red(tail, unlit, view, Vector3(origin.x, 0.05, origin.z + distance))
        var b := _rear_red(stop, unlit, view, Vector3(origin.x, 0.05, origin.z + distance))
        print("REAR distance=%.1f left/center/right tail_red8=%s brake_red8=%s" % [distance, t, b])
        if correction:
            var point := Vector3(origin.x, 0.05, origin.z + distance)
            var old_tail := _rear_red(previous_tail, unlit, view, point)
            var old_stop := _rear_red(previous_stop, unlit, view, point)
            print("REAR_PREVIOUS distance=%.1f left/center/right tail_red8=%s brake_red8=%s" % [distance, old_tail, old_stop])
            if is_equal_approx(distance, 3.1) and (minf(b.x, b.z) <= old_stop.y + 5.0 or b.y >= minf(b.x, b.z) * 0.45):
                failures += 1
                printerr("Both new STOP pools should be brighter than the old center and visibly separated.")
    race._apply_time_of_day(TIME.Preset.DAY)
    race._set_lamp_mode(LAMPS.Mode.OFF)
    await _shot("rear-day-off")
    race.lamps.set_replay_state(LAMPS.BRAKING)
    await _shot("rear-day-off-stop")
    view.queue_free()

func _central_spill() -> SpotLight3D:
    var central := race.lamps.rear_spots[0].duplicate() as SpotLight3D
    central.position.x = 0.0
    central.rotation_degrees = Vector3(-49.0, 180.0, 0.0)
    central.light_color = Color("#ff2437")
    central.spot_angle = 40.0
    central.visible = false
    race.car_root.add_child(central)
    return central

func _rear_red(lit: Image, off: Image, view: Camera3D, center: Vector3) -> Vector3:
    var mount: SpotLight3D = race.lamps.rear_spots[1]
    var offset := Vector3(mount.global_position.x - race.car_root.global_position.x + 0.12, 0, 0)
    return 255.0 * Vector3(
        _delta(lit, off, view.unproject_position(center - offset)).r,
        _delta(lit, off, view.unproject_position(center)).r,
        _delta(lit, off, view.unproject_position(center + offset)).r)

func _stacked_surfaces() -> void:
    race._apply_time_of_day(TIME.Preset.NIGHT)
    var paving := race.track.get_node("Nitro Wheelz Park paving") as MeshInstance3D
    var deck := MeshInstance3D.new()
    var surface := BoxMesh.new()
    surface.size = Vector3(5.0, 0.2, 9.0)
    deck.mesh = surface
    deck.material_override = paving.material_override
    var origin: Vector3 = race.car_root.global_position
    deck.position = origin + Vector3(0, 2.3, -1.0)
    root.add_child(deck)
    race.car_root.position.y += 2.4
    var view := Camera3D.new()
    root.add_child(view)
    view.position = origin + Vector3(0, 5.8, 9.0)
    view.look_at(origin + Vector3(0, 1.1, 2.8))
    view.make_current()
    race.lamps.set_replay_state(0)
    var unlit := await _shot("deck-off")
    race.lamps.set_replay_state(LAMPS.BRAKING)
    var stop := await _shot("deck-stop")
    var upper := _rear_red(stop, unlit, view, origin + Vector3(0, 2.4, 3.15))
    var lower := _rear_red(stop, unlit, view, Vector3(origin.x, 0.05, origin.z + 3.85))
    print("DECK left/center/right red8 upper=%s lower=%s" % [upper, lower])
    if minf(upper.x, upper.z) < 3.0 or lower.abs().length() > 1.0:
        failures += 1
        printerr("Rear STOP should illuminate the deck without lighting the lower asphalt sample.")
    view.queue_free()
    deck.queue_free()

func _performance(reference: bool) -> void:
    race.set_camera_mode(1, false)
    race._set_lamp_mode(LAMPS.Mode.ON)
    race.lamps.set_replay_state(LAMPS.POSITION | LAMPS.BRAKING)
    var central := _central_spill() if correction and not reference else null
    for before in [true, false, false, true, true, false]:
        var stock: bool = before and not correction and not reference
        if reference:
            _reference_profile(before, 22.0 if before else LAMPS.ANGLE)
        else:
            _beam(18.5 if stock else LAMPS.ANGLE, BeamProfile.STOCK if stock else BeamProfile.CURRENT)
            race.lamps.set_rear_spill_enabled(not before)
        if central != null:
            central.visible = before
            central.light_energy = CENTRAL_STOP
        for i in 45:
            await process_frame
        var samples := PackedFloat32Array()
        var elapsed := Time.get_ticks_usec()
        for i in 120:
            await process_frame
            var now := Time.get_ticks_usec()
            samples.append((now - elapsed) / 1000.0)
            elapsed = now
        samples.sort()
        var rss := []
        var rss_mib := 0.0
        if OS.get_name() == "Linux" and OS.execute("ps", ["-o", "rss=", "-p", str(OS.get_process_id())], rss) == 0:
            rss_mib = float(str(rss[0]).strip_edges()) / 1024.0
        var label := "stock" if stock else ("before" if before else "candidate")
        print("FRAME %s p50_ms=%.2f p95_ms=%.2f p50_fps=%.1f static_mib=%.1f rss_mib=%.1f draw_calls=%d" %
            [label, samples[59], samples[113], 1000.0 / samples[59],
            OS.get_static_memory_usage() / 1048576.0, rss_mib,
            Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])

func _shot(name: String) -> Image:
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if image.save_png(out.path_join(name + ".png")) != OK:
        failures += 1
        printerr("Could not save " + name)
    return image

func _delta(lit: Image, unlit: Image, at: Vector2) -> Color:
    var pixel := Vector2i(at * Vector2(lit.get_size()) / root.get_visible_rect().size)
    if not Rect2i(Vector2i.ZERO, lit.get_size()).grow(-1).has_point(pixel):
        failures += 1
        printerr("Measurement point is outside the capture: ", pixel)
        return Color.BLACK
    var sum := Color(0, 0, 0, 0)
    for y in range(-1, 2):
        for x in range(-1, 2):
            var p := pixel + Vector2i(x, y)
            sum += lit.get_pixelv(p) - unlit.get_pixelv(p)
    return sum / 9.0
