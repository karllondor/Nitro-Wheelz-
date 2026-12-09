extends "res://tests/net_park_peer.gd"
## Normal lobby, race scene, actual hub footprints and real ENet. Files only
## communicate test barriers and expected digests; no snow data crosses them.
const SNOW := preload("res://scripts/winter/snow_map.gd")
const START := Vector2(22.0, 43.0)

func _link():
    return race.net.snow_link

func _map() -> SNOW:
    return race.race_environment.winter.snow_map

func _fingerprint() -> String:
    var ctx := HashingContext.new()
    ctx.start(HashingContext.HASH_SHA256)
    ctx.update(var_to_bytes(_map().snapshot(OS.get_environment("SNOW_MIXED_VERSION") != "1")))
    return ctx.finish().hex_encode()

func _write_number(path: String, number: int) -> void:
    var file := FileAccess.open(sync_dir.path_join(path), FileAccess.WRITE)
    file.store_32(number)
    file.close()

func _read_number(path: String) -> int:
    var file := FileAccess.open(sync_dir.path_join(path), FileAccess.READ)
    return file.get_32()

func _mass_in_common_lane() -> int:
    # Each reading represents the same cell's mm of removed depth. Positive
    # changes here require both cars to travel through this same five-metre lane.
    var removed_mm := 0.0
    for x in range(155, 197):
        for z in range(260, 300):
            removed_mm += maxf(0.0, SNOW.INITIAL_DEPTH_MM-_map().depth_mm(Vector3((x+0.5)*SNOW.CELL,0,(z+0.5)*SNOW.CELL)))
    return roundi(removed_mm)

func _compare(label: String) -> bool:
    if not await _sync(label+"-both-stopped"):
        return false
    # Wheel stamps flush at 20 Hz. Compare after the host has applied all guest
    # stamps, using the actual reliable stream index, not wall-clock equality.
    if not host:
        if not await _until(func(): return _link()._queue.is_empty(), "guest wheel queue drained"):
            return false
        _mark(label+"-submitted")
    else:
        if not await _until(func(): return _marked(label+"-submitted"), "guest issued final wheel batch"):
            return false
        await create_timer(0.30).timeout
        _write_number(label+"-seq", int(_link().sequence))
        var file := FileAccess.open(sync_dir.path_join(label+"-hash"),FileAccess.WRITE)
        file.store_string(_fingerprint())
        file.close()
        _mark(label+"-verify")
    if not await _until(func(): return _marked(label+"-verify"), label+" authoritative checkpoint"):
        return false
    var wanted := _read_number(label+"-seq")
    if not await _until(func(): return int(_link().sequence)==wanted, label+" canonical event count"):
        return false
    var hex_digest := _fingerprint()
    if not _check(hex_digest == FileAccess.get_file_as_string(sync_dir.path_join(label+"-hash")),label+" CPU bytes differ"):
        return false
    print("SNOW_PEERS ",JSON.stringify({"stage":label,"host":host,"driver":driver,"sequence":wanted,"digest":hex_digest,
        "chunks":_map().stats().chunks,"bytes_sent":_link().bytes_sent,"received_rows":_link().received,
        "rejoins":_link().checkpoints_received,"common_lane_mm":_mass_in_common_lane()}))
    var folder := OS.get_environment("SNOW_LAN_CAPTURE")
    if host and label in ["second","catchup"] and not folder.is_empty() and DisplayServer.get_name() != "headless":
        DirAccess.make_dir_recursive_absolute(folder)
        var camera := Camera3D.new()
        race.add_child(camera)
        camera.position = Vector3(25.0,7.5,37.5)
        camera.look_at(Vector3(18,0,30),Vector3.UP)
        camera.make_current()
        for i in 3:
            await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png(folder.path_join(label+".png"))
        camera.free()
        race.chase.make_current()
    return await _sync(label+"-verified")

func _drive_lane(label: String, start: Vector2) -> bool:
    race.model.reset(start,0.0)
    race.net.mark_recovered()
    await create_timer(0.12).timeout
    race.model.velocity = Vector2.UP*9.0
    Input.action_press("throttle",0.48)
    var folder := OS.get_environment("SNOW_LAN_CAPTURE")
    if label=="guest" and not folder.is_empty() and DisplayServer.get_name()!="headless":
        if not await _until(func(): return race.model.position.y < start.y-5.0,"guest entered host tracks"):
            return false
        var near_car: Vector3 = race.car_root.global_position
        var far_car: Vector3 = race.net.remote_car.global_position
        var centre := near_car.lerp(far_car,0.5)
        var camera := Camera3D.new()
        race.add_child(camera)
        camera.position=centre+Vector3(1.8,11.0,7.0)
        camera.look_at(centre,Vector3.UP)
        camera.make_current()
        var visible_ui: Array[CanvasLayer] = []
        for layer in race.find_children("*","CanvasLayer",true,false):
            if layer.visible:
                layer.hide()
                visible_ui.append(layer)
        await RenderingServer.frame_post_draw
        DirAccess.make_dir_recursive_absolute(folder)
        root.get_texture().get_image().save_png(folder.path_join("two-cars-"+driver+".png"))
        print("WINTER3_TANDEM_METRES ",near_car.distance_to(far_car))
        for layer in visible_ui:
            layer.show()
        camera.free()
        race.chase.make_current()
    if not await _until(func(): return race.model.position.y < start.y-15.0,label+" drove through the common lane"):
        return false
    Input.action_release("throttle")
    race.model.reset(race.model.position,0.0)
    race.net.mark_recovered()
    return true

func _until(test: Callable, label: String, milliseconds := 10000) -> bool:
    # Software GL must load the native scene, textures and shaders. Keep the
    # real network deadlines and ordinary headless regression timings intact.
    if not OS.get_environment("SNOW_LAN_CAPTURE").is_empty():
        milliseconds = maxi(milliseconds,28000)
    return await super._until(test,label,milliseconds)

func _start_park() -> bool:
    current_scene.ready_toggle()
    if host:
        if not await _until(room.can_start,"both drivers ready"):
            return false
        current_scene.start_game()
    if not await _until(_in_park,"the two normal Park scenes loaded"):
        return false
    race = current_scene
    return await _until(func(): return room.park_peer_loaded() and _link()!=null,"both winter peers loaded")

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    host = args[0]=="host"
    driver = args[1]
    port = args[2]
    sync_dir = args[3]
    if not OS.get_environment("SNOW_LAN_CAPTURE").is_empty():
        preload("res://scripts/dev_settings.gd").set_render_quality(1)
    CARS.select("red")
    S.Season.select(S.Season.Id.WINTER if host else S.Season.Id.SUMMER)
    change_scene_to_file(LOBBY)
    if not await _until(_lobby,"normal lobby"):
        return
    if host:
        current_scene.host_game(P.PARK_PATH,int(port))
        room = current_scene.session
        _mark("listen")
    else:
        if not await _until(func(): return _marked("listen"),"host listening"):
            return
        _connect_ui()
    if not await _until(func(): return room.state==S.State.LOBBY,"both drivers joined"):
        return
    if not await _start_park():
        return
    if not _check(race.season==S.Season.Id.WINTER and _map().stats().chunks==0,"host assigned a fresh winter surface"):
        return
    if not await _sync("loaded"):
        return
    var started := Time.get_ticks_msec()
    if host and not await _drive_lane("host",START):
        return
    if not await _compare("first"):
        return
    var first_mass := _mass_in_common_lane()
    var first_seq := int(_link().sequence)
    if not _check(first_mass>100 and first_seq>12,"host compressed real wheel prints through the measured lane"):
        return
    if not host and not await _drive_lane("guest",START):
        return
    if not await _compare("second"):
        return
    var second_mass := _mass_in_common_lane()
    var second_hash := _fingerprint()
    if not _check(int(_link().sequence)>first_seq+12 and second_mass>first_mass+100 and int(_link().received)>0,
            "guest added actual wheel prints in the same lane on both peers"):
        return
    race._restart()
    if not await _compare("recovery") or not _check(_fingerprint()==second_hash, "independent Park recovery preserved snow"):
        return
    var rejoin_t0 := Time.get_ticks_msec()
    if host:
        if not await _until(func(): return room.other_id==0, "guest left the living Park"):
            return
        if not await _drive_lane("host-solo", START+Vector2(12,0)):
            return
        _mark("open-again")
        if not await _until(func(): return _marked("reconnected") and room.park_peer_loaded(),"late join loaded"):
            return
    else:
        _pause_button("RETURN TO LOBBY")
        if not await _until(_lobby, "guest left for lobby"):
            return
        if not await _until(func(): return _marked("open-again"), "host marked a second lane offline"):
            return
        _connect_ui()
        if not await _until(_in_park, "guest re-entered existing Park"):
            return
        race = current_scene
        if not await _until(func(): return _link().checkpoints_received>0,"guest applied a complete checkpoint"):
            return
        _mark("reconnected")
    if not await _compare("catchup") or not _check(_fingerprint()!=second_hash and _mass_in_common_lane()==second_mass,
            "late join restored both old and offline driving"):
        return
    print("SNOW_TRANSFER ",JSON.stringify({"driver":driver,"host":host,"elapsed_ms":Time.get_ticks_msec()-started,
        "leave_drive_and_rejoin_ms":Time.get_ticks_msec()-rejoin_t0,"sent_after_connect_bytes":_link().bytes_sent,
        "current_seq":_link().sequence,"first_common_mm":first_mass,"second_common_mm":second_mass}))
    if host:
        _pause_button("RETURN TO LOBBY")
    if not await _until(func(): return _lobby() and room.state==S.State.LOBBY, "both returned to ready room"):
        return
    if not await _start_park():
        return
    if not await _compare("new-round") or not _check(_map().stats().chunks==0 and _link().sequence==0,"next run starts with virgin snow"):
        return
    print("PASS: ",driver," parked, drove and synchronized the same snow as ", "host" if host else "guest")
    room.leave()
    race.queue_free()
    room.queue_free()
    await process_frame
    await process_frame
    quit()
