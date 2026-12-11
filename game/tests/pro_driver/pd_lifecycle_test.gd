extends SceneTree
## NITRO PRO DRIVER LAB (#157) contract tests on the REAL race scene (isolated LAB profile only):
##  1. no-input / driver-disabled regression: without the driver nothing moves the car, and
##     attaching the driver changes no physics value;
##  2. the driver moves the car only through the real input actions;
##  3. pause / resume: inputs released while paused, the run clock frozen, driving resumes;
##  4. manual takeover: any real key press disengages at once and releases every action;
##  5. STOP: the LAB stop releases every action, the car is the player's again;
##  6. reset: the race's own reset ends the measured run as invalid and keeps the isolation;
##  7. lifecycle: detach / free with the race leaves no node, held action or player file behind.

const RACE = preload("res://scenes/race.tscn")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const FIX = preload("res://scripts/labs/pro_driver/pro_fixtures.gd")
const TRIAL = preload("res://tests/pro_driver/pd_trial.gd")
const LAB_MARKER := "user://NITRO_PRO_DRIVER_LAB_PROFILE"

var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_main")

func _check(ok: bool, what: String) -> void:
    if ok:
        print("  ok  ", what)
    else:
        print("  BAD ", what)
        failures.append(what)

func _frames(n: int) -> void:
    for i in n:
        await physics_frame

func _user_files() -> PackedStringArray:
    var out := PackedStringArray()
    var stack: Array[String] = ["user://"]
    while not stack.is_empty():
        var d: String = stack.pop_back()
        for f in DirAccess.get_files_at(d):
            out.append(d.path_join(f))
        for sub in DirAccess.get_directories_at(d):
            if sub != "nitro_pro_driver" and sub != "logs" and sub != "shader_cache" and sub != "vulkan":
                stack.append(d.path_join(sub))
    out.sort()
    return out

func _load_race() -> Node:
    ProjectSettings.set_setting("nitro/selected_track", FIX.track_path("sweepers"))
    ProjectSettings.set_setting("nitro/car_variant", CARS.valid("red"))
    var race = RACE.instantiate()
    root.add_child(race)
    var guard := 0
    while not race.venue_ready and guard < 3000:
        await process_frame
        guard += 1
    return race

func _main() -> void:
    if not FileAccess.file_exists(LAB_MARKER):
        printerr("FAIL: refusing to run outside an isolated LAB profile")
        quit(2)
        return
    var files_before := _user_files()

    print("1. no-input / driver-disabled regression")
    var race = await _load_race()
    _check(race.venue_ready, "race scene loaded")
    var p0: Vector2 = race.model.position
    var fp0 := TRIAL.physics_fingerprint(race.model)
    await _frames(240)
    _check(race.model.position.distance_to(p0) < 0.01 and race.model.speed_mps() < 0.05,
        "no input for 2 s: the car stays at the normal start (moved %.4f m)" % race.model.position.distance_to(p0))
    _check(NitroProInput.read() == Vector4.ZERO, "no driving action is held")

    print("2. driving through the real input actions only")
    var s := NitroProSession.new()
    s.attach(race, "PRO", 1, "feedback")
    _check(TRIAL.physics_fingerprint(race.model) == fp0, "attaching the driver changes no physics value")
    _check(race.results_open, "results/records/stars path isolated")
    var saw_input := false
    for i in 360:
        await physics_frame
        if NitroProInput.read() != Vector4.ZERO:
            saw_input = true
    _check(saw_input, "the driver holds real input actions")
    _check(s.odometer > 5.0, "the car moved under the driver (%.1f m)" % s.odometer)
    _check(TRIAL.physics_fingerprint(race.model) == fp0, "physics unchanged after driving")

    print("3. pause / resume")
    race._toggle_pause()
    _check(race.paused, "race paused")
    var clock_p: float = s.clock
    var pos_p: Vector2 = race.model.position
    await _frames(120)
    _check(NitroProInput.read() == Vector4.ZERO, "every action released while paused")
    _check(is_equal_approx(s.clock, clock_p), "driver clock frozen while paused")
    _check(race.model.position.distance_to(pos_p) < 0.001, "car frozen while paused")
    _check(s.engaged, "driver still engaged (pause is not a takeover)")
    var pause_key := InputEventAction.new()
    pause_key.action = &"game_pause"
    pause_key.pressed = true
    Input.parse_input_event(pause_key)
    await _frames(2)
    _check(s.engaged, "the PAUSE key itself does not disengage the driver")
    if race.paused:
        race._toggle_pause()
    var rel := InputEventAction.new()
    rel.action = &"game_pause"
    rel.pressed = false
    Input.parse_input_event(rel)
    await _frames(240)
    _check(not race.paused and s.clock > clock_p + 1.5, "driving resumed after unpause (clock %.2f)" % s.clock)

    print("4. manual takeover")
    var key := InputEventKey.new()
    key.keycode = KEY_F10
    key.physical_keycode = KEY_F10
    key.pressed = true
    Input.parse_input_event(key)
    await _frames(1)
    _check(not s.engaged and s.stop_reason == "manual_takeover", "a real key press disengages at once (%s)" % s.stop_reason)
    _check(NitroProInput.read() == Vector4.ZERO, "every action released on takeover")
    var leaked := false
    for i in 240:
        await physics_frame
        if NitroProInput.read() != Vector4.ZERO:
            leaked = true
    _check(not leaked, "no input applied after takeover (2 s)")
    key.pressed = false
    Input.parse_input_event(key)
    s.detach()
    await _frames(2)
    _check(race.get_node_or_null("Nitro Pro Driver") == null, "detach removes the driver from the race")

    print("5. STOP")
    var s2 := NitroProSession.new()
    s2.attach(race, "SAFE", 2, "feedback")
    await _frames(240)
    s2.stop("stop")
    await _frames(1)
    _check(not s2.engaged and NitroProInput.read() == Vector4.ZERO, "STOP releases every action")
    s2.detach()
    await _frames(2)

    print("6. reset")
    var s3 := NitroProSession.new()
    s3.attach(race, "PRO", 3, "feedback")
    await _frames(240)
    race._reset_run()        # the race's own reset (pause-menu RESTART path)
    await _frames(2)
    _check(race.results_open, "isolation restored at once after a reset")
    _check(s3.done and str(s3.result.get("reason", "")) == "reset", "the measured run ended as 'reset'")
    _check(not bool(s3.result.get("accepted", true)), "a reset run is never an accepted run")
    _check(race.model.position.distance_to(p0) < 0.5, "car back at the normal start")
    _check(NitroProInput.read() == Vector4.ZERO, "every action released after the reset")
    s3.detach()
    var s4 := NitroProSession.new()
    s4.attach(race, "PRO", 4, "feedback")
    await _frames(120)
    s4.reset_run()
    await _frames(2)
    _check(s4.done and not bool(s4.result.get("accepted", true)), "LAB reset ends the run as invalid")
    _check(race.results_open, "LAB reset keeps the isolation")

    print("7. lifecycle")
    var s5 := NitroProSession.new()
    s5.attach(race, "CONTENT", 5, "feedback")
    await _frames(120)
    race.queue_free()        # leaving the race with the driver engaged
    await _frames(3)
    _check(NitroProInput.read() == Vector4.ZERO, "freeing the race with the driver engaged leaves no held action")
    var files_after := _user_files()
    var added: Array[String] = []
    for f in files_after:
        if not files_before.has(f):
            added.append(f)
    _check(added.is_empty(), "no player file written outside the LAB folder %s" % str(added))
    if failures.is_empty():
        print("PASS: pd_lifecycle_test")
        quit(0)
    else:
        print("FAIL: pd_lifecycle_test ", failures)
        quit(1)
