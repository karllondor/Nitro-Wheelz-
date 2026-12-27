extends SceneTree
## Finish screen (v0.1.16 redesign): ranking by points, best/delta logic,
## per-lap splits recorded by the race, and a clean non-overlapping layout.
const RESULTS = preload("res://scripts/ui/race_results.gd")
const ID: String = "qa_results_screen"

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    _clear()
    var prev: Array = [
        {"track_id":ID,"seconds":59.71,"score":7259,"stars":3,"date":"2026-11-19T10:40:00"},
        {"track_id":ID,"seconds":61.28,"score":7105,"stars":2,"date":"2026-11-19T10:41:00"},
        {"track_id":ID,"seconds":54.24,"score":2460,"stars":3,"date":"2026-11-19T10:42:00"}]
    var stamp: String = "2026-11-19T11:00:00"
    var mine: Dictionary = {"track_id":ID,"seconds":61.92,"score":7680,"stars":2,"date":stamp,
        "driver":"KARLL","car":"blue"}
    var laps: Array = [{"time":21.84,"score":2210},{"time":19.66,"score":2890},{"time":20.42,"score":2580}]
    var sm: Dictionary = RESULTS.summarize(ID,"QA",61.92,7680,2,prev,prev+[mine],stamp,{"laps":laps})
    if int(sm["rank"]) != 1 or not bool(sm["new_best"]) or int(sm["prior_best_score"]) != 7259:
        _fail("Best run by points must rank #1 and read NEW BEST: "+str(sm["rank"]))
        return
    if str((sm["this_run"] as Dictionary).get("driver","")) != "KARLL" \
            or str((sm["this_run"] as Dictionary).get("car","")) != "blue":
        _fail("Results must preserve the driver and exact car used for the run")
        return
    if int(sm["best_lap"]) != 1:
        _fail("Fastest lap must be lap 2")
        return
    var low: Dictionary = {"track_id":ID,"seconds":61.0,"score":1407,"stars":2,"date":stamp}
    sm = RESULTS.summarize(ID,"QA",61.0,1407,2,prev,prev+[low],stamp,{})
    if int(sm["rank"]) != 4 or bool(sm["new_best"]) or bool(sm["first_run"]):
        _fail("Lower score must rank by points (#4), not by time")
        return
    var many: Array = []
    for i in range(7):
        many.append({"track_id":ID,"seconds":60.0+i,"score":9000-i*100,"stars":2,"date":"2026-11-19T09:%02d:00" % i})
    sm = RESULTS.summarize(ID,"QA",70.0,100,1,many,many+[{"track_id":ID,"seconds":70.0,"score":100,"stars":1,"date":stamp}],stamp,{})
    if int(sm["rank"]) != 8 or (sm["top"] as Array).size() != 5:
        _fail("A run outside the top 5 must keep its real rank")
        return
    if RESULTS.points(1234567) != "1,234,567" or RESULTS.points(950) != "950":
        _fail("Point formatting")
        return
    # Race records per-lap splits that add up to the total.
    var race: Node3D = (load("res://scenes/race.tscn") as PackedScene).instantiate()
    root.add_child(race)
    await process_frame
    race.set_physics_process(false)
    var model = race.get("model")
    var scorer = race.get("scorer")
    var tangent := Vector2(0,-1)
    model.velocity = tangent*20.0
    for lap_i in range(3):
        race.set("time_elapsed",float(race.get("time_elapsed"))+20.0+lap_i)
        scorer.total += 1000*(lap_i+1)
        for station in [0.25,0.5,0.75,0.97,0.01]:
            race.call("_lap_logic",station,tangent,1.0/120.0)
    var splits: Array = race.get("lap_splits")
    if splits.size() != 3 or not bool(race.get("finished")):
        _fail("Race must record three lap splits and finish (%d)" % splits.size())
        return
    var sum_pts: int = 0
    for sp in splits:
        sum_pts += int(sp["score"])
        if float(sp["time"]) <= 0.0:
            _fail("Lap split time must be positive")
            return
    if sum_pts != int(scorer.total):
        _fail("Lap points must add up to the total (%d vs %d)" % [sum_pts,int(scorer.total)])
        return
    race.queue_free()
    await process_frame
    # Layout: sections and buttons on screen, no overlaps, portrait + landscape.
    var view: NitroRaceResults = RESULTS.new()
    root.add_child(view)
    for screen in [Vector2(720,1600),Vector2(1280,2276),Vector2(1280,720),Vector2(1080,1920),Vector2(1080,2400)]:
        var lay: Dictionary = view.layout(screen)
        var full := Rect2(Vector2.ZERO,screen)
        var keys: Array[String] = ["announcement","title","hero","laps","chips","top","restart","menu"]
        for key in keys:
            if not full.encloses(Rect2(lay[key])):
                _fail("Results section off-screen: %s at %s" % [key,str(screen)])
                return
        for i in range(keys.size()):
            for j in range(i+1,keys.size()):
                if Rect2(lay[keys[i]]).intersects(Rect2(lay[keys[j]])):
                    _fail("Results sections overlap: %s / %s at %s" % [keys[i],keys[j],str(screen)])
                    return
        if Rect2(lay["restart"]).size.y < screen.y*0.05:
            _fail("Buttons too small to tap at "+str(screen))
            return
    view.show_race(ID,"QA",61.92,7680,90.0,func(): pass,func(): pass,{"laps":laps,"best_chain":956})
    await process_frame
    if view.buttons.size() != 2 or view.buttons[0].text != "RESTART":
        _fail("Finish screen must offer RESTART and GARAGE / MENU with no playback callback")
        return
    view.queue_free()
    await process_frame
    if not await _action_contract(laps):
        return
    _clear()
    print("PASS: results ranking and lap splits, centered announcement above the board and car, independent restart/edit/menu/playback and event actions")
    print("NOT RUN: readability check on the owner's phone")
    quit(0)

func _action_contract(laps: Array) -> bool:
    var calls: Array[String] = []
    var retry := func(): calls.append("retry")
    var leave := func(): calls.append("menu")
    var watch := func(): calls.append("watch")
    var stats := {"laps": laps, "length_m": 860.0, "on_edit": func(): calls.append("edit")}
    NWTokens.simulated_insets = Vector4(12, 48, 18, 32)
    root.size = Vector2i(360, 800)
    await process_frame
    var view := RESULTS.new()
    root.add_child(view)
    view.show_race(ID, "QA", 61.92, 9120, 90.0, retry, leave, stats, watch)
    var saved := FileAccess.get_sha256(RESULTS.STORAGE)
    for size in [Vector2i(360, 800), Vector2i(390, 844), Vector2i(960, 540), Vector2i(1920, 1080)]:
        root.size = size
        await process_frame
        await process_frame
        var sections := view.layout(root.get_visible_rect().size)
        var banner: Rect2 = sections.title
        var car := view.get_node("Banner art/Car") as TextureRect
        var registry: GDScript = load("res://scripts/ui/v2/nw_data.gd")
        var opaque: Rect2 = registry.car_box(view.data.this_run.car)
        var silhouette := Rect2(car.global_position + opaque.position * car.size, opaque.size * car.size)
        var safe: Vector4 = NWTokens.layout(root).safe
        var usable := root.get_visible_rect().grow_individual(-safe.x, -safe.y, -safe.z, -safe.w)
        var announcement: Rect2 = sections.announcement
        if not banner.grow(0.01).encloses(silhouette) or not usable.encloses(announcement) \
                or not is_equal_approx(announcement.get_center().x, usable.get_center().x):
            _fail("Car or announcement escapes its bounds at " + str(size))
            return false
        for key in ["title", "hero", "chips", "laps", "top", "restart", "menu", "watch_replay"]:
            if announcement.end.y >= Rect2(sections[key]).position.y:
                _fail("Announcement must sit above %s at %s" % [key, size])
                return false
        var rects: Array[Rect2] = []
        for button in view.buttons:
            var rect := button.get_global_rect()
            if not usable.encloses(rect) or rects.any(func(used: Rect2): return used.intersects(rect)):
                _fail("Result action outside the safe area or overlapping another action at " + str(size))
                return false
            rects.append(rect)
    for caption in ["WATCH REPLAY", "RESTART", "EDIT TRACK", "GARAGE / MENU"]:
        for button in view.buttons:
            if button.text == caption:
                await _click(button)
    if calls != ["watch", "retry", "edit", "menu"] or FileAccess.get_sha256(RESULTS.STORAGE) != saved:
        _fail("The four actions must run independently and navigation must leave run records intact")
        return false
    view.queue_free()
    await process_frame
    var event := RESULTS.new()
    root.add_child(event)
    var event_count := RESULTS.track_runs(ID, "practice").size()
    event.show_event(ID, "QA EVENT", 61.92, 7680, retry, leave, stats, {"mode":"practice", "label":"PRACTICE"}, watch)
    if RESULTS.track_runs(ID, "practice").size() != event_count + 1 or not event.data.get("stored", false):
        _fail("A completed event must save its result before offering navigation or replay")
        return false
    var event_saved := FileAccess.get_sha256(RESULTS.STORAGE)
    await process_frame
    await _click(event.get_node("WATCH REPLAY"))
    await _click(event.get_node("DRIVE AGAIN"))
    await _click(event.get_node("EDIT ROAD"))
    if calls.slice(4) != ["watch", "retry", "edit"] or FileAccess.get_sha256(RESULTS.STORAGE) != event_saved:
        _fail("Event replay and navigation must run independently without saving the completed run twice")
        return false
    event.queue_free()
    await process_frame
    return true

func _click(button: Button) -> void:
    for down in [true, false]:
        var event := InputEventMouseButton.new()
        event.position = button.get_global_rect().get_center()
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = down
        root.push_input(event, true)
        await process_frame

func _clear() -> void:
    var keep: Array = []
    for run in RESULTS.read_runs():
        if str(run.get("track_id","")) != ID:
            keep.append(run)
    var f := FileAccess.open(RESULTS.STORAGE,FileAccess.WRITE)
    f.store_string(JSON.stringify(keep,"  "))
    f.close()

func _fail(msg: String) -> void:
    printerr("FAIL: "+msg)
    _clear()
    quit(1)
