extends "res://tests/capture_ui_v2.gd"
## Godot 4.7.2, a native display and an isolated XDG profile are required.

const TILE = preload("res://scenes/track_builder.tscn")
const NODE_EDITOR = preload("res://scenes/track_editor.tscn")
const TERRAIN = preload("res://scenes/terrain_builder.tscn")
const PREVIEWS = preload("res://scripts/ui/track_preview_cache.gd")

func _remove(node: Node) -> void:
    root.remove_child(node)
    node.free()
    await process_frame

func _shot(name: String, frames: int = 5) -> void:
    for i in frames:
        await process_frame
    await RenderingServer.frame_post_draw
    var pixels := root.get_texture().get_image()
    if pixels == null or pixels.is_empty() or pixels.save_jpg(out_dir + tag + "_" + name + ".jpg", 0.9) != OK:
        printerr("FAIL: capture " + name)
        quit(1)
        return
    print("SHOT ", name, " ", pixels.get_size())

func _run() -> void:
    out_dir = OS.get_environment("OUT_DIR").trim_suffix("/") + "/"
    tag = OS.get_environment("TAG")
    DirAccess.make_dir_recursive_absolute(out_dir)
    PROFILE.set_driver_name("Karll QA")
    var insets := OS.get_environment("SAFE").split(",", false)
    if insets.size() == 4:
        T.simulated_insets = Vector4(float(insets[0]), float(insets[1]), float(insets[2]), float(insets[3]))
    if _wanted("tiles"):
        await _tile_views()
    if OS.get_environment("PAGES") == "tile_desktop":
        await _existing_tile_view()
    if _wanted("nodes"):
        await _node_views()
    if _wanted("terrain"):
        await _terrain_views()
    if _wanted("menus"):
        await _menu_views()
    print("PASS: Task 02A selected software-rendered capture groups")
    quit()

func _tile_views() -> void:
    var tile = TILE.instantiate()
    root.add_child(tile)
    tile.grid.generate(194, 24)
    tile._rebuild()
    tile._fit_camera(true)
    var result: Dictionary = STORE.create(tile._track_data("Garden Circuit", ""), "Garden Circuit", "built_")
    if result.has("error"):
        printerr("FAIL: save fixture " + result.error)
        quit(1)
        return
    tile._accept_saved(result)
    await _shot("tile_builder")
    tile._help()
    await _shot("tile_help")
    tile.get_node("Editor list dialog").cancel()
    await process_frame
    tile._request_open()
    await _shot("tile_open")
    tile.get_node("Editor list dialog").cancel()
    await process_frame
    var terrain_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/event_workshop_29.json"))
    var terrain_saved := STORE.create(terrain_raw, "Workshop S-Bends", "terrain_")
    if terrain_saved.has("error"):
        printerr("FAIL: create landscape fixture " + terrain_saved.error)
        quit(1)
        return
    var worker := root.get_node_or_null(PREVIEWS.WORKER)
    var deadline := Time.get_ticks_msec() + 35000
    while worker != null and worker.running and Time.get_ticks_msec() < deadline:
        await process_frame
    for saved in [result, terrain_saved]:
        var file_path := PREVIEWS.DIRECTORY.path_join(PREVIEWS.key(saved.path, saved.data) + ".jpg")
        if not FileAccess.file_exists(file_path):
            printerr("FAIL: saved still missing for " + str(saved.data.name))
            quit(1)
            return
        DirAccess.copy_absolute(file_path, out_dir + tag + "_still_" + saved.path.get_file().get_basename() + ".jpg")
    await _remove(tile)


func _existing_tile_view() -> void:
    var tile = TILE.instantiate()
    root.add_child(tile)
    await _shot("tile_builder")
    await _remove(tile)

func _node_views() -> void:
    var editor = NODE_EDITOR.instantiate()
    editor.set_help_hidden(true)
    root.add_child(editor)
    editor._close_dialog()
    await _shot("node_editor")
    editor._request_new()
    await _shot("node_new")
    editor._close_dialog()
    editor._show_dialog("help")
    await _shot("node_help")
    await _remove(editor)


func _terrain_views() -> void:
    var terrain = TERRAIN.instantiate()
    root.add_child(terrain)
    await _shot("terrain_builder", 7)
    terrain._help()
    await _shot("terrain_help")
    terrain.get_node("Editor list dialog").cancel()
    await process_frame
    terrain._enter_build()
    await _shot("track_builder_3d", 7)
    terrain._help()
    await _shot("track_3d_help")
    await _remove(terrain)


func _menu_views() -> void:
    # An existing file without a still has a biome texture and its own route outline.
    var existing: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/driftwood_circuit.json"))
    var legacy_path := "user://nitro_track_existing_forest_loop.json"
    existing.id = "existing_forest_loop"
    existing.name = "Existing Forest Loop"
    var file := FileAccess.open(legacy_path, FileAccess.WRITE)
    file.store_string(JSON.stringify(existing))
    file.close()

    var tile_saved: Dictionary = {}
    for entry in STORE.entries():
        if entry.name == "Garden Circuit":
            tile_saved = entry
            break
    var menu = BOOT.instantiate()
    menu.navigate_enabled = false
    root.add_child(menu)
    await _shot("home")
    menu.show_page("build")
    await _shot("builder_menu")
    ProjectSettings.set_setting("nitro/selected_track", tile_saved.get("path", STORE.FALLBACK))
    menu.show_page("setup")
    await _shot("freestyle")
    menu.show_page("drive")
    await _shot("track_select")
    var own := menu.find_child("Section MY TRACKS", true, false) as Control
    menu._track_scroll().ensure_control_visible(own)
    await _shot("my_tracks", 12)
    var custom := menu.find_child("My track " + str(tile_saved.get("id", "")), true, false)
    if custom != null:
        menu._track_scroll().ensure_control_visible(custom)
    await _shot("cached_custom", 12)
    if not menu.compact:
        var legacy := menu.find_child("My track existing_forest_loop", true, false)
        if legacy != null:
            menu._track_scroll().ensure_control_visible(legacy)
        await _shot("fallback_custom", 12)
    await _remove(menu)
    var car_select = GARAGE.instantiate()
    car_select.set("navigate_enabled", false)
    root.add_child(car_select)
    await _shot("car_select")
    await _remove(car_select)
