extends SceneTree
## NITRO PRO DRIVER LAB (#157): smoke test of the LAB entry (isolated LAB profile only).
## Loads pro_driver_lab.tscn, selects Sweepers / red / SAFE, START drives a full run through the
## real race scene, the run is saved with the production replay writer (into a LAB library that
## was filled to the production limit first: the oldest LAB replay is archived and frees its slot),
## VIEW REPLAY opens that saved file in the real Replay Studio, RESET returns the car to the normal
## start, STOP hands the car back.

const LAB = preload("res://scenes/labs/pro_driver_lab.tscn")
const STORE = preload("res://scripts/replay/replay_store.gd")

var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_main")

func _check(ok: bool, what: String) -> void:
    print("  ok  " if ok else "  BAD ", what)
    if not ok:
        failures.append(what)

func _main() -> void:
    if not FileAccess.file_exists("user://NITRO_PRO_DRIVER_LAB_PROFILE"):
        printerr("FAIL: refusing to run outside an isolated LAB profile")
        quit(2)
        return
    # Fill the LAB profile's library to the production limit, so the run below must exercise the
    # LAB's full-library path (archive the oldest LAB replay, free its slot, save the new run).
    DirAccess.make_dir_recursive_absolute(STORE.DIR)
    var n := 0
    while STORE.saved().size() < STORE.CAPACITY:
        n += 1
        var file := "take-%d.nwr" % (1000000000000000 + n)
        FileAccess.open(STORE.DIR.path_join(file), FileAccess.WRITE).store_string("LAB placeholder")
    var oldest: String = STORE.saved()[STORE.CAPACITY - 1]
    var lab = LAB.instantiate()
    root.add_child(lab)
    await process_frame
    _check(lab.isolated and not lab.start_btn.disabled, "LAB entry opens in the isolated profile")
    lab.select("sweepers", "red", "SAFE", "mpc", 1)
    lab._on_start()
    var guard := 0
    while (lab.session == null or not lab.session.engaged) and guard < 6000:
        await process_frame
        guard += 1
    _check(lab.session != null and lab.session.engaged, "START attaches the driver to the real race")
    _check(not lab.stop_btn.disabled and lab.start_btn.disabled, "STOP enabled, START disabled while driving")
    var frames := 0
    while not lab.session.done and frames < 120 * 200:
        await physics_frame
        frames += 1
    _check(lab.session.done and str(lab.session.result.get("reason")) == "finished", "SAFE run finished (%s)" % str(lab.session.result.get("reason")))
    await process_frame
    var library := STORE.saved()
    _check(lab.last_replay != "" and library.size() == STORE.CAPACITY and library[0] == lab.last_replay,
        "the run was saved as a replay file in the LAB library although it was full")
    _check(not library.has(oldest) and FileAccess.file_exists(lab.LAB_REPLAY_ARCHIVE.path_join(oldest)),
        "the oldest LAB replay was archived before its library slot was freed")
    _check(FileAccess.file_exists(lab.LAB_REPLAY_ARCHIVE.path_join(lab.last_replay)), "the new run is archived too")
    var take = STORE.read(lab.last_replay.get_file())
    _check(take != null and take.meta.has("pro_driver") and bool(take.meta.pro_driver.autonomous), "saved replay reads back with autonomous-demonstration metadata")
    _check(not lab.replay_btn.disabled, "VIEW REPLAY enabled")
    lab._on_replay()
    await process_frame
    var studio = lab.race.get_node_or_null("ReplayStudio")
    _check(studio != null, "VIEW REPLAY opens the saved run in Replay Studio")
    if studio != null:
        var g := 0
        while studio.state != studio.PAUSED and g < 600:
            await process_frame
            g += 1
        _check(studio.stage != null, "Replay Studio staged the saved run")
        studio._close()
        await process_frame
    lab._on_reset()
    await process_frame
    _check(not lab.race.finished and lab.race.model.speed_mps() < 0.01, "RESET returns the car to the normal start")
    lab._on_start()
    var g2 := 0
    while (lab.session == null or not lab.session.engaged) and g2 < 600:
        await process_frame
        g2 += 1
    await create_timer(0.5).timeout
    lab._on_stop()
    await process_frame
    _check(not lab.session.engaged and NitroProInput.read() == Vector4.ZERO, "STOP hands the car back (no held action)")
    lab.queue_free()
    await process_frame
    if failures.is_empty():
        print("PASS: pd_lab_test")
        quit(0)
    else:
        print("FAIL: pd_lab_test ", failures)
        quit(1)
