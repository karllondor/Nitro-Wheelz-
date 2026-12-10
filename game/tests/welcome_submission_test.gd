extends SceneTree
## Run with an empty XDG_DATA_HOME. Use the real welcome screen and a
## directory at the profile path to simulate an unwritable destination.

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var profile := ProjectSettings.globalize_path(NitroDriverProfile.PATH)
    assert(not FileAccess.file_exists(profile), "Use an empty test data directory")
    assert(DirAccess.make_dir_absolute(profile) == OK)
    ProjectSettings.set_setting("nitro/boot_page","welcome")
    var boot := preload("res://scenes/boot.tscn").instantiate()
    root.add_child(boot)
    await process_frame
    assert(boot.page_name == "welcome")
    var field := boot.find_child("Welcome name",true,false) as LineEdit
    var confirm := boot.find_child("Welcome continue",true,false) as Button
    field.text = "Owner QA"
    field.text_changed.emit(field.text)
    assert(not confirm.disabled)
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        _pointer(confirm.get_global_rect().get_center(),true)
        assert(confirm.is_pressed())
        _pointer(confirm.get_global_rect().get_center(),false)
    else:
        confirm.pressed.emit()
    field.text_submitted.emit(field.text)
    assert(boot._welcome_pending and confirm.disabled and not field.editable)
    assert(confirm.text == "SAVING PROFILE.")
    assert(confirm.get_theme_stylebox("disabled") == confirm.get_theme_stylebox("pressed"))
    assert(not NitroDriverProfile.has_profile())
    assert(await _settled(boot))
    assert(boot.page_name == "welcome" and field.editable and not confirm.disabled)
    assert(field.text == "Owner QA" and "TRY AGAIN" in boot.status_label.text)
    assert(DirAccess.remove_absolute(profile) == OK)
    field.text_submitted.emit(field.text)
    assert(await _settled(boot))
    assert(boot.page_name == "main" and NitroDriverProfile.get_driver_name() == "Owner QA")
    print("PASS: welcome submission shows pressed/pending, rejects duplicate input, preserves the name on failure, and retries")
    boot.queue_free()
    await process_frame
    quit()

func _settled(boot: Node) -> bool:
    var until := Time.get_ticks_msec() + 5000
    while boot._welcome_pending and Time.get_ticks_msec() < until:
        await process_frame
    return not boot._welcome_pending

func _pointer(at: Vector2, down: bool) -> void:
    var event := InputEventMouseButton.new()
    event.position = at
    event.global_position = at
    event.button_index = MOUSE_BUTTON_LEFT
    event.pressed = down
    root.push_input(event,true)
