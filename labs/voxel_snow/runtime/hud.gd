extends CanvasLayer
signal reset_car
signal change_camera
signal new_run(spacing: float, method: String, with_collision: bool, measure: bool)
var result := Label.new()
var settings := VBoxContainer.new()
var sizes := OptionButton.new()
var methods := OptionButton.new()
var collider := CheckBox.new()
var status := Label.new()

func setup() -> void:
    var panel := PanelContainer.new()
    panel.position = Vector2(16, 14)
    if OS.has_feature("mobile"):
        panel.position = Vector2(28, 112)
        panel.scale = Vector2(1.4, 1.4)
    var box := StyleBoxFlat.new()
    box.bg_color = Color(0.038, 0.068, 0.10, 0.90)
    box.set_corner_radius_all(7)
    box.content_margin_left = 14
    box.content_margin_right = 14
    box.content_margin_top = 9
    box.content_margin_bottom = 9
    panel.add_theme_stylebox_override("panel", box)
    add_child(panel)
    var stack := VBoxContainer.new()
    panel.add_child(stack)
    var title := Label.new()
    title.text = "NITRO   /   VOXEL SNOW"
    title.add_theme_color_override("font_color", Color("9feaf5"))
    stack.add_child(title)
    stack.add_child(status)
    var row := HBoxContainer.new()
    stack.add_child(row)
    for caption in ["Kamera", "Powrót na śnieg"]:
        var button := Button.new()
        button.text = caption
        row.add_child(button)
        _mobile_button(button)
        if caption == "Kamera":
            button.pressed.connect(func(): change_camera.emit())
        else:
            button.pressed.connect(func(): reset_car.emit())
    var setup_button := Button.new()
    setup_button.text = "Ustawienia LAB"
    row.add_child(setup_button)
    _mobile_button(setup_button)
    if OS.has_feature("android"):
        _report_touch_target("SNOW_SETTINGS_UV", setup_button)
    setup_button.pressed.connect(func(): settings.visible = not settings.visible)
    stack.add_child(settings)
    settings.hide()
    for caption in ["160 mm", "80 mm", "40 mm"]:
        sizes.add_item(caption)
    sizes.select(1)
    for caption in ["Raz na klatkę", "Po każdym kole"]:
        methods.add_item(caption)
    for pair in [["Woksel", sizes], ["Aktualizacja", methods]]:
        var option_row := HBoxContainer.new()
        var label := Label.new()
        label.text = pair[0]
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        settings.add_child(option_row)
        option_row.add_child(label)
        option_row.add_child(pair[1])
    collider.text = "Przebudowuj kolizję śniegu"
    settings.add_child(collider)
    for measure: bool in [false, true]:
        var run := Button.new()
        run.text = "Pomiar · nowy śnieg" if measure else "Jazda · nowy śnieg"
        settings.add_child(run)
        _mobile_button(run)
        run.pressed.connect(start_selected.bind(measure))
        if measure and OS.has_feature("android"):
            settings.visibility_changed.connect(_report_touch_target.bind("SNOW_TRIAL_UV", run))
    stack.add_child(result)
    result.add_theme_font_size_override("font_size", 14)
    result.hide()
    if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
        _touch("◀", "steer_left", 0.09)
        _touch("▶", "steer_right", 0.25)
        _touch("DRIFT", "handbrake", 0.58)
        _touch("HAM.", "brake", 0.75)
        _touch("GAZ", "throttle", 0.92)
        _touch("POMIAR", "", 0.92, -284)
    else:
        var help := Label.new()
        help.text = "W/S · gaz/hamulec    A/D · skręt    Spacja · ręczny"
        help.add_theme_font_size_override("font_size", 15)
        stack.add_child(help)

# Android delivers real screen contacts directly to the LAB controls, the same
# route the pedals use. Keep GUI keyboard/controller activation on the Button.
func _mobile_button(button: Button) -> void:
    if not OS.has_feature("mobile"):
        return
    button.custom_minimum_size.y = 56
    button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var touch := TouchScreenButton.new()
    var bounds := RectangleShape2D.new()
    touch.shape = bounds
    touch.shape_centered = false
    button.add_child(touch)
    var fit := func():
        bounds.size = button.size.max(Vector2.ONE)
        touch.position = button.size * 0.5
    button.resized.connect(fit)
    fit.call()
    touch.released.connect(button.pressed.emit)

func start_selected(measure: bool) -> void:
    settings.hide()
    result.hide()
    new_run.emit([0.16, 0.08, 0.04][sizes.selected], ["frame", "wheel"][methods.selected], collider.button_pressed, measure)

func _touch(caption: String, action: String, fraction: float, top := -132) -> void:
    var base := Control.new()
    add_child(base)
    base.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    base.anchor_left = fraction
    base.anchor_right = fraction
    base.offset_top = top
    base.offset_left = -48
    base.offset_right = 48
    base.offset_bottom = top + 96
    base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var circle := Panel.new()
    var bg := StyleBoxFlat.new()
    bg.bg_color = Color(0.03, 0.08, 0.12, 0.78)
    bg.border_color = Color("9feaf5")
    bg.set_border_width_all(2)
    bg.set_corner_radius_all(48)
    circle.add_theme_stylebox_override("panel", bg)
    base.add_child(circle)
    circle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var label := Label.new()
    label.text = caption
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    circle.add_child(label)
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var touch := TouchScreenButton.new()
    if not action.is_empty():
        touch.action = action
    touch.passby_press = not action.is_empty()
    touch.shape = CircleShape2D.new()
    touch.shape.radius = 48
    touch.position = Vector2(48, 48)
    touch.shape_centered = false
    base.add_child(touch)
    if action.is_empty():
        touch.released.connect(start_selected.bind(true))
        if OS.has_feature("android"):
            _report_touch_target("SNOW_QUICK_UV", touch)
    elif action == "throttle" and OS.has_feature("android"):
        _report_touch_target("SNOW_GAS_UV", touch)

func _report_touch_target(marker: String, item: CanvasItem) -> void:
    if not item.is_visible_in_tree():
        return
    await get_tree().process_frame
    await get_tree().process_frame
    var rect := get_viewport().get_visible_rect()
    var local := Vector2.ZERO
    if item is Control:
        local = (item as Control).size * 0.5
    var point := item.get_global_transform_with_canvas() * local
    var unit := (point - rect.position) / rect.size
    print(marker, " ", JSON.stringify([unit.x, unit.y]))
