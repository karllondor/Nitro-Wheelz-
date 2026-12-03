extends Node
## One offscreen still at a time, queued by a committed write or an explicit track selection.
## List consumers only read existing files. The route overlay remains available on a cache miss.

const TRACK = preload("res://scripts/world/drift_track.gd")
const TERRAIN = preload("res://scripts/world/terrain/terrain_track.gd")
const CATALOG = preload("res://scripts/world/terrain/terrain_catalog.gd")
const STEPS = preload("res://scripts/world/step_runner.gd")
const GROUND = preload("res://assets/surfaces/grass_night.webp")
const SIZE := Vector2i(512, 288)
const DIRECTORY := "user://nitro_track_previews"
const REVISION := 1
const WORKER := "TrackPreviewWorker"
const MAX_QUEUE := 8
const MAX_TEXTURES := 12

static var _textures: Dictionary = {}
var jobs: Dictionary = {}
var running := false

static func fingerprint(raw: Dictionary) -> String:
    var visual := {}
    for part in ["schema_version", "generator_version", "seed", "closed", "topology", "width_m",
            "widths_m", "start_index", "theme", "control_points", "builder", "elevation",
            "world", "road_style", "event_version"]:
        if raw.has(part):
            visual[part] = raw[part]
    return JSON.stringify([REVISION, visual], "", true, true).sha256_text()

static func key(path: String, raw: Dictionary) -> String:
    return path.sha256_text() + "-" + fingerprint(raw)

static func _file(cache_key: String) -> String:
    return DIRECTORY.path_join(cache_key + ".jpg")

static func read_texture(cache_key: String) -> Texture2D:
    if _textures.has(cache_key):
        var hit: Texture2D = _textures[cache_key]
        _textures.erase(cache_key)
        _textures[cache_key] = hit
        return hit
    var path := _file(cache_key)
    if not FileAccess.file_exists(path):
        return null
    var image := Image.load_from_file(path)
    if image == null or image.is_empty() or image.get_size() != SIZE:
        return null
    var texture := ImageTexture.create_from_image(image)
    if _textures.size() >= MAX_TEXTURES:
        _textures.erase(_textures.keys().front())
    _textures[cache_key] = texture
    return texture

static func biome_color(raw: Dictionary) -> Color:
    var desc := TERRAIN.world_of(raw)
    if desc.is_empty():
        return Color(0.72, 0.84, 0.67)
    var palette: Dictionary = CATALOG.info(str(desc.archetype)).ground
    var ground: Color = palette.low
    return ground.lightened(0.50)

static func enqueue(path: String, raw: Dictionary) -> void:
    var tree := Engine.get_main_loop() as SceneTree
    if tree == null or DisplayServer.get_name() == "headless":
        return
    var cache_key := key(path, raw)
    if FileAccess.file_exists(_file(cache_key)):
        return
    # A secondary terrain world can exceed the budget of a phone already running an editor.
    if OS.has_feature("mobile") and not TERRAIN.world_of(raw).is_empty() \
            and int(OS.get_memory_info().get("physical", 0)) < 6 * 1024 * 1024 * 1024:
        return
    var worker := tree.root.get_node_or_null(WORKER)
    if worker == null:
        worker = load("res://scripts/ui/track_preview_cache.gd").new()
        worker.name = WORKER
        tree.root.add_child(worker)
    worker._schedule(path, cache_key)

func _schedule(path: String, cache_key: String) -> void:
    if jobs.size() >= MAX_QUEUE and not jobs.has(path):
        jobs.erase(jobs.keys().front())
    jobs[path] = cache_key
    if not running:
        running = true
        _drain.call_deferred()

func _still_current(path: String, cache_key: String) -> bool:
    if not FileAccess.file_exists(path):
        return false
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return raw is Dictionary and key(path, raw) == cache_key

func _drain() -> void:
    while not jobs.is_empty():
        # Let the save dialog close and avoid a render during Track Select.
        await get_tree().create_timer(0.35).timeout
        var current := get_tree().current_scene
        if current != null and (current.scene_file_path == "res://scenes/race.tscn" or
                (current.scene_file_path == "res://scenes/boot.tscn" and current.get("page_name") in ["drive", "track_trash"])):
            await get_tree().create_timer(1.0).timeout
            continue
        var path: String = jobs.keys().front()
        var cache_key: String = jobs[path]
        jobs.erase(path)
        if _still_current(path, cache_key) and not FileAccess.file_exists(_file(cache_key)):
            await _capture(path, cache_key)
    running = false

func _capture(path: String, cache_key: String) -> void:
    var start := Time.get_ticks_msec()
    var memory: int = Performance.get_monitor(Performance.MEMORY_STATIC)
    var view := SubViewport.new()
    view.size = SIZE
    view.own_world_3d = true
    view.disable_3d = false
    view.render_target_update_mode = SubViewport.UPDATE_DISABLED
    view.gui_disable_input = true
    add_child(view)
    var road := TRACK.new()
    road.track_data_path = path
    road.defer_terrain = true
    view.add_child(road)
    if not road.track_valid:
        view.queue_free()
        return
    if not road.pending_terrain.is_empty():
        await STEPS.run_sliced(road.build_terrain_steps(road.pending_terrain), get_tree(), 10.0)
    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.keep_aspect = Camera3D.KEEP_HEIGHT
    camera.far = 7000.0
    view.add_child(camera)
    _frame_route(camera, road)
    camera.current = true
    view.render_target_update_mode = SubViewport.UPDATE_ONCE
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image := view.get_texture().get_image()
    var resident_delta: int = int(Performance.get_monitor(Performance.MEMORY_STATIC)) - memory
    view.queue_free()
    if image == null or image.is_empty() or not _still_current(path, cache_key):
        return
    if DirAccess.make_dir_recursive_absolute(DIRECTORY) != OK:
        return
    var target := _file(cache_key)
    var temporary := target + ".tmp"
    if image.save_jpg(temporary, 0.85) != OK or DirAccess.rename_absolute(temporary, target) != OK:
        DirAccess.remove_absolute(temporary)
        return
    var prefix := path.sha256_text() + "-"
    for file in DirAccess.get_files_at(DIRECTORY):
        if file.begins_with(prefix) and file.ends_with(".jpg") and file != target.get_file():
            _textures.erase(file.get_basename())
            DirAccess.remove_absolute(DIRECTORY.path_join(file))
    if OS.is_debug_build():
        var file := FileAccess.open(target, FileAccess.READ)
        print("TRACK_PREVIEW ", path.get_file(), " time_ms=", Time.get_ticks_msec() - start,
            " godot_static_delta_bytes=", resident_delta, " jpg_bytes=", file.get_length())

static func _frame_route(camera: Camera3D, road: NitroDriftTrack) -> void:
    var points := PackedVector3Array()
    var bounds := AABB(Vector3(road.centerline[0].x, road.hy(0), road.centerline[0].y), Vector3.ZERO)
    for i in road.centerline.size():
        var sample := road.centerline[i]
        var point := Vector3(sample.x, road.hy(i), sample.y)
        points.append(point)
        bounds = bounds.expand(point)
    var center := bounds.get_center()
    var distance := clampf(bounds.size.length() * 0.75, 130.0, 3100.0)
    camera.position = center + Vector3(0.38, 0.87, 0.32).normalized() * distance
    camera.look_at(center)
    var axes := camera.basis.orthonormalized().inverse()
    var low := Vector2(INF, INF)
    var high := Vector2(-INF, -INF)
    for point in points:
        var projected := axes * (point - center)
        low = low.min(Vector2(projected.x, projected.y))
        high = high.max(Vector2(projected.x, projected.y))
    var mid := (low + high) * 0.5
    camera.position += camera.basis * Vector3(mid.x, mid.y, 0.0)
    var span := high - low
    camera.size = 58.0 + maxf(span.y, span.x * float(SIZE.y) / float(SIZE.x)) * 1.16
