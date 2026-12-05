extends SceneTree
## Native framebuffer evidence, without a second camera or render viewport.
## Run at --fixed-fps 12, on a disposable recording_test profile.
const Store = preload("res://scripts/replay/replay_store.gd")
const Studio = preload("res://scenes/replay/studio.tscn")
var target := OS.get_environment("REPLAY_CAPTURE_DIR")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var take := Store.read(Store.LAST)
    if not take or take.duration()<61 or target.is_empty() or DisplayServer.get_name()=="headless":
        push_error("A 61s recording, display and REPLAY_CAPTURE_DIR are required.")
        quit(1)
        return
    Engine.max_physics_steps_per_frame = 20
    DirAccess.make_dir_recursive_absolute(target)
    var studio := Studio.instantiate()
    studio.current_take = take
    root.add_child(studio)
    await create_timer(0.4).timeout
    studio.play()
    var n := 0
    var actual := {}
    var started := Time.get_ticks_usec()
    while studio.seconds<60.0:
        await RenderingServer.frame_post_draw
        if studio.state==studio.PLAYING:
            if studio.bar.visible:
                push_error("Visible toolbar in clean frame")
                quit(1)
                return
            root.get_texture().get_image().save_jpg(target.path_join("%04d.jpg" % n),0.88)
            actual[studio.stage.director.active] = true
            n += 1
    print("MONTAGE frames=",n," replay_seconds=",studio.seconds," live_shots=",actual.keys()," capture_wall_s=",(Time.get_ticks_usec()-started)/1000000.0)
    studio._close()
    await process_frame
    await process_frame
    quit()
