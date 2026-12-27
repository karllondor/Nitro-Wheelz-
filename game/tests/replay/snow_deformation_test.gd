extends SceneTree
## Disk round trip through the shared Park scene. Set SNOW_REPLAY_CAPTURE to
## write uncropped native frames of the backward/forward seek on a real display.
const Race = preload("res://scenes/race.tscn")
const Stage = preload("res://scripts/replay/replay_stage.gd")
const Store = preload("res://scripts/replay/replay_store.gd")
const Season = preload("res://scripts/winter/season.gd")
const Dev = preload("res://scripts/dev_settings.gd")
const Journal = preload("res://scripts/winter/snow_journal.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, label: String) -> void:
    if not value:
        failures += 1
        push_error(label)

func _hash_state(map) -> String:
    return Store._digest(var_to_bytes(map.snapshot())).hex_encode()

func _capture(folder: String, name: String) -> String:
    if folder.is_empty():
        return ""
    for i in 4:
        await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    var path := folder.path_join(name+".png")
    check(image.save_png(path) == OK, "Failed to write "+path)
    return FileAccess.get_sha256(path)

func run() -> void:
    var folder := OS.get_environment("SNOW_REPLAY_CAPTURE")
    if (not folder.is_empty() and DisplayServer.get_name() == "headless") or not Store.saved().is_empty():
        push_error("Use a fresh profile and a display for optional captures.")
        quit(1)
        return
    if not folder.is_empty():
        DirAccess.make_dir_recursive_absolute(folder)
    # Negative controls on the same codec used for disk and network.
    var command := PackedInt32Array([-61,10,8,346,15,22,104,331,91,-89,123,-14001])
    var encoded := Journal.encode(2,command,0.5,50.45,1)
    check(encoded.size() == 31 and Journal.stamp_at(encoded,0) == command, "signed contact codec")
    check(not Journal.valid_row(encoded.slice(0,-1),0), "truncated contact")
    encoded[27] = 8
    check(not Journal.valid_row(encoded,0), "invalid car / wheel")
    command[3] = 50000
    check(Journal.encode(0,command,0.5,1.0).is_empty(), "relocation cannot become one stamp")
    Season.select(Season.Id.WINTER)
    Dev.set_render_quality(Dev.RENDER_QUALITY_NAMES.find("LOW"))
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/nitro_wheelz_park.json")
    ProjectSettings.set_setting("nitro/park_mode","free")
    var race = Race.instantiate()
    root.add_child(race)
    current_scene = race
    race.set_physics_process(false)
    race.set_process(false)
    race.model.velocity = race.model.forward()*14.0
    Input.action_press("throttle",0.86)
    Input.action_press("steer_right",0.70)
    for tick in 600:
        if tick == 140:
            Input.action_press("handbrake",1)
        if tick == 170:
            Input.action_release("handbrake")
        if tick == 220:
            Input.action_release("steer_right")
        race._physics_process(1.0/120.0)
    Input.action_release("throttle")
    var expected := _hash_state(race.race_environment.winter.snow_map)
    race._toggle_pause()
    race._watch_park_replay()
    var studio = race.get_node_or_null("ReplayStudio")
    if studio == null:
        push_error("No Replay Studio for the Winter Park run")
        quit(1)
        return
    studio._save()
    var file: String = studio.saved_file
    studio._close()
    await process_frame
    var bytes := FileAccess.get_file_as_bytes(Store.DIR.path_join(file))
    var take = Store.read(file)
    if take == null or take.snow_events.is_empty():
        push_error("Expected winter contact stream in "+file)
        race.free()
        quit(1)
        return
    check(bytes.decode_u32(4) == 4 and take.dynamic_snow and take.snow_events.size()/Journal.TIMED_ROW >= 80,"Version 4 carries actual wheel passes")
    # A results overlay borrows the venue, then restores the original map
    # before returning control, even when the player closes while rewound.
    var borrowed := Stage.new()
    root.add_child(borrowed)
    borrowed.setup(take,race.track,race.race_environment)
    borrowed.display(0.25,true)
    borrowed.release_environment()
    check(_hash_state(race.race_environment.winter.snow_map) == expected,"Returning from borrowed replay restores race snow")
    borrowed.free()
    race.free()
    var stage := Stage.new()
    root.add_child(stage)
    current_scene = stage
    stage.setup(take)
    stage.director.mode = stage.director.CHASE
    stage.display(take.duration(),true)
    check(_hash_state(stage.environment.winter.snow_map) == expected,"V4 playback reproduces complete live map")
    stage.display(2.75,true)
    var first := _hash_state(stage.environment.winter.snow_map)
    var cloud: Dictionary = stage.effects.snow.contact_stats()
    var picture := await _capture(folder,"replay-2_75")
    stage.display(0.25,true)
    check(first != _hash_state(stage.environment.winter.snow_map),"Rewinding removes future deformation")
    await _capture(folder,"replay-0_25")
    stage.display(2.75,true)
    check(first == _hash_state(stage.environment.winter.snow_map),"Forward seek reconstructs identical snow bytes")
    check(stage.effects.snow.contact_stats() == cloud and cloud.active > 0,"Identical live layers on second seek")
    var revisited := await _capture(folder,"replay-2_75-return")
    check(picture == revisited,"Raw replay PNG is byte-identical after rewind")
    print("SNOW_REPLAY stamps=",take.snow_events.size()/Journal.TIMED_ROW," bytes=",bytes.size()," live_sha=",expected,
        " seek_sha=",first," FX=",cloud," png_sha=",picture)
    stage.director.begin_edit(stage.car_pose())
    var look_at: Vector3 = stage.car.position+Vector3(192,0,0)
    stage.camera.look_at_from_position(look_at+Vector3(2,3,4),look_at)
    stage.director.distance = stage.camera.position.distance_to(look_at)
    stage.director.apply_edit(stage.car_pose(),false)
    stage.refresh_snow_view()
    var chunk := Vector2i(floori(look_at.x/16),floori(look_at.z/16))
    var map_focus: Vector3i = stage.environment.winter.snow_map._last_focus
    check(Vector2i(map_focus.x,map_focus.z) == chunk,"World-fixed camera streams the observed tiles while the car is away")
    if DisplayServer.get_name() != "headless":
        check(stage.environment.winter.atlas._focus == chunk,"GPU page table follows the fixed camera")
    stage.director.mode = stage.director.CHASE
    if DisplayServer.get_name() == "headless":
        _exercise_checkpoints(stage,take)
    stage.free()
    # Store retains the original v3 static-pavement and timed rear plume path.
    take.dynamic_snow = false
    take.snow_events.clear()
    take.meta.conditions = {"revision":1,"season":"WINTER","surface":"COMPACTED_SNOW","weather":"SNOWFALL"}
    var legacy := Store.save(take)
    var old = Store.read(legacy)
    check(old != null and not old.dynamic_snow and FileAccess.get_file_as_bytes(Store.DIR.path_join(legacy)).decode_u32(4)==3, "v3 cold compatibility")
    if old != null:
        stage = Stage.new()
        root.add_child(stage)
        stage.setup(old)
        stage.display(2.75,true)
        check(stage.environment.winter.legacy_snow and stage.effects.snow.previous_slot == 27,"Legacy original pavement and powder path")
        stage.free()
    # Multiple venues and their material resources were retired synchronously.
    # Let deferred RenderingServer frees drain before shutting down the driver.
    await process_frame
    await process_frame
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        RenderingServer.force_sync()
    print("PASS: v4 dynamic wheel timeline, seeking, v3 legacy and borrowed venue" if failures == 0 else "FAIL: snow replay")
    quit(int(failures > 0))

## A repeated real wheel stream supplies a longer, predictable unit workload.
## This is a seek/cache stress fixture, separate from the captured Park drive.
func _exercise_checkpoints(stage: Stage, take) -> void:
    var original: PackedByteArray = take.snow_events.duplicate()
    var count := original.size()/Journal.TIMED_ROW
    var spacing := roundi(take.duration()*1000000)+1000
    for repeat in range(1,8):
        var lap := original.duplicate()
        for offset in range(0,lap.size(),Journal.TIMED_ROW):
            lap.encode_u32(offset,int(original.decode_u32(offset))+repeat*spacing)
        take.snow_events.append_array(lap)
    var seconds := spacing*8.0/1000000.0
    var last: int = (take.count()-1)*take.WIDTH
    var original_duration: float = take.duration()
    take.frames[last+take.T] = seconds
    take.visuals[(take.count()-1)*take.VISUAL_WIDTH+take.VT] = seconds
    stage.display(seconds,true)
    check(not stage.effects.snow_checkpoints.is_empty(),"Long timeline built a compressed seek checkpoint")
    var after_checkpoint := 0.82*seconds
    stage.display(after_checkpoint,true)
    var expected := _hash_state(stage.environment.winter.snow_map)
    stage.display(0.25,true)
    stage.display(after_checkpoint,true)
    check(_hash_state(stage.environment.winter.snow_map) == expected,"Checkpoint and forward rebuild byte-equal")
    print("SNOW_CHECKPOINT synthetic_laps=8 stamps=",count*8," checkpoints=",stage.effects.snow_checkpoints.size(),
        " cached_bytes=",stage.effects.checkpoint_bytes," seek_sha=",expected)
    take.snow_events = original
    take.frames[last+take.T] = original_duration
    take.visuals[(take.count()-1)*take.VISUAL_WIDTH+take.VT] = original_duration
