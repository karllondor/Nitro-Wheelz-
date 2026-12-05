extends SceneTree
## Run from a disposable checkout with garage-creative-workspaces.patch applied.
const GARAGE = preload("res://scenes/garage.tscn")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const WORK = preload("res://scripts/ui/v2/creative/workspace.gd")
var failures := 0

func _initialize():
    run.call_deferred()

func check(ok: bool, detail: String):
    if not ok:
        failures += 1
        printerr("FAIL: ", detail)

func frames():
    for i in 5:
        await process_frame

func click(b: Button, target_x: float = 0.5):
    if b == null or not b.is_visible_in_tree():
        check(false, "missing button")
        return
    var parent := b.get_parent()
    while parent != null:
        if parent is ScrollContainer:
            parent.ensure_control_visible(b)
            await frames()
            break
        parent = parent.get_parent()
    var rect := b.get_global_rect()
    var pt := rect.position + rect.size * Vector2(target_x, 0.5)
    var motion := InputEventMouseMotion.new()
    motion.position = pt
    root.push_input(motion, true)
    await process_frame
    for down in [true, false]:
        var ev := InputEventMouseButton.new()
        ev.position = pt
        ev.button_index = MOUSE_BUTTON_LEFT
        ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
        ev.pressed = down
        root.push_input(ev, true)
        await process_frame
    await frames()

func run():
    var garage = GARAGE.instantiate()
    root.add_child(garage)
    for dims in [Vector2i(360, 800), Vector2i(390, 844), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
        T.simulated_insets = Vector4(12, 48, 18, 32) if dims.y > dims.x else Vector4.ZERO
        root.size = dims
        await frames()
        for route in ["LIVERY EDITOR", "TUNING & UPGRADES"]:
            await click(garage.find_child(route, true, false))
            if garage.creative_page == "":
                check(false, "click did not open " + route + " at " + str(dims))
                continue
            var heading := garage.find_child("Editor heading", true, false) as Control
            var back: Button = garage.creative_back
            var help := garage.find_child("HELP", true, false) as Button
            var layout := WORK.editor_layout(root)
            var inset: Vector4 = layout.safe
            var safe := root.get_visible_rect().grow_individual(-inset.x, -inset.y, -inset.z, -inset.w)
            for b: Button in [back, help]:
                var rect := b.get_global_rect()
                var face := b.get_theme_stylebox("normal") as StyleBoxFlat
                var diameter := rect.size.x + face.expand_margin_left + face.expand_margin_right if face != null else 0.0
                check(safe.encloses(rect) and rect.size.is_equal_approx(Vector2.ONE * float(layout.target))
                    and face != null and face.corner_radius_top_left >= floori(diameter * 0.5)
                    and diameter >= rect.size.x * 0.80 and diameter <= rect.size.x * 0.85
                    and is_equal_approx(rect.get_center().y, heading.get_global_rect().get_center().y - 3.0 * float(layout.u))
                    and not rect.intersects(heading.get_global_rect()), route + " raised round face and full safe target")
            if route == "TUNING & UPGRADES":
                var drive := garage.find_child("Tuning test drive", true, false) as Button
                var apply := garage.find_child("Tuning apply", true, false) as Button
                check(apply.disabled and drive.size.is_equal_approx(apply.size)
                    and safe.encloses(drive.get_global_rect()), "equal tuning actions in safe area")
            await click(help, 0.96)
            check(garage.has_node("Editor list dialog"), route + " Help opens")
            var sys := root.get_node("AndroidBack")
            sys.forget_last_back()
            check(sys.handle_back() == "modal", route + " system Back closes Help")
            await frames()
            await click(back, 0.04)
            check(garage.creative_page == "", route + " Back returns to Garage")
    if failures == 0:
        print("PASS: Garage proposal raised headers, invisible Help and Back edges and equal Tuning actions at five viewport sizes")
    quit(int(failures > 0))
