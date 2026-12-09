extends SceneTree
## A native race load, render and teardown loop. Sample after pending frees and three draws.
const Race := preload("res://scenes/race.tscn")
const Dev := preload("res://scripts/dev_settings.gd")

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var method := RenderingServer.get_current_rendering_method()
    var out := OS.get_environment("OUT_DIR")
    if out.is_empty() or method != OS.get_environment("EXPECT_METHOD") or DisplayServer.get_name() == "headless":
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    Dev.set_render_quality(Dev.RENDER_QUALITY_NAMES.find("LOW"))
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/harbor_drift_lab.json")
    var samples := []
    for cycle in 10:
        seed(89)
        var race := Race.instantiate()
        root.add_child(race)
        race.set_physics_process(false)
        for i in 3:
            await RenderingServer.frame_post_draw
        race.free()
        for i in 3:
            await process_frame
            await RenderingServer.frame_post_draw
        var rss_kib := -1
        if FileAccess.file_exists("/proc/self/status"):
            var status := FileAccess.open("/proc/self/status", FileAccess.READ)
            while not status.eof_reached():
                var line := status.get_line()
                if line.begins_with("VmRSS:"):
                    rss_kib = int(line.trim_prefix("VmRSS:").strip_edges().split(" ", false)[0])
                    break
        samples.append({"cycle": cycle + 1, "rss_kib": rss_kib, "nodes": get_node_count(),
            "resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
            "heap_bytes": OS.get_static_memory_usage(),
            "renderer_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)})
    var output := FileAccess.open(out.path_join("memory.json"),FileAccess.WRITE)
    output.store_string(JSON.stringify({"method":method,"adapter":RenderingServer.get_video_adapter_name(),"samples":samples},"  "))
    output.close()
    print("MEMORY ",method," cycles=",samples.size()," last=",samples.back())
    quit()
