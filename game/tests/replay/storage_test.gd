extends SceneTree
const Race = preload("res://scenes/race.tscn")
const Store = preload("res://scripts/replay/replay_store.gd")
const Stage = preload("res://scripts/replay/replay_stage.gd")
const Take = preload("res://scripts/replay/replay_take.gd")
const Library = preload("res://scenes/replay/library.tscn")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)

func _run() -> void:
    if DirAccess.dir_exists_absolute(Store.DIR):
        push_error("Use a fresh test profile.")
        quit(1)
        return
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    var race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    var initial_ram := OS.get_static_memory_usage()
    # Hold throttle into the real outside wall. Capture the impact separately
    # from the pose sampling grid and keep running the complete physics loop.
    Input.action_press("throttle")
    for i in 120*300:
        race._physics_process(1.0/120.0)
    Input.action_release("throttle")
    var take: Take = race.replay_recorder.take
    check(take.validate() and take.count()==9001,"Five minutes at 30 Hz")
    check(take.impacts.size()>=2,"Wall event stream")
    var filename := Store.save(take)
    var last := Store.save(take,true)
    check(last==Store.LAST and not filename.is_empty(),"Last and saved")
    # The installed stance and steering kit travel with the take and survive a round trip.
    var wanted := {"camber_front":-6.5,"camber_rear":-3.5,"spacer_mm_front":15,"spacer_mm_rear":5,"steering_kit":"wisefab_angle","wheel_color":"#c6a04a"}
    take.meta["stance"] = wanted
    var stance_file := Store.save(take)
    var stance_back: Take = Store.read(stance_file)
    check(stance_back!=null and stance_back.meta.get("stance",{}).get("steering_kit")=="wisefab_angle" and absf(float(stance_back.meta.stance.camber_front)+6.5)<0.001 and int(stance_back.meta.stance.spacer_mm_front)==15 and stance_back.meta.stance.get("wheel_color","")=="#c6a04a","Stance round trip")
    check(Store._meta_ok(take.meta),"Stance meta valid")
    take.meta["stance"] = {"camber_front":"x"}
    check(not Store._meta_ok(take.meta),"Bad stance rejected")
    take.meta["stance"] = {"hack":1}
    check(not Store._meta_ok(take.meta),"Unknown stance key rejected")
    take.meta.erase("stance")
    check(Store._meta_ok(take.meta),"Old take without stance stays valid")
    var bytes := FileAccess.get_file_as_bytes(Store.DIR.path_join(filename))
    print("FIVE_MINUTE frames=",take.count()," bytes=",bytes.size()," static_memory_delta=",OS.get_static_memory_usage()-initial_ram," impact_count=",take.impacts.size()/2)
    var original_sha := FileAccess.get_sha256(Store.DIR.path_join(last))
    var bad := Store.DIR.path_join("take-1.nwr")
    for fault in ["version","truncated","digest"]:
        var variant := bytes.duplicate()
        match fault:
            "version": variant.encode_u32(4,99)
            "truncated": variant.resize(32)
            "digest": variant[-1] ^= 1
        var file := FileAccess.open(bad,FileAccess.WRITE)
        file.store_buffer(variant)
        file.close()
        var before := FileAccess.get_sha256(bad)
        check(Store.read("take-1.nwr")==null and FileAccess.get_sha256(bad)==before,"Keep invalid "+fault)
    check(Store.read("../escape.nwr")==null and Store.read("take-77.nwr")==null,"Missing / traversal")
    var changed: String = take.meta.layout_sha256
    take.meta.layout_sha256 = "bad"
    check(not Stage.availability(take).is_empty(),"Changed track rejected")
    take.meta.layout_sha256 = changed
    while Store.saved().size()<Store.CAPACITY:
        if Store.save(take).is_empty():
            check(false,"Fill library")
            break
    check(Store.save(take).is_empty() and Store.saved().size()==Store.CAPACITY and FileAccess.get_sha256(Store.DIR.path_join(last))==original_sha,"Capacity preserves files")
    race.time_elapsed = Take.MAX_SECONDS+1.0
    race.finished = true
    race.replay_recorder.tick(race,0,0,0,{}, {})
    check(race.replay_recorder.completed and Store.read(Store.LAST).meta.get("truncated",false),"Long run remains watchable with explicit limit")
    race.queue_free()
    await process_frame
    await process_frame
    var library := Library.instantiate()
    root.add_child(library)
    await process_frame
    check(library.list.item_count==Store.CAPACITY+1 and library.remove.disabled,"Last + library enumerate")
    library.list.select(1)
    library._select(1)
    library._confirm()
    check(library.confirm.visible and Store.saved().size()==Store.CAPACITY,"Confirmation required")
    library.confirm.get_cancel_button().pressed.emit()
    check(Store.saved().size()==Store.CAPACITY,"Cancel delete")
    library._confirm()
    library.confirm.confirmed.emit()
    library.confirm.hide()
    check(Store.saved().size()==Store.CAPACITY-1 and FileAccess.file_exists(bad),"Delete selected only")
    library.list.select(0)
    library._open()
    await create_timer(0.3).timeout
    var studio = library.get_child(-1)
    check(library.playing and studio.bar.is_visible_in_tree(),"Open last through library")
    # A mesh without a physics collider still obstructs the wheel shot.
    studio.seek(5.0)
    var director = studio.stage.director
    director.mode = director.WHEEL
    director.frame(studio.seconds,studio.stage.row)
    var focus: Vector3 = studio.stage.car.position+Vector3.UP
    var eye: Vector3 = studio.stage.camera.position
    var blocker := MeshInstance3D.new()
    blocker.name = "Tunnel portal test"
    blocker.mesh = BoxMesh.new()
    studio.stage.track.add_child(blocker)
    blocker.position = focus.lerp(eye,0.72)
    director.sight.build(studio.stage.track)
    check(not director.sight.clear(focus,eye),"Uncollided rendered portal blocks line of sight")
    director.frame(studio.seconds,studio.stage.row)
    check(director.active==director.DRONE and director.sight.clear(focus,studio.stage.camera.position),"Occluded detail falls back to clear view")
    studio.stage.track.remove_child(blocker)
    blocker.free()
    director.sight.build(studio.stage.track)
    studio.begin_edit()
    studio.bar.follow.button_pressed = false
    studio._finish_edit(true)
    var fixed: Transform3D = studio.stage.camera.transform
    studio.seek(50)
    check(fixed.is_equal_approx(studio.stage.camera.transform),"World-fixed framing survives seek")
    studio.seek(200.0)
    check(studio.stage.impact_cursor==Take.upper(take.impacts,2,200.0),"Seek consumes past impact audio")
    studio._close()
    await process_frame
    check(not library.playing and library.visible,"Back restores library")
    library.queue_free()
    await process_frame
    await process_frame
    if failures==0:
        print("PASS: five-minute recording, impacts, version/checksum validation, bounded library, confirmed deletion and return")
    quit(1 if failures else 0)
