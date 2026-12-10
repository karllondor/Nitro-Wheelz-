extends SceneTree
## SPATIAL AUDIO 3.0 in Replay Studio (issue #135). Needs the take recording_test writes (same XDG profile):
##   XDG_DATA_HOME=P godot --headless --audio-driver Dummy --path game --fixed-fps 60 --script res://tests/replay/recording_test.gd
##   XDG_DATA_HOME=P godot --headless --audio-driver Dummy --path game --fixed-fps 60 --script res://tests/replay/spatial_replay_test.gd
## SPATIAL chosen: the replay car carries the six emitters, the director's camera is the listener (every mode,
## orthographic included), scrubbing stops and restarts them without duplicates, closing the studio frees them.
## Replay Studio has no Car Swap on this branch (nothing to swap).
const Store = preload("res://scripts/replay/replay_store.gd")
const Studio = preload("res://scenes/replay/studio.tscn")
const Director = preload("res://scripts/replay/replay_director.gd")
const Drive = preload("res://scripts/audio/drive_audio.gd")
const Spatial = preload("res://scripts/audio/spatial_audio.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", message)

func _frames(n: int) -> void:
    for i in n:
        await process_frame

## Audio runs on real time (the Dummy driver consumes in real time), the replay clock on fixed frames: wait in ms.
func _until(cond: Callable, ms: int) -> void:
    var t0 := Time.get_ticks_msec()
    while not cond.call() and Time.get_ticks_msec() - t0 < ms:
        await process_frame

func _wait_ms(ms: int) -> void:
    var t0 := Time.get_ticks_msec()
    while Time.get_ticks_msec() - t0 < ms:
        await process_frame

func _spatial_nodes(node: Node) -> int:
    var n := 0
    for c in node.find_children("*", "Node", true, false):
        if c.get_script() == Spatial:
            n += 1
    return n

func _run() -> void:
    if FileAccess.file_exists("res://tests/replay/fixture.nwr") and not FileAccess.file_exists(Store.DIR.path_join(Store.LAST)):
        DirAccess.make_dir_recursive_absolute(Store.DIR)
        var file := FileAccess.open(Store.DIR.path_join(Store.LAST), FileAccess.WRITE)
        file.store_buffer(FileAccess.get_file_as_bytes("res://tests/replay/fixture.nwr"))
        file.close()
    var take = Store.read(Store.LAST)
    if not take:
        printerr("FAIL: no take (run recording_test first in this profile): ", Store.last_error)
        quit(1)
        return
    Drive.preferred_output = Drive.Output.SPATIAL
    var studio = Studio.instantiate()
    studio.current_take = take
    root.add_child(studio)
    await _frames(30)
    var stage = studio.stage
    var audio: NitroDriveAudio = stage.audio
    check(audio.spatial == null or not audio.spatial.running, "paused first frame: no emitters running yet")
    studio.play()
    await _until(func(): return studio.state == studio.PLAYING and audio.output == Drive.Output.SPATIAL and audio._xf == audio.Xfade.NONE, 3000)
    var sp: Spatial = audio.spatial
    check(studio.state == studio.PLAYING and audio.output == Drive.Output.SPATIAL and sp != null and sp.running,
        "play: SPATIAL 3D on the replay car (%s)" % audio.output_label())
    if sp == null:
        quit(1)
        return
    check(sp.target == stage.car and sp.players.size() == 6 and sp.listener.is_current(), "emitters follow the replay car, listener current")
    check(sp.source.begins_with("CAR DATA"), "emitter positions from the car data (%s)" % sp.source)
    var voice = audio.synth
    var blocks := audio.perf.synth_blocks
    await _wait_ms(400)
    check(audio.perf.synth_blocks > blocks, "synthesis runs while playing")
    # Every director mode: the listener is the studio camera (top-down: above the view), no synth restart.
    for mode in [Director.DRONE, Director.TRACKSIDE, Director.ORBIT, Director.TOP, Director.CHASE, Director.CLOSE, Director.AUTO]:
        stage.director.mode = mode
        await _frames(12)
        var cam: Camera3D = stage.camera
        if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
            check(sp.listener_mode.begins_with("TOP-DOWN"), "%s: top-down listener" % Director.NAMES[mode])
        else:
            check(sp.listener.global_position.distance_to(cam.global_position) < 0.01,
                "%s: listener on the studio camera" % Director.NAMES[mode])
        check(audio.synth == voice and absf(sp.pitch - 1.0) < 1e-6, "%s: same synth, no pitch change" % Director.NAMES[mode])
        var at: Vector3 = sp.players[Spatial.Emitter.EXHAUST].global_position
        var want: Vector3 = stage.car.global_transform * sp.local[Spatial.Emitter.EXHAUST]
        check(at.distance_to(want) < 0.05, "%s: exhaust emitter on the car" % Director.NAMES[mode])
    # Scrubbing: each seek stops the engine (deactivate + reset), the emitters with it; no duplicates.
    studio.pause()
    await _until(func(): return studio.state == studio.PAUSED, 3000)
    for t in [0.0, 3.0, 1.5, take.duration() * 0.8, 0.5]:
        studio.seek(t)
        await _frames(3)
        var playing := 0
        for p in sp.players:
            playing += int(p.playing and not p.stream_paused)
        check(playing == 0 and not audio.is_active(), "seek %.1f s: engine and emitters stopped" % t)
    check(_spatial_nodes(studio) == 1, "one spatial node after scrubbing (found %d)" % _spatial_nodes(studio))
    studio.play()
    await _until(func(): return studio.state == studio.PLAYING and audio.output == Drive.Output.SPATIAL and sp.running, 3000)
    check(audio.output == Drive.Output.SPATIAL and sp.running and audio.spatial == sp, "play after scrubbing: the same emitters again")
    # LEGACY from the same studio session, then back.
    audio.set_output(Drive.Output.LEGACY)
    await _until(func(): return audio._xf == audio.Xfade.NONE, 3000)
    check(audio.output == Drive.Output.LEGACY and audio.synth_player.playing and not sp.running, "LEGACY in replay")
    audio.set_output(Drive.Output.SPATIAL)
    await _until(func(): return audio.output == Drive.Output.SPATIAL and audio._xf == audio.Xfade.NONE, 3000)
    check(audio.output == Drive.Output.SPATIAL and sp.running, "back to SPATIAL in replay")
    # Close: everything goes with the studio.
    var ref: WeakRef = weakref(sp)
    studio.queue_free()
    await _frames(4)
    check(ref.get_ref() == null, "closing the studio frees the emitters")
    Drive.preferred_output = Drive.Output.LEGACY
    if failures == 0:
        print("PASS: Replay Studio SPATIAL 3D - emitters on the replay car, studio camera as listener in 7 director modes, ",
            "scrubbing without leftovers, LEGACY <-> SPATIAL, freed on close")
    quit(1 if failures > 0 else 0)
