extends Node
## Instrumentation entry for a separate *_picker.apk built by the LAB tool.
## The system picker is left for a human or Android UI instrumentation to accept.
@onready var tree: SceneTree = get_tree()

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    call_deferred("_run")

func _put(path: String, value: String) -> void:
    var f := FileAccess.open("user://" + path,FileAccess.WRITE)
    if f != null:
        f.store_string(value)
        f.close()

func _run() -> void:
    if not FileAccess.file_exists("user://black-box-test-profile") or OS.get_name() != "Android":
        tree.quit(2)
        return
    var box = tree.root.get_node("BlackBox")
    if FileAccess.file_exists("user://picker-kill-trigger"):
        _abrupt_recovery_probe(box)
        return
    if FileAccess.file_exists("user://picker-restart-trigger"):
        _restart_probe(box)
        return
    _put("picker-driver", "started")
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    if tree.change_scene_to_file("res://scenes/race.tscn") != OK:
        _put("picker-failure","Could not load the synthetic race")
        return
    await tree.scene_changed
    await tree.process_frame
    if not is_instance_valid(tree.current_scene) or tree.current_scene.scene_file_path != "res://scenes/race.tscn":
        _put("picker-failure","Unexpected scene before race pause")
        return
    while not tree.current_scene.is_physics_processing():
        await tree.process_frame
    _put("picker-driver","race_ready")
    tree.current_scene._toggle_pause()
    var button: Button = tree.current_scene.pause_menu.find_child("REPORT BUG",true,false)
    if button == null:
        _put("picker-failure","REPORT BUG missing from race pause")
        tree.quit(1)
        return
    _put("picker-driver","opening_review")
    button.pressed.emit()
    while not is_instance_valid(box.panel) or box.panel.page != "review":
        await tree.process_frame
    var name_saved: String = box.panel.selected_report
    if name_saved.is_empty():
        _put("picker-failure",box.reports.problem)
        tree.quit(1)
        return
    box.panel.note_field.text = "gray road after camera switch"
    var export_zip: Button = box.panel.body.find_child("EXPORT ZIP",true,false)
    if export_zip == null:
        _put("picker-failure","EXPORT ZIP missing from report review")
        tree.quit(1)
        return
    # Save the host handshake first. Opening DocumentsUI can suspend the
    # game before its next instruction. The host still verifies the native
    # filename and Save control before sending any input.
    _put("picker-driver","opening_picker")
    _put("picker-ready",name_saved)
    export_zip.pressed.emit()
    while not box.panel.status.text.begins_with("Export verified"):
        if "failed" in box.panel.status.text or "unavailable" in box.panel.status.text:
            _put("picker-failure",box.panel.status.text)
            tree.quit(1)
            return
        await tree.process_frame
    _put("picker-verified",name_saved)
    tree.quit()

func _restart_probe(box) -> void:
    var old_path := "user://picker-restart-before"
    if not FileAccess.file_exists(old_path):
        _put("picker-restart-before", JSON.stringify({"session":box.journal.session, "pid":OS.get_process_id()}))
        box.open_center()
        box.panel._show("RECOVERY")
        var button: Button = box.panel.body.find_child("RESTART GAME PROCESS", true, false)
        if button == null:
            _put("picker-failure", "Native restart action unavailable")
            return
        button.pressed.emit()
        box.panel.confirmation.confirmed.emit()
        return
    var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(old_path))
    var verified := false
    for name_saved in box.reports.files():
        var manifest: Dictionary = box.reports.read_manifest(name_saved)
        if manifest.get("session") == old.session and box.reports.verify(box.reports.path(name_saved)):
            verified = true
    var changed: bool = old.pid != OS.get_process_id() and old.session != box.journal.session
    if not verified or not changed:
        _put("picker-failure","Previous incident or new process/session missing")
        return
    _put("picker-restart-verified", "new process and session; previous ZIP verified")


func _abrupt_recovery_probe(box) -> void:
    var marker := "user://picker-kill-ready"
    if not FileAccess.file_exists(marker):
        # Persist a normal sample. The host kills this process before any ZIP
        # is marked, so the next process has to recover the old session itself.
        box._sample()
        if box.journal.flush() != OK:
            _put("picker-failure","Could not persist the interrupted test session")
            return
        _put("picker-kill-ready", box.journal.session)
        return
    var prior := FileAccess.get_file_as_string(marker)
    if prior == box.journal.session:
        _put("picker-failure","Expected a new session after process kill")
        return
    var recovered: String = box.mark(prior)
    var manifest: Dictionary = box.reports.read_manifest(recovered)
    if recovered.is_empty() or manifest.get("session") != prior or manifest.get("termination_at_capture") != "interrupted/unknown" or not box.reports.verify(box.reports.path(recovered)):
        _put("picker-failure","Interrupted Android session could not be recovered")
        return
    _put("picker-kill-verified","interrupted session recovered in a new process")
