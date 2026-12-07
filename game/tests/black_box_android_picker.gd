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
    _put("picker-driver", "started")
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    tree.change_scene_to_file("res://scenes/race.tscn")
    await tree.scene_changed
    await tree.process_frame
    tree.current_scene._toggle_pause()
    var button: Button = tree.current_scene.pause_menu.find_child("REPORT BUG",true,false)
    if button == null:
        _put("picker-failure","REPORT BUG missing from race pause")
        tree.quit(1)
        return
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
    export_zip.pressed.emit()
    _put("picker-ready",name_saved)
    while not box.panel.status.text.begins_with("Export verified"):
        if "failed" in box.panel.status.text or "unavailable" in box.panel.status.text:
            _put("picker-failure",box.panel.status.text)
            tree.quit(1)
            return
        await tree.process_frame
    _put("picker-verified",name_saved)
    tree.quit()
