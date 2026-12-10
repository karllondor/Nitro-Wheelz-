extends SceneTree
## Run after recording_test in its disposable profile. Open the same recording
## through the library and the results host, then inspect the actual exported ZIP.
const Store = preload("res://scripts/replay/replay_store.gd")
const Library = preload("res://scenes/replay/library.tscn")
const Studio = preload("res://scripts/replay/replay_studio.gd")
const Race = preload("res://scenes/race.tscn")
const Dev = preload("res://scripts/dev_settings.gd")
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
const Director = preload("res://scripts/replay/replay_director.gd")
const CANARY := "private-replay@example.invalid"
var failures := 0
var box
var studio
var expected_displayed := ""

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", message)

func settle() -> void:
    for i in 30:
        await process_frame

func inspect_zip(expected: String) -> void:
    if not is_instance_valid(box.panel) or box.panel.page != "review":
        check(false,"REPORT BUG opened incident review")
        return
    var name_saved: String = box.panel.selected_report
    var path: String = box.reports.path(name_saved)
    check(box.reports.verify(path),"ZIP checksum and inventory")
    var z := ZIPReader.new()
    if z.open(path) != OK:
        check(false,"ZIP opens")
        return
    for member in z.get_files():
        check(member in ["README.txt","manifest.json","metrics.jsonl","events.jsonl","context.json"],"Only expected diagnostic members")
        var data := z.read_file(member).get_string_from_utf8()
        check(CANARY not in data and ".nwr" not in data and "layout_sha256" not in data,"No replay title, path or payload metadata in " + member)
    var context: Dictionary = JSON.parse_string(z.read_file("context.json").get_string_from_utf8())
    z.close()
    var state: Dictionary = context.get("state",{})
    check(state.get("scene") == "studio" and state.get("playback") == expected,"Nested Studio overrides host context")
    check(state.get("track") == "benchmark_oval" and state.get("profile_option") == studio.stage.environment._bound_option
        and context.get("viewport_configured",{}).get("msaa") == root.msaa_3d,"Allowlisted track, active quality and actual viewport configuration")
    var replay: Dictionary = context.get("replay",{})
    var take = studio.current_take
    check(replay.get("format_version") == take.format_version and is_equal_approx(float(replay.get("playback_s",-1)),studio.seconds),"Recorded format and pre-modal timestamp")
    check(replay.get("speed") == studio.rate and replay.get("original_vehicle_id") == take.meta.car,"Playback speed and original vehicle")
    check(replay.get("displayed_vehicle_id") == expected_displayed and replay.get("season") == "winter","Effective presentation supplied by Studio")
    check(replay.get("time_of_day") == take.visual_state(studio.seconds).preset,"Recorded time of day")
    check(replay.get("active_camera") == Director.NAMES[studio.stage.director.active],"Resolved camera")
    var effects: Dictionary = replay.get("effects",{})
    check(effects.get("lamp_bits") == int(studio.stage.row[take.LAMPS]) and effects.get("reverse") == studio.stage.reversed and effects.has_all(["clouds","skid","smoke","visible"]),"Actual effects at mark")

func recovery(action: String, button_name: String) -> void:
    box.panel._show("RECOVERY")
    var button: Button = box.panel.body.find_child(button_name,true,false)
    if button == null:
        check(false,"Recovery control " + action)
        return
    var before: int = box.reports.files().size()
    button.pressed.emit()
    check(is_instance_valid(box.panel.confirmation),"Confirmation for " + action)
    box.panel.confirmation.confirmed.emit()
    await process_frame
    check(box.reports.files().size() == before + 1,"Snapshot before " + action)

func _run() -> void:
    if not FileAccess.file_exists(Store.DIR.path_join(Store.LAST)):
        check(false,"recording_test fixture required")
        quit(1)
        return
    box = root.get_node("BlackBox")
    var private_path := Store.DIR.path_join(Store.LAST)
    var fingerprint := FileAccess.get_sha256(private_path)
    var library = Library.instantiate()
    root.add_child(library)
    current_scene = library
    library._open()
    await settle()
    studio = library.get_child(-1)
    var take = studio.current_take
    var default_replay: Dictionary = box.game_context().get("replay",{})
    check(default_replay.get("season") == "summer" and default_replay.get("displayed_vehicle_id") == take.meta.car,
        "Studio reports the recorded Summer season and original vehicle")
    take.meta.title = CANARY
    box.set_replay_presentation(studio,CANARY,CANARY)
    check(CANARY not in JSON.stringify(box.game_context()),"Ignore unconstrained Studio presentation strings")
    box.set_replay_presentation(studio,Cars.ORDER[-1],"winter")
    expected_displayed = Cars.ORDER[-1]
    if studio.has_method("cycle_car"):
        studio.cycle_car()
        expected_displayed = studio.stage.variant
        check(expected_displayed != take.meta.car,"Real Car Swap in connected Studio")
    studio.seek(5.5)
    studio.rate = 2.0
    var bridge = box._replay
    check(bridge.report.is_visible_in_tree(),"Paused Replay report action visible")
    var click := InputEventMouseButton.new()
    click.button_index = MOUSE_BUTTON_LEFT
    click.position = bridge.report.get_global_rect().get_center()
    click.pressed = true
    root.push_input(click,true)
    click.pressed = false
    root.push_input(click,true)
    inspect_zip("paused")
    if not is_instance_valid(box.panel):
        quit(1)
        return
    box.panel.cancel()
    await process_frame
    studio.play()
    await settle()
    check(studio.state == studio.PLAYING and not studio.bar.visible,"Clean playback")
    var safe := NitroHudStyle.safe_play_rect(root)
    var contact := InputEventScreenTouch.new()
    contact.index = 0
    contact.position = safe.position + safe.size * Vector2(0.08,0.88)
    contact.pressed = true
    root.push_input(contact,true)
    await create_timer(0.75).timeout
    inspect_zip("playing")
    if not is_instance_valid(box.panel):
        quit(1)
        return
    var frozen_at: float = studio.seconds
    await settle()
    check(studio.seconds == frozen_at and not studio.can_process(),"Modal holds clock")
    contact.pressed = false
    root.push_input(contact,true)
    box.panel.cancel()
    await settle()
    check(studio.seconds > frozen_at and studio.state == studio.PLAYING,"Playback resumes after report")
    var key := InputEventKey.new()
    key.keycode = KEY_F8
    key.pressed = true
    root.push_input(key,true)
    inspect_zip("playing")
    studio.stage.director.mode = Director.BUMPER
    await recovery("camera","RESET ACTIVE CAMERA")
    check(studio.stage.director.mode == Director.AUTO and root.get_camera_3d() == studio.stage.camera,"Active replay camera reset")
    var requested := Dev.render_quality()
    var viewport_before := [root.scaling_3d_scale, root.msaa_3d]
    await recovery("profile","USE SAFE GRAPHICS PROFILE")
    check(studio.stage.environment._bound_option == Dev.RENDER_PROFILE_BASE + 1 and Dev.recovery_low,"LOW applied to replay lighting")
    await recovery("profile","RESTORE REQUESTED PROFILE")
    check(studio.stage.environment._bound_option == requested and Dev.render_quality() == requested,"Requested quality restored")
    check(viewport_before == [root.scaling_3d_scale, root.msaa_3d],"Actual replay viewport settings restored")
    var prior_id: int = studio.get_instance_id()
    await recovery("reload","RELOAD CURRENT SCENE")
    await settle()
    studio = box._replay.studio
    check(studio.get_instance_id() != prior_id and studio.current_take == take and studio.state == studio.PAUSED,"Fresh Studio from same take")
    check(library.playing and not library.visible and studio.get_parent() == library,"Library remains held")
    studio.begin_edit()
    studio.stage.director.distance = 21.0
    box.open_center()
    await recovery("camera","RESET ACTIVE CAMERA")
    check(studio.state == studio.EDITING and studio.stage.director.distance == 8.0,"Manual orbit reset around car")
    box.panel.cancel()
    await process_frame
    studio._close()
    await process_frame
    check(library.visible and not library.playing and box._replay == null,"Return callback restored")
    library.queue_free()
    await process_frame
    # Older files have no conditions metadata. Exercise that shape on the
    # in-memory copy, without rewriting the private fixture.
    take.meta.erase("conditions")
    ProjectSettings.set_setting("nitro/selected_track",take.meta.track_path)
    var race = Race.instantiate()
    root.add_child(race)
    current_scene = race
    race.replay_recorder.take = take
    race.replay_recorder.completed = true
    race.finished = true
    Studio.watch_finished(race)
    await settle()
    studio = box._replay.studio
    check(studio.race == race and studio.stage.track == race.track,"Borrowed race track")
    var legacy_replay: Dictionary = box.game_context().get("replay",{})
    check(legacy_replay.get("season") == null,"Legacy replay without conditions reports an unknown season")
    box.open_center()
    await recovery("reload","RELOAD CURRENT SCENE")
    await settle()
    studio = box._replay.studio
    check(studio.race == race and race.process_mode == Node.PROCESS_MODE_DISABLED,"Reload holds original results host")
    studio._close()
    await process_frame
    check(race.process_mode != Node.PROCESS_MODE_DISABLED and box._replay == null,"Original race restored")
    check(FileAccess.get_sha256(private_path) == fingerprint,"Private recording byte-identical")
    race.queue_free()
    await process_frame
    if failures == 0:
        print("PASS: Replay Studio reports, playback hold, allowlisted ZIP, active camera, safe graphics, library and results reload")
    quit(1 if failures else 0)
