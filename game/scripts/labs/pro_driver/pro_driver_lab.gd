extends Node
## NITRO PRO DRIVER LAB (#157): the isolated LAB entry (Linux first).
## Select course, car and SAFE / PRO / CONTENT, START / STOP, RESET, and VIEW the saved replay in
## the real Replay Studio. It loads the REAL race scene with the normal start placement and
## attaches the shared driver through NitroProSession (inputs only). Any key / pad / touch /
## mouse press on the race takes the car back at once (manual takeover).
##
## Refuses to start outside an isolated LAB profile (tools/pro_driver/lab.sh creates one), so the
## owner's saves, records, stars, unlocks, garage and replay library are never touched. Not linked
## from any production menu.

const RACE = preload("res://scenes/race.tscn")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const FIX = preload("pro_fixtures.gd")
const STORE = preload("res://scripts/replay/replay_store.gd")
const STUDIO = preload("res://scripts/replay/replay_studio.gd")
const LAB_MARKER := "user://NITRO_PRO_DRIVER_LAB_PROFILE"
const LAB_REPLAY_ARCHIVE := "user://nitro_pro_driver/replays"
const COURSES := ["sweepers", "fuji", "cargo", "touge"]
const CAR_LIST := ["red", "white", "blue", "e30", "flame", "a86_kitsune", "a86_kaiju"]
const PROFILE_LIST := ["PRO", "SAFE", "CONTENT"]
const STRATEGIES := ["mpc", "feedback"]

var race: Node
var session: NitroProSession
var loaded_key := ""
var last_replay := ""
var busy := false
var panel: PanelContainer
var course_opt: OptionButton
var car_opt: OptionButton
var profile_opt: OptionButton
var strategy_opt: OptionButton
var seed_box: SpinBox
var start_btn: Button
var stop_btn: Button
var reset_btn: Button
var replay_btn: Button
var hide_btn: Button
var status: Label
var live: Label
var isolated := false

func _ready() -> void:
    name = "NitroProDriverLab"
    isolated = FileAccess.file_exists(LAB_MARKER)
    _build_ui()
    if not isolated:
        _say("REFUSED: not an isolated LAB profile.\nStart with tools/pro_driver/lab.sh (it creates a separate user-data profile).")
        start_btn.disabled = true
    else:
        _say("Isolated LAB profile: %s\nSelect course, car and profile, then START." % ProjectSettings.globalize_path("user://"))
    _refresh_buttons()

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 40
    add_child(layer)
    panel = PanelContainer.new()
    panel.position = Vector2(12, 12)
    panel.custom_minimum_size = Vector2(380, 0)
    layer.add_child(panel)
    var box := VBoxContainer.new()
    panel.add_child(box)
    var title := Label.new()
    title.text = "NITRO PRO DRIVER LAB (#157) - experimental, isolated"
    box.add_child(title)
    course_opt = _option(box, "Course", COURSES)
    car_opt = _option(box, "Car", CAR_LIST)
    profile_opt = _option(box, "Profile", PROFILE_LIST)
    strategy_opt = _option(box, "Strategy", STRATEGIES)
    var row := HBoxContainer.new()
    var sl := Label.new()
    sl.text = "Seed"
    sl.custom_minimum_size.x = 90
    row.add_child(sl)
    seed_box = SpinBox.new()
    seed_box.min_value = 0
    seed_box.max_value = 999
    seed_box.value = 1
    row.add_child(seed_box)
    box.add_child(row)
    var buttons := HBoxContainer.new()
    box.add_child(buttons)
    start_btn = _button(buttons, "START", _on_start)
    stop_btn = _button(buttons, "STOP", _on_stop)
    reset_btn = _button(buttons, "RESET", _on_reset)
    replay_btn = _button(buttons, "VIEW REPLAY", _on_replay)
    hide_btn = _button(box, "HIDE PANEL (H)", func() -> void: panel.visible = false)
    status = Label.new()
    status.autowrap_mode = TextServer.AUTOWRAP_WORD
    status.custom_minimum_size = Vector2(360, 0)
    box.add_child(status)
    live = Label.new()
    box.add_child(live)

func _option(box: VBoxContainer, label: String, items: Array) -> OptionButton:
    var row := HBoxContainer.new()
    var l := Label.new()
    l.text = label
    l.custom_minimum_size.x = 90
    row.add_child(l)
    var o := OptionButton.new()
    for it in items:
        o.add_item(str(it))
    row.add_child(o)
    box.add_child(row)
    return o

func _button(box: Container, text: String, cb: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE     # keyboard driving keys never press LAB buttons
    b.pressed.connect(cb)
    box.add_child(b)
    return b

func _say(text: String) -> void:
    status.text = text
    print("PD_LAB ", text.replace("\n", " | "))

func _refresh_buttons() -> void:
    var running := session != null and session.engaged
    start_btn.disabled = busy or running or not isolated
    stop_btn.disabled = not running
    reset_btn.disabled = busy or race == null
    replay_btn.disabled = busy or last_replay == "" or running

func selection() -> Dictionary:
    return {"course": COURSES[course_opt.selected], "car": CAR_LIST[car_opt.selected],
        "profile": PROFILE_LIST[profile_opt.selected], "strategy": STRATEGIES[strategy_opt.selected],
        "seed": int(seed_box.value)}

## Programmatic selection (used by the LAB smoke test).
func select(course: String, car: String, profile_id: String, strategy := "mpc", seed_v := 1) -> void:
    course_opt.select(COURSES.find(course))
    car_opt.select(CAR_LIST.find(car))
    profile_opt.select(PROFILE_LIST.find(profile_id))
    strategy_opt.select(STRATEGIES.find(strategy))
    seed_box.value = seed_v

func _on_start() -> void:
    if busy or not isolated:
        return
    busy = true
    _refresh_buttons()
    var sel := selection()
    var key := "%s|%s" % [sel.course, sel.car]
    if race == null or key != loaded_key or bool(race.finished):
        await _load(sel)
    if race == null or not race.venue_ready:
        _say("FAILED: race did not load")
        busy = false
        _refresh_buttons()
        return
    if session != null:
        session.detach()
        session = null
    session = NitroProSession.new()
    session.attach(race, sel.profile, sel.seed, sel.strategy)
    session.run_finished.connect(_on_finished)
    session.disengaged.connect(func(reason: String) -> void:
        _say("Driver disengaged: %s. The car is yours." % reason)
        _refresh_buttons())
    _say("DRIVING: %s / %s / %s (%s, seed %d). Any key or pad press takes over." % [sel.profile, sel.car, sel.course, sel.strategy, sel.seed])
    busy = false
    _refresh_buttons()

func _load(sel: Dictionary) -> void:
    if race != null:
        race.queue_free()
        race = null
        await get_tree().process_frame
    _say("Loading %s with %s ..." % [sel.course, sel.car])
    ProjectSettings.set_setting("nitro/selected_track", FIX.track_path(str(sel.course)))
    ProjectSettings.set_setting("nitro/car_variant", CARS.valid(str(sel.car)))
    ProjectSettings.set_setting("nitro/park_mode", "free")
    race = RACE.instantiate()
    add_child(race)
    move_child(race, 0)
    var guard := 0
    while not race.venue_ready and guard < 6000:
        await get_tree().process_frame
        guard += 1
    loaded_key = "%s|%s" % [sel.course, sel.car]

func _on_stop() -> void:
    if session != null:
        session.stop("stop")
    _refresh_buttons()

func _on_reset() -> void:
    if race == null:
        return
    if session != null and not session.done:
        session.reset_run()
    elif race.has_method("_reset_run"):
        race._reset_run()
    _say("Reset to the normal start. START drives a fresh run.")
    _refresh_buttons()

func _on_finished(result: Dictionary) -> void:
    var saved := _save_replay()
    if saved != "":
        last_replay = saved
    var verdict := "ACCEPTED (human visual review still REQUIRED)" if bool(result.get("accepted", false)) else "REJECTED: %s" % ", ".join(PackedStringArray(result.get("reject_reasons", [])))
    _say("Run %s: %s\nlaps %s  contacts %s  recoveries %s  drift %.0f %%\nreplay: %s" % [
        str(result.get("reason")), verdict, str(result.get("lap_times_s")), str(result.get("contacts")),
        str(result.get("recoveries")), 100.0 * float(result.get("drift_fraction", 0.0)),
        ("%s\nLAB replay archive: %s" % [ProjectSettings.globalize_path(STORE.DIR.path_join(saved)),
            ProjectSettings.globalize_path(LAB_REPLAY_ARCHIVE)]) if saved != "" else "(not saved: %s)" % STORE.last_error])
    _refresh_buttons()

## Saves the finished run with the production replay writer into the LAB profile's library (the
## library VIEW REPLAY reads) and keeps a copy of every LAB replay in LAB_REPLAY_ARCHIVE. The
## library holds the production maximum of 8; when it is full, the oldest LAB replay, already
## archived, gives up its library slot. Only the isolated LAB profile is ever touched.
func _save_replay() -> String:
    if session == null:
        return ""
    var saved := session.save_ghost()
    var library := STORE.saved()
    if saved == "" and library.size() >= STORE.CAPACITY:
        var oldest: String = library[library.size() - 1]  # saved() lists newest first
        if _archive_replay(oldest) and STORE.erase_saved(oldest) == OK:
            saved = session.save_ghost()
    if saved != "" and not _archive_replay(saved):
        push_warning("LAB replay %s is in the library but could not be archived" % saved)
    return saved

func _archive_replay(file: String) -> bool:
    DirAccess.make_dir_recursive_absolute(LAB_REPLAY_ARCHIVE)
    var target := LAB_REPLAY_ARCHIVE.path_join(file)
    if FileAccess.file_exists(target):
        return true
    return DirAccess.copy_absolute(ProjectSettings.globalize_path(STORE.DIR.path_join(file)),
        ProjectSettings.globalize_path(target)) == OK

func _on_replay() -> void:
    if last_replay == "" or race == null:
        return
    var take = STORE.read(last_replay.get_file())
    if take == null:
        _say("Replay could not be read: %s" % last_replay)
        return
    panel.visible = false
    STUDIO._watch_host(race, take)
    var studio = race.get_node_or_null("ReplayStudio")
    if studio != null:
        studio.returned.connect(func() -> void: panel.visible = true, CONNECT_ONE_SHOT)

func _process(_delta: float) -> void:
    if session != null and is_instance_valid(race) and session.phase in ["transfer", "arm", "run"] and session.engaged:
        live.text = "%s  %4.0f km/h  angle %5.1f  laps %d  contacts %d  recoveries %d" % [session.phase,
            race.model.speed_kmh(), race.model.drift_angle, (race.lap_splits as Array).size(), session.contacts.size(),
            session.ctrl.recoveries.size()]

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
        panel.visible = not panel.visible
