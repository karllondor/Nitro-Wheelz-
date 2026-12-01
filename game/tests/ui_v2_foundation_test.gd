extends SceneTree
## Focused test: no gameplay, real device or export claims.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const TH = preload("res://scripts/ui/v2/nw_theme.gd")
const L = preload("res://scripts/ui/v2/nw_layout.gd")
const C = preload("res://scripts/ui/v2/nw_components.gd")
const SHOWCASE = preload("res://scenes/dev/ui_v2_showcase.tscn")

func _initialize() -> void:
    call_deferred("_run")

func _fail(reason: String) -> void:
    printerr("FAIL: UI v2 foundation: "+reason)
    quit(1)

func _run() -> void:
    # Exact design token and contrast sanity checks.
    if T.CARBON.to_html(false) != "10121b" or T.ACTION.to_html(false) != "ff8200":
        _fail("design palette changed")
        return
    for fill in [T.DEFAULT_FILL,T.ACTION_FILL,T.DANGER_FILL]:
        if T.contrast(T.TEXT,fill) < 4.5:
            _fail("button text contrast")
            return
    if T.contrast(T.CONTROL_EDGE,T.DEFAULT_FILL) < 3.0 or T.contrast(T.TEXT,T.ACTION_FILL) < 3.0:
        _fail("control or focus contrast")
        return
    # Safe inset conversion: 100px left and 50px right at 2x scale.
    var e: Vector4 = L.safe_insets(Vector2(1000,450),Rect2(0,0,2000,900),Rect2(100,0,1850,900))
    if not e.is_equal_approx(Vector4(50,0,25,0)):
        _fail("safe area conversion")
        return
    if L.safe_insets(Vector2(1000,450),Rect2(0,0,2000,900),Rect2(0,0,0,0)) != Vector4.ZERO:
        _fail("invalid safe area fallback")
        return
    var cases: Array = [
        [Vector2(1280,960),Vector2(800,600),"pc",160.0],
        [Vector2(1280,720),Vector2(1920,1080),"pc",160.0],
        [Vector2(1280,720),Vector2(2560,1440),"web",160.0],
        [Vector2(1600,720),Vector2(2400,1080),"mobile",420.0],
        [Vector2(1280,720),Vector2(1280,720),"mobile",160.0],
        [Vector2(720,1280),Vector2(720,1280),"mobile",160.0]
    ]
    for spec in cases:
        for scale in [0.8,1.0,1.2]:
            var m: Dictionary = L.metrics_for(spec[0],spec[1],spec[2],spec[3],Vector4.ZERO,scale)
            if float(m["unit"]) <= 0 or float(m["usable_width"]) <= 0 or int(m["columns"]) not in [1,2]:
                _fail("invalid responsive metrics")
                return
            if spec[2] == "mobile":
                var physical: float = float(m["row"])*float(m["stretch"])
                if physical+0.01 < T.TOUCH_DP*float(m["density_estimate"]):
                    _fail("estimated touch target reduced below 48dp")
                    return
    for u in [0.6,1.0,1.8]:
        var theme: Theme = TH.build(u)
        for type in [&"Button",TH.PRIMARY,TH.DANGER]:
            for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
                if not theme.has_stylebox(state,type):
                    _fail("missing state "+state)
                    return
            var focus: StyleBoxFlat = theme.get_stylebox("focus",type) as StyleBoxFlat
            if focus.draw_center or focus.border_width_left < 1:
                _fail("focus overlay hides face")
                return
    var scene: Control = SHOWCASE.instantiate() as Control
    root.add_child(scene)
    await process_frame
    await process_frame
    var buttons: Array[Node] = scene.find_children("*","Button",true,false)
    if buttons.size() < 7 or scene.theme == null:
        _fail("showcase missing controls or theme")
        return
    var primary: Button
    var disabled: Button
    var danger: Button
    for node in buttons:
        var b: Button = node as Button
        if b.text == "DRIFT NOW":
            primary = b
        elif b.text == "UNAVAILABLE":
            disabled = b
        elif b.text == "DELETE EXAMPLE":
            danger = b
    if primary == null or disabled == null or danger == null or not disabled.disabled or primary.icon == null:
        _fail("native control state/icon wiring")
        return
    if primary.custom_minimum_size.y <= 0 or primary.focus_next.is_empty():
        _fail("action layout or focus missing")
        return
    # Exercise real signal wiring, not a fake gameplay action. Hardware
    # pointer/keyboard/controller dispatch must be tested separately.
    primary.pressed.emit()
    if int(scene.get("_activation_count")) != 1:
        _fail("primary callback")
        return
    danger.grab_focus()
    danger.pressed.emit()
    await process_frame
    var modal: Control = scene.get("_modal")
    if not is_instance_valid(modal) or not modal.is_in_group("nitro_modal"):
        _fail("confirmation not opened")
        return
    if primary.focus_mode != Control.FOCUS_NONE:
        _fail("background focus is not suppressed")
        return
    modal.call("cancel")
    await process_frame
    await process_frame
    if scene.get("_modal") != null or get_nodes_in_group("nitro_modal").size() != 0:
        _fail("cancel did not close overlay")
        return
    if primary.focus_mode != Control.FOCUS_ALL:
        _fail("focus mode not restored")
        return
    if int(scene.get("_activation_count")) != 2:
        _fail("cancel callback")
        return
    scene.queue_free()
    await process_frame
    print("PASS: UI v2 tokens, contrast, responsive estimates, theme states, showcase callbacks and confirmation cancellation")
    print("NOT RUN: physical touch, controller, desktop/Web renders or hardware performance")
    quit(0)
