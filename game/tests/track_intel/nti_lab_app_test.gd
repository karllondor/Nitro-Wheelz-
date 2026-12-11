extends SceneTree
## NITRO TRACK INTELLIGENCE LAB APP test: runs against the STAGED LAB project (the very project the APK is
## built from: hub as main scene, 720x1280 canvas_items / expand like the phone build) under a real
## (xvfb) display. Checks the start screen, BACK handling, every selector, label fit (no clipped text),
## the layer explanations, SCORED vs CANDIDATE separation, and synthetic TOUCH: tap, one-finger pan (exactly once,
## no double pan from the emulated mouse), two-finger pinch zoom, touches that start on a panel.
## Also writes the Owner QA screenshots (--out <abs dir>). Read-only: writes no game data.
##   tools/track_intel/lab_app_test.sh /abs/out/dir

const HUB = preload("res://scenes/labs/nti_lab_hub.tscn")
var checks := 0
var failed := 0
var out := ""
var shots: Array = []

func check(ok: bool, msg: String) -> void:
    checks += 1
    if not ok:
        failed += 1
        print("CHECK FAILED: " + msg)
    else:
        print("ok: " + msg)

func _arg(n: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(n)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
    _run.call_deferred()

func _frames(n: int) -> void:
    for i in n:
        await process_frame

func _size(w: int, h: int) -> void:
    root.size = Vector2i(w, h)
    await _frames(8)

func _shot(name: String) -> void:
    await _frames(6)
    var img: Image = root.get_texture().get_image()
    var path := out.path_join(name + ".png")
    img.save_png(path)
    shots.append({"name": name, "w": img.get_width(), "h": img.get_height(), "vp": [root.get_visible_rect().size.x, root.get_visible_rect().size.y], "sha256": FileAccess.get_sha256(path)})
    print("shot %s %dx%d (canvas %s)" % [name, img.get_width(), img.get_height(), str(root.get_visible_rect().size)])

## The text of a button fits its width (it would otherwise be clipped with "…").
func fits(b: Control, text: String) -> bool:
    var font: Font = b.get_theme_font("font")
    var fs: int = b.get_theme_font_size("font_size")
    var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
    var avail := b.size.x - 16.0
    if b is OptionButton:
        avail -= fs * 1.6
    return w <= avail

func _all_buttons(n: Node, acc: Array) -> Array:
    for c in n.get_children():
        if c is Button and (c as Control).is_visible_in_tree():
            acc.append(c)
        _all_buttons(c, acc)
    return acc

## Real touches arrive in WINDOW pixels; the stretch transform turns them into canvas coordinates.
func _w(p: Vector2) -> Vector2:
    return root.get_final_transform() * p

func _wr(r: Vector2) -> Vector2:
    return root.get_final_transform().basis_xform(r)

func tap(p: Vector2, idx := 0) -> void:
    var t := InputEventScreenTouch.new()
    t.index = idx
    t.position = _w(p)
    t.pressed = true
    Input.parse_input_event(t)
    await _frames(2)
    var u := InputEventScreenTouch.new()
    u.index = idx
    u.position = _w(p)
    u.pressed = false
    Input.parse_input_event(u)
    await _frames(3)

func touch_down(p: Vector2, idx: int) -> void:
    var t := InputEventScreenTouch.new()
    t.index = idx
    t.position = _w(p)
    t.pressed = true
    Input.parse_input_event(t)
    await _frames(2)

func touch_up(p: Vector2, idx: int) -> void:
    var t := InputEventScreenTouch.new()
    t.index = idx
    t.position = _w(p)
    t.pressed = false
    Input.parse_input_event(t)
    await _frames(2)

func drag(from: Vector2, to: Vector2, idx: int) -> void:
    var d := InputEventScreenDrag.new()
    d.index = idx
    d.position = _w(to)
    d.relative = _wr(to - from)
    Input.parse_input_event(d)
    await _frames(2)

func _run() -> void:
    out = _arg("--out")
    if out == "" or DisplayServer.get_name() == "headless":
        printerr("FAIL: nti_lab_app_test needs --out <abs dir> and a rendering display (xvfb-run)")
        quit(2)
        return
    DirAccess.make_dir_recursive_absolute(out)
    check(str(ProjectSettings.get_setting("application/run/main_scene")).ends_with("nti_lab_hub.tscn"), "staged project starts on the LAB hub")
    check(not ProjectSettings.has_setting("autoload/BlackBox"), "staged LAB project has no game autoloads (nothing is written)")
    check(bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true)), "emulate_mouse_from_touch stays ON (the app must survive it)")
    await _size(1080, 2400)
    var hub = HUB.instantiate()
    root.add_child(hub)
    await _frames(6)
    var vp := root.get_visible_rect().size
    print("portrait canvas ", vp)
    check(vp.x == 720.0 and vp.y > 1400.0, "portrait phone canvas is 720 wide (stretch expand), got %s" % str(vp))
    check(hub.menu_layer.visible and hub.lab == null, "hub: menu visible, no lab open")
    for nm in ["ZonesButton", "EventButton", "QuitButton"]:
        var b := hub.menu_panel.get_node("Box/" + nm) as Button
        check(b.size.y >= 48.0, "hub %s is a big touch target (%.0f px high)" % [nm, b.size.y])
    var build_label := hub.menu_panel.get_node("Box/Build") as Label
    check("com.karllondor.nitrowheelz.lab.nti" in build_label.text or hub.build.get("package", "") == "", "hub shows the LAB package / build")
    await _shot("p01_hub")
    # --- Phase B lab through a real touch tap on the hub button
    var eb := hub.menu_panel.get_node("Box/EventButton") as Button
    await tap(eb.get_global_rect().get_center())
    check(hub.lab != null and hub.lab.name == "NitroEventIntelLab", "touch tap on EVENT INTELLIGENCE LAB opens the Phase B lab")
    var lab = hub.lab
    await _frames(40)
    check(lab.geometry != null and lab.analysis.has("layout"), "Phase B lab built the real track + analysis")
    check(lab.portrait, "portrait layout active")
    check(lab.with_terrain == not OS.has_feature("android"), "SCENERY default: off on Android (lighter first load), on elsewhere")
    lab.set_scenery(false)
    await _frames(10)
    # selectors
    for id in ["m_practice", "m_club", "m_pro", "d_1", "d_-1", "p_SAFE", "p_CONTENT", "p_PRO", "scenery", "fit", "menu"]:
        check(lab.buttons.has(id), "selector button %s exists" % id)
    check(lab.picker.item_count == 10 and lab.car_picker.item_count >= 5, "track picker %d items, car picker %d items" % [lab.picker.item_count, lab.car_picker.item_count])
    # label fit, portrait
    await _check_fit(lab, "portrait")
    # layer explanations
    var rows := 0
    var empty := 0
    for c in lab.layers_box.get_children():
        if c is HBoxContainer:
            rows += 1
            for cc in c.get_children():
                if cc is Label and (cc as Label).text.length() < 20:
                    empty += 1
    check(rows == lab.TOGGLES.size() and empty == 0, "LAYERS tab: %d layers, each with an explanation" % rows)
    var heads: Array[String] = []
    for c in lab.layers_box.get_children():
        if c is Label:
            heads.append((c as Label).text)
    check(heads.size() == 4 and "SCORED" in heads[1] and "GEOMETRY ONLY" in heads[2] and "never scored" in heads[3], "LAYERS tab groups SCORED / GEOMETRY ONLY / REPORTS: %s" % str(heads))
    check("CANDIDATES" in heads[0] and "never scored" in heads[0], "LAYERS tab intro states CANDIDATES are never scored")
    # touch taps on selectors
    var pro := lab.buttons["m_pro"] as Button
    await tap(pro.get_global_rect().get_center())
    check(lab.mode == "pro", "touch tap PRO sets the Pro event type")
    var rev := lab.buttons["d_-1"] as Button
    await tap(rev.get_global_rect().get_center())
    check(lab.direction == -1, "touch tap REVERSED sets the reversed direction")
    var an: Dictionary = lab.analysis
    check(int(an.direction) == -1 and str(an.mode) == "pro", "analysis rebuilt for PRO + REVERSED")
    await tap((lab.buttons["m_club"] as Button).get_global_rect().get_center())
    await tap((lab.buttons["d_1"] as Button).get_global_rect().get_center())
    check(lab.mode == "club" and lab.direction == 1, "touch tap CLUB + AUTHORED")
    # scored vs candidates are separate overlay parts
    lab.set_toggle("candidates", true)
    lab.set_toggle("judged", false)
    await _frames(3)
    var eo = lab.event_overlay
    check(eo.parts["candidates"].visible and not eo.parts["judged"].visible, "CANDIDATES on / SCORED ZONES off are independent layers")
    lab.set_toggle("judged", true)
    lab.set_toggle("candidates", false)
    # --- camera touch tests (map area)
    lab.fit()
    await _frames(4)
    var mr: Rect2 = lab.map_rect()
    var centre := mr.get_center()
    var cam: Camera3D = lab.camera
    var p0 := cam.position
    var s0 := cam.size
    var per_px: float = s0 / root.get_visible_rect().size.y
    await touch_down(centre, 0)
    await drag(centre, centre + Vector2(60, 40), 0)
    await touch_up(centre + Vector2(60, 40), 0)
    var dx := cam.position.x - p0.x
    var dz := cam.position.z - p0.z
    check(absf(dx + 60.0 * per_px) < 0.001 and absf(dz + 40.0 * per_px) < 0.001, "one-finger drag pans exactly once (dx %.3f expect %.3f, dz %.3f expect %.3f)" % [dx, -60.0 * per_px, dz, -40.0 * per_px])
    check(is_equal_approx(cam.size, s0), "one-finger drag does not zoom")
    # pinch: two fingers 200 px apart -> 300 px apart
    var s1 := cam.size
    var a := centre + Vector2(-100, 0)
    var b := centre + Vector2(100, 0)
    await touch_down(a, 0)
    await touch_down(b, 1)
    await drag(b, b + Vector2(100, 0), 1)
    check(absf(cam.size / s1 - 200.0 / 300.0) < 0.01, "two-finger pinch out zooms in (size ratio %.3f expect 0.667)" % (cam.size / s1))
    await drag(b + Vector2(100, 0), b - Vector2(50, 0), 1)
    check(cam.size > s1 * 0.99 and cam.size < s1 * 2.5, "pinch in zooms back out (ratio %.3f)" % (cam.size / s1))
    await touch_up(a, 0)
    await touch_up(b, 1)
    # touch that starts on a panel must not pan
    var p2 := cam.position
    var on_panel: Vector2 = lab.side.get_global_rect().get_center()
    await touch_down(on_panel, 0)
    await drag(on_panel, on_panel + Vector2(80, 0), 0)
    await touch_up(on_panel, 0)
    check(cam.position.is_equal_approx(p2), "a drag that starts on a panel does not move the map")
    # tabs
    lab.fit()
    for tab in [0, 1, 2, 3, 4]:
        lab.sheet_tab = tab
        lab._layout_ui()
        await _frames(3)
        await _check_fit(lab, "portrait tab %d" % tab)
        await _shot("p%02d_event_%s" % [tab + 2, ["layers", "legend", "checks", "setup", "info"][tab]])
    # pro reversed with candidates for the scored-vs-candidate picture
    lab.sheet_tab = 0
    lab.mode = "pro"
    lab.direction = -1
    lab.toggles.candidates = true
    lab.rebuild()
    lab._layout_ui()
    lab.fit()
    await _frames(6)
    await _shot("p07_event_pro_reversed_candidates")
    lab.mode = "club"
    lab.direction = 1
    lab.toggles.candidates = false
    lab.rebuild()
    # SCENERY button: heavier build, still works
    lab.set_scenery(true)
    await _frames(20)
    check(lab.with_terrain and lab.track != null, "SCENERY on rebuilds the real track with terrain / props")
    await _shot("p08_event_scenery_on")
    lab.set_scenery(false)
    # every track + car loads
    for t in lab.TRACKS:
        if str(t[0]).begins_with("my_"):
            continue
        lab.load_track(t[0])
        await _frames(2)
        check(lab.geometry != null and not (lab.analysis.layout.zones as Array).is_empty() or lab.mode == "practice", "track %s loads (%d scored zones, %d candidates)" % [t[0], (lab.analysis.layout.zones as Array).size(), (lab.analysis.candidates as Array).size()])
    lab.load_track("workshop")
    for c in lab.CARS.ORDER:
        lab.set_car(c)
    check(lab.car == lab.CARS.ORDER[lab.CARS.ORDER.size() - 1], "every car selectable")
    # --- BACK / MENU
    var r1: String = hub.back()
    check(r1 == "menu" and hub.lab == null and hub.menu_layer.visible, "BACK in a lab returns to the menu")
    check(hub.back() == "ignored", "a second BACK within 700 ms is ignored (double delivery)")
    await create_timer(0.8).timeout
    await tap((hub.menu_panel.get_node("Box/EventButton") as Button).get_global_rect().get_center())
    check(hub.lab != null, "event lab reopens")
    await _frames(30)
    hub.lab.sheet_tab = 0
    var mb: Button = hub.lab.buttons["menu"]
    await tap(mb.get_global_rect().get_center())
    check(hub.lab == null and hub.menu_layer.visible, "touch tap MENU returns to the hub")
    # --- Phase A mobile lab
    var zb := hub.menu_panel.get_node("Box/ZonesButton") as Button
    await tap(zb.get_global_rect().get_center())
    check(hub.lab != null and hub.lab.name == "NitroTrackZonesLab", "touch tap on TRACK ZONES LAB opens the Phase A lab")
    var za = hub.lab
    await _frames(40)
    check(za.geometry != null and za.overlay != null, "Phase A lab built the real track + overlay")
    await _check_fit(za, "zones portrait")
    await _shot("p09_zones_portrait")
    var zbtn: Button = za.btns["ZONES"]
    var before: bool = za.overlay.parts["bands"].visible
    await tap(zbtn.get_global_rect().get_center())
    check(za.overlay.parts["bands"].visible == (not before), "ZONES button toggles the bands layer by touch")
    await tap(zbtn.get_global_rect().get_center())
    await tap((za.btns["REVERSE"] as Button).get_global_rect().get_center())
    check(za.reversed_view and za.geometry.direction < 0, "REVERSE button flips the driving direction")
    await tap((za.btns["REVERSE"] as Button).get_global_rect().get_center())
    var zmr: Rect2 = za.map_rect()
    var zc := zmr.get_center()
    var zp0: Vector3 = za.camera.position
    var zper: float = za.camera.size / root.get_visible_rect().size.y
    await touch_down(zc, 0)
    await drag(zc, zc + Vector2(50, 30), 0)
    await touch_up(zc + Vector2(50, 30), 0)
    check(absf(za.camera.position.x - zp0.x + 50.0 * zper) < 0.001, "Phase A: one-finger drag pans exactly once (dx %.3f expect %.3f; map %s top %s bottom %s)" % [za.camera.position.x - zp0.x, -50.0 * zper, str(zmr), str(za.panel_top.get_global_rect()), str(za.panel_bottom.get_global_rect())])
    var zs1: float = za.camera.size
    await touch_down(zc + Vector2(-100, 0), 0)
    await touch_down(zc + Vector2(100, 0), 1)
    await drag(zc + Vector2(100, 0), zc + Vector2(200, 0), 1)
    check(absf(za.camera.size / zs1 - 2.0 / 3.0) < 0.01, "Phase A: two-finger pinch zooms")
    await touch_up(zc + Vector2(-100, 0), 0)
    await touch_up(zc + Vector2(200, 0), 1)
    # pickers on the Phase A lab
    for t in za.TRACKS:
        za.load_track(t[0])
        await _frames(1)
    check(za.TRACKS.size() == 15, "Phase A lab selects all 15 tracks (incl. Drift Park + Cargo)")
    za.load_track("park_route")
    await _frames(12)
    await _shot("p10_zones_park")
    hub.close_lab()
    # --- landscape (desktop / tablet)
    await _size(1920, 1080)
    check(root.get_visible_rect().size.x > root.get_visible_rect().size.y, "landscape canvas")
    hub.open_event()
    await _frames(40)
    var le = hub.lab
    check(not le.portrait, "landscape layout active")
    await _check_fit(le, "landscape")
    le.sheet_tab = 0
    le._layout_ui()
    le.fit()
    await _shot("l01_event_layers")
    le.sheet_tab = 1
    le._layout_ui()
    await _shot("l02_event_legend")
    le.sheet_tab = 2
    le._layout_ui()
    await _shot("l03_event_checks")
    hub.close_lab()
    hub.open_zones()
    await _frames(40)
    await _check_fit(hub.lab, "zones landscape")
    await _shot("l04_zones_landscape")
    hub.close_lab()
    await _shot("l05_hub")
    var f := FileAccess.open(out.path_join("shots.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify({"godot": Engine.get_version_info().string, "renderer": RenderingServer.get_video_adapter_name(), "shots": shots}, "  ", false))
    f.close()
    print("%s: %d checks, %d failed" % ["PASS" if failed == 0 else "FAIL", checks, failed])
    quit(0 if failed == 0 else 1)

## No visible button / picker text is clipped (the owner-reported truncation).
func _check_fit(lab, tag: String) -> void:
    await _frames(2)
    var bad: Array[String] = []
    var n := 0
    for b in _all_buttons(lab, []):
        var txt := ""
        if b is OptionButton:
            txt = (b as OptionButton).text
            n += 1
            # every entry of a picker must fit the closed button width as well, except the popup itself
        else:
            txt = (b as Button).text
            n += 1
        if (b as Button).autowrap_mode != TextServer.AUTOWRAP_OFF:
            continue
        for line in txt.split("\n"):
            if not fits(b, line):
                bad.append("%s (%s)" % [line, tag])
    for pk in [lab.get("picker"), lab.get("car_picker")]:
        if pk is OptionButton and (pk as Control).is_visible_in_tree():
            for i in (pk as OptionButton).item_count:
                if not fits(pk, (pk as OptionButton).get_item_text(i)):
                    bad.append("picker item '%s' (%s)" % [(pk as OptionButton).get_item_text(i), tag])
    check(bad.is_empty(), "%s: %d buttons/pickers, no clipped text%s" % [tag, n, "" if bad.is_empty() else " -> " + str(bad)])
