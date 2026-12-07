extends SceneTree
## Synthetic Dev Log stills. Requires isolated profile and a real viewport.
var out: String
var box

func _initialize() -> void:
    call_deferred("_run")

func _shot(id: String) -> void:
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if image == null or image.save_png(out.path_join(id + ".png")) != OK:
        quit(2)

func _run() -> void:
    out = OS.get_environment("OUT_DIR")
    if out.is_empty() or not FileAccess.file_exists("user://black-box-test-profile") or DisplayServer.get_name() == "headless":
        quit(2)
        return
    box = root.get_node("BlackBox")
    change_scene_to_file("res://scenes/race.tscn")
    await scene_changed
    var race = current_scene
    race._toggle_pause()
    await _shot("after-pause")
    var incident: Button = race.pause_menu.find_child("REPORT BUG",true,false)
    push_warning("Synthetic shader compilation test")
    incident.pressed.emit()
    for i in 120:
        await process_frame
        if is_instance_valid(box.panel) and box.panel.page == "review":
            break
    if not is_instance_valid(box.panel) or box.panel.candidate == null:
        print("FAIL: synthetic viewport capture unavailable")
        quit(1)
        return
    box.panel.note_field.text = "gray road after camera switch"
    box.panel.note_field.text_changed.emit(box.panel.note_field.text)
    await _shot("incident-review")
    box.panel._show("EVENT LOG")
    await _shot("event-log")
    box.panel._show("SAVED REPORTS")
    await _shot("local-reports")
    box.panel.cancel()
    change_scene_to_file("res://scenes/terrain_builder.tscn")
    await scene_changed
    await _shot("builder-report")
    print("PASS: synthetic desktop portrait capture")
    quit()
