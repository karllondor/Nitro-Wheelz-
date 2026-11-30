extends SceneTree
## Reproducible software-render captures using the production race cameras and mark recorder.
## OUT_DIR must point to a writable directory. Set CONTROL=1 for mark-hidden comparison frames.
const RACE = preload("res://scenes/race.tscn")
const PROTOCOL = preload("res://scripts/net/net_protocol.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const CATALOG = preload("res://scripts/world/terrain/terrain_catalog.gd")
const FIELD = preload("res://scripts/world/terrain/terrain_field.gd")
const ROUTE = preload("res://scripts/world/terrain/terrain_track.gd")
const TERRAIN_SEED := 621727
const ROUTE_SEED := 5
const STEP := 0.45
const SAMPLES := 101
const CAMERA_SLUGS: Array[String] = ["top-down", "chase", "chase-close"]

var out := OS.get_environment("OUT_DIR")
var failed := false

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    if out.is_empty() or DisplayServer.get_name() == "headless":
        printerr("FAIL: capture needs OUT_DIR and a render display")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting("nitro/car_variant", "white")
    var touge := _generate_touge()
    if touge.is_empty():
        quit(1)
        return
    await _capture("park", PROTOCOL.PARK_PATH)
    await _capture("flat", PROTOCOL.TRACKS[0])
    await _capture("touge", touge)
    if not failed:
        print("PASS: three production camera renders per track")
    quit(1 if failed else 0)

func _generate_touge() -> String:
    var desc := CATALOG.descriptor("jp_touge", TERRAIN_SEED)
    var field := FIELD.new("jp_touge", TERRAIN_SEED)
    field.bake()
    var generated := ROUTE.generate_route(ROUTE.new_grid(), field, desc, ROUTE_SEED)
    if not generated["ok"]:
        printerr("FAIL: Touge route generation")
        return ""
    var path := "user://nitro_track_task05b_capture.json"
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        printerr("FAIL: saving generated Touge")
        return ""
    file.store_string(JSON.stringify(generated["data"]))
    return path

func _capture(label: String, path: String) -> void:
    ProjectSettings.set_setting("nitro/selected_track", path)
    var race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    await process_frame
    if race.model == null:
        printerr("FAIL: race setup ", label)
        failed = true
        race.queue_free()
        await process_frame
        return
    race._apply_time_of_day(TIME.Preset.DAY)
    var track: NitroDriftTrack = race.track
    var station := 0.0
    if label != "park":
        station = _start_station(track, label == "touge")
    var points := PackedVector2Array()
    for i in SAMPLES + 1:
        var distance := i * STEP
        if label == "park":
            var angle := 2.65 + distance / 31.0
            points.append(Vector2(10, 21) + Vector2(cos(angle), sin(angle)) * 31.0)
        else:
            points.append(_point_at(track, station + distance))
    race.sfx.set_process(false)
    for i in SAMPLES:
        var point := points[i]
        var tangent := (points[i + 1] - point).normalized()
        var previous := points[maxi(0, i - 1)]
        var heading := atan2(tangent.x, -tangent.y) + 0.24
        race.model.reset(point, heading)
        race.model.velocity = tangent * 12.0
        race.sfx.drive_tick(43.2, 0.0, 0.0, 0.8, false, STEP / 12.0)
        race._record_marks(STEP / 12.0, 0.8, track.sample_info(point), previous, false)
    var marks = race.skid_node
    var grade := (track.road_height_at(points[SAMPLES - 1]) - track.road_height_at(points[0])) / (STEP * (SAMPLES - 1))
    print("CAPTURE %s track=%s station=%.3f grade=%.3f updates=%d mean_us=%.2f max_us=%d triangles=%d chunks=%d last_vertices=%d" % [
        label, track.track_id, station, grade, marks.update_count,
        float(marks.update_usec_total) / maxi(marks.update_count, 1), marks.update_usec_max,
        marks.triangle_count(), marks.chunks.size(), marks.last_rebuilt_vertices])
    if marks.update_count != SAMPLES - 1:
        printerr("FAIL: mark continuity ", label)
        failed = true
    # Reuse the stroke and car pose for each camera. Park the car partway
    # along the historical trail so both chase views can inspect the rubber.
    var pose_index := 38
    var pose := points[pose_index]
    var direction := (points[pose_index + 1] - pose).normalized()
    race.model.reset(pose, atan2(direction.x, -direction.y))
    race.car_y = track.road_height_at(pose)
    race.heading_grade = (track.road_height_at(pose + direction * 0.5) - track.road_height_at(pose - direction * 0.5))
    race.body_pitch = atan(race.heading_grade)
    race._update_visuals()
    for mode in CAMERA_SLUGS.size():
        race.set_camera_mode(mode, false)
        race._snap_cameras()
        var name := label + "-" + CAMERA_SLUGS[mode]
        marks.show()
        await _shot(name)
        if OS.get_environment("CONTROL") == "1":
            marks.hide()
            await _shot(name + "-control")
    race.queue_free()
    await process_frame

func _start_station(track: NitroDriftTrack, sloped: bool) -> float:
    var length := STEP * SAMPLES
    var best_grade := -1.0
    var best_station := 0.0
    for i in range(2, track.centerline.size() - 2):
        var station := float(track.arc_lengths[i])
        if station + length > track.length_metres - 12.0:
            break
        var start := track.centerline[i]
        var middle := _point_at(track, station + length * 0.5)
        var end := _point_at(track, station + length)
        if (middle - start).normalized().dot((end - middle).normalized()) < 0.5:
            continue
        var grade := absf(track.road_height_at(end) - track.hy(i)) if sloped else 1.0 - (end - start).length() / length
        if grade > best_grade:
            best_grade = grade
            best_station = station
    return best_station

func _point_at(track: NitroDriftTrack, distance: float) -> Vector2:
    for i in range(track._segment_count()):
        var next := (i + 1) % track.centerline.size()
        var start := track.centerline[i]
        var end := track.centerline[next]
        var offset := distance - track.arc_lengths[i]
        if offset <= start.distance_to(end):
            return start.lerp(end, offset / start.distance_to(end))
    return track.centerline[-1]

func _shot(name: String) -> void:
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if image.save_png(out.path_join(name + ".png")) != OK:
        printerr("FAIL: saving ", name)
        failed = true
    else:
        print("IMAGE %s %s" % [name, image.get_size()])
