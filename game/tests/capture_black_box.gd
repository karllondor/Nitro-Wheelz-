extends SceneTree
## Synthetic Dev Log stills. Requires isolated profile and a real viewport.
var out: String
var box
var movie := false

func _initialize() -> void:
    call_deferred("_run")

func _shot(id: String) -> void:
    if movie:
        for i in (36 if id == "incident-review" else 20):
            await process_frame
        return
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if image == null or image.save_png(out.path_join(id + ".png")) != OK:
        quit(2)

func _run() -> void:
    out = OS.get_environment("OUT_DIR")
    movie = "--black-box-movie" in OS.get_cmdline_user_args()
    if (out.is_empty() and not movie) or not FileAccess.file_exists("user://black-box-test-profile") or DisplayServer.get_name() == "headless":
        quit(2)
        return
    if movie:
        AudioServer.set_bus_mute(0, true)
        Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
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
