extends "res://tests/capture_ui_v2.gd"
## Extra Task 01 screens. Run this same script against both revisions with separate disposable XDG data.
## Main menu, Settings, Player Card, garage, race, etc. use capture_ui_v2.gd at the same window size.

const NODE_EDITOR = preload("res://scenes/track_editor.tscn")
const TILE_EDITOR = preload("res://scenes/track_builder.tscn")
const TERRAIN_EDITOR = preload("res://scenes/terrain_builder.tscn")
const MONITOR = preload("res://scenes/dev/input_monitor.tscn")
const NET_RESULTS = preload("res://scripts/net/net_results.gd")
const FOREST_DESIGNER = preload("res://scenes/forest_lab_designer.tscn")
const TOUCH_DIAG = preload("res://scripts/ui/touch_diagnostics.gd")
const MODAL = preload("res://scripts/ui/mobile_modal.gd")

func _remove(node: Node) -> void:
    node.get_parent().remove_child(node)
    node.free()
    await process_frame

func _menu() -> Control:
    var menu := BOOT.instantiate() as Control
    menu.set("navigate_enabled", false)
    root.add_child(menu)
    await process_frame
    return menu

func _menu_views() -> void:
    var menu := await _menu()
    menu.call("show_page", "settings")
    for tab in ["controls", "graphics"]:
        (menu.find_child("Tab " + tab, true, false) as Button).pressed.emit()
        await _shot("settings_" + tab)
    menu.call("show_page", "dev")
    for tab in ["diagnostics", "vehicle", "graphics", "tools"]:
        (menu.find_child("Developer tab " + tab, true, false) as Button).pressed.emit()
        await _shot("developer_" + tab)
        if tab == "graphics":
            var quality := menu.find_child("Render quality", true, false) as OptionButton
            var options := menu.find_child("Developer options scroll", true, false) as ScrollContainer
            options.ensure_control_visible(quality)
            quality.show_popup()
            await _shot("developer_quality_popup")
            quality.get_popup().hide()
    menu.call("show_page", "elev")
    await _shot("elevation")
    menu.call("show_page", "profile")
    var shirt := menu.find_child("Look shirt", true, false) as Button
    (menu.find_child("Page scroll", true, false) as ScrollContainer).ensure_control_visible(shirt)
    shirt.pressed.emit()
    await _shot("player_card_category")
    await _remove(menu)

func _states() -> void:
    var menu := await _menu()
    menu.call("show_page", "main")
    var settings := menu.find_child("SETTINGS", true, false) as Button
    root.warp_mouse(Vector2.ONE)
    await _shot("home_idle")
    settings.grab_focus()
    await _shot("home_keyboard_focus")
    var motion := InputEventMouseMotion.new()
    motion.position = settings.get_global_rect().get_center()
    motion.global_position = motion.position
    root.warp_mouse(motion.position)
    await process_frame
    root.push_input(motion, true)
    settings.grab_focus(true)
    await _shot("home_hover")
    var press := InputEventMouseButton.new()
    press.position = motion.position
    press.global_position = motion.position
    press.button_index = MOUSE_BUTTON_LEFT
    press.button_mask = MOUSE_BUTTON_MASK_LEFT
    press.pressed = true
    root.push_input(press, true)
    await _shot("home_pressed")
    press = press.duplicate()
    press.position = Vector2.ZERO
    press.button_mask = 0
    press.pressed = false
    root.push_input(press, true)
    await _remove(menu)

func _creative_views() -> void:
    var garage := GARAGE.instantiate() as Control
    garage.set("navigate_enabled", false)
    root.add_child(garage)
    await _shot("garage_collection", 18)
    for workspace in ["livery", "tuning"]:
        garage.call("_open_creative", workspace)
        await _shot("garage_" + workspace, 18)
    await _remove(garage)

    var tile := TILE_EDITOR.instantiate()
    root.add_child(tile)
    await _shot("tile_editor")
    await _remove(tile)

    var node := NODE_EDITOR.instantiate()
    root.add_child(node)
    node.call("_close_dialog")
    await _shot("node_editor")
    for kind in ["help", "new", "save"]:
        node.call("_show_dialog", kind)
        await _shot("node_" + kind)
        node.call("_close_dialog")
        await process_frame
    node.call("_request_open")
    await _shot("node_open")
    await _remove(node)

    var terrain := TERRAIN_EDITOR.instantiate()
    root.add_child(terrain)
    await _shot("terrain_setup")
    terrain.call("_enter_build")
    await _shot("terrain_build", 18)
    terrain.call("_open_tracks")
    await _shot("terrain_open")
    terrain.call("_close_dialog")
    terrain.call("_name_dialog")
    await _shot("terrain_save_file")
    await _remove(terrain)

func _diagnostics() -> void:
    var monitor := MONITOR.instantiate()
    root.add_child(monitor)
    await _shot("input_monitor")
    await _remove(monitor)
    var forest := FOREST_DESIGNER.instantiate()
    root.add_child(forest)
    await _shot("forest_designer")
    await _remove(forest)
    var menu := await _menu()
    var diagnostics := TOUCH_DIAG.new()
    menu.add_child(diagnostics)
    await _shot("touch_diagnostics")
    await _remove(diagnostics)
    for sample in [["DELETE TRACK", "DELETE", null], ["RENAME TRACK", "RENAME", "Night Loop"],
            ["OVERWRITE TRACK", "SAVE", null], ["UNSAVED CHANGES", "DISCARD", null]]:
        var modal := MODAL.open(menu, "Sample file confirmation", sample[0],
            "Night Loop", sample[1], func(_name: String = "") -> String: return "", sample[2])
        await _shot("file_" + sample[1].to_lower())
        await _remove(modal)
    await _remove(menu)

    var session := NitroNetSession.new()
    session.drivers.assign([
        {"slot": 0, "name": "Karll QA", "car": "red", "points": 8420, "time_ms": 92000, "status": "FINISHED"},
        {"slot": 1, "name": "Guest", "car": "white", "points": 5810, "time_ms": 99000, "status": "FINISHED"},
    ])
    var net := NET_RESULTS.new()
    root.add_child(net)
    net.show_round(session, "SHIN-KAWA", func(): pass, func(): pass)
    await _shot("lan_results_disabled")
    await _remove(net)
    session.free()

func _run() -> void:
    out_dir = OS.get_environment("OUT_DIR").trim_suffix("/") + "/"
    tag = OS.get_environment("TAG")
    DirAccess.make_dir_recursive_absolute(out_dir)
    var portrait := root.size.y > root.size.x
    STYLE.profile_override = "mobile" if portrait else "pc"
    _fixture()
    if _wanted("states"):
        await _states()
    if _wanted("menus"):
        await _menu_views()
    if _wanted("creative"):
        await _creative_views()
    if _wanted("diagnostics"):
        await _diagnostics()
    print("PASS: Task 01 supplementary screenshots")
    quit()
