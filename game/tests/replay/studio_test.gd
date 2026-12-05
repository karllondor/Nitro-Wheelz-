extends Node
## Run recording_test first in the same disposable profile. Exercises routed
## viewport input, the real slide tween and serialized data in the native scene.
const Store = preload("res://scripts/replay/replay_store.gd")
const Take = preload("res://scripts/replay/replay_take.gd")
const Director = preload("res://scripts/replay/replay_director.gd")
const Studio = preload("res://scenes/replay/studio.tscn")
var studio
var failures := 0
var trace: Array[String] = []
var output := OS.get_environment("REPLAY_CAPTURE_DIR")
var screenshots := false

func _ready() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error(message)
    else:
        trace.append(message)

func _run() -> void:
    # Export rehearsals add the recording_test output to a disposable PCK.
    if FileAccess.file_exists("res://tests/replay/fixture.nwr") and not FileAccess.file_exists(Store.DIR.path_join(Store.LAST)):
        DirAccess.make_dir_recursive_absolute(Store.DIR)
        var file := FileAccess.open(Store.DIR.path_join(Store.LAST),FileAccess.WRITE)
        file.store_buffer(FileAccess.get_file_as_bytes("res://tests/replay/fixture.nwr"))
        file.close()
    var take := Store.read(Store.LAST)
    if not take:
        push_error(Store.last_error)
        get_tree().quit(1)
        return
    screenshots = not output.is_empty() and DisplayServer.get_name() != "headless"
    if screenshots:
        DirAccess.make_dir_recursive_absolute(output)
    var fingerprint := _saves()
    studio = Studio.instantiate()
    studio.current_take = take
    get_tree().root.add_child(studio)
    await _settle()
    check(studio.state==studio.PAUSED and studio.seconds==0,"Paused first frame")
    await _snap("paused")
    var free: Vector2 = studio.surface.size*Vector2(0.54,0.26)
    _click(free)
    check(studio.state==studio.HIDING and studio.seconds==0.0,"Viewport Play starts exit with clock frozen")
    if screenshots:
        await get_tree().create_timer(0.11).timeout
    await _snap("strip-exiting")
    _click(free) # A second release in the exit transition cannot reverse it.
    var guarded := true
    for i in 100:
        if studio.state==studio.PLAYING:
            break
        guarded = guarded and studio.seconds==0.0
        await get_tree().process_frame
    check(guarded and studio.state==studio.PLAYING and not studio.bar.visible,"Clock held until strip completely gone")
    await _snap("clean")
    var order := PackedInt32Array()
    for i in 10:
        var before: float = studio.seconds
        _click(studio.hot_zone().get_center())
        order.append(studio.stage.director.active)
        check(studio.state==studio.PLAYING and not studio.bar.is_visible_in_tree() and studio.seconds>=before,"Clean switch %d" % (i+1))
        await get_tree().process_frame
    print("CAMERA ORDER ",order)
    check(order[8]==order[0] and order[9]==order[1] and order[0]!=order[1],"Stable camera wrap")
    _click(free)
    var stopped: float = studio.seconds
    await _settle()
    check(studio.state==studio.PAUSED and studio.seconds==stopped and studio.bar.visible,"Tap freezes time during entrance")
    studio.slider.value = 25.5
    _press("+5 s")
    check(is_equal_approx(studio.seconds,30.5),"Forward five seconds")
    _press("−5 s")
    check(is_equal_approx(studio.seconds,25.5),"Back five seconds")
    for t in [8.0,4.7,8.0,0.0,take.duration(),5.0]:
        studio.seek(t)
        var row := take.sample(t)
        check(studio.stage.car.position.distance_to(Take.position_of(row))<0.001 and studio.stage.lamps.bits==int(row[Take.LAMPS]) and absf(studio.stage.audio.synth.rpm-row[Take.RPM])<0.01,"Seek restores pose, lamps and RPM at %.2f" % t)
    var mark_count := Take.upper(take.marks,Take.MARK_WIDTH,8.0)
    studio.seek(8.0)
    var triangles: int = studio.stage.effects.ribbons.triangle_count()
    studio.seek(0.0)
    studio.seek(8.0)
    check(mark_count>0 and triangles>0 and studio.stage.effects.ribbons.triangle_count()==triangles,"Repeated seek reconstructs recorded skid geometry once")
    var smoke_index := -1
    for i in take.count():
        if int(take.frames[i*Take.WIDTH+Take.FLAGS]) & Take.SMOKE:
            smoke_index = i
            break
    if smoke_index >= 0:
        studio.seek(take.frames[smoke_index*Take.WIDTH]+0.15)
        var puff_positions := []
        for puff in studio.stage.effects.puffs:
            if puff.visible:
                puff_positions.append(puff.position)
        var smoke_t: float = studio.seconds
        studio.seek(0)
        studio.seek(smoke_t)
        var actual := []
        for puff in studio.stage.effects.puffs:
            if puff.visible:
                actual.append(puff.position)
        check(not actual.is_empty() and actual==puff_positions,"Smoke restores to the same time and position")
    studio.seek(5.0)
    _pick(Director.CHASE)
    check(studio.stage.director.mode==Director.CHASE,"Named CHASE picker")
    var original: Transform3D = studio.stage.camera.transform
    _press("Manual / Photo")
    await get_tree().process_frame
    await get_tree().process_frame
    _touch(0,free,true)
    _drag(0,free+Vector2(45,12),Vector2(45,12))
    _touch(1,free+Vector2(90,0),true)
    _drag(1,free+Vector2(112,18),Vector2(22,18))
    _touch(1,free+Vector2(112,18),false)
    _touch(0,free+Vector2(45,12),false)
    _click(studio.hot_zone().get_center())
    check(studio.state==studio.EDITING and studio.seconds==5.0 and not studio.stage.camera.transform.is_equal_approx(original),"Orbit, pan, pinch and hot-zone editing lock")
    await _snap("manual")
    _press("Photo preview")
    check(studio.state==studio.PHOTO and not studio.bar.visible,"Photo hides controls")
    await _snap("photo")
    _click(free)
    check(studio.state==studio.EDITING and studio.seconds==5.0,"Still preview tap returns to edit without time advance")
    var edited: Transform3D = studio.stage.camera.transform
    _press("Apply")
    await get_tree().process_frame
    await get_tree().process_frame
    check(studio.state==studio.PAUSED and edited.is_equal_approx(studio.stage.camera.transform),"Applied framing retained, paused")
    var relative: Transform3D = studio.stage.car_pose().affine_inverse()*edited
    studio.seek(14)
    check((studio.stage.car_pose()*relative).is_equal_approx(studio.stage.camera.transform),"Applied camera follows car after seek")
    _press("Manual / Photo")
    await get_tree().process_frame
    await get_tree().process_frame
    _press("Reset")
    _press("Cancel")
    await get_tree().process_frame
    await get_tree().process_frame
    check((studio.stage.car_pose()*relative).is_equal_approx(studio.stage.camera.transform),"Cancel restores previous custom frame")
    _pick(Director.AUTO)
    var cuts: PackedFloat32Array = studio.stage.director.starts
    var planned: PackedInt32Array = studio.stage.director.cuts
    var distinct := {}
    var valid := true
    for i in cuts.size():
        if cuts[i]>60:
            break
        if i>0:
            valid = valid and cuts[i]-cuts[i-1]>=3.0 and cuts[i]-cuts[i-1]<=5.0 and planned[i]!=planned[i-1]
        distinct[planned[i]] = true
    check(valid and distinct.size()>=4,"60-second AUTO schedule, dwell and variety")
    var horizon := minf(60.0,take.duration())
    for n in range(int(horizon*8)):
        var t := n/8.0
        studio.seek(t)
        var cam: Camera3D = studio.stage.camera
        if not cam.global_transform.is_finite() or cam.is_position_behind(studio.stage.car.position):
            check(false,"Invalid shot at %.2f" % t)
            break
    studio.seek(21)
    var pose: Transform3D = studio.stage.camera.transform
    studio.seek(55)
    studio.seek(21)
    check(pose.is_equal_approx(studio.stage.camera.transform),"Deterministic AUTO after reverse seek")
    studio.seek(take.duration())
    studio.play()
    await _settle()
    check(studio.seconds<2 and studio.state==studio.PLAYING,"Restart at end")
    studio._close()
    await get_tree().process_frame
    await get_tree().process_frame
    check(_saves()==fingerprint,"Non-replay player files byte-identical")
    print("ASSERTIONS ",trace.size()," failures=",failures," AUTO cuts=",cuts," shots=",planned)
    if failures==0:
        print("PASS: replay transport, ten switches, editing, seeking, 60-second director and save isolation")
    get_tree().quit(1 if failures else 0)

func _settle() -> void:
    await get_tree().create_timer(0.29).timeout
    await get_tree().process_frame

func _pick(id: int) -> void:
    var index: int = studio.picker.get_item_index(id)
    studio.picker.select(index)
    studio.picker.item_selected.emit(index)

func _press(caption: String) -> void:
    for button: Button in studio.bar.find_children("*","Button",true,false):
        if button.text==caption and button.is_visible_in_tree():
            _click(button.get_global_rect().get_center())
            return
    check(false,"Missing control "+caption)

func _click(at: Vector2) -> void:
    for down in [true,false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.position = at
        event.pressed = down
        get_tree().root.push_input(event,true)

func _touch(index: int, at: Vector2, down: bool) -> void:
    var event := InputEventScreenTouch.new()
    event.index = index
    event.position = at
    event.pressed = down
    get_tree().root.push_input(event,true)

func _drag(index: int, at: Vector2, delta: Vector2) -> void:
    var event := InputEventScreenDrag.new()
    event.index = index
    event.position = at
    event.relative = delta
    get_tree().root.push_input(event,true)

func _snap(label: String) -> void:
    if screenshots:
        await RenderingServer.frame_post_draw
        get_tree().root.get_texture().get_image().save_png(output.path_join(label+".png"))

func _saves() -> Dictionary:
    var hashes := {}
    for file in DirAccess.get_files_at("user://"):
        hashes[file] = FileAccess.get_sha256("user://".path_join(file))
    return hashes
