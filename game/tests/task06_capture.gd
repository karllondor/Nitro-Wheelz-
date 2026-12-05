extends SceneTree
## Run with a native GL display. OUT_DIR must be outside res://.
## Add -- --bare to measure the same route and drive with structures gated off.
const Lab = preload("res://scripts/world/multilevel/crossover_lab.gd")
var lab: Lab
var output := OS.get_environment("OUT_DIR")
var failed := false

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    if output.is_empty() or DisplayServer.get_name() == "headless":
        printerr("Requires OUT_DIR and a rendering display")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(output)
    # Frame trials isolate geometry. Stop the autoload before warmup so its
    # playback references have time to retire on the audio thread.
    var music := root.get_node_or_null("Music")
    if music and music.player:
        music.player.stop()
        music.player.stream = null
    lab = Lab.new()
    lab.structures = "--bare" not in OS.get_cmdline_user_args()
    root.add_child(lab)
    lab.set_physics_process(false)
    lab.status.hide()
    await physics_frame
    await physics_frame
    var route := lab.adapter.route
    var start := route.frame("south-mouth", 0.6)
    lab.place(start, 1)
    lab.update_eye()
    for i in 24:
        lab.drive(1.0/60, 0, 0.55, 0, 0)
        lab.update_eye()
        await RenderingServer.frame_post_draw
    # Matched 120-frame moving sequence. Fixed 1/60 s drive steps avoid
    # changing the measured route and camera path when rendering speed varies.
    lab.place(start, 1)
    var times: Array[float] = []
    var last := Time.get_ticks_usec()
    for i in 120:
        lab.drive(1.0/60, 0, 0.55, 0, 0)
        lab.update_eye()
        await RenderingServer.frame_post_draw
        var now := Time.get_ticks_usec()
        times.append((now - last) / 1000.0)
        last = now
    var duration := float(times.reduce(func(a, b): return a+b, 0.0))
    times.sort()
    var rss: Array = []
    OS.execute("ps", ["-o","rss=", "-p", str(OS.get_process_id())], rss)
    print("PERF ", JSON.stringify({"structures":lab.structures,"frames":120,"warmup":24,
        "p50_ms": times[59],"p95_ms":times[113],"mean_fps":120000.0/duration,
        "rss_kib":int(str(rss[0]).strip_edges()) if not rss.is_empty() else 0,
        "godot_static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
        "renderer":RenderingServer.get_video_adapter_name(),"viewport":str(root.size),
        "end":str(lab.body.position)}))
    if lab.structures:
        lab.place(route.frame("high-deck", 0.34), 1)
        lab.drive(1.0/60,0,0,0,0)
        await _fixed("bridge", Vector3(28,23,40), Vector3(-2,6,-4))
        lab.place(route.frame("south-mouth", 0.55), 1)
        lab.drive(1.0/60,0,0,0,0)
        lab.update_eye()
        await _save("lower-approach")
        lab.place(route.frame("bore-approach", 0.0), 1)
        lab.drive(1.0/60,0,0,0,0)
        lab.update_eye()
        await _save("portal")
        lab.place(route.frame("stone-bore", 0.52), -1)
        lab.drive(1.0/60,0,0,0,0)
        lab.update_eye()
        await _save("bore-lamps-on")
        for light in lab.lamps.spots: light.visible = false
        await _save("bore-lamps-off")
        # Isolate the lower receiver at the shared XZ. Stress control aims the
        # original two spots down through the deck; all poses and exposures lock.
        lab.place(route.frame("west-abutment", 0.0), 1)
        lab.drive(1.0/60,0,0,0,0)
        for light in lab.lamps.spots:
            light.visible = true
            light.rotation_degrees.x = -16
        await _fixed("leak-masked", Vector3(0,4.3,12), Vector3(0,2,0))
        for light in lab.lamps.spots: light.visible = false
        await _save("leak-off")
        for light in lab.lamps.spots:
            light.visible = true
            light.light_cull_mask |= lab.World.LOWER
        await _save("leak-unmasked")
        for light in lab.lamps.spots: light.visible = false
        await _fixed("bridge-shadow", Vector3(3,6.5,18), Vector3(0,2,-4))
        for child in lab.world.get_children():
            if child is MeshInstance3D and child.layers == lab.World.UPPER:
                child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        await _save("bridge-shadow-control")
    root.remove_child(lab)
    lab.free()
    for i in 3: await process_frame
    quit(1 if failed else 0)

func _fixed(label: String, at: Vector3, aim: Vector3) -> void:
    lab.camera.position = at
    lab.camera.look_at(aim)
    await _save(label)

func _save(label: String) -> void:
    for i in 3: await RenderingServer.frame_post_draw
    var img := root.get_texture().get_image()
    if img.save_png(output.path_join(label + ".png")) != OK:
        failed = true
        printerr("Capture failed ", label)
