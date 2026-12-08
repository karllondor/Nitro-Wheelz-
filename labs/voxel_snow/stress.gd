extends SceneTree
## Accelerated headless companion to the wall-clock rendered soak. All edits
## use the same four wheel mounts, SDF, native mesher and fixed-step replay.
func _initialize() -> void:
    call_deferred("_run")

func _rss_kib() -> int:
    var proc := FileAccess.open("/proc/self/status", FileAccess.READ)
    if proc == null:
        return -1
    while not proc.eof_reached():
        var line := proc.get_line()
        if line.begins_with("VmRSS:"):
            return line.split("kB")[0].trim_prefix("VmRSS:").strip_edges().to_int()
    return -1

func _run() -> void:
    var lab = load("res://lab/main.tscn").instantiate()
    root.add_child(lab)
    lab.set_physics_process(false)
    lab.set_process(false)
    var trace = lab.TRIAL.new()
    trace.lab = lab
    trace._trajectory(0)
    lab.previous.clear()
    lab._pose(0)
    var minutes := 30
    var tick := 0
    var started := Time.get_ticks_msec()
    var samples := []
    for minute in minutes:
        for frame in 3600:
            for sample in 2:
                tick += 1
                trace._trajectory(tick)
                lab._pose(1.0 / 120)
            lab.snow.flush()
            if frame % 60 == 0:
                await process_frame
        var row := {"minute":minute + 1, "wall_s":(Time.get_ticks_msec() - started) / 1000.0,
            "tiles":lab.snow.volumes.size(), "rss_kib":_rss_kib(), "rebuilds":lab.snow.updates,
            "cuts":lab.snow.cuts, "deposits":lab.snow.deposits}
        samples.append(row)
        print("SNOW_STRESS ", JSON.stringify(row))
    var ok: bool = lab.snow.volumes.size() <= lab.snow.meshes.size() and lab.snow.dirty.is_empty() and Array(lab.wheel_count).min() > 0
    var file := FileAccess.open(str(lab.args.get("out", "user://snow-stress.json")), FileAccess.WRITE)
    file.store_string(JSON.stringify({"minutes_simulated":minutes, "ticks":tick, "samples":samples, "passed":ok}))
    trace.free()
    quit(0 if ok else 1)
