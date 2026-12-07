extends CanvasLayer
signal reset_car
signal change_camera
var status := Label.new()

func setup() -> void:
    var panel := PanelContainer.new()
    panel.position = Vector2(16, 14)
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
        if caption == "Kamera":
            button.pressed.connect(func(): change_camera.emit())
        else:
            button.pressed.connect(func(): reset_car.emit())
    if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
        _touch("◀", "steer_left", 0.09)
        _touch("▶", "steer_right", 0.25)
        _touch("DRIFT", "handbrake", 0.58)
        _touch("HAM.", "brake", 0.75)
        _touch("GAZ", "throttle", 0.92)
    else:
        var help := Label.new()
        help.text = "W/S · gaz/hamulec    A/D · skręt    Spacja · ręczny"
        help.add_theme_font_size_override("font_size", 15)
        stack.add_child(help)

func _touch(caption: String, action: String, fraction: float) -> void:
    var base := Control.new()
    add_child(base)
    base.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    base.anchor_left = fraction
    base.anchor_right = fraction
    base.offset_top = -132
    base.offset_left = -48
    base.offset_right = 48
    base.offset_bottom = -36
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
    touch.action = action
    touch.passby_press = true
    touch.shape = CircleShape2D.new()
    touch.shape.radius = 48
    touch.position = Vector2(48, 48)
    touch.shape_centered = false
    base.add_child(touch)
