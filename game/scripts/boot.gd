extends Control
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const LIGHTING_SELECTOR = preload("res://scripts/ui/lighting_selector.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const NW_THEME = preload("res://scripts/ui/v2/nw_theme.gd")
const NW_TOKENS = preload("res://scripts/ui/v2/nw_tokens.gd")
const NW_MENU_ART = preload("res://assets/brand/loading_screen.jpg")
const RESULTS = preload("res://scripts/ui/race_results.gd")
const DNA = preload("res://scripts/world/track_dna.gd")
const SETTINGS = preload("res://scripts/ui/settings_panel.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const SYNTH = preload("res://scripts/audio/engine_synth.gd")
const LAST_SAVED: String = "user://nitro_editor_last_path.txt"
const PHYS_DEV = preload("res://scripts/world/terrain/physics_dev.gd")
const TERRAIN_TRACK = preload("res://scripts/world/terrain/terrain_track.gd")
const PROFILE = preload("res://scripts/player/driver_profile.gd")
const PROGRESS = preload("res://scripts/player/player_progress.gd")
const PARK_LAYOUT = preload("res://scripts/park/park_layout.gd")
const PARK_PROGRESS = preload("res://scripts/park/park_progress.gd")
const PARK_TUTORIAL = preload("res://scripts/park/park_tutorial.gd")
const AVATAR = preload("res://scripts/ui/avatar.gd")
const EDIT_TOOLS = preload("res://scripts/world/track_edit_tools.gd")
const TOUCH_SCROLL = preload("res://scripts/ui/touch_scroll.gd")
const ICONS = preload("res://scripts/ui/ui_icons.gd")
## v0.1.35 flow (owner: "garage: no track, track: no car" was confusing): ONE
## RACE SETUP page (track + car + DRIVE) joins the track list and the garage.
##   main DRIVE -> setup;  setup TRACK -> track list (pick -> back to setup);
##   setup CAR -> garage (back -> setup);  garage TRACK -> track list (pick ->
##   back to the garage);  profile track -> setup (then the garage for the car).
## Scene changes remember where to land via ProjectSettings:
##   nitro/boot_page    first page of the menu after the scene loads (consumed);
##   nitro/track_return "setup" | "garage": where a picked track goes next;
##   nitro/garage_return "main" | "setup": the garage's BACK target.
## Player main menu (owner audit P2): four clear choices — DRIVE, GARAGE,
## TRACK BUILDER, SETTINGS — each opening its own page; tools for testing
## (controller diagnostics) live under DEVELOPER. Portrait-first sizes,
## focusable buttons for controllers.
const STORE = preload("res://scripts/world/player_track_store.gd")
const FILE_DIALOG = preload("res://scripts/ui/track_file_dialog.gd")
const TRACKS: Array = [
    ["SHIN-KAWA","res://tracks/shin_kawa_v2.json","shin_kawa_v2"],
    ["SHIN-KAWA • FULL CIRCUIT","res://tracks/shin_kawa_full_circuit.json","shin_kawa_full_circuit"],
    ["OVAL","res://tracks/benchmark_oval.json","benchmark_oval"],
    ["SWEEPERS","res://tracks/benchmark_sweepers.json","benchmark_sweepers"],
    ["DRIFTWOOD CIRCUIT","res://tracks/driftwood_circuit.json","driftwood_circuit"],
    ["TESTANDORI RACEWAY","res://tracks/testandori_raceway.json","testandori_raceway"],
    ["FUJI SPEEDWAY SHORT","res://tracks/fuji_speedway_short.json","fuji_speedway_short"]]

var ui_unit: float = 1.0
## v0.1.63 (owner QA: oversized buttons, scrolling, glyph boxes on the Web): on desktop and Web the menu uses COMPACT metrics
## (NitroHudStyle.menu_metrics: real-pixel sized buttons, two-column lists, vector icons instead of arrow glyphs). The phone
## layout (profile "mobile") keeps every legacy number below, untouched.
var compact: bool = false
var mm: Dictionary = {}
## Where _big() puts new buttons (a grid on the compact track list / setup / developer pages); null = the page itself.
var _into: Container
var _stamp: Label
var _relayout_queued: bool = false
var page: VBoxContainer
## v0.1.52 (issue #65 / #59): every page scrolls inside a bounded area (long DEVELOPER / MY TRACKS pages ran off the
## bottom of a phone, BACK included) and BACK lives in a footer that never scrolls away.
var page_scroll: NitroTouchScroll
var footer: HBoxContainer
var _column: VBoxContainer
var _dashboard: HBoxContainer
var _hero: TextureRect
var _background: ColorRect
var _logo: TextureRect
var page_name: String = ""
var status_label: Label
## Tests / tools: do not really change scene; the request is recorded instead.
var navigate_enabled: bool = true
var last_scene: String = ""

func _measure() -> Vector2:
    var s: Vector2 = get_viewport_rect().size
    compact = STYLE.platform_profile() != "mobile"
    if compact:
        mm = STYLE.menu_metrics(s,STYLE.stretch_scale(get_viewport()))
        ui_unit = float(mm["unit"])
    else:
        mm = {}
        var portrait: bool = s.y > s.x
        ui_unit = clampf(s.x/700.0,1.0,2.2) if portrait else 1.0
    return s

func _ready() -> void:
    STYLE.ensure_settings()
    var s: Vector2 = _measure()
    var portrait: bool = s.y > s.x
    theme = _make_theme()
    var background := ColorRect.new()
    _background = background
    background.color = Color(0.016,0.014,0.024)
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var column := VBoxContainer.new()
    _column = column
    column.custom_minimum_size = Vector2(s.x*(0.83 if portrait else 0.42),0)
    if compact:
        column.custom_minimum_size = Vector2(float(mm["column_w"]),0)
    column.add_theme_constant_override("separation",int(12*ui_unit))
    _dashboard = HBoxContainer.new()
    _dashboard.name = "UI V2 Dashboard"
    _dashboard.alignment = BoxContainer.ALIGNMENT_CENTER
    center.add_child(_dashboard)
    _hero = TextureRect.new()
    _hero.name = "UI V2 Hero"
    _hero.texture = NW_MENU_ART
    _hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    _hero.clip_contents = true
    _hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hero.hide()
    _dashboard.add_child(_hero)
    _dashboard.add_child(column)
    # Brand artwork derived from user-supplied graffiti logo.
    var logo := TextureRect.new()
    logo.name = "Nitro Wheelz Graffiti Crown Logo"
    logo.texture = load("res://assets/brand/nitro_wheelz_logo.svg") as Texture2D
    logo.custom_minimum_size = Vector2(s.x*0.70,s.y*(0.17 if portrait else 0.22))
    if compact:
        logo.custom_minimum_size = Vector2(float(mm["logo_h"])*2.6,float(mm["logo_h"]))
    logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_child(logo)
    _logo = logo
    page_scroll = TOUCH_SCROLL.new()
    page_scroll.name = "Page scroll"
    page_scroll.unit = ui_unit
    column.add_child(page_scroll)
    page = VBoxContainer.new()
    page.name = "Menu page"
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.add_theme_constant_override("separation",int(12*ui_unit))
    page_scroll.add_child(page)
    page.minimum_size_changed.connect(_fit_page)
    footer = HBoxContainer.new()
    footer.name = "Page footer"
    footer.alignment = BoxContainer.ALIGNMENT_CENTER
    footer.add_theme_constant_override("separation",int(12*ui_unit))
    column.add_child(footer)
    status_label = Label.new()
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.add_theme_font_size_override("font_size",int(16*ui_unit))
    status_label.add_theme_color_override("font_color",Color(1.0,0.45,0.45))
    column.add_child(status_label)
    var stamp := Label.new()
    _stamp = stamp
    stamp.text = "NITRO WHEELZ v"+str(ProjectSettings.get_setting("application/config/version","unknown"))
    stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    stamp.add_theme_font_size_override("font_size",int(15*ui_unit))
    stamp.add_theme_color_override("font_color",STYLE.DIM)
    column.add_child(stamp)
    var start: String = str(ProjectSettings.get_setting("nitro/boot_page","main"))
    ProjectSettings.set_setting("nitro/boot_page","main")
    # First launch (real game only): ask for the player's name before anything else.
    if get_tree().get_script() == null and not PROFILE.has_profile():
        start = "welcome"
    show_page(start)
    # A resizable desktop window / browser tab: rebuild the menu with the metrics of the new size.
    get_viewport().size_changed.connect(_queue_relayout)
    if OS.has_feature("debug") and OS.has_feature("android") and FileAccess.file_exists("user://qa-workshop.once"):
        DirAccess.remove_absolute("user://qa-workshop.once")
        get_tree().root.add_child.call_deferred(preload("res://tests/android_workshop_capture.gd").new())
    if OS.has_feature("debug") and OS.has_feature("android") and FileAccess.file_exists("user://qa-damage.once"):
        DirAccess.remove_absolute("user://qa-damage.once")
        get_tree().root.add_child.call_deferred(load("res://tests/park_damage_capture.gd").new())
    # #33 on-device integration check (multiplayer + node editor + terrain drive), same explicit adb marker mechanism.
    if OS.has_feature("debug") and OS.has_feature("android") and FileAccess.file_exists("user://qa-integration.once"):
        DirAccess.remove_absolute("user://qa-integration.once")
        get_tree().root.add_child.call_deferred(load("res://tests/android_integration_capture.gd").new())
    if OS.has_feature("debug") and OS.has_feature("android") and FileAccess.file_exists("user://qa-circuits.once"):
        DirAccess.remove_absolute("user://qa-circuits.once")
        get_tree().root.add_child.call_deferred(load("res://tests/three_circuit_checks.gd").new())
    if OS.has_feature("debug") and OS.has_feature("android") and FileAccess.file_exists("user://qa-hotfix.once"):
        DirAccess.remove_absolute("user://qa-hotfix.once")
        get_tree().root.add_child.call_deferred(load("res://tests/qa_hotfix_checks.gd").new())

    if OS.has_feature("debug") and OS.has_feature("android") and FileAccess.file_exists("user://qa-tracks.once"):
        DirAccess.remove_absolute("user://qa-tracks.once")
        get_tree().root.add_child.call_deferred(load("res://tests/track_management_checks.gd").new())
    if OS.has_feature("debug") and OS.has_feature("android") and FileAccess.file_exists("user://qa-uxrescue.once"):
        DirAccess.remove_absolute("user://qa-uxrescue.once")
        get_tree().root.add_child.call_deferred(load("res://tests/android_ux_checks.gd").new())

func _is_v2_page() -> bool:
    return page_name in ["main","setup"]

func _make_theme() -> Theme:
    if _is_v2_page():
        return NW_THEME.build(ui_unit)
    return STYLE.desktop_theme(ui_unit) if compact else STYLE.screen_theme(ui_unit)

func _queue_relayout() -> void:
    if not _relayout_queued:
        _relayout_queued = true
        call_deferred("_relayout")

## Window resized (desktop / Web): new metrics, same page. The welcome page keeps what the player is typing.
func _relayout() -> void:
    _relayout_queued = false
    if not is_inside_tree():
        return
    _measure()
    theme = _make_theme()
    if _stamp != null:
        _stamp.add_theme_font_size_override("font_size",int(15*ui_unit))
    status_label.add_theme_font_size_override("font_size",int(16*ui_unit))
    if page_name == "welcome":
        _apply_page_layout(page_name)
        _fit_page()
    else:
        show_page(page_name)

## Compact layout: how wide the page column is and how large the logo is for the page being shown.
func _apply_page_layout(which: String) -> void:
    var s: Vector2 = get_viewport_rect().size
    var portrait: bool = s.y > s.x
    var z: float = STYLE.stretch_scale(get_viewport())
    var preview: bool = which in ["main","setup"]
    var wide: bool = preview and not portrait and s.x*z >= 960.0 and s.x/s.y >= 1.48
    _background.color = NW_TOKENS.CARBON if preview else Color(0.016,0.014,0.024)
    _dashboard.add_theme_constant_override("separation",roundi(24.0*ui_unit))
    _hero.visible = wide
    _hero.custom_minimum_size = Vector2(s.x*0.34,s.y*0.79) if wide else Vector2.ZERO
    _column.add_theme_constant_override("separation",int(8*ui_unit) if preview and compact else int(12*ui_unit))
    page.add_theme_constant_override("separation",int(8*ui_unit) if preview and compact else int(12*ui_unit))
    if compact:
        var key: String = "wide_w" if ["drive","dev","profile","track_trash"].has(which) else ("panel_w" if which == "setup" else "column_w")
        _column.custom_minimum_size.x = float(mm[key])
        var lh: float = float(mm["logo_h"])*(1.0 if (which == "main" or which == "welcome") else (0.42 if which == "dev" else 0.58))
        _logo.custom_minimum_size = Vector2(lh*2.6,lh)
    else:
        _column.custom_minimum_size.x = s.x*(0.83 if portrait else 0.42)
        _logo.custom_minimum_size = Vector2(s.x*0.70,s.y*(0.17 if portrait else 0.22))
    if wide:
        _column.custom_minimum_size.x = s.x*0.49
        # Only one source artwork, no new viewport, shader or texture generation.
        var logo_h: float = minf(s.y*0.115,96.0*ui_unit)
        _logo.custom_minimum_size = Vector2(logo_h*2.6,logo_h)
    _stamp.text = ("UI 2.0 PREVIEW  /  " if preview else "")+"NITRO WHEELZ v"+str(ProjectSettings.get_setting("application/config/version","unknown"))
    _stamp.add_theme_color_override("font_color",NW_TOKENS.MUTED if preview else STYLE.DIM)

func _clear_page() -> void:
    for holder in [page,footer]:
        for child in (holder as Node).get_children():
            holder.remove_child(child)
            child.queue_free()
    status_label.text = ""
    _into = null
    _exit_armed_ms = -100000

## Height of the scrolling page: its content, but never more than the screen minus the logo, the BACK footer and
## the status / version lines (so BACK is always visible and the rest scrolls).
func _fit_page() -> void:
    if page_scroll == null or not is_inside_tree():
        return
    var h: float = get_viewport_rect().size.y
    var sep: float = float(_column.get_theme_constant("separation"))
    var used: float = h*0.05
    var shown: int = 0
    for c in _column.get_children():
        var ctl: Control = c
        if ctl == page_scroll or not ctl.visible:
            continue
        used += ctl.get_combined_minimum_size().y
        shown += 1
    used += sep*float(shown)
    var room: float = maxf(h-used,220.0*ui_unit)
    page_scroll.custom_minimum_size.y = minf(page.get_combined_minimum_size().y,room)
    footer.visible = footer.get_child_count() > 0

## Android BACK (android_back.gd turns it into ui_cancel) and Escape: the page's BACK, or leave the game from the
## main menu on a phone (Android convention). Never on the welcome page (a name is required first).
func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        go_back()

## v0.1.54 (owner phone report): BACK on the main menu leaves the game only on a SECOND press within EXIT_WINDOW_MS (and at
## least EXIT_MIN_GAP_MS after the first, so one BACK delivered twice - Android 16 does that - can never close the game).
const EXIT_WINDOW_MS: int = 3000
const EXIT_MIN_GAP_MS: int = 700
var _exit_armed_ms: int = -100000

func go_back() -> String:
    for child in footer.get_children():
        if child is Button and (child.has_meta("nw_back") or (child as Button).text.begins_with("◀")) and not (child as Button).disabled:
            (child as Button).pressed.emit()
            return "back"
    if page_name == "main" and (OS.has_feature("mobile") or not navigate_enabled):
        var now: int = Time.get_ticks_msec()
        var since: int = now-_exit_armed_ms
        if since >= EXIT_MIN_GAP_MS and since <= EXIT_WINDOW_MS:
            _back_log("BACK on the main menu (second press) -> leave the game")
            if navigate_enabled:
                get_tree().quit()
            return "quit"
        if since > EXIT_WINDOW_MS:
            _exit_armed_ms = now
            status_label.text = "PRESS BACK AGAIN TO EXIT"
            _back_log("BACK on the main menu (first press) -> asks to press again")
            return "armed"
        return "none"
    return "none"

func _back_log(line: String) -> void:
    var nav: Node = get_tree().root.get_node_or_null("AndroidBack")
    if nav != null and nav.has_method("record"):
        nav.call("record",line)

## Test hook: pretend the "press again" prompt was shown long ago.
func disarm_exit() -> void:
    _exit_armed_ms = -100000

func show_page(which: String) -> void:
    _clear_page()
    page_name = which
    theme = _make_theme()
    _apply_page_layout(which)
    page_scroll.scroll_vertical = 0
    match which:
        "drive": _drive_page()
        "track_trash": _track_trash_page()
        "setup": _setup_page()
        "park": _park_page()
        "profile": _profile_page()
        "welcome": _welcome_page()
        "build": _build_page()
        "settings": _settings_page()
        "dev": _dev_page()
        "elev": _elevation_page()
        _:
            page_name = "main"
            _main_page()
    footer.visible = footer.get_child_count() > 0
    _fit_page()
    for child in page.get_children():
        if child is Button:
            (child as Button).grab_focus()
            break
    # the focus must not scroll a long page away from its top
    page_scroll.set_deferred("scroll_vertical",0)

func _main_page() -> void:
    _profile_chip()
    var drive: Button = _big("DRIVE",func(): show_page("setup"),true)
    drive.name = "DRIVE"
    if compact:
        _icon(drive,"play")
    _big("NITRO WHEELZ PARK",func(): show_page("park")).name = "PARK"
    _big("LOCAL MULTIPLAYER",func(): _go("res://scenes/multiplayer_lobby.tscn")).name = "LOCAL MULTIPLAYER"
    _big("GARAGE",func(): _open_garage("main")).name = "GARAGE"
    _big("TRACK BUILDER",func(): show_page("build")).name = "TRACK BUILDER"
    _big("SETTINGS",func(): show_page("settings")).name = "SETTINGS"
    var hint := Label.new()
    hint.text = "JOYSTICK • GAS • BRAKE • HANDBRAKE\nCAM switches camera  •  PAUSE opens settings"
    if compact:
        hint.text = "W A S D / ARROWS DRIVE  •  SPACE HANDBRAKE\nC CAMERA  •  R RESTART  •  ESC PAUSE"
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hint.add_theme_font_size_override("font_size",int((float(mm["hint_font"])/ui_unit if compact else 16.0)*ui_unit))
    hint.add_theme_color_override("font_color",STYLE.MUTED)
    page.add_child(hint)
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation",int(12*ui_unit))
    page.add_child(row)
    var dev := _small("DEVELOPER",func(): show_page("dev"))
    page.remove_child(dev)
    row.add_child(dev)
    if not OS.has_feature("mobile"):
        var quit := _small("QUIT",func(): get_tree().quit())
        page.remove_child(quit)
        row.add_child(quit)

## DRIVE: built-in CIRCUITS first, then MY TRACKS (every track the player
## saved from the editor or the 3D builder, newest first, each with its best
## score and an EDIT button) - clearly separated, scrolls when long.
func _drive_page() -> void:
    _title("CHOOSE A TRACK")
    var list: VBoxContainer = _scroll_list()
    _section(list,"CIRCUITS")
    var circuits: Container = _grid(list)
    for t in TRACKS:
        var best: int = _best(str(t[2]))
        var label: String = str(t[0])+("\nBEST %s PTS" % RESULTS.points(best) if best > 0 else "\nNO RUN YET")
        var b: Button = _big(label,_pick_track.bind(str(t[1])))
        b.name = "Track "+str(t[2])
        _move(b,circuits)
    var mine: Array[Dictionary] = saved_tracks()
    _section(list,"MY TRACKS" if not mine.is_empty() else "MY TRACKS • none yet: TRACK BUILDER")
    var own: Container = _grid(list)
    for t in mine:
        var row := VBoxContainer.new()
        row.name = "My track "+str(t["id"])
        row.add_theme_constant_override("separation",int(6*ui_unit))
        own.add_child(row)
        var path: String = t.path
        var best2: int = _best(str(t.id))
        var label2: String = "%s • %d m\n%s" % [str(t.name).to_upper(),int(t.length),
            "BEST %s PTS" % RESULTS.points(best2) if best2 > 0 else "NO RUN YET"]
        var drive: Button = _big(label2 if compact else "DRIVE  ▸  "+label2,_pick_track.bind(path))
        drive.name = "Track custom"
        drive.clip_text = true
        _icon(drive,"play")
        STYLE.style_button(drive,ui_unit,true)
        _move(drive,row)
        var actions := HBoxContainer.new()
        actions.add_theme_constant_override("separation",int(8*ui_unit))
        row.add_child(actions)
        var edit := _track_action(actions,"EDIT",_edit_track.bind(path))
        edit.name = "Edit "+str(t.id)
        _track_action(actions,"RENAME",_rename_saved_track.bind(path))
        _track_action(actions,"DELETE",_delete_saved_track.bind(path))
    var deleted := STORE.entries(true)
    if not deleted.is_empty():
        _move(_small("TRACK TRASH",func(): show_page("track_trash")),list)
    _section(list,"QUICK")
    _move(_big("RANDOM TRACK",_random_track),list).name = "Track random"
    _small("◀  BACK",_leave_track_list).name = "Back"

func _track_action(row: HBoxContainer, caption: String, action: Callable) -> Button:
    var button := _small(caption,action)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.custom_minimum_size = Vector2(0.0,(float(mm["small_h"]) if compact else 56.0*ui_unit))
    _move(button,row)
    return button

func _rename_saved_track(path: String) -> void:
    var raw := STORE.read(path)
    if raw.is_empty():
        status_label.text = "TRACK IS UNAVAILABLE"
        return
    var expected := FileAccess.get_sha256(path)
    var title := str(raw.get("name","TRACK"))
    FILE_DIALOG.show(self,"RENAME TRACK","Rename %s" % title,"RENAME",func(new_name: String) -> String:
        var result := STORE.rename(path,new_name,expected)
        if result.has("error"):
            return result.error
        show_page("drive")
        return "",title)

func _delete_saved_track(path: String) -> void:
    var raw := STORE.read(path)
    if raw.is_empty():
        status_label.text = "TRACK IS UNAVAILABLE"
        return
    var expected := FileAccess.get_sha256(path)
    FILE_DIALOG.show(self,"DELETE TRACK","Move “%s” to Track Trash? It will disappear from My Tracks until restored." % str(raw.get("name","TRACK")),
        "DELETE",func() -> String:
            var error := STORE.trash(path,expected)
            if error == "":
                show_page("drive")
            return error)

func _track_trash_page() -> void:
    _title("TRACK TRASH")
    var list := _scroll_list()
    for entry in STORE.entries(true):
        var path: String = entry.path
        var button := _big(("RESTORE  ▸  " if not compact else "RESTORE  •  ")+str(entry.name),func():
            var error := STORE.restore(path)
            if error == "":
                show_page("drive")
            else:
                status_label.text = error)
        button.clip_text = true
        _move(button,list)
    _small("◀  BACK",func(): show_page("drive"))

static func saved_tracks() -> Array[Dictionary]:
    return STORE.entries()

func _edit_track(path: String) -> void:
    var raw := STORE.read(path)
    if raw.is_empty():
        status_label.text = "TRACK IS UNAVAILABLE"
        return
    if not TERRAIN_TRACK.world_of(raw).is_empty() and not EDIT_TOOLS.node_shaped(raw):
        # Terrain-first tracks reopen in the terrain builder (same world); a circuit shaped in the node editor
        # (v0.1.42, keeps its landscape) reopens in the node editor.
        ProjectSettings.set_setting("nitro/terrain_edit_track",path)
        _go("res://scenes/terrain_builder.tscn")
        return
    var f: FileAccess = FileAccess.open(LAST_SAVED,FileAccess.WRITE)
    if f != null:
        f.store_string(path)
        f.close()
    _go("res://scenes/track_editor.tscn")

## v0.1.52: the list is part of the page, which scrolls as a whole (page_scroll). The old nested 56 %-high
## ScrollContainer fought the page for the finger and left little room on short phones.
func _scroll_list() -> VBoxContainer:
    var list := VBoxContainer.new()
    list.name = "Track list"
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation",int(12*ui_unit))
    page.add_child(list)
    return list

## Two equal columns on the compact desktop / Web pages (track list, setup, developer); a single column on a phone.
func _grid(parent: Node, columns: int = 2) -> Container:
    if not compact:
        return parent as Container
    var g := GridContainer.new()
    g.name = "Grid"
    g.columns = columns
    g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    g.add_theme_constant_override("h_separation",int(float(mm["separation"])))
    g.add_theme_constant_override("v_separation",int(float(mm["separation"])))
    parent.add_child(g)
    return g

## Compact only: a vector icon on a button (the shipped fonts have no arrow / star glyphs; the Web has no fallback font).
func _icon(button: Button, icon: String, right: bool = false) -> void:
    if compact:
        ICONS.apply(button,icon,float(mm["icon"]),STYLE.stretch_scale(get_viewport()),right)

func _section(parent: Node, txt: String) -> void:
    var l := Label.new()
    l.name = "Section "+txt
    l.text = txt
    l.add_theme_font_override("font",STYLE.BOLD)
    l.add_theme_font_size_override("font_size",int(17*ui_unit))
    l.add_theme_color_override("font_color",STYLE.PINK_SOFT if txt.begins_with("MY") else STYLE.MUTED)
    parent.add_child(l)

func _move(node: Control, parent: Node) -> Control:
    node.get_parent().remove_child(node)
    parent.add_child(node)
    return node

func _build_page() -> void:
    _title("TRACK BUILDER")
    _big("TERRAIN BUILDER\nCOUNTRY • LANDSCAPE • ROAD",func(): _go("res://scenes/terrain_builder.tscn"),true).name = "Terrain builder"
    _big("BUILD • 3D TILES\nTAP TO LAY ROAD",func(): _go("res://scenes/track_builder.tscn")).name = "Builder 3D"
    _big("EDIT NODES\nSHAPE ANY CIRCUIT",func():
        ProjectSettings.set_setting("nitro/editor_open_latest",true)
        _go("res://scenes/track_editor.tscn")).name = "Editor nodes"
    _big("GENERATE & DRIVE\nRANDOM VALID LOOP",_random_track).name = "Generate"
    _small("◀  BACK",func(): show_page("main"))

func _settings_page() -> void:
    _title("SETTINGS")
    var panel: NitroSettingsPanel = SETTINGS.new()
    panel.name = "Settings panel"
    page.add_child(panel)
    panel.build(ui_unit,false)
    panel.accent_changed.connect(func(_a: String) -> void:
        theme = _make_theme()
        call_deferred("show_page","settings"))
    _small("◀  BACK",func(): show_page("main"))

## Diagnostic overlays drawn over the game (touch hitboxes + map rectangle, audio debug, terrain telemetry).
static func active_overlays() -> PackedStringArray:
    var out: PackedStringArray = []
    if load("res://scripts/ui/touch_diagnostics.gd").enabled():
        out.append("TOUCH")
    if load("res://scripts/ui/audio_debug_overlay.gd").enabled():
        out.append("AUDIO")
    if bool(PHYS_DEV.load_settings().get("telemetry",false)):
        out.append("TELEMETRY")
    return out

## v0.1.52 (issue #65): one switch that turns every diagnostic overlay off (the green / red outlines are the TOUCH
## DIAGNOSTICS overlay, an intended developer tool; its switch used to be below the bottom of the phone screen).
static func overlays_off() -> void:
    load("res://scripts/ui/touch_diagnostics.gd").set_enabled(false)
    load("res://scripts/ui/audio_debug_overlay.gd").set_enabled(false)
    PHYS_DEV.set_value("telemetry",false)

func _dev_page() -> void:
    _title("DEVELOPER")
    # Compact desktop / Web: keep two columns where the captions fit.
    _into = _grid(page) if compact else null
    var on: PackedStringArray = active_overlays()
    var ov: Button = _big("DIAGNOSTIC OVERLAYS: "+(" + ".join(on)+" ON\nTAP TO TURN ALL OFF" if not on.is_empty() else "ALL OFF"),func():
        overlays_off()
        show_page("dev"))
    ov.name = "Overlays off"
    ov.disabled = on.is_empty()
    STYLE.style_button(ov,ui_unit,not on.is_empty())
    if compact:
        # a switched-off, disabled button keeps the glass frame instead of the engine's flat grey
        ov.add_theme_stylebox_override("disabled",STYLE.button_box(ui_unit,"normal"))
        ov.add_theme_color_override("font_disabled_color",STYLE.DIM)
    if OS.has_feature("debug") and OS.has_feature("android"):
        _small("PARK DAMAGE FRAME TEST",func():
            var probe = load("res://tests/park_damage_capture.gd").new()
            probe.interactive = true
            get_tree().root.add_child(probe))
    _big("CONTROLLER DIAGNOSTICS",func(): _go("res://scenes/dev/input_monitor.tscn")).name = "Diagnostics"
    # v0.1.38 (owner decision 2026-11-22, #25): the physics mode used by the NEXT race. ARCADE_PLUS
    # (default) = the approved arcade handling with credible top speeds; REAL_POWER_TEST = a power-curve
    # drivetrain with game-shifted gears for a same-car A/B test. Runs in REAL_POWER_TEST are not saved.
    var pmode: String = CARS.physics_mode()
    var real_on: bool = pmode == CARS.MODE_REAL_POWER
    var mode_b: Button = _big("ACTIVE PHYSICS MODE:\n"+pmode+(" (DEFAULT)" if not real_on else "  •  RUNS NOT SAVED")+"\nAPPLIES TO THE NEXT RACE • TAP TO SWITCH",func():
        CARS.set_physics_mode(CARS.MODE_ARCADE_PLUS if CARS.physics_mode() == CARS.MODE_REAL_POWER else CARS.MODE_REAL_POWER)
        show_page("dev"))
    mode_b.name = "Physics mode"
    STYLE.style_button(mode_b,ui_unit,real_on)
    # Way back to the old handling: every car on the Lada baseline physics.
    var forced: bool = CARS.baseline_physics_forced()
    var phys: Button = _big("BASELINE PHYSICS FOR ALL CARS: "+("ON" if forced else "OFF"),func():
        CARS.set_baseline_physics_forced(not CARS.baseline_physics_forced())
        show_page("dev"))
    phys.name = "Baseline physics"
    STYLE.style_button(phys,ui_unit,forced)
    # v0.1.34: the Car Factory GLB models are the normal player-visible cars;
    # this switch shows the earlier procedural Lada / RYU-32 for comparison
    # (looks only, saves untouched).
    var fac: bool = CARS.factory_test_models()
    var fac_b: Button = _big("CAR FACTORY GLB CARS: "+("ON" if fac else "OFF")+"\nDEFAULT ON • OFF = EARLIER PROCEDURAL LADA / RYU-32",func():
        CARS.set_factory_test_models(not CARS.factory_test_models())
        show_page("dev"))
    fac_b.name = "Factory test models"
    STYLE.style_button(fac_b,ui_unit,not fac)
    var dbg_on: bool = load("res://scripts/ui/audio_debug_overlay.gd").enabled()
    var dbg_b: Button = _big("AUDIO DEBUG OVERLAY: "+("ON" if dbg_on else "OFF"),func():
        load("res://scripts/ui/audio_debug_overlay.gd").set_enabled(not dbg_on)
        show_page("dev"))
    dbg_b.name = "Audio debug"
    STYLE.style_button(dbg_b,ui_unit,dbg_on)
    # Issue #20: strength of the foliage sway (trees); lets a phone test tell wind
    # from any other movement. DEFAULT 1.0 / HALF 0.5 / OFF 0.0.
    var wind: float = float(load("res://scripts/dev_settings.gd").get_value("developer","vegetation_wind",1.0))
    var wind_steps: Array = [1.0,0.5,0.0]
    var wind_names: Array = ["DEFAULT","HALF","OFF"]
    var wind_i: int = 0
    for wi in range(wind_steps.size()):
        if absf(float(wind_steps[wi])-wind) < 0.01:
            wind_i = wi
    var wind_b: Button = _big("VEGETATION WIND: "+str(wind_names[wind_i])+"\nTREE SWAY • TERRAIN TRACKS",func():
        load("res://scripts/dev_settings.gd").set_value("developer","vegetation_wind",float(wind_steps[(wind_i+1)%wind_steps.size()]))
        show_page("dev"))
    wind_b.name = "Vegetation wind"
    STYLE.style_button(wind_b,ui_unit,wind_i != 0)
    var terrain = preload("res://scripts/world/terrain/terrain_world.gd")
    var walls: String = terrain.retaining_wall_mode()
    var wall_b: Button = _big("RETAINING WALLS: "+walls.to_upper()+"\nNEXT TERRAIN LOAD",func():
        var next: int = (terrain.WALL_MODES.find(walls)+1)%terrain.WALL_MODES.size()
        load("res://scripts/dev_settings.gd").set_value("developer","retaining_walls",terrain.WALL_MODES[next])
        show_page("dev"))
    wall_b.name = "Retaining walls"
    STYLE.style_button(wall_b,ui_unit,walls != "all")
    # Issue #48 phone A/B: sun shadow filter / atlas and real tree shadows (DAWN, GOLDEN HOUR).
    var env = load("res://scripts/lighting/race_environment.gd")
    var sq: int = env.shadow_quality()
    var sq_b: Button = _big("RENDER QUALITY: "+str(env.SHADOW_QUALITY_NAMES[sq])+"\nNEXT RACE • COMPARE FPS IN TOUCH DIAGNOSTICS",func():
        load("res://scripts/dev_settings.gd").set_value("developer","shadow_quality",(sq+1)%env.SHADOW_QUALITY_NAMES.size())
        show_page("dev"))
    sq_b.name = "Render quality"
    STYLE.style_button(sq_b,ui_unit,sq != 0)
    var ts: bool = env.tree_shadows()
    var ts_b: Button = _big("TREE SUN SHADOWS: "+("ON" if ts else "OFF")+"\nNEXT RACE • DAY / DAWN / GOLDEN HOUR",func():
        load("res://scripts/dev_settings.gd").set_value("developer","tree_shadows",not ts)
        show_page("dev"))
    ts_b.name = "Tree sun shadows"
    STYLE.style_button(ts_b,ui_unit,ts)
    # Issue #54 FOREST LAB (developer only): the eight tree species on TOUGE routes, CLASSIC by default.
    var lab = load("res://scripts/world/forest_lab/forest_lab_settings.gd")
    var lab_on: bool = lab.mode() == "lab"
    var lab_b: Button = _big("FOREST LAB: "+("ON" if lab_on else "CLASSIC")+"\nNEW TREES • TOUGE ROUTES ONLY",func():
        lab.set_mode("classic" if lab_on else "lab")
        show_page("dev"))
    lab_b.name = "Forest lab mode"
    STYLE.style_button(lab_b,ui_unit,lab_on)
    var lab_den: int = int(lab.read()["density"])
    var lab_d: Button = _big("FOREST DENSITY: "+str(lab.DENSITY_NAMES[lab_den])+"\nFOREST LAB ONLY",func():
        lab.write_value("density",(lab_den+1)%3)
        show_page("dev"))
    lab_d.name = "Forest density"
    var designer: Button = _big("TREE DESIGNER"+("" if compact else " ▶")+"\nINSPECT • TUNE • SAVE PRESETS",func(): _go("res://scenes/forest_lab_designer.tscn"))
    designer.name = "Tree designer"
    _icon(designer,"forward",true)
    var elev_b: Button = _big("ELEVATION PHYSICS"+("" if compact else " ▶")+"\nTERRAIN TRACKS",func(): show_page("elev"))
    elev_b.name = "Elevation physics"
    _icon(elev_b,"forward",true)
    # v0.1.32 mobile QA: touch / hitbox / input-order / FPS / wheel-angle
    # overlay in the Track Builder and the race.
    var td_on: bool = load("res://scripts/ui/touch_diagnostics.gd").enabled()
    var td_b: Button = _big("TOUCH DIAGNOSTICS: "+("ON" if td_on else "OFF")+"\nTOUCH IDS • HITBOXES • FPS • WHEELS",func():
        load("res://scripts/ui/touch_diagnostics.gd").set_enabled(not td_on)
        show_page("dev"))
    td_b.name = "Touch diagnostics"
    STYLE.style_button(td_b,ui_unit,td_on)
    # Issue #16: hide ONE visual layer of the car in a race so a phone test can
    # tell which layer draws a black shape during the first drift.
    var layers: Array = ["off","smoke","skid","shadow","wheels"]
    var hidden: String = str(load("res://scripts/dev_settings.gd").get_value("developer","hide_layer","off"))
    if not layers.has(hidden):
        hidden = "off"
    var iso_b: Button = _big("DRIFT LAYER ISOLATION: "+("OFF" if hidden == "off" else "HIDE "+hidden.to_upper())+"\nTYRE SMOKE • SKID MARKS • CONTACT SHADOW • WHEELS",func():
        var next: String = str(layers[(layers.find(hidden)+1)%layers.size()])
        load("res://scripts/dev_settings.gd").set_value("developer","hide_layer",next)
        show_page("dev"))
    iso_b.name = "Drift layer isolation"
    STYLE.style_button(iso_b,ui_unit,hidden != "off")
    if _into is GridContainer and _into.get_combined_minimum_size().x+30.0*ui_unit > get_viewport_rect().size.x:
        (_into as GridContainer).columns = 1
    _into = null
    # v0.1.54: the last system BACK events (kept across restarts) so a phone report can say what happened.
    var nav: Node = get_tree().root.get_node_or_null("AndroidBack")
    if nav != null and nav.has_method("log_lines"):
        var back_log := Label.new()
        back_log.name = "System back log"
        back_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        back_log.add_theme_font_size_override("font_size",int(13*ui_unit))
        back_log.add_theme_color_override("font_color",STYLE.DIM)
        back_log.text = "SYSTEM BACK LOG (latest last):\n"+"\n".join(nav.call("log_lines",3 if compact else 6))
        page.add_child(back_log)
    var dev_info := Label.new()
    dev_info.name = "Developer preset info"
    dev_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    dev_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dev_info.add_theme_font_size_override("font_size",int(15*ui_unit))
    dev_info.add_theme_color_override("font_color",STYLE.MUTED)
    dev_info.text = "Developer options are stored apart from your game settings."
    _into = _grid(page) if compact else null
    _big("RESET DEVELOPER DEFAULTS",func():
        load("res://scripts/dev_settings.gd").reset_defaults()
        show_page("dev")).name = "Developer reset"
    _big("EXPORT DEVELOPER PRESET",func():
        var path: String = load("res://scripts/dev_settings.gd").export_preset()
        dev_info.text = "Saved %s (also copied to the clipboard)" % ProjectSettings.globalize_path(path)).name = "Developer export"
    page.add_child(dev_info)
    var bench_label := Label.new()
    bench_label.name = "Benchmark result"
    bench_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bench_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    bench_label.add_theme_font_size_override("font_size",int(16*ui_unit))
    bench_label.add_theme_color_override("font_color",STYLE.MUTED)
    _big("AUDIO BENCHMARK",func(): bench_label.text = audio_benchmark()).name = "Audio benchmark"
    _into = null
    page.add_child(bench_label)
    var info := Label.new()
    info.text = "Godot %s  •  %s renderer" % [Engine.get_version_info().get("string",""),
        str(ProjectSettings.get_setting("rendering/renderer/rendering_method","?"))]
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info.add_theme_font_size_override("font_size",int(15*ui_unit))
    info.add_theme_color_override("font_color",STYLE.MUTED)
    page.add_child(info)
    _small("◀  BACK",func(): show_page("main"))

## DEVELOPER > ELEVATION PHYSICS (terrain tracks only; flat tracks never
## change). Local setting, switchable at any time, no regeneration.
func _elevation_page() -> void:
    _title("ELEVATION PHYSICS")
    var s: Dictionary = PHYS_DEV.load_settings()
    var grade: int = int(s["grade_force"])
    var g: Button = _big("GRADE FORCE: %d %%" % grade,func():
        PHYS_DEV.set_value("grade_force",PHYS_DEV.next_grade(int(PHYS_DEV.load_settings()["grade_force"])))
        show_page("elev"))
    g.name = "Grade force"
    STYLE.style_button(g,ui_unit,grade > 0)
    for item in [["camera_pitch","CAMERA PITCH"],["banking","BANKING / BODY ROLL"],["suspension","SUSPENSION (VISUAL)"],
            ["telemetry","TELEMETRY OVERLAY"]]:
        var key: String = str(item[0])
        var on: bool = bool(s[key])
        var b: Button = _big("%s: %s" % [str(item[1]),"ON" if on else "OFF"],func():
            PHYS_DEV.set_value(key,not bool(PHYS_DEV.load_settings()[key]))
            show_page("elev"))
        b.name = str(item[1])
        STYLE.style_button(b,ui_unit,on)
    var smooth: bool = str(s["grounding"]) == "smooth"
    var gr: Button = _big("GROUNDING: %s" % ("SMOOTH" if smooth else "SNAP"),func():
        PHYS_DEV.set_value("grounding","snap" if str(PHYS_DEV.load_settings()["grounding"]) == "smooth" else "smooth")
        show_page("elev"))
    gr.name = "Grounding"
    var note := Label.new()
    note.text = "0 % = the flat arcade handling. Grade force adds g·sin(slope) along the road; the other switches are visual or readouts."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    note.add_theme_font_size_override("font_size",int(14*ui_unit))
    note.add_theme_color_override("font_color",STYLE.MUTED)
    page.add_child(note)
    _small("◀  BACK",func(): show_page("dev"))

# ------------------------------------------------------------------ helpers

## CPU cost of the engine synth for each car profile on THIS device.
func audio_benchmark() -> String:
    var lines: PackedStringArray = []
    for v in ["red","blue"]:
        var ms: float = SYNTH.benchmark(CARS.engine(v),1.0)
        lines.append("%s: %.1f ms per second of audio (%.1f%% of one core)" % [
            str(CARS.engine(v).get("layout","?")),ms,ms/10.0])
    return "\n".join(lines)

# ------------------------------------------------- v0.1.35 profile + flow

## Every track that can be loaded again: built-in circuits + MY TRACKS.
func _known_tracks(include_trash: bool = false) -> Array:
    var out: Array = []
    for t in TRACKS:
        out.append({"id":str(t[2]),"name":str(t[0]),"path":str(t[1])})
    for t2 in saved_tracks():
        out.append({"id":str(t2["id"]),"name":str(t2["name"]).to_upper(),"path":str(t2["path"])})
    if include_trash:
        var known_ids := {}
        for track in out:
            known_ids[track.id] = true
        for entry in STORE.entries(true):
            if not known_ids.has(entry.id):
                out.append({"id":entry.id,"name":str(entry.name).to_upper(),"path":""})
                known_ids[entry.id] = true
    return out

## The track DRIVE would start now: this session's pick, else the last one the
## player chose (saved), else SHIN-KAWA.
static func current_track() -> String:
    var chosen: String = str(ProjectSettings.get_setting("nitro/selected_track",""))
    if chosen == "":
        chosen = PROFILE.last_track()
    if chosen == PARK_LAYOUT.TRACK_PATH:
        # the Park is a place of its own, never "the track you last raced"
        chosen = PROFILE.last_track()
    if chosen == "" or not FileAccess.file_exists(chosen) or chosen == PARK_LAYOUT.TRACK_PATH:
        chosen = "res://tracks/shin_kawa_v2.json"
    return chosen

## Display name of a track file ("RANDOM TRACK" for a generated one).
static func track_label(path: String) -> String:
    for t in TRACKS:
        if str(t[1]) == path:
            return str(t[0])
    for t2 in saved_tracks():
        if str(t2["path"]) == path:
            return str(t2["name"]).to_upper()
    return "RANDOM TRACK"

func _current_track() -> String:
    return current_track()

func _track_info(path: String) -> Dictionary:
    for t in _known_tracks():
        if str(t["path"]) == path:
            return t
    return {"id":"","name":"RANDOM TRACK","path":path}

func _pick_track(path: String) -> void:
    ProjectSettings.set_setting("nitro/selected_track",path)
    PROFILE.set_last_track(path)
    _after_track_pick()

func _after_track_pick() -> void:
    var back: String = str(ProjectSettings.get_setting("nitro/track_return","setup"))
    ProjectSettings.set_setting("nitro/track_return","setup")
    if back == "garage":
        _go("res://scenes/garage.tscn")
    else:
        show_page("setup")

func _leave_track_list() -> void:
    var back: String = str(ProjectSettings.get_setting("nitro/track_return","setup"))
    ProjectSettings.set_setting("nitro/track_return","setup")
    if back == "garage":
        _go("res://scenes/garage.tscn")
    else:
        show_page("setup")

func _open_garage(from_page: String) -> void:
    ProjectSettings.set_setting("nitro/garage_return",from_page)
    _go("res://scenes/garage.tscn")

func _open_track_list(from: String) -> void:
    ProjectSettings.set_setting("nitro/track_return",from)
    show_page("drive")

## The profile picture + name + stars at the top of the main menu (opens the card).
func _profile_chip() -> void:
    var row := HBoxContainer.new()
    row.name = "Player chip"
    row.add_theme_constant_override("separation",int(12*ui_unit))
    page.add_child(row)
    var av: NitroAvatar = AVATAR.new()
    av.name = "Avatar"
    av.custom_minimum_size = Vector2(86,86)*ui_unit
    if compact:
        av.custom_minimum_size = Vector2.ONE*float(mm["two_line_h"])
    av.set_look(PROFILE.avatar())
    row.add_child(av)
    var stars: int = PROGRESS.total_stars(PROGRESS.rows(_known_tracks(true)))
    var chip: Button = _big("%s\n%s%d" % [PROFILE.get_driver_name().to_upper(),"" if compact else "★ ",stars]+" STARS",func(): show_page("profile"))
    chip.name = "PROFILE"
    _icon(chip,"star")
    chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _move(chip,row)

## RACE SETUP: the one place where track, car and DRIVE meet.
func _setup_page() -> void:
    _title("YOUR RACE")
    var path: String = _current_track()
    var info: Dictionary = _track_info(path)
    var best: int = _best(str(info["id"])) if str(info["id"]) != "" else 0
    var pair: Container = _grid(page)
    _into = pair if compact else null
    var arrow: String = "  ▸  " if not compact else ":  "
    var track_b: Button = _big("TRACK%s%s\n%s" % [arrow,str(info["name"]),("BEST %s PTS" % RESULTS.points(best)) if best > 0 else "NO RUN YET"],
        func(): _open_track_list("setup"))
    track_b.name = "Setup track"
    var car: String = CARS.selected()
    var cinfo: Dictionary = CARS.info(car)
    var car_b: Button = _big("CAR%s%s\n%s • %s" % [arrow,str(cinfo["short"]),str(cinfo["paint"]),"CLICK TO CHANGE" if compact else "TAP TO CHANGE"],func(): _open_garage("setup"))
    car_b.name = "Setup car"
    _into = null
    var selector := LIGHTING_SELECTOR.new()
    selector.name = "Time of day"
    page.add_child(selector)
    selector.configure(TIME.LABELS, TIME.selected(), TIME.select, ui_unit, true)
    var go: Button = _big("DRIVE",_race.bind(path),true)
    go.name = "Setup drive"
    _small("◀  BACK",func(): show_page("main")).name = "Back"

## NITRO WHEELZ PARK (issue #27): ONE open pavement, two ways in. START TUTORIAL = the
## guided lessons (resumes where you stopped); FREE DRIVE = the same pavement with no
## lessons, no gates, no scoring - skip the tutorial any time, also later in the pause menu.
func _park_page() -> void:
    _title("NITRO WHEELZ PARK")
    var lead := Label.new()
    lead.text = "ONE BIG OPEN PAVEMENT\nDonuts • figure-eights • a long eight • orange cones that never stop you"
    lead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    lead.add_theme_font_size_override("font_size",int(17*ui_unit))
    lead.add_theme_color_override("font_color",STYLE.MUTED)
    page.add_child(lead)
    var total: int = PARK_TUTORIAL.LESSONS.size()
    var done: int = PARK_PROGRESS.completed().size()
    var label: String = "START TUTORIAL" if done == 0 else ("CONTINUE TUTORIAL  %d / %d" % [mini(done,total),total])
    var tut: Button = _big(label,_start_park.bind("tutorial"),true)
    tut.name = "Park tutorial"
    if done > 0:
        _big("RESTART TUTORIAL",func(): ProjectSettings.set_setting("nitro/park_reset",true); _start_park("tutorial")).name = "Park tutorial restart"
    _big("FREE DRIVE  •  SKIP TUTORIAL",_start_park.bind("free")).name = "Park free drive"
    var car: String = CARS.selected()
    var cinfo: Dictionary = CARS.info(car)
    _big("CAR%s%s\n%s • %s" % ["  ▸  " if not compact else ":  ",str(cinfo["short"]),str(cinfo["paint"]),"CLICK TO CHANGE" if compact else "TAP TO CHANGE"],func(): _open_garage("park")).name = "Park car"
    _small("◀  BACK",func(): show_page("main")).name = "Back"

## Start the Park in "tutorial" or "free" mode (the same race scene, same pavement).
func _start_park(mode: String) -> void:
    ProjectSettings.set_setting("nitro/park_mode",mode)
    _race(PARK_LAYOUT.TRACK_PATH)

## PLAYER CARD: avatar, name, stars, tracks driven (tap = load it, then pick a car).
func _profile_page() -> void:
    _title("PLAYER CARD")
    var head := HBoxContainer.new()
    head.name = "Card head"
    head.add_theme_constant_override("separation",int(14*ui_unit))
    page.add_child(head)
    var av: NitroAvatar = AVATAR.new()
    av.name = "Avatar"
    av.custom_minimum_size = Vector2(150,150)*ui_unit
    if compact:
        av.custom_minimum_size = Vector2.ONE*float(mm["two_line_h"])*1.8
    av.set_look(PROFILE.avatar())
    head.add_child(av)
    var col := VBoxContainer.new()
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_theme_constant_override("separation",int(8*ui_unit))
    head.add_child(col)
    var name_in := LineEdit.new()
    name_in.name = "Player name"
    name_in.text = PROFILE.get_driver_name()
    name_in.max_length = PROFILE.MAX_LENGTH
    name_in.placeholder_text = "YOUR NAME"
    name_in.custom_minimum_size.y = 52.0*ui_unit
    name_in.add_theme_font_size_override("font_size",int(24*ui_unit))
    _style_input(name_in)
    name_in.text_submitted.connect(func(v: String) -> void:
        if PROFILE.is_valid_input(v):
            name_in.text = PROFILE.set_driver_name(v))
    name_in.focus_exited.connect(func() -> void:
        if PROFILE.is_valid_input(name_in.text):
            name_in.text = PROFILE.set_driver_name(name_in.text)
        else:
            name_in.text = PROFILE.get_driver_name())
    col.add_child(name_in)
    var rows: Array = PROGRESS.rows(_known_tracks(true))
    var stars_l := Label.new()
    stars_l.name = "Total stars"
    stars_l.text = ("%d STARS  •  %d TRACKS" if compact else "★ %d STARS  •  %d TRACKS") % [PROGRESS.total_stars(rows),rows.size()]
    stars_l.add_theme_font_override("font",STYLE.BOLD)
    stars_l.add_theme_font_size_override("font_size",int(20*ui_unit))
    stars_l.add_theme_color_override("font_color",STYLE.GOLD)
    if compact:
        var star_row := HBoxContainer.new()
        star_row.add_theme_constant_override("separation",int(8*ui_unit))
        star_row.add_child(ICONS.rect("star",float(mm["icon"])*1.1,STYLE.stretch_scale(get_viewport()),STYLE.GOLD))
        star_row.add_child(stars_l)
        col.add_child(star_row)
    else:
        col.add_child(stars_l)
    # Look: each button cycles one part of the character.
    var look := HBoxContainer.new()
    look.name = "Look"
    look.add_theme_constant_override("separation",int(8*ui_unit))
    page.add_child(look)
    for part in [["skin","SKIN"],["hair","HAIR"],["style","STYLE"],["shirt","T-SHIRT"]]:
        var lb := Button.new()
        lb.name = "Look "+str(part[0])
        lb.text = str(part[1])
        lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        lb.custom_minimum_size.y = (float(mm["small_h"])*1.1 if compact else 56.0*ui_unit)
        lb.add_theme_font_size_override("font_size",int(17*ui_unit))
        STYLE.style_button(lb,ui_unit)
        lb.pressed.connect(func(): av.set_look(PROFILE.cycle_avatar(str(part[0]))))
        look.add_child(lb)
    var list: VBoxContainer = _scroll_list()
    _section(list,"TRACKS DRIVEN  •  TAP TO DRIVE AGAIN" if not rows.is_empty() else "NO TRACK DRIVEN YET")
    var driven: Container = _grid(list)
    for r in rows:
        var row: Dictionary = r
        var stars_txt: String = PROGRESS.star_text(int(row["best_stars"]))
        if compact:
            stars_txt = "%d/3 STARS" % int(row["best_stars"])   # the ★ ☆ glyphs are not in the shipped fonts
        var label: String = "%s\n%s   %s  •  %s PTS" % [str(row["name"]),stars_txt,
            RESULTS.clock(float(row["best_seconds"])),RESULTS.points(int(row["best_points"]))]
        var path: String = row.path
        var b: Button = _big(label+("\nIN TRACK TRASH" if path == "" else ""),_pick_track.bind(path))
        b.disabled = path == ""
        b.name = "Driven "+str(row["id"])
        _move(b,driven)
    _small("◀  BACK",func(): show_page("main")).name = "Back"

## FIRST LAUNCH: the player card starts with a name.
func _welcome_page() -> void:
    _title("WELCOME, DRIVER")
    var q := Label.new()
    q.text = "WHAT SHOULD WE CALL YOU?"
    q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    q.add_theme_font_size_override("font_size",int(20*ui_unit))
    q.add_theme_color_override("font_color",STYLE.MUTED)
    page.add_child(q)
    var input := LineEdit.new()
    input.name = "Welcome name"
    input.max_length = PROFILE.MAX_LENGTH
    input.placeholder_text = "YOUR NAME"
    input.alignment = HORIZONTAL_ALIGNMENT_CENTER
    input.custom_minimum_size.y = 64.0*ui_unit
    input.add_theme_font_size_override("font_size",int(28*ui_unit))
    _style_input(input)
    page.add_child(input)
    var hint := Label.new()
    hint.text = "%d – %d CHARACTERS  •  LETTERS, DIGITS, SPACE\nYOU CAN CHANGE IT AND DRESS YOUR DRIVER IN PROFILE" % [PROFILE.MIN_LENGTH,PROFILE.MAX_LENGTH]
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hint.add_theme_font_size_override("font_size",int(15*ui_unit))
    hint.add_theme_color_override("font_color",STYLE.DIM)
    page.add_child(hint)
    var go: Button = _big("CONTINUE",func(): _confirm_welcome(input),true)
    go.name = "Welcome continue"
    go.disabled = true
    input.text_changed.connect(func(v: String) -> void: go.disabled = not PROFILE.is_valid_input(v))
    input.text_submitted.connect(func(_v: String) -> void: _confirm_welcome(input))
    _focus_later(input)

## A readable text field in the menu style (glass fill, accent border, white text).
func _style_input(le: LineEdit) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.07,0.06,0.11)
    normal.border_color = STYLE.PINK_SOFT
    normal.set_border_width_all(maxi(2,int(2.0*ui_unit)))
    normal.set_corner_radius_all(int(12.0*ui_unit))
    normal.content_margin_left = 14.0*ui_unit
    normal.content_margin_right = 14.0*ui_unit
    le.add_theme_stylebox_override("normal",normal)
    var focus: StyleBoxFlat = normal.duplicate()
    focus.border_color = STYLE.PINK
    le.add_theme_stylebox_override("focus",focus)
    le.add_theme_color_override("font_color",STYLE.WHITE)
    le.add_theme_color_override("font_placeholder_color",STYLE.DIM)
    le.add_theme_color_override("caret_color",STYLE.PINK)
    le.add_theme_font_override("font",STYLE.BOLD)

func _focus_later(c: Control) -> void:
    await get_tree().process_frame
    if is_instance_valid(c) and c.is_inside_tree():
        c.grab_focus()

func _confirm_welcome(input: LineEdit) -> void:
    if not PROFILE.is_valid_input(input.text):
        status_label.text = "NAME: AT LEAST %d LETTERS OR DIGITS" % PROFILE.MIN_LENGTH
        return
    PROFILE.set_driver_name(input.text)
    show_page("main")

func _title(txt: String) -> void:
    var l := Label.new()
    l.text = txt
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.add_theme_font_override("font",STYLE.BOLD)
    l.add_theme_font_size_override("font_size",int(float(mm["title_font"]) if compact else 26*ui_unit))
    l.add_theme_color_override("font_color",STYLE.WHITE)
    page.add_child(l)

func _big(caption: String, action: Callable, primary: bool = false) -> Button:
    var b := Button.new()
    b.text = caption
    var two_lines: bool = caption.contains("\n")
    b.custom_minimum_size.y = (86.0 if two_lines else 74.0)*ui_unit
    b.add_theme_font_size_override("font_size",int((21.0 if two_lines else 26.0)*ui_unit))
    if compact:
        b.custom_minimum_size.y = float(mm["two_line_h"] if two_lines else mm["button_h"])
        b.add_theme_font_size_override("font_size",int(float(mm["two_line_font"] if two_lines else mm["button_font"])))
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if _is_v2_page():
        if primary:
            b.theme_type_variation = NW_THEME.PRIMARY
    else:
        STYLE.style_button(b,ui_unit,primary)
    b.pressed.connect(action)
    (_into if _into != null else page).add_child(b)
    return b

func _small(caption: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = caption
    b.custom_minimum_size = Vector2(170.0,52.0)*ui_unit
    b.add_theme_font_size_override("font_size",int(17.0*ui_unit))
    if compact:
        b.custom_minimum_size = Vector2(120.0*ui_unit,float(mm["small_h"]))
        b.add_theme_font_size_override("font_size",int(float(mm["small_font"])))
    if not _is_v2_page():
        STYLE.style_button(b,ui_unit)
    b.pressed.connect(action)
    if caption.begins_with("◀"):
        # BACK sits in the footer under the scrolling page: always on screen, thumb size.
        b.custom_minimum_size = Vector2(320.0,64.0)*ui_unit
        b.add_theme_font_size_override("font_size",int(21.0*ui_unit))
        b.set_meta("nw_back",true)
        if compact:
            # Desktop / Web: a vector chevron instead of the missing "◀" glyph, and a mouse-sized button.
            b.text = caption.trim_prefix("◀").strip_edges()
            b.custom_minimum_size = Vector2(mm["back_size"])
            b.add_theme_font_size_override("font_size",int(float(mm["back_font"])))
            _icon(b,"back")
        footer.add_child(b)
        footer.visible = true
    else:
        page.add_child(b)
    return b

func _best(track_id: String) -> int:
    var best: int = 0
    for run in RESULTS.track_runs(track_id):
        best = maxi(best,int((run as Dictionary).get("score",0)))
    return best

func _race(track_path: String) -> void:
    ProjectSettings.set_setting("nitro/selected_track",track_path)
    _go("res://scenes/race.tscn")

func _random_track() -> void:
    # Never start a race with an unvalidated corridor.
    var creator: Variant = load("res://scripts/world/track_generator.gd").new()
    var result: Dictionary = creator.generate(Time.get_ticks_usec())
    if bool(result.get("ok",false)):
        _pick_track(str(result["path"]))
    else:
        status_label.text = "GENERATION FAILED: "+str(result.get("error","unknown"))

func _go(scene: String) -> void:
    last_scene = scene
    if not navigate_enabled:
        return
    if get_tree().get_script() == null and (scene.ends_with("race.tscn") or scene.ends_with("terrain_builder.tscn")):
        # v0.1.27: the loading card appears at once (no frozen menu while
        # the next screen is prepared).
        var b: CanvasLayer = load("res://scripts/ui/busy_overlay.gd").open(self,"LOADING",false,true)
        await get_tree().process_frame
        await get_tree().process_frame
    get_tree().change_scene_to_file(scene)
