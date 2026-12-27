extends SceneTree
const Journal = preload("res://addons/black_box/journal.gd")
const Reports = preload("res://addons/black_box/reports.gd")
const Center = preload("res://scripts/diagnostics/diagnostics_center.gd")
const Collector = preload("res://addons/black_box/engine_log.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const PRIVATE := "player@example.invalid /home/PRIVATE_PERSON/docs 192.0.2.1 Bearer fAkE_T0kEn_130"
var failures := 0
var box

func _initialize() -> void:
    call_deferred("_run")

func check(value: bool, name_test: String) -> void:
    if not value:
        failures += 1
        print("FAIL: ",name_test)

func _run() -> void:
    if not FileAccess.file_exists("user://black-box-test-profile"):
        quit(2)
        return
    box = root.get_node("BlackBox")
    var args := OS.get_cmdline_user_args()
    for policy in ["enable", "disable", "off"]:
        if "--policy=" + policy in args:
            await _launch_policy(policy)
            return
    if "--short-write" in OS.get_cmdline_user_args():
        var path := "user://short-write.bin"
        var prefix := "verified prefix".to_utf8_buffer()
        var writer := Journal.new()
        check(writer._append_bytes(path, prefix) == OK, "regular file writable below cap")
        check(writer._append_bytes(path, "a".repeat(65536).to_utf8_buffer()) != OK, "OS short write propagated")
        check(FileAccess.get_file_as_bytes(path) == prefix, "short write restored prior bytes")
        if failures == 0:
            print("PASS: operating-system file-size limit and rollback")
        quit(int(failures > 0))
        return
    if "--check-previous" in OS.get_cmdline_user_args():
        _check_previous()
        return
    if "--wait-for-kill" in OS.get_cmdline_user_args():
        box._sample()
        box.journal.flush()
        print("READY_FOR_KILL ",box.journal.session)
        return
    await _scene("race")
    var race = current_scene
    race._toggle_pause()
    var button: Button = race.pause_menu.find_child("REPORT BUG",true,false)
    check(button != null and button.text == "REPORT BUG","pause action")
    push_error("Synthetic shader compilation " + PRIVATE)
    push_warning("Synthetic texture " + PRIVATE)
    print("test stdout " + PRIVATE)
    box.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
    box.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
    button.pressed.emit()
    var panel = box.panel
    check(panel != null and paused and race.paused, "review from paused race")
    var name_saved: String = panel.selected_report
    check(Reports.verify(Reports.path(name_saved)),"verified incident")
    var data := _payload(name_saved)
    check("player marked incident" in data and "shader compilation" in data and "background" in data,"mark, logger and lifecycle")
    check(not "screenshot.png" in data, "default screenshot exclusion")
    var manifest := Reports.read_manifest(name_saved)
    check(manifest.session == box.journal.session, "snapshot source")
    check(manifest.termination_at_capture == "active", "marked live session")
    check("metrics.process_rss_bytes" in manifest.missing_fields, "unavailable counters declared")
    var original := FileAccess.get_file_as_bytes(Reports.path(name_saved))
    var catalog = box.reports
    catalog.limit_bytes = 1
    check(box.mark().is_empty() and FileAccess.get_file_as_bytes(Reports.path(name_saved)) == original,"quota preserves incident")
    catalog.limit_bytes = Reports.LIMIT
    check(Reports.copy_verified(name_saved,"user://missing-parent/out.zip") != OK,"unwritable export")
    check(catalog.attach(name_saved,PackedByteArray(),"gray road " + PRIVATE),"note attachment")
    data = _payload(name_saved)
    check("gray road" in data and "[…]" in data and not "player@example.invalid" in data,"privacy note")
    var m2 := Reports.read_manifest(name_saved)
    check(m2.files["events.jsonl"] == manifest.files["events.jsonl"] and m2.incident_utc == manifest.incident_utc,"frozen history")
    check(Reports.copy_verified(name_saved,"user://export.zip") == OK and Reports.verify("user://export.zip"),"standalone copy")
    check(Reports.remove("../nitro_settings.cfg") == ERR_INVALID_PARAMETER,"delete containment")
    var image := Image.create_empty(8,8,false,Image.FORMAT_RGB8)
    image.fill(Color.CORAL)
    check(catalog.attach(name_saved,image.save_png_to_buffer(),"") and Reports.read_manifest(name_saved).files.has("screenshot.png"),"opt-in screenshot")
    var row := {"level":"WARN","category":"camera","message":"changed"}
    check(Center.matches(row,"WARN","camera","CHANGE") and not Center.matches(row,"INFO","camera","") and not Center.matches(row,"WARN","scene",""),"event filters")
    panel._show("EVENT LOG")
    check(panel.events.item_count > 0,"log populated")
    panel._show("SYSTEM INFO")
    panel._show("RECOVERY")
    var n_before := Reports.files().size()
    panel._recover("camera")
    check(Reports.files().size() == n_before + 1 and race.camera_mode == 0, "capture before recovery")
    var quality := DEV.render_quality()
    panel._recover("profile")
    check(DEV.render_quality() == DEV.RENDER_PROFILE_BASE + 1,"safe graphics")
    panel._recover("profile")
    check(DEV.render_quality() == quality,"restore prior profile")
    catalog.limit_bytes = 1
    var before_camera: int = race.camera_mode
    panel._recover("camera")
    check("stopped" in panel.status.text and before_camera == race.camera_mode,"failed snapshot blocks recovery")
    catalog.limit_bytes = Reports.LIMIT
    panel._saved(name_saved)
    panel._ask("Delete?",panel._delete.bind(name_saved))
    panel.cancel()
    check(FileAccess.file_exists(Reports.path(name_saved)),"delete canceled")
    panel.cancel()
    check(not paused and race.paused,"pause restored")
    await _scene("terrain_builder")
    var builder = current_scene
    check(builder.buttons.has("REPORT BUG"),"builder action")
    builder._set_draw()
    var signature: String = builder._build_signature()
    builder.buttons["REPORT BUG"].pressed.emit()
    check(box.panel != null and signature == builder._build_signature(),"builder unchanged")
    box.panel.cancel()
    await process_frame
    await _scene("track_builder")
    check(current_scene.buttons.has("REPORT BUG"),"tile builder action")
    await _scene("boot")
    current_scene.show_page("dev")
    await process_frame
    var center_button: Button = current_scene.find_child("Diagnostics Center",true,false)
    check(center_button != null,"Developer diagnostics entry")
    if center_button != null:
        center_button.pressed.emit()
        check(box.panel != null,"center opened")
        box.panel.cancel()
    _queue_test()
    _disk_tests()
    _incident_storage_test()
    _recent_events_test()
    if failures == 0:
        print("PASS: Black Box runtime contract")
    quit(int(failures > 0))

func _launch_policy(policy: String) -> void:
    check(box.recording_available and box.active == (policy == "disable"), "explicit launch policy")
    if not box.active:
        check(box.process_mode == Node.PROCESS_MODE_DISABLED and box.get_child_count() == 0
            and box.engine_log == null and box.journal == null and box.reports == null
            and not scene_changed.is_connected(box._scene_started)
            and not root.child_entered_tree.is_connected(box._scene_entered), "inactive recorder has no worker, timers, stores, logger or scene listeners")
        check(box.mark().is_empty(), "inactive mark skips storage")
        await _scene("race")
        current_scene._toggle_camera(false)
        await create_timer(2.2).timeout
        check(box.sequence == 0 and box.recent_events().is_empty(), "no records after driving and timers")
    if policy != "off":
        var workspace := preload("res://scripts/ui/v2/nw_developer_panel.gd").new()
        var layout := NWTokens.layout(root)
        workspace.theme = NWTheme.build(layout.u, layout.mobile)
        root.add_child(workspace)
        workspace.build(layout, "diagnostics", Callable(), Callable(), Callable())
        var selector := workspace.find_child("Black Box recording", true, false) as OptionButton
        check(selector != null, "Black Box option is present in Developer Mode")
        if selector != null:
            var index := int(policy == "enable")
            selector.select(index)
            selector.item_selected.emit(index)
            check(DEV.black_box_requested() == bool(index), "Developer Mode persisted explicit choice")
            check(box.active == (policy == "disable"), "setting applies when the process relaunches")
        workspace.queue_free()
    if failures == 0:
        print("PASS: Black Box launch policy ", policy)
    quit(int(failures > 0))

func _recent_events_test() -> void:
    for index in 270:
        box._record("INFO", "game", "state changed", {"step":index, "view":[1.0, 2.0], "active":true})
    var recent: Array[Dictionary] = box.recent_events()
    check(recent.size() == 256, "compact live event history keeps the original bound")
    if recent.size() != 256:
        return
    check(int(recent[0].fields.step) == 14 and int(recent[-1].fields.step) == 269 and
            int(recent[-1].seq) - int(recent[0].seq) == 255,
            "compact live history retains the correct rows in sequence after wrap")
    check(recent[-1].fields.view == [1.0, 2.0] and recent[-1].fields.active == true,
            "live history preserves typed nested fields")
    var row: Dictionary = box.journal.pending[-1]
    check(row == recent[-1], "the live view matches the next row written to the journal")

func _scene(id: String) -> void:
    change_scene_to_file("res://scenes/" + id + ".tscn")
    await scene_changed
    await process_frame

func _queue_test() -> void:
    var collector := Collector.new()
    for i in 32:
        collector._log_message(PRIVATE,true)
    var rows := collector.take()
    check(rows.size() == 1 and rows[0].count == 32,"coalesced engine messages")
    var workers := []
    for worker in 2:
        var thread := Thread.new()
        thread.start(func():
            for line in 400:
                collector._log_error(PRIVATE,PRIVATE,line,"texture",PRIVATE,false,Logger.ERROR_TYPE_SCRIPT,[]))
        workers.append(thread)
    for thread: Thread in workers:
        thread.wait_to_finish()
    rows = collector.take()
    check(rows.size() <= Collector.LIMIT + 1 and rows.back().kind == "overflow","bounded threaded overflow")

func _disk_tests() -> void:
    var writer := Journal.new()
    check(writer.start({}) == OK,"test journal start")
    writer.segment_bytes = 1024
    for i in 100:
        writer.append({"type":"event","session":writer.session,"seq":i,"message":"synthetic-" + "x".repeat(80)})
        writer.flush()
    var segment_files := Array(DirAccess.get_files_at(writer.directory)).filter(Journal.is_segment)
    check(segment_files.size() == 4 and FileAccess.get_size(writer.directory + segment_files.back()) <= writer.segment_bytes,"disk rotation")
    var snap := Journal.snapshot(writer.session)
    check(snap.events.size() > 0 and snap.events.size() < 100 and not snap.partial,"rotated prefix")
    var old_dir := writer.directory
    writer.directory += "unwritable/"
    for n in 600:
        writer.append({"type":"event","session":writer.session,"seq":n})
    check(writer.flush() != OK and writer.pending.size() == 512 and writer.drop_count == 88,"disk failure and bounded retry")
    writer.directory = old_dir
    check(writer.flush() == OK,"write retry")
    # A mark/fault/exit barrier must drain the worker before reading back.
    var queued := Journal.new()
    check(queued.start({}) == OK, "worker journal start")
    for seq in 24:
        queued.append({"type":"event","session":queued.session,"seq":seq,"message":"synthetic"})
        if seq == 8 or seq == 15:
            queued.flush_background()
    check(queued.flush() == OK, "barrier drains pending and in-flight writes")
    var rows: PackedStringArray = Journal.snapshot(queued.session).events
    check(rows.size() == 24, "one persisted row per queued event")
    for i in rows.size():
        check(JSON.parse_string(rows[i]).seq == i, "worker preserves event order")
    var clean_dir := queued.directory
    queued.directory += "absent/"
    queued.append({"type":"event","session":queued.session,"seq":24})
    queued.flush_background()
    queued.append({"type":"event","session":queued.session,"seq":25})
    check(queued.flush() != OK and queued.pending.size() == 2, "worker failure preserves pending order")
    queued.directory = clean_dir
    check(queued.flush() == OK and Journal.snapshot(queued.session).events.size() == 26, "retry preserves committed prefix")
    var bad_zip := FileAccess.open("user://corrupt.zip", FileAccess.WRITE)
    bad_zip.store_string("synthetic failure")
    bad_zip.close()
    check(not Reports.verify("user://corrupt.zip"),"corrupt ZIP rejected")

func _incident_storage_test() -> void:
    var name_saved: String = box.mark()
    var path := Reports.path(name_saved)
    var original := FileAccess.get_file_as_bytes(path)
    check(DirAccess.rename_absolute(path, path + ".tmp") == OK, "interrupt ZIP commit")
    box.reports.recover_staging()
    check(FileAccess.get_file_as_bytes(path) == original and Reports.verify(path), "verified staged incident recovered")
    var corrupt := FileAccess.open(path, FileAccess.WRITE)
    corrupt.store_string("synthetic corrupt saved report")
    corrupt.close()
    box.open_center()
    box.panel._saved(name_saved)
    check(box.panel.body.find_child("EXPORT ZIP", true, false) == null and box.panel.body.find_child("DELETE REPORT", true, false) != null, "corrupt report keeps explicit deletion and blocks export")
    box.panel.cancel()
    Reports.remove(name_saved)

func _payload(name_saved: String) -> String:
    var reader := ZIPReader.new()
    if reader.open(Reports.path(name_saved)) != OK:
        return ""
    var parts := PackedStringArray()
    for file in reader.get_files():
        if file != "screenshot.png":
            parts.append(reader.read_file(file).get_string_from_utf8())
    reader.close()
    return "\n".join(parts)

func _check_previous() -> void:
    var id := ""
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--previous="):
            id = arg.get_slice("=",1)
    var snap := Journal.snapshot(id)
    check(not snap.is_empty() and snap.partial and not snap.events.is_empty(), "truncated session valid prefix")
    var report: String = box.mark(id)
    var m := Reports.read_manifest(report)
    check(m.get("termination_at_capture") == "interrupted/unknown" and m.get("session") == id and m.get("history_partial"),"previous interrupted session report")
    check(Reports.verify(Reports.path(report)),"previous ZIP")
    if failures == 0:
        print("PASS: previous session after process kill")
    quit(int(failures > 0))
