extends SceneTree
## Normal boot scene, native button input, file/race round trip and Garage routes.
const PROFILE = preload("res://scripts/player/driver_profile.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const NODE_EDITOR = preload("res://scripts/ui/track_editor.gd")
const STORE = preload("res://scripts/world/player_track_store.gd")

func _initialize() -> void:
    call_deferred("_run")

func _frames(count: int = 4) -> void:
    for i in range(count):
        await process_frame

func _fail(reason: String) -> void:
    printerr("FAIL: ", reason)
    quit(1)

func _click(name: String) -> bool:
    if current_scene == null:
        _fail("Missing scene while looking for " + name)
        return false
    var target: Button = current_scene.find_child(name, true, false)
    return await _click_button(target, name)

func _click_button(target: Button, description: String) -> bool:
    if target == null or not target.is_visible_in_tree() or target.disabled:
        _fail("Cannot click " + description + " in " + current_scene.scene_file_path)
        return false
    var ancestor: Node = target.get_parent()
    while ancestor != null:
        if ancestor is ScrollContainer:
            ancestor.ensure_control_visible(target)
            await _frames()
            break
        ancestor = ancestor.get_parent()
    var point := target.get_global_rect().get_center()
    var move := InputEventMouseMotion.new()
    move.position = point
    move.global_position = point
    root.push_input(move, true)
    await process_frame
    for down in [true, false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
        event.position = point
        event.global_position = point
        event.pressed = down
        root.push_input(event, true)
        await process_frame
    await _frames()
    return true

func _tap_at(point: Vector2) -> void:
    for down in [true, false]:
        var event := InputEventScreenTouch.new()
        event.position = root.get_final_transform() * point
        event.pressed = down
        Input.parse_input_event(event)
        Input.flush_buffered_events()
        await _frames()

func _scene(path: String) -> bool:
    for i in range(240):
        await process_frame
        if current_scene != null and current_scene.scene_file_path == path:
            await _frames()
            return true
    _fail("Scene did not open: " + path)
    return false

func _action(name: String) -> void:
    for down in [true, false]:
        var action := InputEventAction.new()
        action.action = name
        action.pressed = down
        root.push_input(action, true)
        await process_frame
    await _frames()

func _run() -> void:
    root.size = Vector2i(1280, 720)
    var mode := OS.get_environment("PERSIST_CHECK")
    if mode == "read":
        var look: Dictionary = COSMETICS.current("blue", CARS.cosmetic_profile("blue"))
        if look.paint_color_hex != "#267A80" or look.livery_id != "stripes" \
                or not COSMETICS.is_signature(COSMETICS.current("e30", CARS.cosmetic_profile("e30")), CARS.cosmetic_profile("e30")):
            _fail("Restart did not restore the saved per-car appearance")
            return
        print("PASS: RYU-32 Teal with stripes restored after process restart; E30 Signature unchanged")
        quit()
        return

    PROFILE.set_driver_name("Creative QA")
    NODE_EDITOR.set_help_hidden(true)
    CARS.select("blue")
    change_scene_to_file("res://scenes/boot.tscn")
    if not await _scene("res://scenes/boot.tscn"):
        return
    if not await _click("PROFILE") or current_scene.page_name != "profile":
        _fail("The round Profile shortcut must open the player card")
        return
    await _action("ui_cancel")
    if current_scene.page_name != "main" or not await _click("DEVELOPER") or current_scene.page_name != "dev":
        _fail("Profile Back and the compact Developer shortcut must keep their Home routes")
        return
    await _action("ui_cancel")
    if current_scene.page_name != "main":
        _fail("Back must return from Developer to Home")
        return
    if not await _click("TRACK BUILDER") or not await _click("Editor nodes"):
        return
    if not await _scene("res://scenes/track_editor.tscn"):
        return
    var add: Button = current_scene.workspace.get_node("ADD NODE")
    add.grab_focus()
    for down in [true, false]:
        var event := InputEventJoypadButton.new()
        event.button_index = JOY_BUTTON_DPAD_DOWN
        event.pressed = down
        root.push_input(event, true)
        await process_frame
    var focused := root.gui_get_focus_owner()
    if focused == null or focused == add or not current_scene.workspace.is_ancestor_of(focused):
        _fail("Directional focus did not move between Node Editor tools")
        return
    if not await _click("Save as"):
        return
    if current_scene.name_input == null:
        _fail("Save As did not open the in-game name field")
        return
    current_scene.name_input.text = "Creative navigation circuit"
    var save_buttons: Array[Node] = current_scene.dialog_overlay.find_children("*", "Button", true, false)
    var save: Button
    for button in save_buttons:
        if button.text == "SAVE":
            save = button
    if not await _click_button(save, "Save As confirmation"):
        return
    var saved: String = current_scene.last_saved_path
    if not STORE.owned_path(saved):
        _fail("Save As did not create a player track")
        return
    if not await _click("Open"):
        return
    if not await _click("Open " + saved.get_file().get_basename()):
        return
    if not await _click("Drive") or not await _click("Confirm"):
        return
    if not await _scene("res://scenes/race.tscn"):
        return
    await _action("ui_cancel")
    if not await _click("EDIT TRACK") or not await _scene("res://scenes/track_editor.tscn"):
        return
    if current_scene.last_saved_path != saved:
        _fail("Test Drive did not return to the same player track")
        return
    var saved_hash := FileAccess.get_sha256(saved)
    if not await _click("ADD NODE") or not await _click("BACK"):
        return
    if current_scene.get_node_or_null("Track file dialog") == null:
        _fail("Back from a dirty workspace must ask before discarding")
        return
    var system_back := root.get_node("AndroidBack")
    system_back.forget_last_back()
    if system_back.handle_back() != "modal" or system_back.handle_back() != "ignored":
        _fail("System Back must cancel the discard prompt and ignore the duplicate event")
        return
    await _frames()
    if current_scene.get_node_or_null("Track file dialog") != null or FileAccess.get_sha256(saved) != saved_hash:
        _fail("Canceling Back must preserve the existing track and dismiss the confirmation")
        return
    if not await _click("UNDO"):
        return
    if not await _click("BACK") or not await _scene("res://scenes/boot.tscn"):
        return
    if current_scene.page_name != "build":
        _fail("Node Editor Back did not restore Track Builder")
        return
    if not await _click("Terrain builder"):
        return
    if not await _scene("res://scenes/terrain_builder.tscn"):
        return
    NWTokens.simulated_insets = Vector4(12, 48, 18, 48)
    root.size = Vector2i(360, 800)
    await _frames(8)
    var help := current_scene.find_child("HELP", true, false) as Button
    var help_rect := help.get_global_rect()
    await _tap_at(help_rect.position + help_rect.size * Vector2(0.96, 0.5))
    if current_scene.get_node_or_null("Editor list dialog") == null:
        _fail("The invisible edge of the Help target must open Terrain Builder help in portrait")
        return
    system_back.forget_last_back()
    if system_back.handle_back() != "modal":
        _fail("System Back must close Help before leaving the builder")
        return
    await _frames()
    if not await _click("DRAW ROAD") or current_scene.stage != "build":
        _fail("Terrain setup did not enter the road workspace")
        return
    var back := current_scene.find_child("BACK", true, false) as Button
    var back_rect := back.get_global_rect()
    await _tap_at(back_rect.position + back_rect.size * Vector2(0.04, 0.5))
    if current_scene.stage != "setup":
        _fail("The invisible edge of the Back target must return to Terrain Builder setup in portrait")
        return
    NWTokens.simulated_insets = Vector4(-1, 0, 0, 0)
    root.size = Vector2i(1280, 720)
    await _frames(8)
    await _action("ui_cancel")
    if not await _scene("res://scenes/boot.tscn"):
        return
    if current_scene.page_name != "main":
        await _action("ui_cancel")
    if not await _click("GARAGE") or not await _scene("res://scenes/garage.tscn"):
        return
    if not await _click("LIVERY EDITOR") or not await _click("Livery preset 1"):
        return
    if not await _click("COLOR PALETTE") or not await _click("Palette TEAL"):
        return
    await _action("ui_cancel")
    if not await _click("TUNING & UPGRADES") or not await _click("STEERING"):
        return
    if not await _click("Tuning test drive") or not await _scene("res://scenes/race.tscn"):
        return
    print("PASS: Home shortcuts, controller focus, editor navigation, portrait Back and Help target edges, system Back, dirty-track protection, Garage Livery and Tuning Test Drive")
    quit()
