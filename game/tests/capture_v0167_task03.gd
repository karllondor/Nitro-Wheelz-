extends SceneTree
## Native Compatibility captures. Always use an isolated XDG_DATA_HOME.
## OUT_DIR=/abs/captures SAFE=12,48,18,48 godot --path game --resolution 360x800 \
##     --script res://tests/capture_v0167_task03.gd
const BOOT = preload("res://scenes/boot.tscn")
const NODE_EDITOR = preload("res://scenes/track_editor.tscn")
const TILE = preload("res://scenes/track_builder.tscn")
const TERRAIN = preload("res://scenes/terrain_builder.tscn")
const GARAGE = preload("res://scenes/garage.tscn")
const PROFILE = preload("res://scripts/player/driver_profile.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const RESULTS = preload("res://scripts/ui/race_results.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")

var output := OS.get_environment("OUT_DIR")
var pages := OS.get_environment("PAGES").split(",", false)
var timed := OS.get_environment("TIMING") == "1"
var failed := false

func _initialize() -> void:
    _run.call_deferred()

func _wanted(page: String) -> bool:
    return pages.is_empty() or pages.has(page)

func _shot(page: String) -> void:
    for i in 8:
        await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if image == null or image.get_size() != DisplayServer.window_get_size() \
            or image.save_jpg(output.path_join(page + ".jpg"), 0.90) != OK:
        printerr("FAIL: capture ", page)
        failed = true
        return
    print("SHOT ", page, " ", image.get_size(), " viewport=", root.get_visible_rect().size,
        " safe=", T.layout(root).safe)
    if timed:
        await _measure(page)

func _measure(page: String) -> void:
    for i in 30:
        await process_frame
    var intervals: Array[float] = []
    var start := Time.get_ticks_usec()
    var previous := start
    for i in 120:
        await process_frame
        var now := Time.get_ticks_usec()
        intervals.append(float(now - previous) / 1000.0)
        previous = now
    intervals.sort()
    print("TIMING ", page, " p50_ms=", intervals[59], " p95_ms=", intervals[113],
        " fps=", 120000000.0 / float(previous - start),
        " godot_static_mib=", Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)

func _remove(node: Node) -> void:
    node.queue_free()
    await process_frame

func _run() -> void:
    if output.is_empty() or DirAccess.make_dir_recursive_absolute(output) != OK:
        printerr("FAIL: OUT_DIR must be writable")
        quit(1)
        return
    var insets := OS.get_environment("SAFE").split(",", false)
    if insets.size() == 4:
        T.simulated_insets = Vector4(float(insets[0]), float(insets[1]), float(insets[2]), float(insets[3]))
    PROFILE.set_driver_name("Karll QA")
    CARS.select("blue")
    if _wanted("home"):
        RESULTS.save_run("benchmark_oval", 59.0, 7700, 3, [], "2026-12-01T10:00:00", "Karll QA", "blue")
        var home = BOOT.instantiate()
        root.add_child(home)
        await _shot("home")
        await _remove(home)
    if _wanted("node"):
        var editor = NODE_EDITOR.instantiate()
        editor.set_help_hidden(true)
        root.add_child(editor)
        await _shot("node")
        await _remove(editor)
    if _wanted("tile"):
        var tile = TILE.instantiate()
        root.add_child(tile)
        tile.grid.generate(194, 24)
        tile._rebuild()
        tile._fit_camera(true)
        await _shot("tile")
        await _remove(tile)
    if _wanted("terrain"):
        var terrain = TERRAIN.instantiate()
        root.add_child(terrain)
        await _shot("terrain")
        terrain._enter_build()
        await _shot("track_3d")
        await _remove(terrain)
    if _wanted("creative"):
        var garage = GARAGE.instantiate()
        root.add_child(garage)
        garage._open_creative("livery")
        await _shot("livery")
        garage._open_creative("tuning")
        await _shot("tuning")
        await _remove(garage)
    if _wanted("results"):
        await _results()
    if not failed:
        print("PASS: native Task 03 viewport captures")
    quit(int(failed))

func _results() -> void:
    var laps := [{"time": 21.4, "score": 8300}, {"time": 21.5, "score": 8700}, {"time": 21.4, "score": 8600}]
    var stats := {"length_m": 860.0, "laps": laps, "on_edit": func(): pass}
    var playback_enabled := OS.get_environment("WATCH_REPLAY") == "1"
    RESULTS.save_run("capture_best", 71.2, 22100, 3, [], "2026-12-01T10:00:00", "Karll QA", "blue")
    for fixture in [["results", "capture_first"], ["results_best", "capture_best"]]:
        var board := RESULTS.new()
        root.add_child(board)
        var args := [fixture[1], "OJCÓW CIRCUIT", 64.3, 25600, 70.0, func(): pass, func(): pass, stats]
        if playback_enabled:
            args.append(func(): pass)
        board.callv("show_race", args)
        await _shot(fixture[0])
        await _remove(board)
    var event := RESULTS.new()
    root.add_child(event)
    event.show_event("capture_event_workshop", "WORKSHOP S-BENDS", 56.4, 9200, func(): pass, func(): pass, stats,
        {"mode":"pro", "label":"Pro event", "filled":9, "missed":2, "planned":12, "technical":11500})
    await _shot("results_event")
    await _remove(event)
