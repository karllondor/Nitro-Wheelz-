extends SceneTree
## #161 Phase D (REF LAB 1.6) - PRO driver checks.
##   1. S4 input-only scan: the Phase D driver code writes no car / race / judge / score / replay state; its only
##      Input calls are action_press / action_release on the game's five driving actions. The #157 session it
##      extends writes only its two isolation fields on the race (results_open, replay_recorder).
##   2. the plan file format: a frozen plan survives its JSON round trip unchanged (practice drives the JSON form,
##      so the saved file is the plan that was driven)
##   3. the real nti_ref_race scene on Ferropolis with the frozen KITSUNE plan: the driver presses the actions, the
##      car moves under them, and two fresh loads give the same trace (S5 in small)
## Run: godot --headless --fixed-fps 120 --audio-driver Dummy --path game --script res://tests/track_intel/nti_driver_test.gd

const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const PLAN = preload("res://scripts/track_intel/driver/nti_ref_plan.gd")
const REF_SESSION = preload("res://scripts/track_intel/driver/nti_ref_pro_session.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const DRIVER_DIR := "res://scripts/track_intel/driver"
const PRO_SESSION := "res://scripts/labs/pro_driver/pro_session.gd"
const PLAN_FILE := "../docs/dev/track_intel/driver/plans/plan_REF-01_a86_kitsune_stock.json"
const ACTIONS := ["steer_left", "steer_right", "throttle", "brake", "handbrake"]
# fields that hold the car's state, the race's state, the judge's verdict, the score or the replay
const STATE_FIELDS := ["position", "global_position", "velocity", "linear_velocity", "angular_velocity", "heading",
    "rotation", "transform", "drift_angle", "yaw_rate", "speed", "wall_collision_count", "finished", "race_started",
    "contacts", "score", "total", "zone_state", "s", "d", "lap", "results_open", "replay_recorder", "smoke"]
# the only Input calls allowed: press / release an action, or read one back
const INPUT_OK := ["action_press", "action_release", "get_action_strength", "is_action_pressed", "get_axis"]
const TICKS := 720               # 6 s at 120 Hz

var checks := 0
var failed := 0

func check(ok: bool, msg: String) -> void:
    checks += 1
    if ok:
        print("  ok ", msg)
    else:
        failed += 1
        print("CHECK FAILED: ", msg)

func _initialize() -> void:
    _run.call_deferred()

static func _strip_comments(src: String) -> String:
    var out := PackedStringArray()
    for line in src.split("\n"):
        var i := line.find("#")
        out.append(line if i < 0 else line.substr(0, i))
    return "\n".join(out)

## Every "<something>.<field> =" / "+=" / "-=" in the source (a write to another object's field).
static func _field_writes(src: String) -> Array:
    var re := RegEx.new()
    re.compile("\\.\\s*([A-Za-z_][A-Za-z0-9_]*)\\s*(\\+|-|\\*|/)?=(?!=)")
    var out := []
    for m in re.search_all(_strip_comments(src)):
        out.append(m.get_string(1))
    return out

## Amendment 1d: the names a file binds to a fresh, offline NitroDriveModel (var m := NitroDriveModel.new()). Such a
## copy is never the race's car: it is built, stepped and dropped inside one function (vehicle identification, as in
## the #157 planner's identify_drift). Writes to it are listed separately and allowed; everything else stays S4.
static func _offline_models(src: String) -> Array:
    var re := RegEx.new()
    re.compile("var\\s+([A-Za-z_][A-Za-z0-9_]*)\\s*:?=\\s*NitroDriveModel\\.new\\(\\)")
    var out := []
    for m in re.search_all(_strip_comments(src)):
        out.append(m.get_string(1))
    return out

## Like _field_writes, as [receiver, field] pairs (receiver = the identifier right before the dot, "" if none).
static func _receiver_writes(src: String) -> Array:
    var re := RegEx.new()
    re.compile("([A-Za-z_][A-Za-z0-9_]*)?\\.\\s*([A-Za-z_][A-Za-z0-9_]*)\\s*(\\+|-|\\*|/)?=(?!=)")
    var out := []
    for m in re.search_all(_strip_comments(src)):
        out.append([m.get_string(1), m.get_string(2)])
    return out

func _scan_checks() -> void:
    # the scanner itself: it sees a write, and not a comparison or a commented line
    check(_field_writes("race.model.position = p\nm.speed += 1\nif a.heading == 0: pass\n# x.velocity = v") == ["position", "speed"],
        "the field-write scanner sees writes only (self-test)")
    var files := []
    for f in DirAccess.get_files_at(DRIVER_DIR):
        if f.ends_with(".gd"):
            files.append(DRIVER_DIR.path_join(f))
    check(files.size() >= 5, "driver sources found (%d)" % files.size())
    var bad := []
    var input_bad := []
    var call_re := RegEx.new()
    call_re.compile("Input\\.([a-z_]+)\\(\\s*(&?\"([a-z_]+)\")?")
    var offline := []
    for path in files:
        var src := FileAccess.get_file_as_string(path)
        var local_models: Array = _offline_models(src)
        for w in _receiver_writes(src):
            if str(w[1]) in STATE_FIELDS:
                if str(w[0]) in local_models and not src.contains("add_child(%s" % w[0]):
                    offline.append("%s: %s.%s =" % [path.get_file(), w[0], w[1]])
                else:
                    bad.append("%s: .%s =" % [path.get_file(), w[1]])
        for m in call_re.search_all(_strip_comments(src)):
            var fn := m.get_string(1)
            if fn not in INPUT_OK:
                input_bad.append("%s: Input.%s" % [path.get_file(), fn])
            elif m.get_string(3) != "" and m.get_string(3) not in ACTIONS:
                input_bad.append("%s: %s" % [path.get_file(), m.get_string(3)])
    check(bad.is_empty(), "S4: the Phase D driver code writes no car / race / judge / score / replay field %s" % [bad])
    # amendment 1d: the in-drift identification steps its own offline model copies (never the race car, never in
    # the scene, never reachable from the race); listed so a reviewer sees them
    print("  S4 note: writes to offline NitroDriveModel copies (vehicle identification): %s" % [offline])
    var dacc := FileAccess.get_file_as_string(DRIVER_DIR.path_join("nti_drift_accel.gd"))
    check(not dacc.contains("race") and not dacc.contains("get_tree") and not dacc.contains("Input."),
        "S4: the vehicle identification touches no race, scene tree or input (offline model copies only)")
    check(input_bad.is_empty(), "S4: its Input calls only press / release (or read) the driving actions %s" % [input_bad])
    var base := FileAccess.get_file_as_string(PRO_SESSION)
    var race_re := RegEx.new()
    race_re.compile("race\\.([A-Za-z_]+)\\s*=(?!=)")
    var race_writes := {}
    for m in race_re.search_all(_strip_comments(base)):
        race_writes[m.get_string(1)] = true
    check(race_writes.keys().all(func(k): return k in ["results_open", "replay_recorder"]),
        "S4: the #157 session it extends writes only its isolation fields on the race %s" % [race_writes.keys()])
    var inp := FileAccess.get_file_as_string("res://scripts/labs/pro_driver/pro_input.gd")
    var inp_bad := []
    for m in call_re.search_all(_strip_comments(inp)):
        var act := m.get_string(3)
        # it also releases action_secondary (the in-race nitro / secondary button) so a player's press never leaks in
        if m.get_string(1) not in INPUT_OK or (act != "" and act not in ACTIONS and not (m.get_string(1) == "action_release" and act == "action_secondary")):
            inp_bad.append(m.get_string(1) + " " + m.get_string(3))
    check(inp_bad.is_empty() and inp.contains("action_press"), "S4: the #157 input path only presses / releases (or reads) the driving actions %s" % [inp_bad])

func _plan_text() -> String:
    return FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join(PLAN_FILE))

func _plan_checks() -> void:
    var text := _plan_text()
    var plan: Dictionary = PLAN.from_json(text)
    check(not plan.is_empty(), "frozen KITSUNE plan loads (%d bytes)" % text.length())
    if plan.is_empty():
        return
    var again: String = PLAN.to_json(plan)
    check(PLAN.to_json(PLAN.from_json(again)) == again, "plan JSON round trip is exact (the saved file = the plan driven)")
    check(str(plan.get("car")) == "a86_kitsune" and str(plan.get("profile")) == "PRO", "plan is the KITSUNE PRO plan")
    check((plan["offsets"] as PackedFloat32Array).size() == (plan["speed_scale"] as PackedFloat32Array).size(),
        "offsets and speed scale have one value per station")

func _track(ref: String) -> Dictionary:
    for t in HUB.TRACKS:
        if str(t["ref"]) == ref:
            return t
    return {}

func _drive(plan: Dictionary) -> Dictionary:
    var track := _track("REF-01")
    ProjectSettings.set_setting("nitro/selected_track", track["path"])
    ProjectSettings.set_setting("nitro/car_variant", "a86_kitsune")
    ProjectSettings.set_setting("nitro/ref_lab/recorder", false)
    ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
    change_scene_to_file(RACE_SCENE)
    await scene_changed
    var race = current_scene
    var session = race.get_node("NTI reference session")
    var t0 := Time.get_ticks_msec()
    while not session.built and Time.get_ticks_msec() - t0 < 60000:
        await process_frame
    var sess = REF_SESSION.new()
    sess.attach_reference(race, "PRO", 1, "mpc", race.track.layout, plan, {"clearance_m": 0.35, "line_pull": 0.05})
    var m = race.model
    var start: Vector2 = m.position
    var pressed := {}
    var trace := []
    var tick := 0
    while tick < TICKS:
        await physics_frame
        if not race.is_physics_processing():
            continue
        tick += 1
        for a in ACTIONS:
            if Input.get_action_strength(a) > 0.0:
                pressed[a] = true
        if tick % 12 == 0:
            trace.append([snappedf(m.position.x, 0.001), snappedf(m.position.y, 0.001), snappedf(m.drift_angle, 0.01)])
    var out := {"moved": m.position.distance_to(start), "pressed": pressed.keys(), "hash": JSON.stringify(trace).sha256_text(),
        "walls": int(race.wall_collision_count), "results_open": bool(race.results_open)}
    sess.detach()
    return out

func _scene_checks() -> void:
    var plan: Dictionary = PLAN.from_json(_plan_text())
    if plan.is_empty():
        check(false, "scene checks need the frozen plan")
        return
    var a: Dictionary = await _drive(plan)
    check(float(a["moved"]) > 40.0, "the car drives under the pressed actions (%.0f m in 6 s)" % float(a["moved"]))
    check("throttle" in a["pressed"] and ("steer_left" in a["pressed"] or "steer_right" in a["pressed"]),
        "throttle and steering actions pressed %s" % [a["pressed"]])
    check(int(a["walls"]) == 0, "no wall contact in the first 6 s")
    check(bool(a["results_open"]), "isolation: the race's results / record path is closed for the AI run")
    var b: Dictionary = await _drive(PLAN.from_json(_plan_text()))
    check(a["hash"] == b["hash"], "two fresh loads give the same trace (%s / %s)" % [str(a["hash"]).substr(0, 12), str(b["hash"]).substr(0, 12)])

func _run() -> void:
    print("NTI driver test (#161 Phase D)")
    _scan_checks()
    _plan_checks()
    await _scene_checks()
    print("NTI checks: %d, failed: %d" % [checks, failed])
    print("PASS: nti_driver_test" if failed == 0 else "FAIL: nti_driver_test")
    quit(0 if failed == 0 else 1)
