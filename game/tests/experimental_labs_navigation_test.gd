extends SceneTree
## Exercises the Developer lab entry scenes without production track/save changes.

const Crossover = preload("res://scenes/labs/crossover_pass.tscn")
const Touge = preload("res://scenes/touge_markings_barriers_lab.tscn")
const Navigation = preload("res://scripts/ui/lab_navigation.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")

var failures: Array[String] = []
var returns := 0


func _initialize() -> void:
    call_deferred("_run")


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures.append(description)
        printerr("FAIL: ", description)


func _run() -> void:
    var previous_page: Variant = ProjectSettings.get_setting("nitro/boot_page")
    var previous_mode := T.mode_override
    var previous_insets := T.simulated_insets
    root.size = Vector2i(390, 844)
    T.mode_override = "mobile"
    T.simulated_insets = Vector4(12, 24, 12, 22)
    await _crossover()
    await _touge()
    await _escape()
    T.mode_override = previous_mode
    T.simulated_insets = previous_insets
    ProjectSettings.set_setting("nitro/boot_page", previous_page)
    if failures.is_empty():
        print("PASS: experimental labs return to Developer, mobile/keyboard input, and front/rear deck light masks")
    quit(0 if failures.is_empty() else 1)


func _navigation(scene: Node, nav: Navigation) -> void:
    nav.navigate_enabled = false
    _check(scene.is_in_group("own_go_back"), "lab owns Android BACK")
    var rect := nav.back_button.get_global_rect()
    _check(root.get_visible_rect().encloses(rect), "visible return fits portrait viewport")
    _check(rect.size.x >= 44.0 and rect.size.y >= 44.0, "return keeps a mobile touch target")
    _check(nav.status_label.position.y >= rect.end.y, "return does not cover lab status")


func _crossover() -> void:
    var lab = Crossover.instantiate()
    lab.force_touch_controls = true
    lab.structures = false
    root.add_child(lab)
    current_scene = lab
    lab.set_physics_process(false)
    await physics_frame
    _navigation(lab, lab.navigation)
    _check(lab.touch != null, "Crossover retains mobile controls")
    for id in ["high-deck", "low-pass"]:
        lab.place(lab.adapter.route.frame(id, 0.5), 1)
        lab.drive(1.0 / 60.0, 0.0, 0.0, 1.0, 0.0)
        var expected: int = lab.World.COMMON | lab.World.receiver(lab.contact.layer_id)
        _check(lab.lamps.spots.size() == 2 and lab.lamps.rear_spots.size() == 2, "both pairs are installed")
        for light in lab.lamps.spots + lab.lamps.rear_spots:
            _check(light.light_cull_mask == expected, "front/rear lights stay on " + id)
    returns = 0
    lab.navigation.return_requested.connect(func(): returns += 1)
    lab.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
    lab.navigation.back_button.pressed.emit()
    _check(returns == 1, "duplicate Android/button return is idempotent")
    _check(lab.navigation.last_scene == Navigation.BOOT_SCENE
        and ProjectSettings.get_setting("nitro/boot_page") == "dev", "Android BACK requests Developer")
    current_scene = null
    lab.queue_free()
    await process_frame


func _touch(touch: NitroRaceTouch, index: int, point: Vector2, pressed: bool) -> void:
    var event := InputEventScreenTouch.new()
    event.index = index
    event.position = point
    event.pressed = pressed
    touch._input(event)


func _touge() -> void:
    var lab = Touge.instantiate()
    lab.force_touch_controls = true
    lab.features = false
    root.add_child(lab)
    current_scene = lab
    lab.set_physics_process(false)
    await physics_frame
    _navigation(lab, lab.navigation)
    _check(lab.touch != null, "Touge has mobile driving controls")
    var geo: Dictionary = lab.touch._layout()
    var gas: Vector2 = Rect2(geo.gas).get_center()
    var start: Vector2 = lab.model.position
    _touch(lab.touch, 0, gas, true)
    for i in 12:
        lab._physics_process(1.0 / 60.0)
    _check(lab.model.position.distance_to(start) > 0.001, "touch GAS drives the real lab model")
    var stick: Vector2 = Vector2(geo.joystick_center) + Vector2(float(geo.joystick_radius) * 0.5, 0)
    _touch(lab.touch, 1, stick, true)
    _touch(lab.touch, 2, Rect2(geo.drift).get_center(), true)
    _check(lab.touch.throttle > 0.0 and lab.touch.steer > 0.0 and lab.touch.handbrake > 0.0,
        "independent fingers support gas, steering and drift together")
    for i in 3:
        _touch(lab.touch, i, Vector2.ZERO, false)
    _check(lab.touch.throttle == 0.0 and lab.touch.handbrake == 0.0, "touch release clears pedals")
    var overhead: bool = lab._overhead
    _touch(lab.touch, 3, Rect2(geo.camera).get_center(), true)
    _touch(lab.touch, 3, Vector2.ZERO, false)
    _check(lab._overhead != overhead, "touch CAM changes view")
    _touch(lab.touch, 4, Rect2(geo.pause).get_center(), true)
    _touch(lab.touch, 4, Vector2.ZERO, false)
    _check(lab._paused and not lab.is_physics_processing(), "touch PAUSE stops lab driving")
    _touch(lab.touch, 4, Rect2(geo.pause).get_center(), true)
    _touch(lab.touch, 4, Vector2.ZERO, false)
    _check(not lab._paused and lab.is_physics_processing(), "touch PAUSE resumes lab driving")
    lab.set_physics_process(false)
    lab.restart()
    lab.set_physics_process(false)
    start = lab.model.position
    Input.action_press("throttle")
    for i in 12:
        lab._physics_process(1.0 / 60.0)
    Input.action_release("throttle")
    _check(lab.model.position.distance_to(start) > 0.001, "keyboard throttle is preserved alongside touch")
    lab.navigation.back_button.pressed.emit()
    _check(lab.navigation.last_scene == Navigation.BOOT_SCENE
        and ProjectSettings.get_setting("nitro/boot_page") == "dev", "visible BACK requests Developer")
    current_scene = null
    lab.queue_free()
    await process_frame


func _escape() -> void:
    var scene := Node.new()
    var nav := Navigation.new()
    nav.navigate_enabled = false
    root.add_child(scene)
    current_scene = scene
    scene.add_child(nav)
    var event := InputEventAction.new()
    event.action = "ui_cancel"
    event.pressed = true
    nav._unhandled_input(event)
    _check(nav.last_scene == Navigation.BOOT_SCENE, "Escape/controller cancel requests Developer")
    current_scene = null
    scene.queue_free()
    await process_frame
