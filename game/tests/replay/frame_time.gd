extends SceneTree
## Also runs unchanged against the starting commit. Set REPLAY_BENCH=studio
## for playback; both race runs receive the same inputs and exact clock ticks.
const Dev = preload("res://scripts/dev_settings.gd")
const Race = preload("res://scenes/race.tscn")
var times := PackedFloat64Array()

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var mode := OS.get_environment("REPLAY_BENCH")
    Dev.set_render_quality(6) # Fixed LOW, avoids AUTO governor differences.
    ProjectSettings.set_setting("nitro/selected_time_of_day",2)
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    var race
    var studio
    if mode=="studio":
        var data = load("res://scripts/replay/replay_store.gd").read("last.nwr")
        if not data:
            push_error("Missing completed run")
            quit(1)
            return
        studio = load("res://scenes/replay/studio.tscn").instantiate()
        studio.current_take = data
        root.add_child(studio)
        await create_timer(0.3).timeout
        studio.play()
        await create_timer(0.3).timeout
    else:
        race = Race.instantiate()
        root.add_child(race)
        race.set_physics_process(false)
        race.set_process(false)
        race.set_camera_mode(1,false)
        Input.action_press("throttle",0.6)
    var last := Time.get_ticks_usec()
    var cpu := PackedFloat64Array()
    for i in 150:
        var begin := Time.get_ticks_usec()
        if race:
            for j in 2:
                race._physics_process(1.0/120.0)
            race._process(1.0/60.0)
        var tick_us := Time.get_ticks_usec()-begin
        await RenderingServer.frame_post_draw
        var now := Time.get_ticks_usec()
        if i>=30:
            times.append((now-last)/1000.0)
            cpu.append(tick_us/1000.0)
        last = now
    times.sort()
    cpu.sort()
    var result := {"mode":mode,"frames":times.size(),"p50_ms":times[60],"p95_ms":times[113],
        "fps":0.0,
        "two_physics_ticks_plus_camera_p50_ms":cpu[60],"static_bytes":OS.get_static_memory_usage(),
        "viewport":str(root.get_visible_rect().size),"adapter":RenderingServer.get_video_adapter_name()}
    var total := 0.0
    for t in times:
        total += t
    result.fps = times.size()*1000.0/total
    if FileAccess.file_exists("/proc/self/status"):
        var proc := FileAccess.open("/proc/self/status",FileAccess.READ)
        for i in 100:
            var line := proc.get_line()
            if line.begins_with("VmRSS:"):
                result["rss_kib"] = line.trim_prefix("VmRSS:").strip_edges().get_slice(" ",0).to_int()
                break
    print("BENCH ",JSON.stringify(result))
    if race:
        Input.action_release("throttle")
        race.queue_free()
    else:
        studio._close()
    await process_frame
    await process_frame
    quit()
