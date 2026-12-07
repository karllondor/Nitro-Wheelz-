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
    var director_clip := OS.get_environment("REPLAY_DIRECTOR_CLIP") == "1"
    if director_clip:
        NitroDevSettings.set_render_quality(9) # explicit ULTRA; no AUTO quality transitions in a master
    Engine.max_physics_steps_per_frame = 20
    DirAccess.make_dir_recursive_absolute(target)
    var studio := Studio.instantiate()
    studio.current_take = take
    root.add_child(studio)
    if director_clip:
        await create_timer(0.4).timeout
        studio.seek(2.0)
        while studio.stage.variant != "a86_kitsune":
            studio.cycle_car()
        studio.stage.director.mode = studio.stage.director.DRONE
        studio.stage.director.frame(studio.seconds,studio.stage.row)
        studio.play()
        var count := 0
        while count < 180:
            await RenderingServer.frame_post_draw
            if studio.state == studio.PLAYING:
                if count == 0:
                    print("CLEAN START movie_frame=",Engine.get_frames_drawn()," replay_seconds=",studio.seconds)
                count += 1
        print("CLEAN END movie_frame=",Engine.get_frames_drawn()," replay_seconds=",studio.seconds)
        studio._close()
        await process_frame
        quit()
        return
    if OS.get_environment("REPLAY_CONTROL_CLIP")=="1":
        await _controls(studio)
        studio._close()
        await process_frame
        await process_frame
        quit()
        return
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


## 30 fps portrait demonstration driven through the same controls as the player.
func _controls(studio) -> void:
    var bar = studio.bar
    var free: Vector2 = studio.surface.size * Vector2(0.50, 0.32)
    var pos := free
    for frame in 360:
        match frame:
            25:
                var rail: Rect2 = bar.slider.get_global_rect()
                _click(rail.position + rail.size * Vector2(0.36, 0.5))
            48: _control(bar, "Forward 5 seconds")
            66: _control(bar, "Rewind 5 seconds")
            85: _control(bar, "Play")
            111: _click(studio.hot_zone().get_center())
            135: _click(free)
            159: _click(bar.speed.get_global_rect().get_center())
            174: _click(bar.picker.get_global_rect().get_center())
            199:
                var shot: Button = bar.shots[studio.stage.director.ORBIT]
                _click(shot.get_global_rect().get_center())
            219: _control(bar, "Manual camera and photo mode")
            229: _pointer(pos, true)
            251: _pointer(pos, false)
            260: _control(bar, "Photo preview")
            280: _click(free)
            288: _control(bar, "Apply")
            302: _control(bar, "Save replay")
            331: _control(bar, "Play")
        if frame in range(230, 251):
            var motion := InputEventMouseMotion.new()
            motion.relative = Vector2(4, -0.75)
            pos += motion.relative
            motion.position = pos
            motion.button_mask = MOUSE_BUTTON_MASK_LEFT
            root.push_input(motion, true)
        await RenderingServer.frame_post_draw
        if studio.state in [studio.PLAYING, studio.PHOTO] and (bar.visible or bar.camera_list.visible):
            push_error("Visible controls in clean capture frame %d" % frame)
            quit(1)
            return
        root.get_texture().get_image().save_jpg(target.path_join("%04d.jpg" % frame), 0.94)
    print("CONTROL CLIP 360 rendered frames, 30 fps, saved=", not studio.saved_file.is_empty(),
        " camera=", studio.stage.director.mode, " speed=", studio.rate)

func _control(bar: Control, label: String) -> void:
    var button := bar.find_child(label, true, false) as Button
    _click(button.get_global_rect().get_center())

func _click(at: Vector2) -> void:
    _pointer(at, true)
    _pointer(at, false)

func _pointer(at: Vector2, down: bool) -> void:
    var event := InputEventMouseButton.new()
    event.button_index = MOUSE_BUTTON_LEFT
    event.position = at
    event.global_position = at
    event.pressed = down
    root.push_input(event, true)
