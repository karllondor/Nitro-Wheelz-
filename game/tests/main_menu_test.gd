extends SceneTree
## Player main menu (owner audit P2): DRIVE / GARAGE / TRACK BUILDER /
## SETTINGS, track list under DRIVE, tools under DEVELOPER, settings panel
## with volumes, no developer tools on the first page.
const BOOT = preload("res://scenes/boot.tscn")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")

func _initialize() -> void:
    call_deferred("_run")

## v0.1.65 UI/UX 2.0: the main page is a composition (angled nav rail + real-data cards), not one flat button list.
## The navigation rail order is the reference order (DRIFT NOW first); the node names are the v0.1.64 ones.
func _names(menu: Node) -> Array[String]:
    var out: Array[String] = []
    var nav: Node = menu.find_child("Main navigation",true,false)
    if nav == null:
        nav = menu.find_child("Menu page",true,false)
    for child in nav.get_children():
        if child is Button:
            out.append(str(child.name))
    return out

func _run() -> void:
    var menu: Control = BOOT.instantiate()
    root.add_child(menu)
    await process_frame
    var main: Array[String] = _names(menu)
    if main != ["DRIVE","PARK","GARAGE","LOCAL MULTIPLAYER","TRACK BUILDER","SETTINGS"]:
        _fail("Main navigation must be DRIFT NOW / DRIFT PARK / GARAGE / MULTIPLAYER / TRACK BUILDER / SETTINGS, got "+str(main))
        return
    var drift: Button = menu.find_child("DRIVE",true,false) as Button
    if drift == null or drift.text != "DRIFT NOW" or drift.theme_type_variation != "NWNavPrimary" or not drift.has_focus():
        _fail("DRIFT NOW must be the focused primary (orange) action")
        return
    var hero = menu.find_child("Hero car", true, false)
    var down := InputEventScreenTouch.new()
    down.index = 4
    down.pressed = true
    down.position = hero.display.get_global_rect().get_center()
    hero._input(down)
    var drag := InputEventScreenDrag.new()
    drag.index = down.index
    drag.relative = Vector2(64, 0)
    var yaw: float = hero.turntable.rotation.y
    var lens: float = hero.camera.fov
    hero._input(drag)
    if is_equal_approx(hero.turntable.rotation.y, yaw) or not is_equal_approx(hero.camera.fov, lens):
        _fail("Menu car did not rotate at a fixed focal length")
        return
    down.pressed = false
    hero._input(down)
    await create_timer(0.65).timeout
    if not is_equal_approx(hero.turntable.rotation.y, yaw):
        _fail("Menu car did not return to its original angle")
        return
    # Park stays one click away (bottom card on desktop), next to the real selected car and personal best cards.
    for n in ["PARK","Main car","Main best","PROFILE","DEVELOPER"]:
        if not (menu.find_child(n,true,false) is Button):
            _fail("Main page is missing "+n)
            return
    if not _home_header(menu):
        return
    var developer := menu.find_child("DEVELOPER", true, false) as Button
    developer.pressed.emit()
    if menu.page_name != "dev" or menu.go_back() != "back" or menu.page_name != "main":
        _fail("The Home Developer shortcut must open Developer and return to Home")
        return
    # Each entry keeps its v0.1.64 route.
    menu.set("navigate_enabled",false)
    (menu.find_child("PARK",true,false) as Button).pressed.emit()
    if str(menu.get("page_name")) != "park":
        _fail("PARK must open the Park page")
        return
    menu.call("show_page","main")
    (menu.find_child("DRIVE",true,false) as Button).pressed.emit()
    (menu.find_child("Setup track",true,false) as Button).pressed.emit()
    if str(menu.get("page_name")) != "drive" or str(ProjectSettings.get_setting("nitro/track_return","")) != "setup":
        _fail("TRACKS must open the track list that returns to YOUR RACE")
        return
    menu.call("show_page","main")
    (menu.find_child("LOCAL MULTIPLAYER",true,false) as Button).pressed.emit()
    if not str(menu.get("last_scene")).ends_with("multiplayer_lobby.tscn"):
        _fail("MULTIPLAYER must open the lobby scene")
        return
    menu.call("show_page","main")
    (menu.find_child("PROFILE",true,false) as Button).pressed.emit()
    if str(menu.get("page_name")) != "profile":
        _fail("The profile chip must open the player card")
        return
    menu.call("show_page","main")
    await process_frame
    if menu.find_child("Diagnostics",true,false) != null:
        _fail("Developer tools must not be on the main page")
        return
    # A player track saved on the device (as the editor writes it).
    var qa: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/benchmark_oval.json"))
    qa["id"] = "custom_qa_menu_track"
    qa["name"] = "QA Menu Track"
    var qf: FileAccess = FileAccess.open("user://nitro_track_qa_menu_track.json",FileAccess.WRITE)
    qf.store_string(JSON.stringify(qa,"  ",false,true))
    qf.close()
    menu.call("show_page","drive")
    await process_frame
    for id in ["shin_kawa_v2","shin_kawa_full_circuit","benchmark_oval","benchmark_sweepers","random"]:
        if menu.find_child("Track "+id,true,false) == null:
            _fail("DRIVE page missing track: "+id)
            return
    # Built-in circuits and the player's own tracks are separate sections.
    var circuits: Node = menu.find_child("Section CIRCUITS",true,false)
    var mine: Node = menu.find_child("Section MY TRACKS",true,false)
    var row: Node = menu.find_child("My track custom_qa_menu_track",true,false)
    if circuits == null or mine == null or row == null or row.find_child("Edit custom_qa_menu_track",true,false) == null:
        _fail("DRIVE must list saved tracks under MY TRACKS with an EDIT button")
        return
    # tree order, not child index: the compact desktop layout puts the tracks of a section in a two-column grid
    if not (_pos(menu,circuits) < _pos(menu,menu.find_child("Track benchmark_oval",true,false)) \
            and _pos(menu,menu.find_child("Track benchmark_sweepers",true,false)) < _pos(menu,mine) \
            and _pos(menu,mine) < _pos(menu,row)):
        _fail("Saved tracks must come after the built-in circuits, in their own section")
        return
    DirAccess.remove_absolute(ProjectSettings.globalize_path("user://nitro_track_qa_menu_track.json"))
    menu.call("show_page","build")
    await process_frame
    for n in ["Builder 3D","Editor nodes","Generate"]:
        if menu.find_child(n,true,false) == null:
            _fail("TRACK BUILDER page missing: "+n)
            return
    menu.call("show_page","settings")
    await process_frame
    var panel: Node = menu.find_child("Settings panel",true,false)
    if panel == null or panel.find_child("Slider music",true,false) == null:
        _fail("SETTINGS needs a MUSIC volume slider")
        return
    if not ResourceLoader.exists("res://assets/music/night_drift.ogg") or root.get_node_or_null("Music") == null:
        _fail("Background music track / Music autoload missing")
        return
    if panel == null or panel.find_child("Slider engine",true,false) == null or panel.find_child("Accent swatches",true,false) == null:
        _fail("SETTINGS page must hold the shared settings panel")
        return
    var shortcut := menu.find_child("DEVELOPER", true, false) as Button
    if shortcut == null or shortcut.icon != NitroUiIcons.canonical("terminal"):
        _fail("Settings needs the code shortcut")
        return
    shortcut.pressed.emit()
    if menu.page_name != "dev" or menu.go_back() != "back" or menu.page_name != "settings":
        _fail("Developer Back must return to the originating menu")
        return
    menu.call("show_page","dev")
    await process_frame
    if menu.find_child("Diagnostics",true,false) == null:
        _fail("Controller diagnostics must live under DEVELOPER")
        return
    if menu.find_child("Audio debug",true,false) == null:
        _fail("DEVELOPER needs the audio debug overlay switch")
        return
    if menu.find_child("Audio mode",true,false) != null:
        _fail("The recorded-SFX audio mode switch was removed with the recordings")
        return
    (menu.find_child("Developer tab vehicle", true, false) as Button).pressed.emit()
    if menu.find_child("Baseline physics", true, false) == null:
        _fail("DEVELOPER > VEHICLE needs the baseline-physics switch")
        return
    (menu.find_child("Developer tab tools", true, false) as Button).pressed.emit()
    if menu.find_child("Audio benchmark", true, false) == null:
        _fail("DEVELOPER > TOOLS needs the audio benchmark")
        return
    var report: String = menu.call("audio_benchmark")
    # v0.1.36: the Lada engine is the 13B rotary (was an I4); the benchmark lists the engines of the cars.
    if not report.contains("ROTARY") or not report.contains("V8") or not report.contains("ms per second"):
        _fail("Audio benchmark must report both engines: "+report)
        return
    NWTokens.simulated_insets = Vector4(60, 48, 74, 48)
    root.size = Vector2i(360, 800)
    menu.show_page("main")
    for i in 6:
        await process_frame
    if not _home_header(menu):
        return
    var name_label := menu.find_child("Driver name", true, false) as Label
    var dev := menu.find_child("DEVELOPER", true, false) as Button
    name_label.text = "W".repeat(24)
    await process_frame
    if name_label.get_global_rect().end.x > dev.global_position.x or not name_label.clip_text \
            or name_label.text_overrun_behavior != TextServer.OVERRUN_TRIM_ELLIPSIS:
        _fail("A long player name must fit the Home header without displacing Developer")
        return
    menu.queue_free()
    await process_frame
    print("PASS: v0.1.65 main menu - DRIFT NOW (focused primary) / DRIFT PARK / GARAGE / MULTIPLAYER / TRACK BUILDER / SETTINGS rail, Park / car / personal-best cards and profile chip with their routes, track list, builder tools, settings panel, developer section")
    print("NOT RUN: thumb reach and readability on the owner's phone")
    quit(0)

func _home_header(menu: Control) -> bool:
    var profile := menu.find_child("PROFILE", true, false) as Button
    var face := profile.get_theme_stylebox("normal") as StyleBoxFlat
    var picture := profile.get_node("Avatar") as Control
    if face == null or face.corner_radius_top_left < floori(profile.size.x * 0.5) \
            or not is_equal_approx(profile.size.x, profile.size.y) or not picture.material is ShaderMaterial:
        _fail("The Home avatar and its face must stay circular")
        return false
    var name_label := menu.find_child("Driver name", true, false) as Label
    var stars := menu.find_child("Total stars", true, false) as Label
    if name_label == null or stars == null or not name_label.is_visible_in_tree() or not stars.is_visible_in_tree() \
            or name_label.text != DATA.driver_name().to_upper() or stars.text != "%d STARS" % DATA.total_stars() \
            or name_label.global_position.x < profile.get_global_rect().end.x:
        _fail("Home must show the saved driver name and earned stars beside the avatar")
        return false
    var dev := menu.find_child("DEVELOPER", true, false) as Button
    var dev_face := dev.get_theme_stylebox("normal") as StyleBoxFlat
    if dev_face == null or not dev.icon is DPITexture or dev.icon != NWUI.HOME_DEVELOPER_ICON \
            or dev.accessibility_name != "Developer":
        _fail("Home Developer needs a visible face, vector code icon and accessible name")
        return false
    var side := dev.size.x + dev_face.expand_margin_left + dev_face.expand_margin_right
    if not is_equal_approx(dev.size.x, dev.size.y) or not is_equal_approx(dev.size.x, profile.size.x) \
            or side > dev.size.x * 0.80 or dev_face.corner_radius_top_left <= 0 \
            or dev_face.corner_radius_top_left >= side * 0.33:
        _fail("Developer must paint a small rounded square within its full pointer target")
        return false
    return true

## Position of a node in the depth-first order of the menu tree.
func _pos(menu: Node, node: Node) -> int:
    return menu.find_children("*","Node",true,false).find(node)

func _fail(msg: String) -> void:
    printerr("FAIL: "+msg)
    quit(1)
