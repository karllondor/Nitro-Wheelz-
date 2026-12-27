extends SceneTree
## Real race finish -> result storage -> fresh-process profile/leaderboard read.
## Run twice with the same isolated XDG_DATA_HOME; set PERSIST_CHECK=read on pass two.
const RACE = preload("res://scenes/race.tscn")
const RESULTS = preload("res://scripts/ui/race_results.gd")
const PROGRESS = preload("res://scripts/player/player_progress.gd")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")
const DRIVER = preload("res://scripts/player/driver_profile.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const NET = preload("res://scripts/net/net_session.gd")
const CLOSED_PATH = "user://nitro_track_qa_event_results_closed.json"
const ROUTE_PATH = "user://nitro_track_terrain_drive.json"
const EXPECTED_PATH = "user://qa_event_results_expected.json"
const BACKUP_PATH = "user://qa_event_results_history_backup.json"
const CLOSED_ID = "qa_event_results_closed"
const ROUTE_ID = "qa_event_results_route"
const LEGACY = {"track_id": CLOSED_ID, "seconds": 51.25, "score": 990001,
    "stars": 3, "date": "2026-11-01T12:00:00", "driver": "Legacy QA", "car": "red"}
var expected: Array = []

func _initialize() -> void:
    if OS.get_environment("XDG_DATA_HOME").is_empty():
        _done("Persistence regression requires a dedicated XDG_DATA_HOME; normal player history was not touched")
        return
    call_deferred("_run")

func _run() -> void:
    root.size = Vector2i(720, 1600)
    if OS.get_environment("PERSIST_CHECK") == "read":
        if not FileAccess.file_exists(EXPECTED_PATH):
            _done("Fresh-process check requires the completed write phase")
            return
        var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXPECTED_PATH))
        if not saved is Array or saved.size() != 9:
            _done("Write phase must preserve expectations for eight finishes and one completed retry")
            return
        expected = saved
        var read_error := _verify_history()
        if read_error.is_empty():
            read_error = await _profile_navigation_check()
        _done(read_error, "Fresh process restored every standard/Practice/Club/Pro result and opened scratch-track records from the player profile")
        return
    var error := await _write_checks()
    if error.is_empty():
        error = _verify_history()
    if error.is_empty():
        error = await _failure_checks()
    if error.is_empty():
        error = _verify_history()
    if error.is_empty() and not _write_json(EXPECTED_PATH, expected):
        error = "Could not preserve fresh-process expectations"
    _done(error, "Eight real open/closed finishes, retry without duplicates, final-chain banking, full metadata, mode isolation, storage failure and excluded sessions")

func _done(error: String, success: String = "") -> void:
    if not error.is_empty():
        printerr("FAIL: ", error)
        quit(1)
        return
    print("PASS: ", success)
    print("NOT RUN: Android process restart and owner phone acceptance")
    quit(0)

func _write_json(path: String, value: Variant) -> bool:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        return false
    var written := file.store_string(JSON.stringify(value, "  "))
    file.close()
    return written

func _write_checks() -> String:
    # The shell runner gives this test its own user directory. Start from an
    # old-format record to catch migration or cross-mode record corruption.
    for run in RESULTS.read_runs():
        if not run is Dictionary or str(run.get("track_id", "")) not in [CLOSED_ID, ROUTE_ID]:
            return "Persistence regression refuses to overwrite unrelated player history; use a dedicated XDG_DATA_HOME"
    if not _write_json(RESULTS.STORAGE, [LEGACY]):
        return "Could not seed an existing standard record"
    DRIVER.set_driver_name("Event QA")
    CARS.set_baseline_physics_forced(false)
    CARS.set_physics_mode(CARS.MODE_ARCADE_PLUS)
    var index := 0
    for mode in ["standard", "practice", "club", "pro"]:
        for route in [false, true]:
            index += 1
            var fixture := "res://tracks/event_workshop_29.json" if route else "res://tracks/fuji_speedway_short.json"
            var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fixture))
            raw.id = ROUTE_ID if route else CLOSED_ID
            raw.name = "QA EVENT ROUTE" if route else "QA EVENT CIRCUIT"
            raw.event_version = 0 if mode == "standard" else 1
            raw.world.event_mode = "practice" if mode == "standard" else mode
            var path: String = ROUTE_PATH if route else CLOSED_PATH
            if not _write_json(path, raw):
                return "Could not write the real race fixture for %s / %s" % [mode, route]
            CARS.select("blue" if route else "e30")
            ProjectSettings.set_setting("nitro/selected_track", path)
            var race = RACE.instantiate()
            root.add_child(race)
            race.set_physics_process(false)
            await process_frame
            if not race.track.track_valid or race.route_mode != route \
                    or race.track.track_id != raw.id or race.track.event_mode != ("" if mode == "standard" else mode):
                race.free()
                return "Fixture loader did not create the requested actual track/mode"
            # Results must work even when no playback was recorded.
            race.replay_recorder = null
            var error := await _finish_and_check(race, mode, index * 100)
            if error.is_empty() and mode == "pro" and not route:
                var before_retry := FileAccess.get_sha256(RESULTS.STORAGE)
                var board: NitroRaceResults = race.results_layer.get_child(0)
                var retry: Button = board.get_node("DRIVE AGAIN")
                retry.pressed.emit()
                await process_frame
                if race.finished or race.results_open or not race.lap_splits.is_empty() \
                        or FileAccess.get_sha256(RESULTS.STORAGE) != before_retry:
                    error = "Retry must reset the race without saving the previous event again"
                else:
                    error = await _finish_and_check(race, mode, 1700)
            race.free()
            await process_frame
            if not error.is_empty():
                return error
    return ""

func _finish_and_check(race, mode: String, seed: int) -> String:
    var before_count := RESULTS.read_runs().size()
    var tangent := Vector2(0, -1)
    race.race_started = true
    race.scorer.best_chain = 5000
    race.scorer.transitions = 7
    race.scorer.kerb_clips = 2
    race.scorer.chains_lost = 1
    race.judge.complete = 0 if mode in ["standard", "practice"] else 2
    race.judge.missed = 0 if mode in ["standard", "practice"] else 1
    race.judge.technical = 0.0 if mode in ["standard", "practice"] else 2120.0
    var wanted_score := 111
    for lap_index in range(race.laps_total):
        race.time_elapsed += 20.125 + lap_index
        var banked := 1000 * (lap_index + 1) + seed
        race.scorer.total += banked
        wanted_score += banked
        race.model.velocity = tangent * 20.0
        if lap_index == race.laps_total - 1:
            # A live final chain must enter the saved score and final split.
            race.scorer.chain_points = 37.0
            race.scorer.multiplier = 3.0
            race.scorer.in_chain = true
        if race.route_mode:
            race._lap_logic(race.track.finish_progress - 0.05, tangent, 1.0 / 120.0)
            race._lap_logic(race.track.finish_progress + 0.001, tangent, 1.0 / 120.0)
        else:
            for station in [0.25, 0.5, 0.75, 0.97, 0.01]:
                race._lap_logic(station, tangent, 1.0 / 120.0)
    if not race.finished or race.scorer.total != wanted_score \
            or race.lap_splits.size() != race.laps_total:
        return "Real finish did not bank the final chain or record every lap for " + mode
    var wanted := {"track_id": race.track.track_id, "track_name": race.track.display_name,
        "mode": mode, "seconds": snappedf(race.time_elapsed, 0.01), "score": wanted_score,
        "driver": "Event QA", "car": CARS.selected(), "route": race.route_mode,
        "lap_limit": race.laps_total, "laps": race.lap_splits.duplicate(true),
        "length_m": race.track.length_metres,
        "stats": {"best_chain": 5000, "transitions": 7, "kerb_clips": 2, "chains_lost": 1}}
    wanted.stars = RESULTS.star_count(wanted_score,
        wanted.length_m / (3.0 if race.route_mode else 1.0)) if mode == "standard" else 0
    if mode != "standard":
        wanted.event = {"mode": mode, "label": {"practice": "PRACTICE", "club": "CLUB EVENT", "pro": "PRO EVENT"}[mode],
            "filled": race.judge.complete, "missed": race.judge.missed,
            "technical": roundi(race.judge.technical),
            "planned": race.track.event_layout.zones.size() * race.laps_total}
    race._show_results()
    await process_frame
    if RESULTS.read_runs().size() != before_count + 1:
        return "Completed %s / route=%s must append exactly one persistent result" % [mode, race.route_mode]
    var board: NitroRaceResults = race.results_layer.get_child(0)
    if not board.data.get("stored", false):
        return "Completed race board did not confirm a successful save"
    var notice: String = RESULTS.save_status_text(board.data)
    if not notice.contains("SAVED ON THIS DEVICE") or notice.contains("NOT SAVED"):
        return "Successful finish footer must report the actual saved state: " + notice
    expected.append(wanted)
    var actual: Dictionary = RESULTS.read_runs().back()
    var error := _record_error(actual, wanted)
    if not error.is_empty():
        return error
    var digest := FileAccess.get_sha256(RESULTS.STORAGE)
    race._show_results()
    board.queue_redraw()
    root.size = Vector2i(1280, 720)
    await process_frame
    root.size = Vector2i(720, 1600)
    await process_frame
    if FileAccess.get_sha256(RESULTS.STORAGE) != digest:
        return "Repeated result presentation or resizing must not save the completed run twice"
    return ""

func _record_error(actual: Dictionary, wanted: Dictionary) -> String:
    for field in ["track_id", "track_name", "mode", "driver", "car", "route"]:
        if actual.get(field) != wanted[field]:
            return "Saved %s is wrong: %s / expected %s" % [field, actual.get(field), wanted[field]]
    for field in ["score", "stars", "lap_limit"]:
        if int(actual.get(field, -1)) != int(wanted[field]):
            return "Saved %s must retain the completed run value" % field
    for field in ["seconds", "length_m"]:
        if not is_equal_approx(float(actual.get(field, -1)), float(wanted[field])):
            return "Saved %s must retain the completed run value" % field
    var actual_laps: Array = actual.get("laps", [])
    if str(actual.get("date", "")).is_empty() or actual_laps.size() != wanted.laps.size():
        return "Saved run must retain its timestamp and complete ordered lap splits"
    var split_points := 0
    var split_seconds := 0.0
    for index in range(actual_laps.size()):
        var lap: Dictionary = actual_laps[index]
        var wanted_lap: Dictionary = wanted.laps[index]
        if int(lap.get("score", -1)) != int(wanted_lap.score) \
                or not is_equal_approx(float(lap.get("time", -1)), float(wanted_lap.time)):
            return "Saved lap order, score or time differs from the completed race"
        split_points += int(lap.score)
        split_seconds += float(lap.time)
    if split_points != int(wanted.score) or absf(split_seconds - float(wanted.seconds)) > 0.006:
        return "Saved lap totals must agree with the banked final score and rounded run time"
    var stats: Dictionary = actual.get("stats", {})
    for field in wanted.stats:
        if int(stats.get(field, -1)) != int(wanted.stats[field]):
            return "Saved run lost the result statistic " + str(field)
    if stats.has("on_edit"):
        return "Result callbacks must never be serialized into history"
    if wanted.has("event"):
        var event: Dictionary = actual.get("event", {})
        for field in ["mode", "label"]:
            if event.get(field) != wanted.event[field]:
                return "Saved event lost its " + field
        for field in ["filled", "missed", "technical", "planned"]:
            if int(event.get(field, -1)) != int(wanted.event[field]):
                return "Saved event lost its sector or technical statistic " + field
    return ""

func _verify_history() -> String:
    var runs: Array = RESULTS.read_runs()
    var legacy_json: Dictionary = JSON.parse_string(JSON.stringify(LEGACY))
    if runs.size() != expected.size() + 1 or runs.front() != legacy_json:
        return "New finishes must preserve the exact pre-existing legacy record"
    var groups := {}
    for wanted in expected:
        var matches: Array = runs.filter(func(run):
            return run.get("track_id") == wanted.track_id \
                and RESULTS.normalize_mode(str(run.get("mode", ""))) == wanted.mode \
                and int(run.get("score", -1)) == int(wanted.score))
        if matches.size() != 1:
            return "Persisted completed run is missing or duplicated: " + str(wanted)
        var error := _record_error(matches[0], wanted)
        if not error.is_empty():
            return error
        var key: String = wanted.track_id + ":" + wanted.mode
        if not groups.has(key):
            groups[key] = {"id": wanted.track_id, "mode": wanted.mode, "runs": 0, "points": 0}
        groups[key].runs += 1
        groups[key].points = maxi(groups[key].points, wanted.score)
    groups[CLOSED_ID + ":standard"].runs += 1
    groups[CLOSED_ID + ":standard"].points = LEGACY.score
    var rows: Array = PROGRESS.rows(DATA.known_tracks(true))
    if rows.size() != 8:
        return "Profile must show standard/Practice/Club/Pro history separately for both track types"
    var keys := {}
    for row in rows:
        var key: String = str(row.id) + ":" + str(row.get("mode", ""))
        if not groups.has(key) or keys.has(str(row.get("group_key", ""))):
            return "Profile merged distinct modes or duplicated a record group"
        keys[str(row.get("group_key", ""))] = true
        var group: Dictionary = groups[key]
        if int(row.runs) != int(group.runs) or int(row.best_points) != int(group.points):
            return "Profile best points and run count must belong only to the selected mode"
        if row.id == ROUTE_ID and (str(row.path) != "" or str(row.name) != "QA EVENT ROUTE" or row.get("trashed", false)):
            return "Unlisted scratch-route history needs its original name without a wrong drive path or trash label"
        if row.id == CLOSED_ID and str(row.path) != (CLOSED_PATH if row.mode == "pro" else ""):
            return "Named track history must offer DRIVE only for the scoring mode currently saved in that file"
        if row.mode != "standard" and int(row.best_stars) != 0:
            return "Saving events must not grant standard-race stars"
        var best: Dictionary = DATA.best(str(row.id), str(row.mode))
        var leaderboard: Array = DATA.leaderboard(str(row.id), 10, str(row.mode))
        if int(best.runs) != int(group.runs) or int(best.points) != int(group.points) \
                or leaderboard.size() != int(group.runs) or int(leaderboard[0].points) != int(group.points):
            return "Leaderboard and best-record adapters must keep event modes isolated"
    if DATA.best(CLOSED_ID).points != LEGACY.score or RESULTS.sorted_by_score(CLOSED_ID)[0] != legacy_json:
        return "Default leaderboard APIs must preserve legacy standard-race records"
    return ""

func _profile_navigation_check() -> String:
    var digest := FileAccess.get_sha256(RESULTS.STORAGE)
    var boot: Control = (load("res://scenes/boot.tscn") as PackedScene).instantiate()
    boot.set("navigate_enabled", false)
    root.add_child(boot)
    await process_frame
    var error := await _profile_navigation_steps(boot)
    boot.queue_free()
    await process_frame
    if error.is_empty() and FileAccess.get_sha256(RESULTS.STORAGE) != digest:
        error = "Opening profile history or its records must never resave a completed run"
    return error

func _profile_navigation_steps(boot: Control) -> String:
    boot.call("show_page", "profile")
    await process_frame
    var driven := boot.find_child("Driven " + ROUTE_ID + " pro", true, false) as Button
    var records := boot.find_child("Records " + ROUTE_ID + " pro", true, false) as Button
    if driven == null or not driven.disabled or not driven.text.contains("QA EVENT ROUTE") \
            or not driven.text.contains("TRACK FILE UNAVAILABLE") or records == null or records.disabled:
        return "Fresh profile must display scratch event history with an available RECORDS action"
    records.pressed.emit()
    await process_frame
    if boot.get("page_name") != "records" or boot.get("records_track") != ROUTE_ID \
            or boot.get("records_mode") != "pro" or boot.find_child("Records drive", true, false) != null:
        return "Scratch RECORDS must open the correct mode without offering an unavailable track"
    var points: String = RESULTS.points(int(DATA.best(ROUTE_ID, "pro").points))
    if not _record_table_text(boot).contains(points):
        return "Scratch event leaderboard did not display its persisted points"
    var normal := boot.find_child("Records tab " + CLOSED_ID, true, false) as Button
    if normal == null:
        return "Legacy standard record group is missing from the records tabs"
    normal.pressed.emit()
    await process_frame
    if boot.get("records_mode") != "standard" or not _record_table_text(boot).contains("990,001"):
        return "Selecting standard records must show the unchanged legacy best"
    var pro := boot.find_child("Records tab " + CLOSED_ID + " pro", true, false) as Button
    if pro == null:
        return "Saved Pro circuit is missing from the records tabs"
    pro.pressed.emit()
    await process_frame
    var drive := boot.find_child("Records drive", true, false) as Button
    if boot.get("records_mode") != "pro" or drive == null or drive.disabled:
        return "The current saved Pro circuit must still offer DRIVE from its records"
    drive.pressed.emit()
    await process_frame
    if boot.get("page_name") != "setup" or ProjectSettings.get_setting("nitro/selected_track", "") != CLOSED_PATH:
        return "A known mode's records must select the correct saved track for the next race"
    return ""

func _record_table_text(boot: Control) -> String:
    var table := boot.find_child("Records table", true, false)
    if table == null:
        return ""
    var text := ""
    for label in table.find_children("*", "Label", true, false):
        text += str(label.text) + "\n"
    return text

func _failure_checks() -> String:
    var original := FileAccess.get_file_as_string(RESULTS.STORAGE)
    if DirAccess.rename_absolute(RESULTS.STORAGE, BACKUP_PATH) != OK:
        return "Could not protect the saved history for the directory-collision check"
    if DirAccess.make_dir_absolute(RESULTS.STORAGE) != OK:
        DirAccess.rename_absolute(BACKUP_PATH, RESULTS.STORAGE)
        return "Could not create a physical storage failure"
    var error := await _unsaved_board("storage")
    DirAccess.remove_absolute(RESULTS.STORAGE)
    if DirAccess.rename_absolute(BACKUP_PATH, RESULTS.STORAGE) != OK:
        return "Could not restore saved history after the directory-collision check"
    if not error.is_empty():
        return error
    var corrupt := "{\"unfinished_history\":"
    var file := FileAccess.open(RESULTS.STORAGE, FileAccess.WRITE)
    file.store_string(corrupt)
    file.close()
    error = await _unsaved_board("storage")
    var corrupt_preserved := FileAccess.get_file_as_string(RESULTS.STORAGE) == corrupt
    file = FileAccess.open(RESULTS.STORAGE, FileAccess.WRITE)
    file.store_string(original)
    file.close()
    if not error.is_empty():
        return error
    if not corrupt_preserved:
        return "A failed append must not erase or replace existing corrupt history"
    CARS.set_physics_mode(CARS.MODE_REAL_POWER)
    error = await _unsaved_board("diagnostic")
    if not error.is_empty():
        CARS.set_physics_mode(CARS.MODE_ARCADE_PLUS)
        return error
    var session := NET.new()
    session.in_race = true
    NET.current = session
    # Both restrictions apply: the multiplayer explanation has precedence.
    error = await _unsaved_board("multiplayer")
    NET.current = null
    session.free()
    CARS.set_physics_mode(CARS.MODE_ARCADE_PLUS)
    if not error.is_empty():
        return error
    if FileAccess.get_file_as_string(RESULTS.STORAGE) != original:
        return "Failed storage and excluded sessions must leave existing records unchanged"
    return ""

func _unsaved_board(reason: String) -> String:
    var board := RESULTS.new()
    root.add_child(board)
    board.show_event("qa_event_results_failure", "QA SAVE FAILURE", 60.0, 1000,
        func(): pass, func(): pass, {"length_m": 300.0, "lap_limit": 3},
        {"mode": "pro", "label": "PRO", "filled": 0, "missed": 0, "technical": 0, "planned": 0})
    await process_frame
    var stored: bool = board.data.get("stored", true)
    var notice: String = RESULTS.save_status_text(board.data).to_upper()
    board.free()
    if stored or notice == "EVENT RESULTS  •  SAVED ON THIS DEVICE ONLY":
        return "Unsuccessful " + reason + " save must never claim the result was saved"
    if reason == "storage" and not (notice.contains("NOT SAVED") or notice.contains("COULD NOT BE SAVED")):
        return "Storage failure must be visible on the event result screen: " + notice
    if reason != "storage" and not notice.contains(reason.to_upper()):
        return "Excluded event must explain its actual " + reason + " restriction: " + notice
    return ""
