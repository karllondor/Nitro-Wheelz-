extends SceneTree
## Run with an isolated XDG_DATA_HOME. Uses the real Boot and Tile Builder scenes.

const BOOT = preload("res://scenes/boot.tscn")
const TILE = preload("res://scenes/track_builder.tscn")
const NODE_EDITOR = preload("res://scenes/track_editor.tscn")
const TERRAIN = preload("res://scenes/terrain_builder.tscn")
const WORK = preload("res://scripts/ui/v2/creative/workspace.gd")
const STORE = preload("res://scripts/world/player_track_store.gd")
const PREVIEWS = preload("res://scripts/ui/track_preview_cache.gd")
const STOCK := "res://tracks/shin_kawa_v2.json"
const TEMP := "user://nitro_track_built.json"
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", label)

func _frames(count := 5) -> void:
    for i in count:
        await process_frame

func _touch(point: Vector2, pressed: bool) -> void:
    var event := InputEventScreenTouch.new()
    event.position = root.get_final_transform() * point
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()
    await _frames(2)

func _drag(scroll: ScrollContainer, target: Control, distance: float, samples: int) -> void:
    scroll.ensure_control_visible(target)
    await _frames()
    var point := target.get_global_rect().get_center()
    var before := scroll.scroll_vertical
    _check(scroll.get_global_rect().has_point(point), "swipe origin is visible")
    var started := Time.get_ticks_usec()
    await _touch(point, true)
    var timings: Array[float] = []
    var last := Time.get_ticks_usec()
    for i in samples:
        var motion := InputEventScreenDrag.new()
        motion.position = root.get_final_transform() * (point + Vector2(0, distance * (i + 1) / samples))
        motion.relative = root.get_final_transform().basis_xform(Vector2(0, distance / samples))
        Input.parse_input_event(motion)
        Input.flush_buffered_events()
        await process_frame
        var now := Time.get_ticks_usec()
        timings.append(float(now - last) / 1000.0)
        last = now
    timings.sort()
    var travelled := scroll.scroll_vertical - before
    _check(absf(travelled + distance) <= 4, "drag follows contact through " + target.name)
    await _touch(point + Vector2(0, distance), false)
    _check(STORE.entries(true).is_empty(), "swipe must never delete a track")
    print("TRACK_SCROLL origin=", target.name, " delta=", travelled, " samples=", samples,
        " elapsed_us=", Time.get_ticks_usec() - started,
        " frame_ms_p50=", timings[timings.size() / 2], " frame_ms_p95=", timings[mini(int(timings.size() * 0.95), timings.size() - 1)])

func _menus() -> void:
    var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(STOCK))
    for i in 30:
        _check(not STORE.create(raw, "List QA %02d" % i).has("error"), "save long list fixture")
    raw.name = "Unlisted Lyon Circuit"
    var temp := FileAccess.open(TEMP, FileAccess.WRITE)
    temp.store_string(JSON.stringify(raw))
    temp.close()
    ProjectSettings.set_setting("nitro/selected_track", TEMP)
    var menu = BOOT.instantiate()
    menu.navigate_enabled = false
    root.add_child(menu)
    menu.show_page("setup")
    await _frames()
    _check(menu.find_child("Setup track name", true, false).text == "UNLISTED LYON CIRCUIT", "unlisted validated track keeps its name")
    _check(menu.find_child("Setup track", true, false).text == "TRACK SELECT"
        and menu.find_child("Setup car", true, false).text == "CAR SELECT", "exact setup action captions")
    _check(menu.find_child("Setup track panel", true, false).global_position.y <
        menu.find_child("Setup lighting panel", true, false).global_position.y and
        menu.find_child("Setup lighting panel", true, false).global_position.y <
        menu.find_child("Setup car panel", true, false).global_position.y, "portrait order is track, time, car")
    _check(menu.footer.is_ancestor_of(menu.find_child("Setup drive", true, false)), "DRIFT is in the sticky footer")
    menu.show_page("drive")
    await _frames()
    var card := menu.find_child("Track custom", true, false) as Button
    var actions := card.get_parent().find_child("Actions", false, false)
    var scroll := menu.page_scroll as ScrollContainer
    var face := card.get_theme_stylebox("normal") as NWSlantBox
    var vertices := face.points(Rect2(Vector2.ZERO, card.size))
    _check(face.corner_radius > 0 and vertices[0].x > vertices[3].x and
        vertices[1].x == vertices[2].x, "shared rounded shape has a sloped left and straight right edge")
    await _drag(scroll, card, -25, 20)
    await _drag(scroll, actions.get_child(0), -130, 7)
    await _drag(scroll, actions.get_child(2), 36, 12)
    _check(menu.page_name == "drive" and menu.last_scene.is_empty() and
        not menu.has_node("Track file dialog"), "drag over card, Edit, Delete keeps the list open")
    var saved_position := scroll.scroll_vertical
    menu.show_page("drive")
    await _frames(8)
    _check(scroll.scroll_vertical == saved_position, "list rebuild preserves scroll position")
    menu.queue_free()
    await _frames()

func _confirm(tile: Node, title := "") -> void:
    var dialog := tile.get_node_or_null("Track file dialog") as NitroMobileModal
    _check(dialog != null, "expected file confirmation")
    if dialog == null:
        return
    if not title.is_empty():
        dialog.name_edit.text = title
    dialog.get_ok_button().pressed.emit()
    await _frames()

func _tile_editor() -> void:
    var tile = TILE.instantiate()
    root.add_child(tile)
    await _frames()
    tile.buttons["GENERATE"].pressed.emit()
    var generated: Dictionary = tile.grid.snapshot()
    _check(tile.loop_ok and not generated.is_empty(), "Generate constructs a valid loop")
    tile.buttons["UNDO"].pressed.emit()
    _check(tile.grid.tile_count() == 0, "Undo restores the blank draft")
    tile.buttons["REDO"].pressed.emit()
    _check(tile.grid.snapshot() == generated, "Redo restores the actual tiles and links")
    tile.buttons["SAVE"].pressed.emit()
    await _confirm(tile, "QA Tile")
    var original: String = tile.saved_path
    if original.is_empty():
        return
    var raw := STORE.read(original)
    var fingerprint := PREVIEWS.key(original, raw)
    tile.buttons["RENAME"].pressed.emit()
    await _confirm(tile, "QA Renamed Tile")
    var renamed := STORE.read(original)
    _check(renamed.id == raw.id and PREVIEWS.key(original, renamed) == fingerprint, "rename preserves identity and still")
    var changed := renamed.duplicate(true)
    changed.world.seed = int(changed.world.seed) + 1
    _check(PREVIEWS.key(original, changed) != fingerprint, "world changes invalidate the still")
    tile.buttons["SAVE"].pressed.emit()
    await _confirm(tile)
    _check(STORE.read(original).id == raw.id, "unchanged Save preserves record ID")
    tile.buttons["SAVE AS"].pressed.emit()
    await _confirm(tile, "QA Tile Copy")
    _check(tile.saved_path != original and STORE.read(tile.saved_path).id != raw.id, "Save As has an independent identity")
    tile.buttons["CLEAR"].pressed.emit()
    tile.buttons["NEW"].pressed.emit()
    var warning := tile.get_node_or_null("Track file dialog") as NitroMobileModal
    _check(warning != null, "New protects unsaved edits")
    if warning != null:
        warning.get_cancel_button().pressed.emit()
        await _frames()
    _check(tile.grid.tile_count() == 0 and not tile.saved_path.is_empty(), "Cancel retains the draft and its association")
    tile.buttons["OPEN"].pressed.emit()
    await _frames()
    var picker: Node = tile.get_node_or_null("Editor list dialog")
    _check(picker != null, "Open presents editable saved circuits")
    if picker != null:
        var match_button: Button
        for candidate in picker.find_children("*", "Button", true, false):
            if candidate.text == "QA Renamed Tile":
                match_button = candidate
        _check(match_button != null, "the renamed legacy tile project remains openable")
        if match_button != null:
            match_button.pressed.emit()
            await _frames()
            await _confirm(tile)
    var restored: Dictionary = tile.grid.snapshot()
    for links in generated.values():
        links.sort()
    for links in restored.values():
        links.sort()
    _check(tile.saved_path == original and restored == generated, "Open restores the saved tiles and links")
    _check(STORE.trash(original, FileAccess.get_sha256(original)).is_empty() and STORE.restore(original).is_empty()
        and PREVIEWS.key(original, STORE.read(original)) == fingerprint, "trash and restore preserve cache identity")
    tile.queue_free()
    await _frames()

func _safe_area_matrix() -> void:
    var node = NODE_EDITOR.instantiate()
    node.set_help_hidden(true)
    var tile = TILE.instantiate()
    var terrain = TERRAIN.instantiate()
    root.add_child(node)
    root.add_child(tile)
    root.add_child(terrain)
    for dimensions in [Vector2i(360, 800), Vector2i(390, 844), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
        NWTokens.simulated_insets = Vector4(12, 48, 18, 32) if dimensions.y > dimensions.x else Vector4.ZERO
        root.size = dimensions
        await _frames(8)
        _editor_bounds(node.workspace, node.canvas, ["Open", "SAVE", "Save as", "RENAME", "Drive"])
        _editor_bounds(tile.ui_root, tile.map_rect, ["OPEN", "SAVE", "SAVE AS", "RENAME", "DRIVE"])
        if terrain.stage == "build":
            terrain._enter_setup()
        _editor_bounds(terrain.ui_root, terrain.map_rect, ["b_OPEN", "b_SAVE", "b_SAVE AS", "b_RENAME", "b_DRIVE"])
        terrain._enter_build()
        _editor_bounds(terrain.ui_root, terrain.map_rect, ["b_OPEN", "b_SAVE", "b_SAVE AS", "b_RENAME", "b_DRIVE"])
    for editor in [node, tile, terrain]:
        editor.queue_free()
    await _frames()
    NWTokens.simulated_insets = Vector4(-1, -1, -1, -1)

func _editor_bounds(workspace: Control, canvas: Rect2, file_names: Array[String]) -> void:
    var layout := WORK.editor_layout(root)
    var safe := WORK.edit_bounds(layout)
    var heading := workspace.get_node("Editor heading") as Control
    var back := workspace.get_node("BACK") as Button
    var help := workspace.get_node("HELP") as Button
    var header := WORK.editor_header_rect(safe, layout)
    var context := "%s at %s" % [heading.get_node("Editor title").text, str(root.size)]
    for button: Button in [back, help]:
        var rect := button.get_rect()
        var face := button.get_theme_stylebox("normal") as StyleBoxFlat
        var diameter := rect.size.x + face.expand_margin_left + face.expand_margin_right if face != null else 0.0
        _check(safe.grow(1.0).encloses(rect) and face != null
            and face.corner_radius_top_left >= floori(diameter * 0.5) and diameter >= rect.size.x * 0.80
            and diameter <= rect.size.x * 0.85 and rect.size.is_equal_approx(Vector2.ONE * float(layout.target))
            and is_equal_approx(rect.get_center().y, header.get_center().y - 3.0 * float(layout.u))
            and button.icon != null
            and not button.accessibility_name.is_empty() and not heading.get_rect().intersects(rect),
            "smaller round face and full target, exactly 3 scaled units above center: " + context)
    _check(is_equal_approx(back.position.y, help.position.y), "Back and Help horizontally aligned: " + context)
    _check(is_equal_approx(heading.get_rect().get_center().x, safe.get_center().x), "centered heading: " + context)
    var first := (workspace.get_node(file_names[0]) as Button).get_rect()
    var previous := Rect2()
    for file_name in file_names:
        var button := workspace.get_node(file_name) as Button
        var rect := button.get_rect()
        var face := button.get_theme_stylebox("normal") as NWSlantBox
        _check(rect.size.is_equal_approx(first.size) and safe.grow(1.0).encloses(rect)
            and not rect.intersects(previous) and not rect.intersects(canvas)
            and face != null and is_zero_approx(face.slant), "equal, straight file cells: " + context)
        previous = rect
    _check(is_equal_approx(heading.position.y - safe.position.y, safe.end.y - first.end.y),
        "matched vertical padding inside the measured safe area: " + context)
    _check(canvas.size.y >= safe.size.y * 0.50, "editor retains at least half the usable height: " + context)
    print("EDITOR_LAYOUT ", context, " safe=", layout.safe, " canvas=", canvas.size)

func _run() -> void:
    root.size = Vector2i(720, 1280)
    await _frames()
    await _menus()
    await _tile_editor()
    await _safe_area_matrix()
    if failures == 0:
        print("PASS: Task 02A Freestyle, Track Select slow/fast/reverse scroll, shared card geometry and Tile Builder file/history round trip")
    quit(int(failures > 0))
