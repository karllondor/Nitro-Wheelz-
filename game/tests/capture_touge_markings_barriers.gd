extends SceneTree
## Native Compatibility fixture screenshots and A/B timing.
## Pass a directory after --. Add --bench, --polish, or --polish-bench.

const LAB = preload("res://scenes/touge_markings_barriers_lab.tscn")
const WARMUP := 48
const FRAMES := 96

var _failed := false


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var args := OS.get_cmdline_user_args()
    if args.is_empty() or DisplayServer.get_name() == "headless":
        push_error("Provide an output directory and run with a Compatibility display.")
        quit(1)
        return
    var music := root.get_node_or_null("Music")
    if music != null:
        music.queue_free()
        await process_frame
    var output := args[0]
    DirAccess.make_dir_recursive_absolute(output)
    Engine.max_fps = 0
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    if args.has("--polish"):
        await _polish_captures(output)
    elif args.has("--polish-bench") or args.has("--bench"):
        await _benchmark(output, args.has("--polish-bench"))
    else:
        await _capture(output)
    await process_frame
    quit.call_deferred(1 if _failed else 0)


func _make_lab(features: bool, text: bool) -> Node3D:
    var lab := LAB.instantiate()
    lab.driving = false
    lab.features = features
    lab.warning_text = text
    lab.show_controls = false
    root.add_child(lab)
    return lab


func _capture(output: String) -> void:
    var lab := _make_lab(true, false)
    await _shot(lab, output, "01_top_no_text", 53, true)
    print("Capture dimensions ", _display_dimensions())
    await _shot(lab, output, "02_chase_no_text", 21, false)
    lab.queue_free()
    await process_frame
    lab = _make_lab(true, true)
    await _shot(lab, output, "03_top_sparse_warning", 53, true)
    await _shot(lab, output, "04_chase_sparse_warning", 21, false)
    await _shot(lab, output, "05_middle_hairpin", 177, true)
    await _shot(lab, output, "06_last_hairpin", 273, true)
    await _shot(lab, output, "09_chase_red_bands", 260, false)
    await _shot(lab, output, "07_breakable_intact", 207, false)
    lab.stress_fragments()
    await _shot(lab, output, "08_breakable_impact", 207, false)
    lab.queue_free()


func _polish_captures(output: String) -> void:
    var lab := _make_lab(true, true)
    lab.inspect_at(277.0, true)
    lab.camera.size = 49.0
    await _save_frame(output, "01_top_down_hairpin")
    await _shot(lab, output, "02_chase_approach", 252.0, false)
    lab.inspect_at(177.0, true)
    lab.camera.size = 128.0
    var overview := Vector3(-21, 6, 1)
    lab.camera.position = overview + Vector3(-6, 138, 20)
    lab.camera.look_at(overview)
    await _save_frame(output, "03_hairpin_series")
    lab.inspect_at(278.0, false)
    lab.camera.position = lab.car.position + Vector3(4.5, 10, -12.5)
    lab.camera.look_at(lab.car.position + Vector3(-3, 0, 8))
    await _save_frame(output, "04_sloped_road")
    lab.inspect_at(24.0, false)
    lab.camera.position += Vector3(0, 2.9, 0)
    lab.camera.look_at(lab.car.position + Vector3(13, 0, 0))
    await _save_frame(output, "05_japanese_warning")
    print("Capture dimensions ", _display_dimensions())
    lab.queue_free()


func _shot(lab: Node3D, output: String, name: String, arc: float, overhead: bool) -> void:
    lab.inspect_at(arc, overhead)
    await _save_frame(output, name)


func _save_frame(output: String, name: String) -> void:
    for i in 3:
        await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    var result := frame.save_jpg(output.path_join(name + ".jpg"), 0.90)
    if result != OK:
        _failed = true
        push_error("Capture failed for " + name)


func _benchmark(output: String, polish: bool) -> void:
    await RenderingServer.frame_post_draw
    var environment := {
        "renderer": RenderingServer.get_current_rendering_method(),
        "adapter": RenderingServer.get_video_adapter_name(),
        "cpu": OS.get_processor_name(),
        "os": OS.get_name(),
        "godot": Engine.get_version_info().string,
        "display": _display_dimensions(),
        "warmup_frames_per_case": WARMUP,
        "sample_frames_per_case": FRAMES,
        "camera": "Same chase pose sequence across all cases. Vehicle follows arc 208 to 286.",
        "order": ["baseline", "no_text", "sparse", "sparse_impact"],
        "cases": {},
    }
    var arc_range := Vector2(208, 286)
    if polish:
        arc_range = Vector2(250, 312)
        environment.camera = "Identical chase and top-down sweeps of the banked hairpin, arc 250 to 312."
        environment.order = ["chase", "top_down"]
    for mode in environment.order:
        var lab := _make_lab(mode != "baseline", polish or mode in ["sparse", "sparse_impact"])
        var result := await _measure(lab, mode == "sparse_impact", arc_range, mode == "top_down")
        if polish:
            result.paint_vertices = lab.paint.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
            result.paint_surfaces = lab.paint.mesh.get_surface_count()
        environment.cases[mode] = result
        lab.queue_free()
        await process_frame
        print(mode, " ", result)
    var result_file := FileAccess.open(output.path_join("frame-cost.json"), FileAccess.WRITE)
    if result_file == null:
        _failed = true
        push_error("Could not write benchmark results")
    else:
        result_file.store_string(JSON.stringify(environment, "  ") + "\n")


func _measure(lab: Node3D, impact: bool, arc_range: Vector2, overhead: bool) -> Dictionary:
    var ms := PackedFloat64Array()
    var draws := PackedInt32Array()
    var primitives := PackedInt32Array()
    var peak_fragments := 0
    var rss_start := -1
    for i in range(-WARMUP, FRAMES):
        var t := float(posmod(i, FRAMES)) / (FRAMES - 1)
        var arc := lerpf(arc_range.x, arc_range.y, t)
        if i == 0:
            rss_start = _rss_kib()
            if impact:
                lab.stress_fragments()
        lab.inspect_at(arc, overhead)
        var began := Time.get_ticks_usec()
        await RenderingServer.frame_post_draw
        if i >= 0:
            ms.append((Time.get_ticks_usec() - began) / 1000.0)
            draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
            primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
            peak_fragments = maxi(peak_fragments, lab.barriers.fragment_count())
    var rss_end := _rss_kib()
    var sum := 0.0
    for frame_ms in ms:
        sum += frame_ms
    ms.sort()
    draws.sort()
    primitives.sort()
    return {
        "p50_ms": snappedf(ms[ceili(FRAMES * 0.50) - 1], 0.001),
        "p95_ms": snappedf(ms[ceili(FRAMES * 0.95) - 1], 0.001),
        "fps_mean": snappedf(1000.0 * FRAMES / maxf(sum, 1.0), 0.01),
        "draw_calls_p50": draws[ceili(FRAMES * 0.50) - 1],
        "primitives_p50": primitives[ceili(FRAMES * 0.50) - 1],
        "process_rss_start_kib": rss_start,
        "process_rss_end_kib": rss_end,
        "peak_fragments": peak_fragments,
    }


func _display_dimensions() -> Dictionary:
    var window_size := DisplayServer.window_get_size()
    var framebuffer := root.get_texture().get_image().get_size()
    var canvas_size := root.get_visible_rect().size
    return {
        "window_px": [window_size.x, window_size.y],
        "framebuffer_readback_px": [framebuffer.x, framebuffer.y],
        "logical_canvas_size": str(canvas_size),
    }


func _rss_kib() -> int:
    var file := FileAccess.open("/proc/self/status", FileAccess.READ)
    if file == null:
        return -1
    while not file.eof_reached():
        var line := file.get_line()
        if line.begins_with("VmRSS:"):
            return int(line.get_slice(":", 1).strip_edges().get_slice(" ", 0))
    return -1
