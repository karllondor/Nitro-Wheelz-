extends SceneTree
## Run with --fixed-fps 30, a fresh XDG profile, and REPLAY_CAPTURE_DIR.
## Uses production inputs at 120 Hz; the only authored pose is the common
## reference camera. The smoke flag comes from the live race itself.
const Race = preload("res://scenes/race.tscn")
const Stage = preload("res://scripts/replay/replay_stage.gd")
const Store = preload("res://scripts/replay/replay_store.gd")
var target := OS.get_environment("REPLAY_CAPTURE_DIR")
func _initialize():
    call_deferred("_run")
func _run():
    if target.is_empty() or DisplayServer.get_name()=="headless" or FileAccess.file_exists(Store.DIR.path_join(Store.LAST)):
        push_error("Native display, REPLAY_CAPTURE_DIR and a fresh disposable profile required")
        quit(1)
        return
    if DirAccess.make_dir_recursive_absolute(target) != OK or FileAccess.file_exists(target.path_join("live.png")) or FileAccess.file_exists(target.path_join("replay.png")):
        push_error("Choose a fresh capture directory")
        quit(1)
        return
    NitroDevSettings.set_render_quality(9)
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    ProjectSettings.set_setting("nitro/selected_time_of_day",1)
    var race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    for child in race.get_children():
        if child is CanvasLayer:
            child.hide()
    var camera := Camera3D.new()
    race.add_child(camera)
    camera.current = true
    camera.fov = 57
    var ticks_smoking := 0
    for tick in 1200:
        if tick % 8 == 0:
            var info: Dictionary = race.track.sample_info(race.model.position)
            var aim: Vector2 = race.track._road_at_arc(info.progress*race.track.length_metres+6.0).centre
            var dir: Vector2 = (aim-race.model.position).normalized()
            var angle: float = race.model.forward().angle_to(dir)
            var steer := clampf(angle*1.75,-1,1)
            var gas := clampf((11.0-race.model.speed_mps())*0.55+0.12,-1,1)
            if tick in range(520,625):
                steer = 0.92
                gas = 0.85
            _axis("steer_right",steer)
            _axis("steer_left",-steer)
            _axis("throttle",gas)
            _axis("brake",-gas)
            _axis("handbrake",1.0 if tick in range(532,620) else 0.0)
        race._physics_process(1.0/120.0)
        if race.tyre_smoke[0].emitting:
            ticks_smoking += 1
        if tick%4==3:
            var car: Node3D = race.car_root
            camera.look_at_from_position(car.to_global(Vector3(3.6,1.5,4.7)),car.to_global(Vector3(0,0.45,0)),Vector3.UP)
            race.race_environment.fit_shadows(camera,root.get_visible_rect().size.aspect(),83.5,0.0)
            await RenderingServer.frame_post_draw
            if ticks_smoking>=36 or tick>=1199:
                print("PAIR t=",race.time_elapsed," ticks_emitting=",ticks_smoking," slip=",race.sfx.tyre_slip," angle=",race.model.drift_angle," rpm=",race.sfx.synth.rpm," gas=",Input.get_action_strength("throttle")," camera=",camera.transform)
                break
    var live: Image = root.get_texture().get_image()
    var live_ok := live.save_png(target.path_join("live.png")) == OK
    var data = race.replay_recorder.take
    if Store.save(data,true) != Store.LAST:
        push_error(Store.last_error)
        quit(1)
        return
    data = Store.read(Store.LAST)
    race.car_root.hide()
    race.skid_node.hide()
    var stage := Stage.new()
    race.add_child(stage)
    stage.setup(data,race.track,race.race_environment)
    stage.display(data.duration(),true)
    stage.camera.global_transform = camera.global_transform
    stage.camera.fov = camera.fov
    stage.environment.fit_shadows(stage.camera,root.get_visible_rect().size.aspect(),83.5,0.0)
    await RenderingServer.frame_post_draw
    var replay: Image = root.get_texture().get_image()
    var replay_ok := replay.save_png(target.path_join("replay.png")) == OK
    var actual: PackedFloat32Array = data.sample(data.duration())
    print("REPLAY t=",data.duration()," rpm=",actual[stage.Take.RPM]," angle=",actual[stage.Take.DRIFT],
        " slip=",stage.audio.tyre_slip_from(actual[stage.Take.SPEED],actual[stage.Take.DRIFT],actual[stage.Take.HANDBRAKE]),
        " gas=",actual[stage.Take.GAS]," smoking=",(int(actual[stage.Take.FLAGS]) & stage.Take.SMOKE) != 0)
    race.queue_free()
    await process_frame
    await process_frame
    var ok := live_ok and replay_ok and ticks_smoking >= 36 and live.get_size() == replay.get_size()
    if ok:
        print("PASS: matched live frame and saved playback at native ",live.get_size())
    quit(0 if ok else 1)
func _axis(action: String, value: float):
    if value>0:
        Input.action_press(action,value)
    else:
        Input.action_release(action)
