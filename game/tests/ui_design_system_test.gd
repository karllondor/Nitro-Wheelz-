extends SceneTree

const BOOT = preload("res://scenes/boot.tscn")
const SIZES := [Vector2i(720,1280), Vector2i(1080,1920), Vector2i(1080,2400), Vector2i(1440,3200),
    Vector2i(1280,720), Vector2i(1920,1080), Vector2i(2560,1440), Vector2i(3440,1440), Vector2i(3840,2160)]
const PROFILES := ["AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA"]
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(condition: bool, detail: String) -> void:
    if not condition:
        failures += 1
        printerr("FAIL: ", detail)

func _frames(count: int = 4) -> void:
    for i in count:
        await process_frame

func _geometry(menu: Control) -> Array[Rect2]:
    var row := menu.find_child("Render profiles", true, false) as HBoxContainer
    var sizes: Array[Rect2] = []
    if row == null or row.get_child_count() != PROFILES.size():
        _check(false, "five profiles in one HBoxContainer")
        return sizes
    var active := 0
    for i in PROFILES.size():
        var button := row.get_child(i) as Button
        var rect := button.get_global_rect()
        var normal := button.get_theme_stylebox("normal") as NWSlantBox
        var room := rect.size.x - normal.get_minimum_size().x
        var caption := button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
            button.get_theme_font_size("font_size")).x
        _check(button.text == PROFILES[i] and button.icon == null and caption <= room + 0.5,
            "%s caption fits without an icon at %s" % [PROFILES[i], root.size])
        _check(row.get_global_rect().grow(0.5).encloses(rect), "%s is in its row at %s" % [button.text, root.size])
        if i > 0:
            _check(rect.size.is_equal_approx(sizes[0].size) and is_equal_approx(rect.position.y, sizes[0].position.y),
                "profile buttons have equal widths, heights and y positions at %s" % root.size)
        for state in ["hover", "pressed", "hover_pressed", "disabled"]:
            var face := button.get_theme_stylebox(state) as NWSlantBox
            _check(face.face_rect(rect) == normal.face_rect(rect) and face.get_minimum_size() == normal.get_minimum_size(),
                "%s %s preserves geometry" % [button.text, state])
        active += int(button.theme_type_variation == "NWSegmentOn")
        sizes.append(rect)
    _check(active == 1, "exactly one production graphics profile is selected")
    return sizes

func _key(key: Key) -> void:
    for down in [true, false]:
        var event := InputEventKey.new()
        event.keycode = key
        event.pressed = down
        root.push_input(event, true)

func _pad(button: JoyButton) -> void:
    for down in [true, false]:
        var event := InputEventJoypadButton.new()
        event.button_index = button
        event.pressed = down
        root.push_input(event, true)

func _touch(position: Vector2, pressed: bool) -> void:
    var event := InputEventScreenTouch.new()
    event.position = root.get_final_transform() * position
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()
    await _frames(2)

func _tap(control: Control) -> void:
    var point := control.get_global_rect().get_center()
    await _touch(point, true)
    await _touch(point, false)

func _new_menu(size: Vector2i) -> Control:
    root.size = size
    await _frames()
    var menu := BOOT.instantiate() as Control
    menu.set("navigate_enabled", false)
    root.add_child(menu)
    await _frames()
    return menu

func _run() -> void:
    NitroDriverProfile.set_driver_name("Design QA")
    var env = NWGraphicsSettings.env()
    NitroDevSettings.set_value("developer", "shadow_quality", env.SHADOW_QUALITY_NAMES.find("AUTO"))
    for dimensions in SIZES:
        var menu := await _new_menu(dimensions)
        menu.set("settings_tab", "graphics")
        menu.call("show_page", "settings")
        await _frames()
        var before := _geometry(menu)
        (menu.find_child("Render profile MEDIUM", true, false) as Button).pressed.emit()
        await _frames()
        var after := _geometry(menu)
        _check(before == after, "changing profile keeps geometry at %s" % dimensions)
        _check(env.shadow_quality() == env.SHADOW_QUALITY_NAMES.find("MEDIUM"), "MEDIUM is saved")
        NitroDevSettings.set_value("developer", "shadow_quality", env.SHADOW_QUALITY_NAMES.find("AUTO"))
        menu.queue_free()
        await _frames(2)

    var desktop := await _new_menu(Vector2i(1280,720))
    var first := root.gui_get_focus_owner()
    _check(first != null and not first.has_focus(true), "first Home control retains hidden keyboard focus")
    _key(KEY_DOWN)
    await _frames()
    var keyboard := root.gui_get_focus_owner()
    _check(keyboard != null and keyboard != first and keyboard.has_focus(true), "keyboard moves and displays focus")
    _pad(JOY_BUTTON_DPAD_DOWN)
    await _frames()
    var controller := root.gui_get_focus_owner()
    _check(controller != null and controller != keyboard and controller.has_focus(true), "controller moves and displays focus")
    var modal := NitroMobileModal.open(desktop, "Design QA dialog", "DELETE TRACK", "Delete the test track?", "DELETE",
        func() -> String: return "")
    _check(root.gui_get_focus_owner() == modal.get_cancel_button(), "destructive dialog initially focuses Cancel")
    _key(KEY_TAB)
    _check(root.gui_get_focus_owner() == modal.get_ok_button(), "Tab reaches Confirm")
    _key(KEY_TAB)
    _check(root.gui_get_focus_owner() == modal.get_cancel_button(), "Tab wraps within the modal")
    modal.queue_free()
    await _frames(2)
    desktop.queue_free()
    await _frames(2)

    var portrait := await _new_menu(Vector2i(720,1280))
    portrait.call("show_page", "profile")
    await _frames()
    var shirt := portrait.find_child("Look shirt", true, false) as Button
    var hair := portrait.find_child("Look hair", true, false) as Button
    var scroll := portrait.find_child("Page scroll", true, false) as ScrollContainer
    scroll.ensure_control_visible(shirt)
    await _frames()
    await _tap(shirt)
    _check(shirt.theme_type_variation == "NWTabOn" and not shirt.has_focus(true),
        "touch activates the actual player-card category without a visible focus ring")
    _check(hair.theme_type_variation == "NWTab", "another category remains neutral")
    portrait.call("show_page", "dev")
    await _frames()
    (portrait.find_child("Developer tab graphics", true, false) as Button).pressed.emit()
    await _frames()
    var options := portrait.find_child("Developer options scroll", true, false) as ScrollContainer
    var designer := portrait.find_child("Tree designer", true, false) as Button
    options.ensure_control_visible(designer)
    await _frames()
    var begin := designer.get_global_rect().get_center()
    var prior := options.scroll_vertical
    _check(prior > 50 and options.get_global_rect().has_point(begin), "Developer Graphics can reach the last action")
    await _touch(begin, true)
    var drag := InputEventScreenDrag.new()
    drag.position = root.get_final_transform() * (begin + Vector2(0, 240))
    drag.relative = root.get_final_transform().basis_xform(Vector2(0, 240))
    Input.parse_input_event(drag)
    Input.flush_buffered_events()
    await _frames(2)
    await _touch(begin + Vector2(0, 240), false)
    _check(options.scroll_vertical < prior and str(portrait.get("last_scene")) == "",
        "a drag starting on a Developer action scrolls without activating it")
    portrait.queue_free()
    await _frames(2)
    if failures == 0:
        print("PASS: equal Graphics rows in nine viewports; native keyboard and controller focus; portrait tap and scroll distinction")
    quit(int(failures > 0))
