extends SceneTree

const NODE = preload("res://scenes/track_editor.tscn")
const GARAGE = preload("res://scenes/garage.tscn")
const TERRAIN = preload("res://scenes/terrain_builder.tscn")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")

var out: String = OS.get_environment("OUT_DIR")
var mode: String = OS.get_environment("AB_MODE")
var metrics: Dictionary = {}

func _initialize() -> void:
    call_deferred("_run")

func _measure(name: String) -> void:
    for i in range(16):
        await process_frame
    root.get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), 0.86)
    if root.size.y > root.size.x:
        return
    var frame_times: Array[float] = []
    var draws: Array[int] = []
    var delta_start: int = Time.get_ticks_usec()
    for i in range(120):
        await process_frame
        var now: int = Time.get_ticks_usec()
        frame_times.append(float(now - delta_start) / 1000.0)
        delta_start = now
        draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
    frame_times.sort()
    draws.sort()
    metrics[name] = {"frame_ms_p50": frame_times[60], "frame_ms_p95": frame_times[114],
        "draw_calls_p50": draws[60], "draw_calls_max": draws[119],
        "reported_texture_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.01)}

func _run() -> void:
    DirAccess.make_dir_recursive_absolute(out)
    if root.size.y > root.size.x:
        T.simulated_insets = Vector4(0, 54, 0, 42)
    var node = NODE.instantiate()
    node.set_help_hidden(true)
    root.add_child(node)
    await _measure("node")
    node._start_new_circle()
    node.data.control_points[3] = node.data.control_points[7].duplicate()
    node._validate()
    await _measure("node-invalid")
    node.queue_free()
    await process_frame

    var terrain = TERRAIN.instantiate()
    root.add_child(terrain)
    await _measure("terrain-setup")
    terrain._pick_country("poland")
    terrain._pick_landscape("pl_tatry")
    terrain.terrain_seed = 3
    terrain.generate_terrain(false)
    terrain._enter_build()
    terrain._pick_event("practice")
    var generated: Dictionary = TT.generate_loop(terrain.grid, terrain.world.field, terrain.descriptor(), 5)
    if not generated.get("ok", false):
        printerr("FAIL: terrain fixture")
        quit(1)
        return
    terrain.route_start = TT.route_order(terrain.grid).order[0]
    terrain._after_edit()
    terrain._fit()
    await _measure("terrain")
    terrain.queue_free()
    await process_frame

    CARS.select("blue")
    var garage = GARAGE.instantiate()
    root.add_child(garage)
    if mode == "after":
        garage._open_creative("livery")
    await _measure("livery")
    if mode == "after":
        garage._open_creative("")
    garage._choose("e30")
    if mode == "after":
        garage._open_creative("tuning")
    await _measure("tuning")
    garage.queue_free()
    for i in range(4):
        await process_frame
    FileAccess.open(out.path_join("metrics.json"), FileAccess.WRITE).store_string(JSON.stringify(metrics, "  ", true, true))
    print("PASS: A/B captures ", mode, " at ", root.size)
    quit(0)
