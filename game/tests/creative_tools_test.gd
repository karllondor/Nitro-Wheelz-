extends SceneTree
## Task 02 focused test and optional viewport evidence.
## OUT_DIR=/isolated/captures godot --path game --resolution 1280x720 --script res://tests/creative_tools_test.gd
const WORK = preload("res://scripts/ui/v2/creative/workspace.gd")
const BUSY = preload("res://scripts/ui/busy_overlay.gd")
const NODE = preload("res://scenes/track_editor.tscn")
const TERRAIN = preload("res://scenes/terrain_builder.tscn")
const GARAGE = preload("res://scenes/garage.tscn")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const TUNING = preload("res://scripts/ui/v2/creative/tuning_panel.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const STORE = preload("res://scripts/world/player_track_store.gd")

var failures: Array[String] = []
var out_dir: String = OS.get_environment("OUT_DIR")
var capture_pages: PackedStringArray = OS.get_environment("CAPTURE_PAGES").split(",", false)

func _initialize() -> void:
    call_deferred("_run")

func _check(condition: bool, description: String) -> void:
    if not condition:
        failures.append(description)

func _frame() -> void:
    for i in range(3):
        await process_frame

func _capture(caption: String) -> void:
    if out_dir.is_empty() or (not capture_pages.is_empty() and not capture_pages.has(caption)):
        return
    await _frame()
    var picture: Image = root.get_texture().get_image()
    var path: String = out_dir.path_join(caption + ".jpg")
    _check(picture != null and picture.save_jpg(path, 0.86) == OK, "capture " + caption)

func _touch(target: Node, method: String, id: int, point: Vector2, pressed: bool) -> void:
    var touch := InputEventScreenTouch.new()
    touch.index = id
    touch.position = point
    touch.pressed = pressed
    target.call(method, touch)

func _check_editor_buttons(branch: Control, map: Rect2, unit: float) -> void:
    var viewport: Rect2 = root.get_visible_rect()
    for entry in branch.find_children("*", "Button", true, false):
        var button := entry as Button
        if not button.is_visible_in_tree():
            continue
        var rect := button.get_global_rect()
        _check(viewport.grow(1.0).encloses(rect), "%s outside viewport: %s" % [button.name, rect])
        _check(rect.size.y >= unit - 1.0, "%s measured below touch target" % button.name)
        if button.has_meta("map_tool"):
            _check(map.encloses(rect), "%s escapes the map" % button.name)
            continue
        _check(not map.intersects(rect), "%s covers the map" % button.name)

func _node_editor() -> void:
    var node = NODE.instantiate()
    node.set_help_hidden(false)
    root.add_child(node)
    await _frame()
    var close: Button = node.dialog_overlay.find_child("CLOSE", true, false)
    _check(close != null and root.get_visible_rect().encloses(close.get_global_rect()), "first-run Help hid its Close button")
    await _capture("node-help")
    node._close_dialog()
    _check_editor_buttons(node.workspace, node.canvas, float(node.workspace_layout.target))
    _check(node.workspace.get_node("Save as").is_visible_in_tree() and node.workspace.get_node("Set start").is_visible_in_tree(),
        "Node editor must expose its tools on entry")
    print("Node editable area ", node.canvas.get_area() / root.get_visible_rect().get_area())
    var point: Vector2 = node._screen_point(node._node_position(0))
    var outside: Vector2 = node.workspace.get_node("BACK").get_global_rect().get_center()
    _touch(node, "_input", 1, point, true)
    _touch(node, "_input", 2, outside, true)
    _check(node.pointer == 1 and not node.pinch_active, "node tool pointer entered the map pinch")
    _touch(node, "_input", 2, outside, false)
    node._request_open()
    _check(node.touches.is_empty() and node.pointer == -999, "Node Editor modal retained a map pointer")
    node._close_dialog()
    await _capture("node-valid")
    var original: Dictionary = node.data.duplicate(true)
    _check(node.workspace.get_node_or_null("CLEAR") == null, "Separate clear control must be removed")
    node.workspace.get_node("NEW").pressed.emit()
    node.dialog_overlay.find_child("BLANK", true, false).pressed.emit()
    await _frame()
    _check(node._point_count() == 0, "New Blank did not start a separate draft")
    node.workspace.get_node("UNDO").pressed.emit()
    _check(node.data == original, "Undo did not restore node geometry")
    node.workspace.get_node("REDO").pressed.emit()
    _check(node._point_count() == 0, "Redo did not restore the blank draft")
    node._undo()
    node._reverse()
    _check(node.redo_stack.is_empty(), "New edit kept obsolete redo history")
    var dirty: Dictionary = node.data.duplicate(true)
    node.workspace.get_node("NEW").pressed.emit()
    node.dialog_overlay.find_child("CIRCLE", true, false).pressed.emit()
    var replace: NitroMobileModal = node.get_node_or_null("Track file dialog")
    _check(replace != null, "New Circle asks before replacing dirty geometry")
    if replace != null:
        replace.get_cancel_button().pressed.emit()
        await _frame()
    _check(node.data == dirty, "Cancel preserves the current draft")
    _check(not node._map_input_at(node.map_tools[0].get_global_rect().get_center()), "Fit handled as a map edit")
    node._start_new_blank()
    for button in node.file_actions:
        _check(button.disabled and not button.tooltip_text.is_empty(), "invalid map allows " + button.text)
    node._start_new_circle()
    node.data.control_points[3] = node.data.control_points[7].duplicate()
    node._validate()
    _check(not node.ready_to_play, "validator accepted a self-intersection")
    await _capture("node-invalid")
    node._back()
    var leave: NitroMobileModal = node.get_node_or_null("Track file dialog")
    _check(leave != null, "Back must protect invalid unsaved geometry")
    if leave != null:
        var draft = node.data.duplicate(true)
        leave.cancel()
        await _frame()
        _check(node.data == draft, "Cancel discarded unsaved geometry")
    node._start_new_circle()
    _check(node.ready_to_play, "new circle should validate")
    for button in node.file_actions:
        _check(not button.disabled, "valid map has disabled " + button.text)
    node._request_save_as()
    await _frame()
    _check(node.dialog_overlay != null, "Save As dialog missing")
    await _capture("node-save-as")
    node._close_dialog()
    _check(node._persist_track("Creative Tools QA and confirmation fixture"), "save before confirmation")
    node._request_save()
    var confirm: NitroMobileModal = node.get_node_or_null("Track file dialog")
    _check(confirm != null, "existing file must request overwrite confirmation")
    if confirm != null:
        await _capture("node-overwrite")
        var path: String = node.last_saved_path
        var changed: Dictionary = STORE.rename(path, "QA outside edit", FileAccess.get_sha256(path))
        _check(not changed.has("error"), "could not create the stale SHA fixture")
        confirm.get_ok_button().pressed.emit()
        _check(str(STORE.read(path).name) == "QA outside edit" and not confirm.is_queued_for_deletion(),
            "stale Save overwrote a file changed while the dialog was open")
        await _capture("node-conflict")
        confirm.cancel()
        DirAccess.remove_absolute(path)
    node.queue_free()
    await _frame()

func _terrain_builder() -> void:
    var terrain = TERRAIN.instantiate()
    root.add_child(terrain)
    await _capture("terrain-setup")
    (terrain.buttons["DRAW ROAD"] as Button).pressed.emit()
    await _frame()
    _check_editor_buttons(terrain.build_box, terrain.map_rect, float(terrain.workspace_layout.target))
    print("Terrain editable area ", terrain.map_rect.get_area() / root.get_visible_rect().get_area())
    _check(terrain.buttons["b_SAVE"].is_visible_in_tree() and terrain.buttons["b_OPEN"].is_visible_in_tree(),
        "Terrain editor must expose its tools on entry")
    var drive: Button = terrain.buttons["b_DRIVE"]
    _check(drive.disabled and not drive.tooltip_text.is_empty(), "empty terrain enables Drive")
    var control: Vector2 = (terrain.buttons["MOVE"] as Button).get_global_rect().get_center()
    var count: int = terrain.grid.tile_count()
    _touch(terrain, "_unhandled_input", 3, control, true)
    _touch(terrain, "_unhandled_input", 3, control, false)
    _check(terrain.grid.tile_count() == count and terrain.touches.is_empty(), "terrain builder tool tap entered map")
    await _capture("terrain-empty")
    terrain._open_tracks()
    await _capture("terrain-open")
    var back := InputEventAction.new()
    back.action = "ui_cancel"
    back.pressed = true
    terrain._unhandled_input(back)
    _check(terrain.dialog == null and terrain.stage == "build", "Back left Terrain Builder instead of closing Open")
    terrain._pick_event("practice")
    terrain._toggle_topology()
    var generated: Dictionary = TT.generate_route(terrain.grid, terrain.world.field, terrain.descriptor(), 12)
    _check(bool(generated.get("ok", false)), "fixture route generation")
    if bool(generated.get("ok", false)):
        terrain.route_start = generated.order[0]
        terrain._after_edit()
        await _frame()
        _check(not drive.disabled, "valid terrain route disables Drive: " + terrain.status_label.text)
        var built_route: Dictionary = terrain.grid.snapshot()
        terrain.buttons["CLEAR"].pressed.emit()
        _check(terrain.grid.tile_count() == 0, "Clear failed to empty the road")
        _check(not terrain.buttons["UNDO"].disabled, "Clear left Undo disabled")
        terrain.buttons["UNDO"].pressed.emit()
        _check(terrain.grid.snapshot() == built_route and not terrain.buttons["REDO"].disabled, "Undo lost the road or left Redo disabled")
        terrain.buttons["REDO"].pressed.emit()
        _check(terrain.grid.tile_count() == 0, "Redo failed to reapply Clear")
        terrain.buttons["UNDO"].pressed.emit()
        _check(terrain.grid.snapshot() == built_route, "Second Undo lost the route")
        await _capture("terrain-route")
        (terrain.buttons["DETAILS"] as Button).pressed.emit()
        await _frame()
        _check_editor_buttons(terrain.build_box, terrain.map_rect, float(terrain.workspace_layout.target))
        await _capture("terrain-details")
    terrain.queue_free()
    await _frame()

func _garage_workspaces() -> void:
    CARS.select("blue")
    var garage = GARAGE.instantiate()
    garage.navigate_enabled = false
    root.add_child(garage)
    await _frame()
    var preview: SubViewport = garage.preview
    var livery: Button = garage.find_child("LIVERY EDITOR", true, false)
    _check(livery != null, "production Garage has no Livery entry")
    livery.pressed.emit()
    await _frame()
    var palette: Container = garage.swatch_row
    var profile: Dictionary = CARS.cosmetic_profile("blue")
    _check(garage.preview == preview and palette.get_child_count() == COSMETICS.paints(profile).size(),
        "Livery did not reuse the Garage preview or the RYU-32 palette")
    var previous: Dictionary = COSMETICS.current("blue", profile)
    var paint: Button = palette.get_child(1)
    var footer: Control = garage.creative_back
    _check(root.get_visible_rect().encloses(footer.get_global_rect()), "Livery footer goes off screen")
    for node in palette.get_children():
        var button := node as Button
        var caption := button.get_node("Paint caption") as Label
        _check(button.get_global_rect().encloses(caption.get_global_rect()), "paint name exceeds the swatch: " + caption.text)
    _check(paint.icon == null and paint.get_node("Livery stripes") != null, "stripes preset has no full-face finish")
    await _capture("livery")
    var display: Control = garage.display
    var position := display.get_global_rect().get_center()
    var angle: float = garage.turntable.rotation.y
    var fov: float = garage.camera.fov
    var camera_pose: Transform3D = garage.camera.transform
    var reflection: SubViewport = garage._reflection_view
    var reflection_camera: Camera3D = garage._reflection_camera
    _check(reflection.find_world_3d() == preview.find_world_3d() and reflection.size.x < preview.size.x
        and is_equal_approx(reflection_camera.position.y, -camera_pose.origin.y) and reflection_camera.fov == fov,
        "floor reflection must project the same car with a mirrored camera at a lower resolution")
    await _frame()
    var reflected_pixels: PackedByteArray
    if DisplayServer.get_name() != "headless":
        var reflected_car: Image = reflection.get_texture().get_image()
        _check(reflected_car.get_used_rect().has_area(), "reflection buffer has no rendered car")
        reflected_pixels = reflected_car.get_data()
        # A change that bypasses the pose update must leave the one-shot texture untouched.
        garage.turntable.rotation.y = angle + 0.35
        await _frame()
        _check(reflection.get_texture().get_image().get_data() == reflected_pixels, "the stationary reflection kept rendering")
        garage.turntable.rotation.y = angle
    _check(is_equal_approx(garage.turntable.rotation.y, angle), "the car rotated while idle")
    _touch(garage, "_input", 5, position, true)
    var drag := InputEventScreenDrag.new()
    drag.index = 5
    drag.position = position + Vector2(70, 0)
    drag.relative = Vector2(70, 0)
    garage._input(drag)
    await _capture("livery-orbit")
    if not reflected_pixels.is_empty():
        await _frame()
        _check(reflection.get_texture().get_image().get_data() != reflected_pixels, "dragging did not refresh the floor reflection")
    _check(garage.camera.fov == fov and garage.camera.transform == camera_pose,
        "dragging changed the preview zoom or camera pose")
    _touch(garage, "_input", 5, drag.position, false)
    _check(garage.turntable.rotation.y != angle and COSMETICS.current("blue", profile) == previous,
        "preview drag changed a cosmetic preset or failed to turn the car")
    await create_timer(0.52).timeout
    _check(is_equal_approx(garage.turntable.rotation.y, angle) and garage.camera.fov == fov,
        "the car failed to return to the original pose at fixed zoom")
    paint.pressed.emit()
    _check(str(COSMETICS.current("blue", profile).livery_id) == "stripes", "actual stripes preset was not persisted")
    await _capture("livery-stripes")
    var stripes: Dictionary = COSMETICS.current("blue", profile)
    (garage.find_child("COLOR PALETTE", true, false) as Button).pressed.emit()
    await _frame()
    var colors: GridContainer = garage.find_child("Livery color palette", true, false)
    _check(colors.is_visible_in_tree() and colors.get_child_count() == 18, "the full color palette is unavailable")
    _check(root.get_visible_rect().encloses(footer.get_global_rect()), "palette footer goes off screen")
    var teal: Button = colors.get_node("Palette TEAL")
    _check(teal.get_global_rect().size.x >= float(garage.L.target) - 1.0,
        "the color palette swatch shrank below the target width")
    var paint_face := teal.get_theme_stylebox("normal") as StyleBoxFlat
    _check(teal.icon == null and paint_face.bg_color.is_equal_approx(Color(Color("#267A80"), T.BUTTON_OPACITY)),
        "palette color does not fill the tile at 80 percent opacity")
    teal.pressed.emit()
    var custom: Dictionary = COSMETICS.current("blue", profile)
    _check(custom.paint_color_hex == "#267A80" and custom.livery_id == stripes.livery_id
        and custom.paint_finish == stripes.paint_finish and custom.wheel_asset_id == stripes.wheel_asset_id
        and teal.button_pressed, "palette color did not save independently of stripes, finish and wheels")
    var selected_face := teal.get_theme_stylebox("pressed") as StyleBoxFlat
    _check(selected_face.border_color == T.SELECTED_EDGE and teal.get_node("Paint selected").visible,
        "selected swatch has no dark outline or selection check")
    _check(str(garage.version_label.text).contains("TEAL + STRIPES"), "the selected palette color is unnamed")
    await _capture("livery-palette")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        await RenderingServer.frame_post_draw
        var loading := BUSY.open(garage, "LOADING TRACK", false, true)
        _check(loading._floor_plate, "loading did not use the current customised Garage car")
        await _capture("custom-loading")
        loading.close()
        await _frame()
    (garage.find_child("PRESETS", true, false) as Button).pressed.emit()
    paint.pressed.emit()
    var wheel: Button = garage.find_child("Creative wheels", true, false)
    wheel.pressed.emit()
    _check(COSMETICS.current("blue", profile).wheel_asset_id != previous.wheel_asset_id,
        "Wheel cycle did not save a compatible wheel")
    var other: Dictionary = COSMETICS.current("e30", CARS.cosmetic_profile("e30"))
    garage._choose("e30")
    _check(COSMETICS.current("e30", CARS.cosmetic_profile("e30")) == other, "car switch leaked cosmetic state")
    garage._choose("blue")
    _check(str(COSMETICS.current("blue", profile).livery_id) == "stripes", "car switch lost the saved RYU-32 preset")
    var reset: Button = garage.find_child("Creative signature", true, false)
    reset.pressed.emit()
    _check(COSMETICS.is_signature(COSMETICS.current("blue", profile), profile), "Signature reset not persisted")
    (garage.find_child("Creative back", true, false) as Button).pressed.emit()
    await _frame()
    garage._choose("e30")
    (garage.find_child("TUNING & UPGRADES", true, false) as Button).pressed.emit()
    await _frame()
    var apply: Button = garage.find_child("Tuning apply", true, false)
    var original_handling: Dictionary = CARS.handling("e30").duplicate(true)
    var before: Dictionary = COSMETICS.current("e30", CARS.cosmetic_profile("e30"))
    (garage.find_child("Tuning concept WELDED", true, false) as Button).pressed.emit()
    _check(apply.disabled and not apply.tooltip_text.is_empty() and CARS.handling("e30") == original_handling,
        "future differential concept changed effective handling or enabled Apply")
    await _capture("tuning-differential")
    (garage.find_child("STEERING", true, false) as Button).pressed.emit()
    await _frame()
    _check(TUNING.steering_anchors("e30") == PackedVector2Array([Vector2(0, 35.5), Vector2(72, 22), Vector2(162, 8.5)]),
        "E30 steering curve differs from current model anchors")
    await _capture("tuning-steering")
    if garage.L.mobile and not out_dir.is_empty():
        var scroll: ScrollContainer = garage.find_child("Creative inspector scroll", true, false)
        scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
        await _capture("tuning-profile")
    _check(garage.preview == preview and COSMETICS.current("e30", CARS.cosmetic_profile("e30")) == before,
        "tuning replaced the preview or persisted an appearance")
    garage.hide()
    _check(preview.render_target_update_mode == SubViewport.UPDATE_DISABLED
        and reflection.render_target_update_mode == SubViewport.UPDATE_DISABLED, "hidden Garage kept rendering")
    (garage.find_child("Tuning test drive", true, false) as Button).pressed.emit()
    _check(str(garage.last_scene) == "res://scenes/race.tscn", "Test Drive bypassed the existing race route")
    garage.queue_free()
    await _frame()

func _run() -> void:
    if DisplayServer.get_name() == "headless":
        var size := OS.get_environment("TEST_SIZE").split("x")
        root.size = Vector2i(int(size[0]), int(size[1])) if size.size() == 2 else Vector2i(1280, 720)
    if root.size.y > root.size.x:
        T.simulated_insets = Vector4(0, 54, 0, 42)
    if not out_dir.is_empty():
        DirAccess.make_dir_recursive_absolute(out_dir)
    await _frame()
    var garage_only := OS.get_environment("GARAGE_ONLY") == "1"
    if not garage_only:
        await _node_editor()
        await _terrain_builder()
    await _garage_workspaces()
    await _frame()
    for failure in failures:
        printerr("FAIL: ", failure)
    if failures.is_empty() and garage_only:
        print("PASS: Garage palette, fixed preview, drag return and read-only tuning at ", root.size)
    elif failures.is_empty():
        print("PASS: Creative Tools layout, map gesture ownership, action gating, per-car livery and in-game read-only tuning at ", root.size)
    quit(int(not failures.is_empty()))
