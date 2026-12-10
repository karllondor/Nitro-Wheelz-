extends SceneTree

const Store = preload("res://scripts/replay/replay_store.gd")
const Race = preload("res://scenes/race.tscn")
var failures := 0

func _initialize() -> void:
    _run.call_deferred()

func _check(condition: bool, message: String) -> void:
    if not condition:
        failures += 1
        push_error(message)

func _run() -> void:
    ProjectSettings.set_setting("nitro/selected_track",NitroParkLayout.TRACK_PATH)
    ProjectSettings.set_setting("nitro/park_mode","free")
    var race = Race.instantiate()
    root.add_child(race)
    _check(race.venue_ready and race.replay_recorder != null,"Park is ready and the solo recorder exists")
    race._toggle_pause()
    var button := race.pause_menu.find_child("REPLAY",true,false) as Button
    _check(button != null and button.disabled,"Replay is disabled before driving")
    race._toggle_pause()
    Input.action_press("throttle")
    for i in 210:
        await physics_frame
    Input.action_release("throttle")
    race._toggle_pause()
    button = race.pause_menu.find_child("REPLAY",true,false) as Button
    if not button or button.disabled:
        push_error("Driving did not enable REPLAY")
        quit(1)
        return
    var player: Transform3D = race.car_root.transform
    var elapsed: float = race.time_elapsed
    var score: int = race.scorer.total
    var live = race.replay_recorder.take
    var files := Store.saved()
    button.pressed.emit()
    var studio = race.get_node_or_null("ReplayStudio")
    if not studio:
        push_error("REPLAY did not open the Studio")
        quit(1)
        return
    var snapshot = studio.current_take
    _check(snapshot != live and snapshot.validate() and studio.stage.track == race.track,"Studio borrows the venue and reads an independent, valid take")
    _check(not DirAccess.dir_exists_absolute(Store.DIR) and Store.saved() == files,"Opening does not save a file")
    var end: float = snapshot.duration()
    while studio.state != studio.PAUSED:
        await process_frame
    studio.begin_scrub()
    studio.bar.slider.value = end * 0.35
    studio.bar.slider.value = end * 0.8
    _check(studio.seconds == 0.0,"Dragging previews time without rebuilding the scene")
    studio.finish_scrub(true)
    while studio.pending_seek >= 0.0:
        await process_frame
    var frame: Transform3D = studio.stage.camera.global_transform
    var stamp: float = studio.seconds
    studio.seek(0)
    studio.seek(stamp)
    _check(absf(stamp-end*0.8) < 0.0011 and studio.stage.camera.global_transform.is_equal_approx(frame),"Committed seek and backward seek reproduce the same frame")
    studio.cycle_car()
    studio.begin_edit()
    studio.toggle_frame_lock(true)
    _check(studio.stage.director.frame_locked and studio.stage.variant != live.meta.car,"Car Swap and Photo Pro still work")
    studio._finish_edit(false)
    studio._save()
    _check(Store.saved().size() == files.size()+1 and Store.read(Store.saved()[0]).frames == snapshot.frames,"Explicit save stores the snapshot")
    studio._close()
    await process_frame
    _check(race.paused and race.pause_layer.visible and race.car_root.transform == player and race.time_elapsed == elapsed
        and race.scorer.total == score and race.replay_recorder.take == live,"Returning restores existing pause, scores, car and clock")
    race._toggle_pause()
    for i in 30:
        await physics_frame
    _check(live.duration() > end and snapshot.duration() == end,"The same recording continues and the viewed snapshot stays fixed")
    race.queue_free()
    await process_frame
    await process_frame
    if failures == 0:
        print("PASS: Park Replay opens without saving, coalesces seeks, saves explicitly and resumes intact")
    quit(int(failures > 0))
