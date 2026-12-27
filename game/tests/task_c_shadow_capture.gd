extends "res://tests/capture_rendering_quality.gd"
## Render a repeatable 4096 reference on the two issue #48 circuits.
## See the Task C handoff for invocation and interpretation of control frames.
const STATIONS := {"fuji": 822.019679314659, "touge": 942.657098650887}
const SAMPLES := 24
var station: float
var variant: String
var io_error := false
var poses := {}
var road_centre := false

func _run() -> void:
    track_key = OS.get_environment("TRACK")
    variant = OS.get_environment("CAR")
    if out.is_empty() or not STATIONS.has(track_key) or variant not in ["blue", "white", "e30"]:
        printerr("Set OUT_DIR, TRACK=fuji|touge and CAR=blue|white|e30")
        quit(1)
        return
    if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
        printerr("A rendering Compatibility display is required")
        quit(1)
        return
    station = STATIONS[track_key]
    road_centre = OS.get_environment("ROAD_CENTRE") == "1"
    seed(1)
    DEV.set_value("developer", "tree_shadows", true)
    DEV.set_value("developer", "shadow_quality", 8) # HIGH, using the normal qualification path
    var path := "res://tracks/fuji_speedway_short.json"
    if track_key == "touge":
        OS.set_environment("KERB_ARC_M", str(station))
        await _build_touge()
        path = TOUGE_PATH
    ProjectSettings.set_setting("nitro/selected_track", path)
    ProjectSettings.set_setting("nitro/car_variant", variant)
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    race.set_physics_process(false)
    race.set_process(false)
    race.touch.hide()
    race.hud.hide()
    _freeze_animation(race)
    if race.car_root.variant != variant or race.race_environment.describe().get("atlas_submitted_px") != 4096:
        printerr("Unexpected car or submitted atlas: ", race.car_root.name, " ", race.race_environment.describe())
        quit(1)
        return
    manifest = {"track": track_key, "car": variant, "station_m": station,
        "commit": OS.get_environment("REVISION"), "runtime": Engine.get_version_info().string,
        "quality": race.race_environment.describe(), "adapter": RenderingServer.get_video_adapter_name(),
        "api": RenderingServer.get_video_adapter_api_version(), "image_px": str(root.get_texture().get_size()),
        "cases": {}}
    if DirAccess.make_dir_recursive_absolute(out) != OK:
        quit(1)
        return
    for camera in ["top", "chase", "chase-close"]:
        if road_centre and camera != "top":
            continue
        race.set_camera_mode(["top", "chase", "chase-close"].find(camera), false)
        for preset in [TIME.Preset.DAY, TIME.Preset.DAWN, TIME.Preset.GOLDEN_HOUR]:
            if road_centre and preset == TIME.Preset.DAY:
                continue
            race._apply_time_of_day(preset)
            sun = race.race_environment._sun
            _park_at_kerb(station)
            var key: String = camera + "-" + TIME.LABELS[preset].to_lower().replace(" ", "-")
            var info := _sun_info(root.get_camera_3d())
            info["car_rect"] = _car_rect(root.get_camera_3d())
            await _shot(key + "-station")
            var complementary := OS.get_environment("CROSS_MOTION") == "1"
            if not complementary and not road_centre:
                info["timing"] = await _measure()
            if (camera == "top") != complementary:
                await _yaw(key)
            else:
                for speed in [3.0, 30.0]:
                    await _drive(key, speed)
            manifest.cases[key] = info
            print("TASK_C ", track_key, " ", variant, " ", key)
    manifest["poses"] = poses
    var f := FileAccess.open(out.path_join("capture.json"), FileAccess.WRITE)
    if f == null:
        quit(1)
        return
    f.store_string(JSON.stringify(manifest, "  "))
    f.close()
    quit(1 if io_error else 0)

func _park_at_kerb(arc: float) -> void:
    super._park_at_kerb(arc)
    if road_centre:
        var section: Dictionary = race.track._road_at_arc(arc)
        race.model.reset(section.centre, race.model.heading)
        race.road_y = race.track.road_height_at(race.model.position)
        race.car_y = race.road_y
        race._update_visuals()
        race._snap_cameras()

func _shot(key: String) -> void:
    var camera := root.get_camera_3d()
    poses[key] = {"car": str(race.car_root.global_transform), "camera": str(camera.global_transform),
        "speed_mps": race.model.speed_mps(), "fov": camera.fov, "size": camera.size,
        "range_m": sun.directional_shadow_max_distance, "split": sun.directional_shadow_split_1}
    await RenderingServer.frame_post_draw
    if root.get_texture().get_image().save_png(out.path_join(key + ".png")) != OK:
        io_error = true

func _measure() -> Dictionary:
    var vp := root.get_viewport_rid()
    RenderingServer.viewport_set_measure_render_time(vp, true)
    for i in 4:
        await RenderingServer.frame_post_draw
    var samples: Array[float] = []
    var start := Time.get_ticks_usec()
    var previous := start
    var cpu := 0.0
    var gpu := 0.0
    for i in SAMPLES:
        await RenderingServer.frame_post_draw
        var now := Time.get_ticks_usec()
        samples.append((now - previous) * 0.001)
        previous = now
        cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
        gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
    var result := {"samples_ms": samples.duplicate(), "fps": SAMPLES * 1000000.0 / (previous - start)}
    samples.sort()
    result["median_ms"] = (samples[11] + samples[12]) / 2
    result["p95_ms"] = samples[ceili(0.95 * SAMPLES) - 1]
    for pass_name in ["visible", "shadow"]:
        var kind := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE if pass_name == "visible" else RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
        result[pass_name + "_draws"] = RenderingServer.viewport_get_render_info(root.get_viewport_rid(), kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
        result[pass_name + "_primitives"] = RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
    result["renderer_cpu_ms"] = cpu / SAMPLES
    result["renderer_gpu_ms"] = gpu / SAMPLES
    RenderingServer.viewport_set_measure_render_time(vp, false)
    result["reported_video_bytes"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
    return result

func _yaw(key: String) -> void:
    # Hold the production camera fixed so heading cannot move the cascade fit.
    var car: Node3D = race.car_root
    var initial := car.rotation.y
    var casters := {}
    for node in car.find_children("*", "GeometryInstance3D", true, false):
        if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.is_visible_in_tree():
            casters[node] = node.cast_shadow
    for index in 16:
        car.rotation.y = initial + TAU * index / 16.0
        var stem := key + "-yaw%02d" % index
        await _shot(stem)
        for node in casters:
            if casters[node] == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
                node.hide()
            else:
                node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        await _shot(stem + "-control")
        for node in casters:
            node.cast_shadow = casters[node]
            node.show()
    car.rotation.y = initial

func _drive(key: String, speed: float) -> void:
    _park_at_kerb(station)
    race.model.velocity = race.model.forward() * speed
    race._snap_cameras()
    for frame in 12:
        for substep in 20:
            race.model.step(1.0 / 240, 0.0, 0.25, 0.0, 0.0)
        race.road_y = race.track.road_height_at(race.model.position)
        race.car_y = race.road_y
        race._update_visuals()
        race._update_camera_view(1.0 / 12)
        await _shot("%s-%02dmps-%02d" % [key, int(speed), frame])
