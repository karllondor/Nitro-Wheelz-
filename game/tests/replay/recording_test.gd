extends SceneTree
## Accelerated deterministic input driver. Only presses standard input actions;
## the live race owns its physics, finish detection, score, and recorder.
const Store = preload("res://scripts/replay/replay_store.gd")
const Take = preload("res://scripts/replay/replay_take.gd")
const Race = preload("res://scenes/race.tscn")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error(message)

func _run() -> void:
    # Tests use a disposable XDG_DATA_HOME; refuse to replace an existing last run.
    if FileAccess.file_exists(Store.DIR.path_join(Store.LAST)):
        push_error("Use an empty test user-data directory.")
        quit(1)
        return
    ProjectSettings.set_setting("nitro/selected_time_of_day",2)
    # Representative pre-existing settings, car setup and saved layout bytes in
    # the disposable profile. Opening WATCH must leave every one untouched.
    for entry in [["nitro_garage.cfg","[garage]\nselected=\"red\"\n"],
            ["nitro_driver.cfg","[driver]\nname=\"REPLAY QA\"\n"],
            ["nitro_settings.cfg","[audio]\nmusic=0.5\n"],
            ["nitro_track_replay_qa.json",FileAccess.get_file_as_string("res://tracks/benchmark_oval.json")]]:
        if not FileAccess.file_exists("user://"+entry[0]):
            var seed_file := FileAccess.open("user://"+entry[0],FileAccess.WRITE)
            seed_file.store_string(entry[1])
            seed_file.close()
    if OS.get_environment("REPLAY_TEST_TASK09")=="1":
        await _menu_adapter()
    for path in ["res://tracks/event_workshop_29.json","res://tracks/benchmark_oval.json"]:
        ProjectSettings.set_setting("nitro/selected_track",path)
        var saved_before := Store.saved().size()
        var race = Race.instantiate()
        root.add_child(race)
        race.set_physics_process(false)
        var step := 1.0/120.0
        var wanted := 10.0
        var inputs := Vector2.ZERO
        var witnesses: Array[Dictionary] = []
        # Witness the run clock, which begins after engine start-up. Integer
        # seconds coincide with recorded 30 Hz samples, even after a start delay.
        var next_witness_time := 1.0
        for tick in 120*595:
            if tick % 8 == 0:
                var info: Dictionary = race.track.sample_info(race.model.position)
                var aim: Vector2 = race.track._road_at_arc(info.progress*race.track.length_metres+6.0).centre
                var dir: Vector2 = (aim-race.model.position).normalized()
                var angle: float = race.model.forward().angle_to(dir)
                inputs.x = clampf(angle*1.75,-1,1)
                inputs.y = clampf((wanted-race.model.speed_mps())*0.55+0.12,-1,1)
                # Exercise transient wheels, slip, smoke and STOP during the oval.
                if not race.route_mode and tick in range(520,590):
                    inputs.x = 0.92
                    inputs.y = 0.85
                _axis("handbrake",1.0 if not race.route_mode and tick in range(532,588) else 0.0)
                _axis("steer_right",inputs.x)
                _axis("steer_left",-inputs.x)
                _axis("throttle",inputs.y)
                _axis("brake",-inputs.y)
            race._physics_process(step)
            if race.race_started and race.time_elapsed+0.000001>=next_witness_time:
                witnesses.append({"t":race.time_elapsed,"position":race.car_root.position,
                    "rotation":race.car_root.quaternion,"rpm":race.sfx.synth.rpm,
                    "lamp":race.lamps.bits,"wheel":race.car_root.rolling_wheels[0].rotation.x})
                next_witness_time += 1.0
            if race.finished:
                break
        for key in ["steer_left","steer_right","throttle","brake","handbrake"]:
            Input.action_release(key)
        var take: Take = race.replay_recorder.take
        check(race.finished and race.results_open,"Input driver must finish "+path)
        check(race.lap_splits.size()==(1 if race.route_mode else 3),"Lap splits")
        check(take.validate(),"Recorder emitted invalid take")
        if OS.get_environment("REPLAY_TEST_TASK09")=="1":
            check(Store.saved().size()==saved_before+1,"Developer auto-save retained the completed run")
        var disk := Store.read(Store.LAST)
        check(disk != null and disk.frames == take.frames and disk.marks == take.marks and disk.impacts == take.impacts,"Exact stream round trip")
        if disk:
            check(Take.position_of(disk.sample(disk.duration())).distance_to(race.car_root.position)<0.001,"Finish position")
            check(Take.position_of(disk.sample(0)).distance_to(Vector3(race.track.start_position().x,take.frames[Take.Y],race.track.start_position().y))<0.001,"Start position")
            var mid := disk.count()/2*Take.WIDTH
            check(Take.position_of(disk.sample(disk.frames[mid])).distance_to(Take.position_of(disk.frames,mid))<0.001,"Middle position")
            for point in witnesses:
                var row := disk.sample(snappedf(point.t,0.001)+0.00001)
                check(Take.position_of(row).distance_to(point.position)<0.003 and
                    Take.rotation_of(row).angle_to(point.rotation)<0.002 and int(row[Take.LAMPS])==point.lamp and
                    absf(row[Take.RPM]-point.rpm)<2 and absf(angle_difference(row[Take.SPIN],point.wheel))<0.01,
                    "Independent live pose / wheel / RPM / lamp at %.2f" % point.t)
            var file := Store.save(take)
            check(not file.is_empty(),"Saved replay")
            print("RECORDED ",path," laps=",race.lap_splits.size()," seconds=",take.duration()," frames=",take.count()," impacts=",take.impacts.size()/2," marks=",take.marks.size()/Take.MARK_WIDTH," bytes=",FileAccess.open(Store.DIR.path_join(Store.LAST),FileAccess.READ).get_length())
        if OS.get_environment("REPLAY_TEST_TASK09")=="1":
            await _results_adapter(race)
        race.queue_free()
        await process_frame
        await process_frame
    if failures == 0:
        print("PASS: open route and three-lap circuit driven through the production finish and persistence paths")
    quit(1 if failures else 0)

func _axis(action: String, strength: float) -> void:
    if strength>0:
        Input.action_press(action,strength)
    else:
        Input.action_release(action)


func _results_adapter(race) -> void:
    var board = race.results_layer.get_child(0)
    var watch := board.get_node_or_null("WATCH REPLAY") as Button
    var retry := board.get_node_or_null("DRIVE AGAIN" if race.track.event_mode != "" else "RESTART") as Button
    check(watch!=null and retry!=null and watch!=retry,"Separate results actions")
    if not watch or not retry:
        return
    var hashes := {}
    for file in DirAccess.get_files_at("user://"):
        hashes[file] = FileAccess.get_sha256("user://".path_join(file))
    var score: int = race.lap_score
    var captures := OS.get_environment("REPLAY_CAPTURE_DIR")
    if not captures.is_empty() and DisplayServer.get_name()!="headless":
        DirAccess.make_dir_recursive_absolute(captures)
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png(captures.path_join("results-%s.png" % race.track.track_id))
    watch.pressed.emit()
    await create_timer(0.30).timeout
    var studio = race.get_node_or_null("ReplayStudio")
    check(studio!=null and studio.stage.camera.is_current(),"Results opens studio")
    if not studio:
        return
    check(not race.can_process() and not race.results_layer.visible,"Live race suspended")
    for child in race.get_children():
        if child is CanvasLayer:
            check(not child.visible,"Race canvas hidden: "+str(child.name))
    studio.seek(studio.current_take.duration()*0.5)
    studio.play()
    await create_timer(0.4).timeout
    check(not studio.bar.visible and studio.state==studio.PLAYING,"Clean playback from results")
    studio._close()
    await process_frame
    await process_frame
    check(race.can_process() and race.results_layer.visible and board==race.results_layer.get_child(0),"Same results instance on return")
    check(race.lap_score==score,"Score preserved")
    for file in hashes:
        check(hashes[file]==FileAccess.get_sha256("user://".path_join(file)),"Preserve "+file)
    retry.pressed.emit()
    check(not race.finished and race.time_elapsed==0 and race.replay_recorder.take.count()==1,"Retry restarts capture")
    print("RESULTS ADAPTER ",race.track.display_name," watch / return / retry, files=",hashes.keys())


func _menu_adapter() -> void:
    var menu = load("res://scenes/boot.tscn").instantiate()
    root.add_child(menu)
    current_scene = menu
    menu.show_page("dev")
    var panel = menu.find_child("Developer panel",true,false)
    panel.select_category("tools")
    var option = panel.find_child("Auto-save replays",true,false)
    check(option!=null,"Developer tools includes auto-save")
    if option:
        option.get_node("ON").pressed.emit()
    menu.show_page("records")
    var library_button: Button
    for button in menu.find_children("*","Button",true,false):
        if button.text=="REPLAY LIBRARY":
            library_button = button
    check(library_button!=null,"Leaderboards exposes replay library")
    if library_button:
        library_button.pressed.emit()
        await process_frame
        await process_frame
        check(current_scene!=null and current_scene.name=="ReplayLibrary","Menu opens replay library scene")
    if is_instance_valid(current_scene):
        current_scene.queue_free()
    await process_frame
    print("MENU ADAPTER Developer auto-save and Leaderboards replay library")
