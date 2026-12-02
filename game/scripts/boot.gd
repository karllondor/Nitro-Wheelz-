extends Control
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const LIGHTING_SELECTOR = preload("res://scripts/ui/lighting_selector.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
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
## v0.1.65 UI/UX 2.0 (Task 01): one shared design system for every menu page.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME_V2 = preload("res://scripts/ui/v2/nw_theme.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")
const BACKDROP = preload("res://scripts/ui/v2/nw_backdrop.gd")
const GRAPHICS = preload("res://scripts/ui/v2/nw_graphics_settings.gd")
## v0.1.35 flow (owner: "garage: no track, track: no car" was confusing): ONE
## RACE SETUP page (track + car + DRIVE) joins the track list and the garage.
##   main DRIVE -> setup;  setup TRACK -> track list (pick -> back to setup);
##   setup CAR -> garage (back -> setup);  garage TRACK -> track list (pick ->
##   back to the garage);  profile track -> setup (then the garage for the car).
## Scene changes remember where to land via ProjectSettings:
##   nitro/boot_page    first page of the menu after the scene loads (consumed);
##   nitro/track_return "setup" | "garage": where a picked track goes next;
##   nitro/garage_return "main" | "setup": the garage's BACK target.
## v0.1.65 UI/UX 2.0: the same routes and node names, new composition (docs/design/ui-ux-v2, original pc-main.png):
## compact brand header with the real profile chip, angled icon-led navigation, dominant orange DRIFT NOW, hero art of
## the selected car rendered from its in-game model, bottom cards with real Park progress / selected car / personal
## best. Portrait (phones) and landscape (desktop / Web) get separate layouts from the same tokens and components.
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

## Design unit (NWTokens.layout "u"): 1.0 on every 16:9 desktop window, ~1.78 on a portrait phone.
var ui_unit: float = 1.0
## true = desktop / Web landscape layout; false = portrait phone layout.
var compact: bool = false
## Responsive layout of the current viewport (NWTokens.layout).
var L: Dictionary = {}
## Where _big() puts new buttons (a grid on some desktop pages); null = the page itself.
var _into: Container
## Version line shown on the main page (a String: no orphan Label node).
var _stamp_text: String = ""
var _relayout_queued: bool = false
var page: VBoxContainer
## v0.1.52 (issue #65 / #59): every page scrolls inside a bounded area and BACK lives in a footer that never scrolls away.
var page_scroll: NitroTouchScroll
var footer: HBoxContainer
var _column: VBoxContainer
var _top: Control
var _hero: TextureRect
var _backdrop: Control
var _safe: MarginContainer
var _body: HBoxContainer
var page_name: String = ""
var status_label: Label
## Tests / tools: do not really change scene; the request is recorded instead.
var navigate_enabled: bool = true
var last_scene: String = ""
## Track list inspector (desktop) follows the focused / hovered card.
var _inspector: VBoxContainer
## LEADERBOARDS page: which track's local top runs are shown.
var records_track: String = ""
## A sticky primary action kept at the right end of the footer (YOUR RACE: DRIVE).
var _footer_tail: Button

func _measure() -> Vector2:
    L = T.layout(get_viewport())
    compact = not bool(L.mobile)
    ui_unit = float(L.u)
    return L.size

func _ready() -> void:
    STYLE.ensure_settings()
    _measure()
    theme = _make_theme()
    _backdrop = BACKDROP.new("main")
    _backdrop.name = "Backdrop"
    add_child(_backdrop)
    _hero = TextureRect.new()
    _hero.name = "Hero art"
    _hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_hero)
    _safe = MarginContainer.new()
    _safe.name = "Safe area"
    _safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_safe)
    var frame := VBoxContainer.new()
    frame.name = "Frame"
    _safe.add_child(frame)
    _top = Control.new()
    _top.name = "Top holder"
    frame.add_child(_top)
    _body = HBoxContainer.new()
    _body.name = "Body"
    _body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _body.alignment = BoxContainer.ALIGNMENT_CENTER
    frame.add_child(_body)
    var column := VBoxContainer.new()
    _column = column
    column.name = "Page column"
    column.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _body.add_child(column)
    page_scroll = TOUCH_SCROLL.new()
    page_scroll.name = "Page scroll"
    page_scroll.unit = ui_unit
    page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    page_scroll.follow_focus = true
    column.add_child(page_scroll)
    page = VBoxContainer.new()
    page.name = "Menu page"
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page_scroll.add_child(page)
    status_label = Label.new()
    status_label.name = "Status"
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.theme_type_variation = "NWError"
    status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    # an overlay line just above the footer: it never takes layout space from the page
    add_child(status_label)
    footer = HBoxContainer.new()
    footer.name = "Page footer"
    footer.alignment = BoxContainer.ALIGNMENT_BEGIN
    column.add_child(footer)
    _stamp_text = "NITRO WHEELZ v"+str(ProjectSettings.get_setting("application/config/version","unknown"))
    _apply_metrics()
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

func _make_theme() -> Theme:
    return THEME_V2.build(ui_unit,not compact)

## Margins / separations that follow the layout (safe area + padding).
func _apply_metrics() -> void:
    _safe.add_theme_constant_override("margin_left",roundi(float(L.margin_l)))
    _safe.add_theme_constant_override("margin_right",roundi(float(L.margin_r)))
    _safe.add_theme_constant_override("margin_top",roundi(float(L.margin_t)))
    _safe.add_theme_constant_override("margin_bottom",roundi(float(L.margin_b)))
    (_safe.get_node("Frame") as VBoxContainer).add_theme_constant_override("separation",roundi((14.0 if compact else 18.0)*ui_unit))
    _column.add_theme_constant_override("separation",roundi((10.0 if compact else 14.0)*ui_unit))
    page.add_theme_constant_override("separation",roundi((14.0 if compact else 18.0)*ui_unit))
    footer.add_theme_constant_override("separation",roundi(16.0*ui_unit))
    page_scroll.unit = ui_unit
    status_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    status_label.offset_left = float(L.margin_l)
    status_label.offset_right = -float(L.margin_r)
    status_label.offset_bottom = -float(L.margin_b)-(56.0 if compact else 108.0)*ui_unit
    status_label.offset_top = status_label.offset_bottom-34.0*ui_unit

func _queue_relayout() -> void:
    if not _relayout_queued:
        _relayout_queued = true
        call_deferred("_relayout")

## Window resized (desktop / Web): new metrics, same page. The welcome page keeps what the player is typing.
func _relayout() -> void:
    _relayout_queued = false
    if not is_inside_tree():
        return
    var before: String = str(L.get("mode",""))+str(L.get("size",Vector2.ZERO))
    _measure()
    if before == str(L.get("mode",""))+str(L.get("size",Vector2.ZERO)):
        return
    theme = _make_theme()
    _apply_metrics()
    if page_name == "welcome":
        _apply_page_layout(page_name)
    else:
        show_page(page_name)

## Column width per page: full-width compositions (main, setup, tracks, profile, settings, records) or a centred form.
func _apply_page_layout(which: String) -> void:
    var full: bool = not compact or ["main","setup","drive","profile","settings","records"].has(which)
    _column.size_flags_horizontal = Control.SIZE_EXPAND_FILL if full else Control.SIZE_SHRINK_CENTER
    _column.custom_minimum_size.x = 0.0 if full else minf(float(L.size.x)-float(L.margin_l)-float(L.margin_r),
        (980.0 if ["dev","track_trash"].has(which) else 760.0)*ui_unit)
    # The page scrolls only when its content is taller than the window (expanding children fill it otherwise).
    page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    var bd: NWBackdrop = _backdrop as NWBackdrop
    bd.style = ("main" if which == "main" else "plain") if compact else ("mobile" if which == "main" else "mobile_plain")
    bd.plate_texture = MAIN_PADDOCK if which == "main" else null
    bd.plate_focus = Vector2(0.57, 0.62) if compact else Vector2(0.55, 0.65)
    bd.plate_area = Rect2()
    _backdrop.queue_redraw()
    _place_hero(which)

## Hero placement (owner polish 2026-12-01): the selected car's still (rendered from its in-game model with its own
## contact shadow and a restrained reflection, assets/ui/v2/hero) stands on the floor of the approved garage plate:
## its body box (hero_boxes.json) is scaled to the plate and its tyre line put on the plate floor, then kept inside
## the stage right of the navigation, under the header and above the cards (every window shape).
func _place_hero(which: String) -> void:
    _hero.visible = which == "main" and compact
    if not _hero.visible:
        return
    var car: String = CARS.selected()
    _hero.texture = DATA.car_hero(car)
    var s: Vector2 = L.size
    var u: float = ui_unit
    var stage_l: float = float(L.margin_l)+450.0*u
    var stage_t: float = float(L.margin_t)+86.0*u
    var stage := Rect2(stage_l,stage_t,s.x-float(L.margin_r)-stage_l,s.y-float(L.margin_b)-150.0*u-stage_t)
    var ground: Vector2 = stage.position + stage.size * Vector2(0.54, 0.92)
    var r: Rect2 = BACKDROP.hero_rect(DATA.car_box(car),ground,stage.size.x * 0.92,stage)
    _hero.position = r.position
    _hero.size = r.size

func _clear_page() -> void:
    for holder in [page,footer,_top]:
        for child in (holder as Node).get_children():
            holder.remove_child(child)
            child.queue_free()
    status_label.text = ""
    _into = null
    _inspector = null
    _footer_tail = null
    page.add_theme_constant_override("separation",roundi((14.0 if compact else 18.0)*ui_unit))
    _exit_armed_ms = -100000

## v0.1.65: page_scroll fills the body (SIZE_EXPAND_FILL), so BACK in the footer is always on screen; kept for callers.
func _fit_page() -> void:
    if page_scroll == null or not is_inside_tree():
        return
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
    _apply_page_layout(which)
    page_scroll.scroll_vertical = 0
    _build_top(which)
    match which:
        "drive": _drive_page()
        "track_trash": _track_trash_page()
        "setup": _setup_page()
        "park": _park_page()
        "profile": _profile_page()
        "records": _records_page()
        "welcome": _welcome_page()
        "build": _build_page()
        "settings": _settings_page()
        "dev": _dev_page()
        "elev": _elevation_page()
        _:
            page_name = "main"
            _place_hero("main")
            _main_page()
    if compact and footer.get_child_count() > 0:
        var sp: Control = UI.spacer(false)
        var hints: Control = UI.hints([["ENTER","SELECT"],["ESC","BACK"],["ARROWS","NAVIGATE"]],L)
        footer.add_child(sp)
        footer.add_child(hints)
        if _footer_tail != null:
            footer.move_child(_footer_tail,footer.get_child_count()-1)
    footer.visible = footer.get_child_count() > 0
    _fit_page()
    var first := page.find_child("Tab " + settings_tab, true, false) as Control if which == "settings" else null
    if first == null:
        for child in page.find_children("*","Button",true,false):
            var b: Button = child
            if not b.disabled and b.focus_mode == Control.FOCUS_ALL:
                first = b
                break
    if first == null:
        first = page.find_child("DRIVE",true,false) as Control
    if first != null:
        first.grab_focus()
    # the focus must not scroll a long page away from its top
    page_scroll.set_deferred("scroll_vertical",0)

## Global header: logo, breadcrumb, profile chip (the welcome page has no profile yet).
func _build_top(which: String) -> void:
    var crumbs := {"setup":"PLAY  /  YOUR RACE","drive":"PLAY  /  TRACK SELECT","track_trash":"TRACKS  /  TRACK TRASH",
        "park":"PLAY  /  NITRO WHEELZ PARK","profile":"DRIVER  /  PLAYER CARD","records":"DRIVER  /  LEADERBOARDS",
        "build":"CREATE  /  TRACK BUILDER","settings":"SETTINGS","dev":"SETTINGS  /  DEVELOPER","elev":"DEVELOPER  /  ELEVATION PHYSICS"}
    var bar: Control = UI.top_bar(L,func(): show_page("profile"),str(crumbs.get(which,"")) if compact else "",which != "welcome")
    bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _top.custom_minimum_size.y = bar.custom_minimum_size.y
    _top.add_child(bar)
    if which == "main" and not compact:
        bar.get_node("Nitro Wheelz Graffiti Crown Logo").hide()
        bar.move_child(bar.get_node("PROFILE"), 0)

# ------------------------------------------------------------------ MAIN

const MAIN_PADDOCK = preload("res://assets/ui/v2/menu_art/dusk-paddock.jpg")
const MAIN_ILLUSTRATIONS := [
    preload("res://assets/ui/v2/menu_art/drift.webp"),
    preload("res://assets/ui/v2/menu_art/garage.webp"),
    preload("res://assets/ui/v2/menu_art/tracks.webp"),
    preload("res://assets/ui/v2/menu_art/people.webp"),
    preload("res://assets/ui/v2/menu_art/builder.webp"),
    preload("res://assets/ui/v2/menu_art/settings.webp"),
]

func _main_page() -> void:
    if compact:
        _main_desktop()
    else:
        _main_mobile()

## Desktop / Web (reference pc-main.png): angled nav rail left, hero right / centre, three real-data cards bottom.
func _main_desktop() -> void:
    var u: float = ui_unit
    var row := UI.hbox(34.0*u,"Main layout")
    row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_child(row)
    var nav := UI.vbox(14.0*u,"Main navigation")
    nav.custom_minimum_size.x = 400.0*u
    nav.size_flags_vertical = Control.SIZE_EXPAND_FILL
    row.add_child(nav)
    nav.add_child(UI.spacer())
    _add_main_navigation(nav)
    nav.add_child(UI.spacer())
    var tools := UI.hbox(12.0*u,"Main tools")
    nav.add_child(tools)
    var dev: Button = UI.button("DEVELOPER",func(): show_page("dev"),L,"NWGhost","wrench","DEVELOPER")
    dev.custom_minimum_size = Vector2(0.0,44.0*u)
    dev.clip_text = false
    tools.add_child(dev)
    if not OS.has_feature("mobile"):
        var quit: Button = UI.button("QUIT",func(): get_tree().quit(),L,"NWGhost","exit","QUIT")
        quit.custom_minimum_size = Vector2(0.0,44.0*u)
        quit.clip_text = false
        tools.add_child(quit)
    var hint := UI.label("WASD DRIVE  •  SPACE HANDBRAKE  •  C CAMERA  •  ESC PAUSE","NWSmall",true)
    hint.name = "Controls hint"
    nav.add_child(hint)
    var right := UI.vbox(12.0*u,"Main stage")
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right.size_flags_vertical = Control.SIZE_EXPAND_FILL
    row.add_child(right)
    right.add_child(UI.spacer())
    var cards := UI.hbox(16.0*u,"Main cards")
    cards.custom_minimum_size.y = 150.0*u
    right.add_child(cards)
    for c in _main_cards():
        (c as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
        cards.add_child(c)
    var stamp_row := UI.hbox(0.0)
    stamp_row.add_child(UI.spacer(false))
    stamp_row.add_child(_stamp_label())
    right.add_child(stamp_row)

## Phones (portrait, mobile-main-portrait.png): logo, hero of the selected car, DRIFT NOW, full-width angled tiles.
func _main_mobile() -> void:
    var u: float = ui_unit
    page.add_theme_constant_override("separation",roundi(12.0*u))
    var stage := Control.new()
    stage.name = "Hero stage"
    stage.custom_minimum_size.y = 380.0*u
    stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
    stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
    page.add_child(stage)
    var hero := TextureRect.new()
    hero.name = "Hero car"
    hero.texture = DATA.car_hero(CARS.selected())
    hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    hero.stretch_mode = TextureRect.STRETCH_SCALE
    hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
    stage.add_child(hero)
    var logo := TextureRect.new()
    logo.name = "Main title logo"
    logo.texture = T.LOGO
    logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    logo.anchor_left = 0.10
    logo.anchor_right = 0.90
    logo.offset_top = -17.0*u
    logo.offset_bottom = 191.0*u
    stage.add_child(logo)
    # The selected car is staged on the wet asphalt behind this Control.
    stage.resized.connect(_place_mobile_hero.bind(stage,hero))
    var tag := UI.label(str(CARS.info(CARS.selected())["short"]),"NWCaps")
    tag.name = "Hero caption"
    tag.add_theme_color_override("font_color",T.MUTED)
    stage.add_child(tag)
    tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
    _add_main_navigation(page)
    var park: Vector2i = DATA.park_progress()
    var park_b: Button = UI.nav("PARK  •  %d / %d LESSONS" % [park.x,park.y],"cone",func(): show_page("park"),L,false,"PARK")
    page.add_child(park_b)
    var tools := UI.hbox(14.0*u,"Main tools")
    var dev: Button = UI.button("DEVELOPER",func(): show_page("dev"),L,"NWGhost","wrench","DEVELOPER")
    dev.custom_minimum_size = Vector2(300.0*u,float(L.target)*0.8)
    tools.add_child(dev)
    tools.add_child(UI.spacer(false))
    tools.add_child(_stamp_label())
    page.add_child(tools)

func _place_mobile_hero(stage: Control, hero: TextureRect) -> void:
    if not is_instance_valid(stage) or not is_instance_valid(hero):
        return
    var sz: Vector2 = stage.size
    var logo_height: float = 153.0 * ui_unit
    var stage_rect := Rect2(sz.x * 0.015, logo_height, sz.x * 0.97, maxf(1.0, sz.y - logo_height))
    var ground: Vector2 = stage_rect.position + stage_rect.size * Vector2(0.50, 0.88)
    var r: Rect2 = BACKDROP.hero_rect(DATA.car_box(CARS.selected()), ground, sz.x * 0.96, stage_rect)
    hero.position = r.position
    hero.size = r.size
    var bd: NWBackdrop = _backdrop as NWBackdrop
    var top: float = stage.get_global_rect().end.y
    if absf(bd.plate_area.end.y-(top+24.0*ui_unit)) > 0.5:
        bd.plate_area = Rect2(0.0,0.0,L.size.x,top+24.0*ui_unit)
        bd.queue_redraw()

func _add_main_navigation(parent: Container) -> void:
    var entries := _nav_items()
    for index in range(entries.size()):
        var item: Array = entries[index]
        var button := UI.nav(str(item[0]), str(item[1]), item[2], L, bool(item[3]), str(item[4])) as NWNavButton
        button.illustration = MAIN_ILLUSTRATIONS[index]
        parent.add_child(button)

## [caption, icon, action, primary, node name] — node names kept from v0.1.64 (tests, Android QA scripts).
func _nav_items() -> Array:
    return [
        ["DRIFT NOW","drift",func(): show_page("setup"),true,"DRIVE"],
        ["GARAGE","garage",func(): _open_garage("main"),false,"GARAGE"],
        ["TRACKS","tracks",func(): _open_track_list("setup"),false,"TRACKS"],
        ["MULTIPLAYER","people",func(): _go("res://scenes/multiplayer_lobby.tscn"),false,"LOCAL MULTIPLAYER"],
        ["BUILDER","wrench",func(): show_page("build"),false,"TRACK BUILDER"],
        ["SETTINGS","gear",func(): show_page("settings"),false,"SETTINGS"]]

func _stamp_label() -> Label:
    var l := UI.label(_stamp_text,"NWSmall")
    l.name = "Version stamp"
    return l

## Bottom cards (reference: daily challenge / garage progress / latest PB) with REAL data only: Park tutorial lessons,
## the selected car, the personal best on the selected track. Each card is one native button.
func _main_cards() -> Array:
    var u: float = ui_unit
    var out: Array = []
    var park: Vector2i = DATA.park_progress()
    var c1: Button = _card_button("PARK",func(): show_page("park"))
    var b1: VBoxContainer = _card_body(c1)
    b1.add_child(_card_caption("PARK LESSONS","cone"))
    # the title is the Park's name (runtime OCR checks click it); no second "DRIVE" caption on the main page
    var pt := UI.label("NITRO WHEELZ PARK","NWBody",true)
    pt.add_theme_font_override("font",T.FONT_BOLD)
    pt.add_theme_font_size_override("font_size",roundi(T.BUTTON*u))
    pt.max_lines_visible = 3
    pt.name = "Park title"
    _fit_one_line(pt,roundi(T.BUTTON*u))
    b1.add_child(pt)
    var prog := UI.hbox(10.0*u)
    var m: Control = UI.meter(float(park.x)/maxf(1.0,float(park.y)),L)
    m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    prog.add_child(m)
    prog.add_child(UI.label("%d / %d" % [park.x,park.y],"NWCaps"))
    b1.add_child(prog)
    out.append(c1)
    var car: String = CARS.selected()
    var info: Dictionary = CARS.info(car)
    var c2: Button = _card_button("Main car",func(): _open_garage("main"))
    var b2: VBoxContainer = _card_body(c2)
    b2.add_child(_card_caption("YOUR CAR","garage"))
    var cn := UI.label(str(info["short"]),"NWData",true)
    cn.max_lines_visible = 2
    b2.add_child(cn)
    var cs := UI.label("%s  •  %s" % [str(info["name"]),str(info["note"]).get_slice(" • ",0)],"NWCaps",true)
    cs.max_lines_visible = 2
    b2.add_child(cs)
    out.append(c2)
    var path: String = _current_track()
    var tinfo: Dictionary = _track_info(path)
    var best: Dictionary = DATA.best(str(tinfo["id"])) if str(tinfo["id"]) != "" else {"points":0,"seconds":INF,"stars":0,"runs":0}
    var c3: Button = _card_button("Main best",func(): _open_track_list("setup"))
    var row3 := UI.hbox(12.0*u)
    row3.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    row3.mouse_filter = Control.MOUSE_FILTER_IGNORE
    c3.add_child(row3)
    var b3: VBoxContainer = UI.vbox(4.0*u)
    b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b3.alignment = BoxContainer.ALIGNMENT_CENTER
    row3.add_child(b3)
    b3.add_child(_card_caption("PERSONAL BEST","trophy"))
    var tn := UI.label(str(tinfo["name"]),"NWBody",true)
    tn.max_lines_visible = 2
    b3.add_child(tn)
    if int(best.runs) > 0:
        b3.add_child(UI.label(DATA.clock(float(best.seconds)),"NWDataOrange",true))
        b3.add_child(UI.label("%s PTS" % DATA.points(int(best.points)),"NWCaps",true))
    else:
        b3.add_child(UI.label("NO RUN YET","NWData",true))
    # the outline joins the card only when the card has room for it next to the text (narrow windows: text only)
    var card_w: float = (float(L.size.x)-float(L.margin_l)-float(L.margin_r)-434.0*u-32.0*u)/3.0
    if card_w >= 230.0*u:
        var map: Control = UI.track_map(path,L,0.8)
        map.custom_minimum_size = Vector2(72.0*u,72.0*u)
        map.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        row3.add_child(map)
    _pad_card(row3)
    out.append(c3)
    return out

## Keeps a short title on ONE line (the exported-build OCR check reads "NITRO WHEELZ PARK" as one line): the font
## shrinks to the label's width, down to min_k of its size; narrower than that it wraps (never clipped).
func _fit_one_line(l: Label, base_px: int, min_k: float = 0.75) -> void:
    var fit := func() -> void:
        var avail: float = l.size.x - 2.0
        if avail <= 0.0:
            return
        var f: Font = l.get_theme_font("font")
        var px: int = base_px
        var floor_px: int = roundi(float(base_px)*min_k)
        while px > floor_px and f.get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > avail:
            px -= 1
        if l.get_theme_font_size("font_size") != px:
            l.add_theme_font_size_override("font_size",px)
    l.resized.connect(fit)

## A card caption that wraps instead of running past the face (icon + NWCaps).
func _card_caption(text: String, icon_name: String) -> HBoxContainer:
    var row: HBoxContainer = UI.caption(text,L,icon_name)
    var l: Label = row.get_child(row.get_child_count()-1)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return row

func _card_button(node_name: String, action: Callable) -> Button:
    var b := Button.new()
    b.name = node_name
    b.theme_type_variation = "NWCardButton"
    b.focus_mode = Control.FOCUS_ALL
    b.pressed.connect(action)
    return b

func _card_body(card: Button) -> VBoxContainer:
    var v := UI.vbox(6.0*ui_unit,"Card body")
    v.alignment = BoxContainer.ALIGNMENT_CENTER
    v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    v.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(v)
    _pad_card(v)
    return v

## Content of a whole-card button sits inside its angled face: the theme's content margins (inset + lean + padding).
func _pad_card(c: Control, variation: String = "NWCardButton") -> void:
    var sb: StyleBox = theme.get_stylebox("normal",variation) if theme != null else null
    c.offset_left = sb.content_margin_left if sb != null else 22.0*ui_unit
    c.offset_right = -(sb.content_margin_right if sb != null else 16.0*ui_unit)
    c.offset_top = sb.content_margin_top+4.0*ui_unit if sb != null else 12.0*ui_unit
    c.offset_bottom = -(sb.content_margin_bottom+4.0*ui_unit) if sb != null else -12.0*ui_unit

# ------------------------------------------------------------------ TRACK SELECT

## TRACK SELECT (reference pc-track-select.png): category rail, track cards drawn from the compiled geometry with real
## best score / time / three stars, an inspector of the focused track. Picking a card keeps the v0.1.35 contract
## (select and return to setup / garage). MY TRACKS keep EDIT / RENAME / DELETE and the Track Trash.
func _drive_page() -> void:
    _title("TRACK SELECT","CHOOSE A TRACK TO DRIFT")
    var u: float = ui_unit
    var mine: Array[Dictionary] = saved_tracks()
    var deleted := STORE.entries(true)
    var row := UI.hbox(22.0*u,"Track select layout")
    row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_child(row)
    var list_holder: Control = row
    var list: VBoxContainer
    if compact:
        var rail := UI.vbox(12.0*u,"Track categories")
        rail.custom_minimum_size.x = 270.0*u
        row.add_child(rail)
        rail.add_child(_category("CIRCUITS","%d" % TRACKS.size(),"flag",func(): _scroll_to("Section CIRCUITS"),true))
        rail.add_child(_category("MY TRACKS","%d" % mine.size(),"tracks",func(): _scroll_to("Section MY TRACKS")))
        if not deleted.is_empty():
            var trash: Button = _category("TRACK TRASH","%d" % deleted.size(),"trash",func(): show_page("track_trash"))
            trash.name = "TRACK TRASH"
            rail.add_child(trash)
        var rnd: Button = _category("RANDOM TRACK","","bolt",_random_track)
        rnd.name = "Track random"
        rail.add_child(rnd)
        rail.add_child(UI.spacer())
        var scroll: NitroTouchScroll = TOUCH_SCROLL.new()
        scroll.name = "Track list scroll"
        scroll.unit = u
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        scroll.follow_focus = true
        scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
        row.add_child(scroll)
        list = _scroll_list(scroll)
        _inspector = UI.vbox(10.0*u,"Track inspector")
        _inspector.custom_minimum_size.x = 330.0*u
        row.add_child(_inspector)
        _inspect(_current_track())
    else:
        row.queue_free()
        _inspector = UI.vbox(10.0*u,"Track inspector")
        page.add_child(_inspector)
        _inspect(_current_track())
        list = _scroll_list(page)
    # columns follow the room the list really has (window width minus rail, inspector, margins and gaps)
    var avail: float = float(L.size.x)-float(L.margin_l)-float(L.margin_r)-(270.0+330.0+2.0*22.0+16.0)*u
    var cols: int = clampi(int(avail/(200.0*u)),1,3)
    # a player track card carries EDIT / RENAME / DELETE under it: the column must hold three captions
    var own_cols: int = clampi(int(avail/(400.0*u)),1,3)
    _section(list,"CIRCUITS")
    var circuits: Container = _grid(list,cols)
    for t in TRACKS:
        var b: Button = _track_card(str(t[0]),str(t[1]),str(t[2]),true)
        b.name = "Track "+str(t[2])
        circuits.add_child(b)
    _section(list,"MY TRACKS" if not mine.is_empty() else "MY TRACKS • none yet: TRACK BUILDER")
    var own: Container = _grid(list,own_cols)
    for t in mine:
        var holder := UI.vbox(6.0*u,"My track "+str(t["id"]))
        holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        own.add_child(holder)
        var path: String = t.path
        var drive: Button = _track_card(str(t.name).to_upper(),path,str(t.id),false)
        drive.name = "Track custom"
        holder.add_child(drive)
        # EDIT / RENAME / DELETE flow onto a second line in a narrow column instead of widening the page
        var actions := HFlowContainer.new()
        actions.name = "Actions"
        actions.add_theme_constant_override("h_separation",roundi(8.0*u))
        actions.add_theme_constant_override("v_separation",roundi(8.0*u))
        holder.add_child(actions)
        var edit := _track_action(actions,"EDIT",_edit_track.bind(path))
        edit.name = "Edit "+str(t.id)
        _track_action(actions,"RENAME",_rename_saved_track.bind(path))
        _track_action(actions,"DELETE",_delete_saved_track.bind(path)).theme_type_variation = "NWDanger"
    if not compact:
        if not deleted.is_empty():
            var trash2: Button = UI.button("TRACK TRASH  •  %d" % deleted.size(),func(): show_page("track_trash"),L,"NWGhost","trash","TRACK TRASH")
            trash2.text = "TRACK TRASH"
            list.add_child(trash2)
        _section(list,"QUICK")
        list.add_child(UI.button("RANDOM TRACK",_random_track,L,"","bolt","Track random"))
    var back: Button = _small("◀  BACK",_leave_track_list)
    back.name = "Back"

func _category(title: String, sub: String, icon_name: String, action: Callable, on: bool = false) -> Button:
    var b: Button = UI.button(title,action,L,"NWSelected" if on else "",icon_name,"Category "+title)
    # the caption stays the exact title (tests and screen readers); the count is a small label inside the tile
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
    b.custom_minimum_size.y = 64.0*ui_unit
    b.tooltip_text = sub
    if sub != "":
        var count := UI.label(sub,"NWSmall")
        count.name = "Count"
        count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        var sb: StyleBox = theme.get_stylebox("normal",b.theme_type_variation if b.theme_type_variation != "" else "Button")
        count.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
        count.offset_left = -60.0*ui_unit-sb.content_margin_right
        count.offset_right = -sb.content_margin_right
        count.offset_top = -14.0*ui_unit
        count.offset_bottom = 14.0*ui_unit
        b.add_child(count)
    return b

func _scroll_to(node_name: String) -> void:
    var target: Control = page.find_child(node_name,true,false) as Control
    var sc: ScrollContainer = page.find_child("Track list scroll",true,false) as ScrollContainer
    if target != null and sc != null:
        sc.ensure_control_visible(target)
        sc.scroll_vertical = int(target.position.y)

## One track card: compiled outline, name, best score / time, three stars. Hover / focus feeds the inspector.
func _track_card(title: String, path: String, id: String, builtin: bool) -> Button:
    var u: float = ui_unit
    var best: Dictionary = DATA.best(id)
    var selected: bool = path == _current_track()
    var b := Button.new()
    b.theme_type_variation = "NWCardSelected" if selected else "NWCardButton"
    b.focus_mode = Control.FOCUS_ALL
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    # desktop: <= 26 % of a 720-unit window (ui_desktop_layout_test card cap); the preview becomes a wide strip
    b.custom_minimum_size.y = (184.0 if compact else 170.0)*u
    b.clip_text = true
    # the text is kept for screen readers / tests; it is drawn by the labels below
    b.text = "%s\n%s" % [title,("BEST %s PTS" % DATA.points(int(best.points))) if int(best.runs) > 0 else "NO RUN YET"]
    b.add_theme_color_override("font_color",Color(0,0,0,0))
    b.add_theme_color_override("font_hover_color",Color(0,0,0,0))
    b.add_theme_color_override("font_focus_color",Color(0,0,0,0))
    b.add_theme_color_override("font_pressed_color",Color(0,0,0,0))
    b.add_theme_color_override("font_hover_pressed_color",Color(0,0,0,0))
    b.pressed.connect(_pick_track.bind(path))
    b.focus_entered.connect(_inspect.bind(path))
    b.mouse_entered.connect(_inspect.bind(path))
    var lay: BoxContainer = UI.vbox(6.0*u) if compact else UI.hbox(16.0*u)
    lay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    b.add_child(lay)
    _pad_card(lay,b.theme_type_variation)
    # owner polish: the real circuit (cached still from the race scene) with its compiled outline in the corner;
    # player tracks have no still and show the outline alone
    var art: Control = _track_art(id,path,0.55 if compact else 0.6)
    art.size_flags_vertical = Control.SIZE_EXPAND_FILL
    art.size_flags_horizontal = Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
    art.custom_minimum_size = Vector2(0.0 if compact else 190.0*u,0.0)
    lay.add_child(art)
    var info := UI.vbox(2.0*u)
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info.alignment = BoxContainer.ALIGNMENT_CENTER
    lay.add_child(info)
    var name_l := UI.label(title,"NWBody" if compact else "NWData",true)
    name_l.name = "Track title"
    name_l.add_theme_font_override("font",T.FONT_BOLD)
    name_l.max_lines_visible = 2
    info.add_child(name_l)
    var meta := UI.hbox(8.0*u)
    meta.add_child(UI.stars(int(best.stars),L,0.7))
    var kind := UI.label(DATA.track_kind(path) if compact else ("BUILT-IN" if builtin else "MY TRACK")+"  •  "+DATA.track_kind(path),"NWSmall",true)
    kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    meta.add_child(kind)
    info.add_child(meta)
    var pb := UI.label(("%s PTS  •  %s" % [DATA.points(int(best.points)),DATA.clock(float(best.seconds))]) if int(best.runs) > 0 else "NO RUN YET",
        "NWKicker" if int(best.runs) > 0 else "NWSmall",true)
    info.add_child(pb)
    return b

## Track art: the cached in-game still (cover-cropped inside a clipping frame) with the compiled outline over its
## corner, or the outline alone (player tracks, missing still).
func _track_art(id: String, path: String, map_k: float) -> Control:
    var u: float = ui_unit
    var tex: Texture2D = DATA.track_preview(id)
    var frame := Control.new()
    frame.name = "Track art"
    frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    if tex == null:
        var only: Control = UI.track_map(path,L,map_k)
        only.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        frame.add_child(only)
        return frame
    frame.clip_contents = true
    var pic := TextureRect.new()
    pic.name = "Track preview"
    pic.texture = tex
    pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
    pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    frame.add_child(pic)
    var shade := TextureRect.new()
    shade.texture = BACKDROP.fade(0.0,0.75,true)
    shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    shade.stretch_mode = TextureRect.STRETCH_SCALE
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.anchor_left = 0.55
    frame.add_child(shade)
    var map: Control = UI.track_map(path,L,map_k*0.7)
    map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    map.anchor_left = 0.62
    map.anchor_top = 0.38
    map.offset_right = -4.0*u
    map.offset_bottom = -4.0*u
    frame.add_child(map)
    return frame

## Inspector of one track (desktop rail + phone summary): big outline, kind / length, stars, best score / time, runs.
func _inspect(path: String) -> void:
    if _inspector == null or not is_instance_valid(_inspector):
        return
    for c in _inspector.get_children():
        _inspector.remove_child(c)
        c.queue_free()
    var u: float = ui_unit
    var info: Dictionary = _track_info(path)
    var best: Dictionary = DATA.best(str(info["id"])) if str(info["id"]) != "" else {"points":0,"seconds":INF,"stars":0,"runs":0}
    var geo: Dictionary = DATA.track_geometry(path)
    var p: PanelContainer = UI.card("",L,"","NWGlass","Inspector card")
    p.size_flags_vertical = Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
    _inspector.add_child(p)
    var body: VBoxContainer = UI.body(p)
    var title := UI.label(str(info["name"]),"NWSection",true)
    title.name = "Inspector title"
    body.add_child(title)
    body.add_child(UI.label(("CURRENT SELECTION" if path == _current_track() else "PREVIEW")+"  •  "+DATA.track_kind(path)+
        ("  •  %.1f KM" % (float(geo.length)/1000.0) if bool(geo.ok) else ""),"NWCaps"))
    var art: Control = _track_art(str(info["id"]),path,1.1)
    art.name = "Inspector art"
    art.custom_minimum_size.y = (170.0 if compact else 230.0)*u
    art.size_flags_vertical = Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
    body.add_child(art)
    var srow := UI.hbox(10.0*u)
    srow.add_child(UI.label("STARS EARNED","NWCaps"))
    srow.add_child(UI.spacer(false))
    srow.add_child(UI.stars(int(best.stars),L,0.9))
    srow.add_child(UI.label("%d / 3" % int(best.stars),"NWCaps"))
    body.add_child(srow)
    body.add_child(UI.rule(L))
    body.add_child(UI.stat_row("trophy","BEST SCORE",DATA.points(int(best.points)) if int(best.runs) > 0 else "—","",L))
    body.add_child(UI.stat_row("timer","BEST TIME",DATA.clock(float(best.seconds)) if int(best.runs) > 0 else "—","",L))
    body.add_child(UI.stat_row("flag","RUNS ON THIS DEVICE",str(int(best.runs)),"",L))

func _track_action(row: Container, caption: String, action: Callable) -> Button:
    var b: Button = UI.button(caption,action,L,"NWGhost",{"EDIT":"edit","RENAME":"rename","DELETE":"trash"}.get(caption,""))
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.custom_minimum_size.y = (40.0 if compact else float(L.target)/ui_unit)*ui_unit
    row.add_child(b)
    return b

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
    _title("TRACK TRASH","RESTORE A DELETED TRACK TO MY TRACKS")
    var list := _scroll_list(page)
    for entry in STORE.entries(true):
        var path: String = entry.path
        var button: Button = UI.button("RESTORE  •  "+str(entry.name),func():
            var error := STORE.restore(path)
            if error == "":
                show_page("drive")
            else:
                status_label.text = error,L,"","restart")
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.custom_minimum_size.y = (56.0 if compact else 96.0)*ui_unit
        list.add_child(button)
    if STORE.entries(true).is_empty():
        list.add_child(UI.label("TRACK TRASH IS EMPTY","NWMuted"))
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

## A list VBox inside `parent` (the page on phones, the track list scroll on desktop).
func _scroll_list(parent: Node = null) -> VBoxContainer:
    var list := VBoxContainer.new()
    list.name = "Track list"
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation",int(14*ui_unit))
    (parent if parent != null else page).add_child(list)
    return list

## Equal columns on desktop / Web; a single column on a phone.
func _grid(parent: Node, columns: int = 2) -> Container:
    if not compact:
        return parent as Container
    var g := GridContainer.new()
    g.name = "Grid"
    g.columns = columns
    g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    g.add_theme_constant_override("h_separation",int(14.0*ui_unit))
    g.add_theme_constant_override("v_separation",int(14.0*ui_unit))
    parent.add_child(g)
    return g

## A vector icon on a button (the shipped fonts have no arrow / star glyphs; the Web has no fallback font).
func _icon(button: Button, icon: String, right: bool = false) -> void:
    button.icon = UI.icon_tex(icon,UI.icon_px(L),L)
    button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT

func _section(parent: Node, txt: String) -> void:
    var l := UI.label(txt,"NWKicker" if txt.begins_with("MY") else "NWCaps")
    l.name = "Section "+txt
    l.add_theme_font_size_override("font_size",roundi((17.0 if compact else 24.0)*ui_unit))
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

## SETTINGS: tabs for the existing player settings (sound + volumes + accent + driver name: settings_panel.gd, stored in
## nitro_settings.cfg / nitro_driver.cfg), the existing graphics choices (same developer keys and values as DEVELOPER,
## nitro_dev.cfg, next race) and a read-only controls overview. No invented options.
static var settings_tab: String = "sound"
func _settings_page() -> void:
    _title("SETTINGS","SOUND • STYLE • GRAPHICS • CONTROLS")
    var u: float = ui_unit
    var row: BoxContainer = UI.hbox(22.0*u,"Settings layout") if compact else UI.vbox(16.0*u,"Settings layout")
    row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_child(row)
    var tabs: BoxContainer = UI.vbox(10.0*u,"Settings tabs") if compact else UI.hbox(8.0*u,"Settings tabs")
    if compact:
        tabs.custom_minimum_size.x = 260.0*u
    row.add_child(tabs)
    for t in [["sound","SOUND & STYLE","speaker"],["graphics","GRAPHICS","monitor"],["controls","CONTROLS","car"]]:
        var on: bool = settings_tab == str(t[0])
        var tb: Button = UI.button(str(t[1]) if compact else str(t[1]).get_slice(" ",0),func():
            settings_tab = str(t[0])
            show_page("settings"),L,"NWTabOn" if on else "NWTab",str(t[2]),"Tab "+str(t[0]))
        tb.alignment = HORIZONTAL_ALIGNMENT_LEFT if compact else HORIZONTAL_ALIGNMENT_CENTER
        tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not compact else Control.SIZE_FILL
        tabs.add_child(tb)
    var box: PanelContainer = UI.panel("NWGlass","Settings content")
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    row.add_child(box)
    var scroll: NitroTouchScroll = TOUCH_SCROLL.new()
    scroll.name = "Settings scroll"
    scroll.unit = u
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.follow_focus = true
    if not compact:
        scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    box.add_child(scroll)
    var content := UI.vbox(12.0*u,"Settings body")
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(content)
    match settings_tab:
        "graphics":
            content.add_child(_settings_heading("GRAPHICS", "Applies to the next race", "monitor"))
            GRAPHICS.build(content,L,func(): show_page("settings"))
        "controls":
            content.add_child(_settings_heading("CONTROLS", "Default bindings", "car"))
            _controls_overview(content)
        _:
            content.add_child(_settings_heading("SOUND & STYLE", "Volume, driver name and HUD accent", "speaker"))
            var panel: NitroSettingsPanel = SETTINGS.new()
            panel.name = "Settings panel"
            panel.v2 = true
            content.add_child(panel)
            panel.build(ui_unit*(1.0 if compact else 1.35),false)
            panel.accent_changed.connect(func(_a: String) -> void:
                call_deferred("show_page","settings"))
    _small("◀  BACK",func(): show_page("main"))

func _settings_heading(caption: String, subtitle: String, icon_name: String) -> Control:
    var band := UI.panel("NWInset", "Settings section header")
    var skin: StyleBoxFlat = theme.get_stylebox("panel", "NWInset").duplicate()
    skin.bg_color = Color("#211B35", 0.93)
    skin.border_width_bottom = maxi(1, roundi(ui_unit))
    skin.border_color = Color(T.BRAND, 0.62)
    band.add_theme_stylebox_override("panel", skin)
    var content := UI.vbox(2.0 * ui_unit)
    content.add_child(UI.caption(caption, L, icon_name))
    content.add_child(UI.label(subtitle, "NWSmall", true))
    band.add_child(content)
    return band

## Read-only binding overview (the actual default bindings; nothing here rebinds input).
func _controls_overview(content: VBoxContainer) -> void:
    var u: float = ui_unit
    var rows: Array = [
        ["KEYBOARD","W / UP GAS  •  S / DOWN BRAKE  •  A D / LEFT RIGHT STEER  •  SPACE HANDBRAKE  •  C CAMERA  •  R RESTART  •  ESC PAUSE"],
        ["XBOX CONTROLLER","LEFT STICK STEER  •  RT GAS  •  LT BRAKE  •  A HANDBRAKE  •  Y CAMERA  •  MENU PAUSE  •  B BACK"],
        ["TOUCH (PHONE)","JOYSTICK STEER  •  GAS / BRAKE PEDALS  •  SIGNATURE HANDBRAKE LEVER (HOLD)  •  CAM  •  PAUSE"]]
    for r in rows:
        var card: PanelContainer = UI.card(str(r[0]),L,"car","NWInset")
        UI.body(card).add_child(UI.label(str(r[1]),"NWBody",true))
        content.add_child(card)
    content.add_child(UI.label("Bindings are shown for reference; this version has no rebinding.","NWSmall",true))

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
    var diagnostics := _dev_section("DIAGNOSTICS", "wrench")
    _into = diagnostics
    var on: PackedStringArray = active_overlays()
    var ov: Button = _big("DIAGNOSTIC OVERLAYS: "+(" + ".join(on)+" ON\nTAP TO TURN ALL OFF" if not on.is_empty() else "ALL OFF"),func():
        overlays_off()
        show_page("dev"))
    ov.name = "Overlays off"
    ov.disabled = on.is_empty()
    _mark(ov,not on.is_empty())
    if OS.has_feature("debug") and OS.has_feature("android"):
        _small("PARK DAMAGE FRAME TEST",func():
            var probe = load("res://tests/park_damage_capture.gd").new()
            probe.interactive = true
            get_tree().root.add_child(probe))
    _big("CONTROLLER DIAGNOSTICS",func(): _go("res://scenes/dev/input_monitor.tscn")).name = "Diagnostics"
    _into = _dev_section("VEHICLE & PHYSICS", "car")
    # v0.1.38 (owner decision 2026-11-22, #25): the physics mode used by the NEXT race. ARCADE_PLUS
    # (default) = the approved arcade handling with credible top speeds; REAL_POWER_TEST = a power-curve
    # drivetrain with game-shifted gears for a same-car A/B test. Runs in REAL_POWER_TEST are not saved.
    var pmode: String = CARS.physics_mode()
    var real_on: bool = pmode == CARS.MODE_REAL_POWER
    var mode_b: Button = _big("ACTIVE PHYSICS MODE:\n"+pmode+(" (DEFAULT)" if not real_on else "  •  RUNS NOT SAVED")+"\nAPPLIES TO THE NEXT RACE • TAP TO SWITCH",func():
        CARS.set_physics_mode(CARS.MODE_ARCADE_PLUS if CARS.physics_mode() == CARS.MODE_REAL_POWER else CARS.MODE_REAL_POWER)
        show_page("dev"))
    mode_b.name = "Physics mode"
    _mark(mode_b,real_on)
    # Way back to the old handling: every car on the Lada baseline physics.
    var forced: bool = CARS.baseline_physics_forced()
    var phys: Button = _big("BASELINE PHYSICS FOR ALL CARS: "+("ON" if forced else "OFF"),func():
        CARS.set_baseline_physics_forced(not CARS.baseline_physics_forced())
        show_page("dev"))
    phys.name = "Baseline physics"
    _mark(phys,forced)
    # v0.1.34: the Car Factory GLB models are the normal player-visible cars;
    # this switch shows the earlier procedural Lada / RYU-32 for comparison
    # (looks only, saves untouched).
    var fac: bool = CARS.factory_test_models()
    var fac_b: Button = _big("CAR FACTORY GLB CARS: "+("ON" if fac else "OFF")+"\nDEFAULT ON • OFF = EARLIER PROCEDURAL LADA / RYU-32",func():
        CARS.set_factory_test_models(not CARS.factory_test_models())
        show_page("dev"))
    fac_b.name = "Factory test models"
    fac_b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _mark(fac_b,not fac)
    _into = diagnostics
    var dbg_on: bool = load("res://scripts/ui/audio_debug_overlay.gd").enabled()
    var dbg_b: Button = _big("AUDIO DEBUG OVERLAY: "+("ON" if dbg_on else "OFF"),func():
        load("res://scripts/ui/audio_debug_overlay.gd").set_enabled(not dbg_on)
        show_page("dev"))
    dbg_b.name = "Audio debug"
    _mark(dbg_b,dbg_on)
    _into = _dev_section("GRAPHICS & TERRAIN", "monitor")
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
    _mark(wind_b,wind_i != 0)
    var terrain = preload("res://scripts/world/terrain/terrain_world.gd")
    var walls: String = terrain.retaining_wall_mode()
    var wall_b: Button = _big("RETAINING WALLS: "+walls.to_upper()+"\nNEXT TERRAIN LOAD",func():
        var next: int = (terrain.WALL_MODES.find(walls)+1)%terrain.WALL_MODES.size()
        load("res://scripts/dev_settings.gd").set_value("developer","retaining_walls",terrain.WALL_MODES[next])
        show_page("dev"))
    wall_b.name = "Retaining walls"
    _mark(wall_b,walls != "all")
    # Issue #48 phone A/B: sun shadow filter / atlas and real tree shadows (DAWN, GOLDEN HOUR).
    var env = load("res://scripts/lighting/race_environment.gd")
    var sq: int = env.shadow_quality()
    var quality_hint: String = "ONE RACE • AUTO NEXT LAUNCH • MAY BE REFUSED" if sq >= env.TRIAL_BASE else "NEXT RACE • COMPARE FPS IN TOUCH DIAGNOSTICS"
    var sq_b: Button = _big("RENDER QUALITY: "+str(env.SHADOW_QUALITY_NAMES[sq])+"\n"+quality_hint,func():
        load("res://scripts/dev_settings.gd").set_value("developer","shadow_quality",(sq+1)%env.SHADOW_QUALITY_NAMES.size())
        show_page("dev"))
    sq_b.name = "Render quality"
    _mark(sq_b,sq != 0)
    var polished: bool = env.surface_polish_enabled()
    var polish_button: Button = _big("SURFACE POLISH: "+("ON" if polished else "OFF")+"\nNEXT RACE • SAME RENDER QUALITY",func():
        load("res://scripts/dev_settings.gd").set_value("developer","surface_polish",not polished)
        show_page("dev"))
    polish_button.name = "Surface polish"
    _mark(polish_button,polished)
    var ts: bool = env.tree_shadows()
    var ts_b: Button = _big("TREE SUN SHADOWS: "+("ON" if ts else "OFF")+"\nNEXT RACE • DAY / DAWN / GOLDEN HOUR",func():
        load("res://scripts/dev_settings.gd").set_value("developer","tree_shadows",not ts)
        show_page("dev"))
    ts_b.name = "Tree sun shadows"
    _mark(ts_b,ts)
    # Issue #54 FOREST LAB (developer only): the eight tree species on TOUGE routes, CLASSIC by default.
    var lab = load("res://scripts/world/forest_lab/forest_lab_settings.gd")
    var lab_on: bool = lab.mode() == "lab"
    var lab_b: Button = _big("FOREST LAB: "+("ON" if lab_on else "CLASSIC")+"\nNEW TREES • TOUGE ROUTES ONLY",func():
        lab.set_mode("classic" if lab_on else "lab")
        show_page("dev"))
    lab_b.name = "Forest lab mode"
    _mark(lab_b,lab_on)
    var lab_den: int = int(lab.read()["density"])
    var lab_d: Button = _big("FOREST DENSITY: "+str(lab.DENSITY_NAMES[lab_den])+"\nFOREST LAB ONLY",func():
        lab.write_value("density",(lab_den+1)%3)
        show_page("dev"))
    lab_d.name = "Forest density"
    var designer: Button = _big("TREE DESIGNER"+"\nINSPECT • TUNE • SAVE PRESETS",func(): _go("res://scenes/forest_lab_designer.tscn"))
    designer.name = "Tree designer"
    _icon(designer,"forward",true)
    var elev_b: Button = _big("ELEVATION PHYSICS"+"\nTERRAIN TRACKS",func(): show_page("elev"))
    elev_b.name = "Elevation physics"
    _icon(elev_b,"forward",true)
    _into = diagnostics
    # v0.1.32 mobile QA: touch / hitbox / input-order / FPS / wheel-angle
    # overlay in the Track Builder and the race.
    var td_on: bool = load("res://scripts/ui/touch_diagnostics.gd").enabled()
    var td_b: Button = _big("TOUCH DIAGNOSTICS: "+("ON" if td_on else "OFF")+"\nTOUCH IDS • HITBOXES • FPS • WHEELS",func():
        load("res://scripts/ui/touch_diagnostics.gd").set_enabled(not td_on)
        show_page("dev"))
    td_b.name = "Touch diagnostics"
    _mark(td_b,td_on)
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
    _mark(iso_b,hidden != "off")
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
    _into = _dev_section("PRESETS & BENCHMARK", "speaker")
    _big("RESET DEVELOPER DEFAULTS",func():
        load("res://scripts/dev_settings.gd").reset_defaults()
        show_page("dev")).name = "Developer reset"
    _big("EXPORT DEVELOPER PRESET",func():
        var path: String = load("res://scripts/dev_settings.gd").export_preset()
        dev_info.text = "Saved %s (also copied to the clipboard)" % ProjectSettings.globalize_path(path)).name = "Developer export"
    var bench_label := Label.new()
    bench_label.name = "Benchmark result"
    bench_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bench_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    bench_label.add_theme_font_size_override("font_size",int(16*ui_unit))
    bench_label.add_theme_color_override("font_color",STYLE.MUTED)
    _big("AUDIO BENCHMARK",func(): bench_label.text = audio_benchmark()).name = "Audio benchmark"
    _into = null
    page.add_child(dev_info)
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

func _dev_section(caption: String, icon_name: String) -> Container:
    var panel := UI.card(caption, L, icon_name, "NWGlass")
    var body := UI.body(panel)
    page.add_child(panel)
    return _grid(body) if compact else body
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
    _mark(g,grade > 0)
    for item in [["camera_pitch","CAMERA PITCH"],["banking","BANKING / BODY ROLL"],["suspension","SUSPENSION (VISUAL)"],
            ["telemetry","TELEMETRY OVERLAY"]]:
        var key: String = str(item[0])
        var on: bool = bool(s[key])
        var b: Button = _big("%s: %s" % [str(item[1]),"ON" if on else "OFF"],func():
            PHYS_DEV.set_value(key,not bool(PHYS_DEV.load_settings()[key]))
            show_page("elev"))
        b.name = str(item[1])
        _mark(b,on)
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

## YOUR RACE (v0.1.35 RACE SETUP, v0.1.65 composition): the real track preview (compiled outline, kind, length, best,
## stars), the selected car (hero render of its in-game model, paint, note), the existing time-of-day choice and DRIVE.
func _setup_page() -> void:
    _title("YOUR RACE","TRACK  •  CAR  •  TIME OF DAY")
    var u: float = ui_unit
    var path: String = _current_track()
    var info: Dictionary = _track_info(path)
    var best: Dictionary = DATA.best(str(info["id"])) if str(info["id"]) != "" else {"points":0,"seconds":INF,"stars":0,"runs":0}
    var geo: Dictionary = DATA.track_geometry(path)
    var row: BoxContainer = UI.hbox(22.0*u,"Setup layout") if compact else UI.vbox(16.0*u,"Setup layout")
    row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_child(row)
    # ---- track
    var tp: PanelContainer = UI.card("TRACK",L,"tracks","NWGlass","Setup track panel")
    tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tp.size_flags_vertical = Control.SIZE_EXPAND_FILL
    tp.size_flags_stretch_ratio = 1.25
    row.add_child(tp)
    var tb: VBoxContainer = UI.body(tp)
    var tname := UI.label(str(info["name"]),"NWSection",true)
    tname.name = "Setup track name"
    tb.add_child(tname)
    tb.add_child(UI.label(DATA.track_kind(path)+("  •  %.2f KM" % (float(geo.length)/1000.0) if bool(geo.ok) else ""),"NWCaps"))
    var map: Control = UI.track_map(path,L,1.4)
    map.custom_minimum_size.y = (90.0 if compact else 200.0)*u
    map.size_flags_vertical = Control.SIZE_EXPAND_FILL
    tb.add_child(map)
    var stats := UI.hbox(18.0*u,"Setup track stats")
    tb.add_child(stats)
    for s in [["BEST SCORE",DATA.points(int(best.points)) if int(best.runs) > 0 else "NO RUN YET"],
            ["BEST TIME",DATA.clock(float(best.seconds)) if int(best.runs) > 0 else "—"]]:
        var col := UI.vbox(0.0)
        col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        col.add_child(UI.label(str(s[0]),"NWCaps"))
        col.add_child(UI.label(str(s[1]),"NWData"))
        stats.add_child(col)
    var scol := UI.vbox(4.0*u)
    scol.add_child(UI.label("STARS %d / 3" % int(best.stars),"NWCaps"))
    scol.add_child(UI.stars(int(best.stars),L,0.95))
    stats.add_child(scol)
    var track_b: Button = UI.button("CHANGE TRACK",func(): _open_track_list("setup"),L,"","tracks","Setup track")
    track_b.text = "TRACK:  %s  •  CHANGE" % str(info["name"])
    tb.add_child(track_b)
    # ---- car + time of day
    var side := UI.vbox(16.0*u,"Setup side")
    side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    side.size_flags_vertical = Control.SIZE_EXPAND_FILL
    row.add_child(side)
    var car: String = CARS.selected()
    var cinfo: Dictionary = CARS.info(car)
    var cp: PanelContainer = UI.card("CAR",L,"garage","NWGlass","Setup car panel")
    cp.size_flags_vertical = Control.SIZE_EXPAND_FILL
    side.add_child(cp)
    var cb: VBoxContainer = UI.body(cp)
    var hero := TextureRect.new()
    hero.name = "Setup car art"
    hero.texture = DATA.car_hero(car)
    hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    hero.custom_minimum_size.y = (80.0 if compact else 200.0)*u
    hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
    hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
    cb.add_child(hero)
    var cname := UI.label(str(cinfo["name"]),"NWData",true)
    cb.add_child(cname)
    cb.add_child(UI.label("%s  •  %s" % [str(cinfo["paint"]),str(cinfo["note"])],"NWCaps",true))
    var car_b: Button = UI.button("CAR:  %s  •  CHANGE" % str(cinfo["short"]),func(): _open_garage("setup"),L,"","garage","Setup car")
    cb.add_child(car_b)
    var lp: PanelContainer = UI.card("TIME OF DAY",L,"sun","NWGlass","Setup lighting panel")
    side.add_child(lp)
    var selector := LIGHTING_SELECTOR.new()
    selector.name = "Time of day"
    selector.v2 = true
    UI.body(lp).add_child(selector)
    selector.configure(TIME.LABELS, TIME.selected(), TIME.select, ui_unit*(1.0 if compact else 1.5), true)
    _small("◀  BACK",func(): show_page("main")).name = "Back"
    # DRIVE is the sticky primary action of the footer (always on screen, never scrolled away on a phone)
    var go: Button = UI.nav("DRIVE","flag",_race.bind(path),L,true,"Setup drive")
    go.custom_minimum_size = Vector2((360.0 if compact else 0.0)*u,(60.0 if compact else 96.0)*u)
    go.size_flags_horizontal = Control.SIZE_SHRINK_END if compact else Control.SIZE_EXPAND_FILL
    footer.add_child(go)
    _footer_tail = go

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
    _big("CAR%s%s\n%s • %s" % [":  ",str(cinfo["short"]),str(cinfo["paint"]),"CLICK TO CHANGE" if compact else "TAP TO CHANGE"],func(): _open_garage("park")).name = "Park car"
    _small("◀  BACK",func(): show_page("main")).name = "Back"
## Start the Park in "tutorial" or "free" mode (the same race scene, same pavement).
func _start_park(mode: String) -> void:
    ProjectSettings.set_setting("nitro/park_mode",mode)
    _race(PARK_LAYOUT.TRACK_PATH)

## PLAYER CARD (sprint-01 profile concept, real data only): avatar + editable name + look, total three-star count,
## tracks driven with best points / time / stars / runs (tap = drive it again), and a LEADERBOARD per track.
func _profile_page() -> void:
    _title("PLAYER CARD","LOCAL PROFILE  •  THIS DEVICE")
    var u: float = ui_unit
    var rows: Array = PROGRESS.rows(_known_tracks(true))
    var row: BoxContainer = UI.hbox(22.0*u,"Profile layout") if compact else UI.vbox(16.0*u,"Profile layout")
    row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_child(row)
    var cardp: PanelContainer = UI.card("DRIVER",L,"user","NWGlass","Card head")
    cardp.custom_minimum_size.x = 360.0*u if compact else 0.0
    row.add_child(cardp)
    var cb: VBoxContainer = UI.body(cardp)
    var head := UI.hbox(14.0*u)
    cb.add_child(head)
    var av: NitroAvatar = AVATAR.new()
    av.name = "Avatar"
    av.custom_minimum_size = Vector2.ONE*(120.0 if compact else 150.0)*u
    av.set_look(PROFILE.avatar())
    head.add_child(av)
    var col := UI.vbox(8.0*u)
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.alignment = BoxContainer.ALIGNMENT_CENTER
    head.add_child(col)
    var name_in := LineEdit.new()
    name_in.name = "Player name"
    name_in.text = PROFILE.get_driver_name()
    name_in.max_length = PROFILE.MAX_LENGTH
    name_in.placeholder_text = "YOUR NAME"
    name_in.custom_minimum_size.y = float(L.target)
    name_in.text_submitted.connect(func(v: String) -> void:
        if PROFILE.is_valid_input(v):
            name_in.text = PROFILE.set_driver_name(v))
    name_in.focus_exited.connect(func() -> void:
        if PROFILE.is_valid_input(name_in.text):
            name_in.text = PROFILE.set_driver_name(name_in.text)
        else:
            name_in.text = PROFILE.get_driver_name())
    col.add_child(name_in)
    var star_row := UI.hbox(8.0*u)
    star_row.add_child(UI.icon("star",L,1.1,T.REWARD))
    var stars_l := UI.label("%d STARS  •  %d TRACKS" % [PROGRESS.total_stars(rows),rows.size()],"NWDataGold")
    stars_l.name = "Total stars"
    star_row.add_child(stars_l)
    col.add_child(star_row)
    var runs_total: int = 0
    for r in rows:
        runs_total += int((r as Dictionary)["runs"])
    col.add_child(UI.label("%d RECORDED RUNS" % runs_total,"NWCaps"))
    cb.add_child(UI.label("LOOK","NWCaps"))
    var look := GridContainer.new()
    look.name = "Look"
    look.columns = 2 if compact else 4
    look.add_theme_constant_override("h_separation",int(8*u))
    look.add_theme_constant_override("v_separation",int(8*u))
    cb.add_child(look)
    for part in [["skin","SKIN"],["hair","HAIR"],["style","STYLE"],["shirt","T-SHIRT"]]:
        var lb: Button = UI.button(str(part[1]),func(): av.set_look(PROFILE.cycle_avatar(str(part[0]))),L,"NWGhost","","Look "+str(part[0]))
        lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        look.add_child(lb)
    var lbb: Button = UI.button("LEADERBOARDS",func(): show_page("records"),L,"","trophy","Leaderboards")
    cb.add_child(lbb)
    if compact:
        cb.add_child(UI.spacer())
    # ---- tracks driven
    var tp: PanelContainer = UI.card("TRACKS DRIVEN  •  TAP TO DRIVE AGAIN" if not rows.is_empty() else "NO TRACK DRIVEN YET",L,"flag","NWGlass","Tracks driven")
    tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tp.size_flags_vertical = Control.SIZE_EXPAND_FILL
    row.add_child(tp)
    var tb: VBoxContainer = UI.body(tp)
    var scroll: NitroTouchScroll = TOUCH_SCROLL.new()
    scroll.name = "Driven scroll"
    scroll.unit = u
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.follow_focus = true
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    if not compact:
        scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    tb.add_child(scroll)
    var list := UI.vbox(10.0*u,"Driven list")
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(list)
    if rows.is_empty():
        list.add_child(UI.label("Drive any circuit: your best points, time and stars appear here.","NWMuted",true))
    for r in rows:
        var rd: Dictionary = r
        var line := UI.hbox(10.0*u,"Driven row "+str(rd["id"]))
        list.add_child(line)
        var path: String = rd.path
        var label: String = "%s\n%d/3 STARS   %s  •  %s PTS  •  %d RUNS" % [str(rd["name"]),int(rd["best_stars"]),
            RESULTS.clock(float(rd["best_seconds"])),RESULTS.points(int(rd["best_points"])),int(rd["runs"])]
        var b: Button = UI.button(label+("\nIN TRACK TRASH" if path == "" else ""),_pick_track.bind(path),L,"NWCardButton","","Driven "+str(rd["id"]))
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        b.custom_minimum_size.y = (64.0 if compact else 120.0)*u
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.disabled = path == ""
        line.add_child(b)
        var id: String = str(rd["id"])
        var rb: Button = UI.button("RECORDS",func():
            records_track = id
            show_page("records"),L,"NWGhost","trophy","Records "+id)
        rb.custom_minimum_size = Vector2(0.0,b.custom_minimum_size.y)
        line.add_child(rb)
    _small("◀  BACK",func(): show_page("main")).name = "Back"

## LEADERBOARDS (sprint-02 concept, local only): top runs of one track on THIS device, points first, faster time breaks
## ties; driver / car / stars / time / points. Unknown historical driver / car stay UNKNOWN. Multiplayer is never stored.
func _records_page() -> void:
    _title("LEADERBOARDS","LOCAL TOP RUNS  •  THIS DEVICE")
    var u: float = ui_unit
    var rows: Array = PROGRESS.rows(_known_tracks(true))
    if records_track == "" and not rows.is_empty():
        records_track = str((rows[0] as Dictionary)["id"])
    var row: BoxContainer = UI.hbox(22.0*u,"Records layout") if compact else UI.vbox(14.0*u,"Records layout")
    row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_child(row)
    var tabs: BoxContainer = UI.vbox(8.0*u,"Records tracks")
    if compact:
        tabs.custom_minimum_size.x = 280.0*u
    row.add_child(tabs)
    tabs.add_child(UI.label("SELECT TRACK","NWCaps"))
    var chosen_path: String = ""
    for r in rows:
        var rd: Dictionary = r
        var id: String = str(rd["id"])
        var on: bool = id == records_track
        if on:
            chosen_path = str(rd["path"])
        var tb: Button = UI.button(str(rd["name"]),func():
            records_track = id
            show_page("records"),L,"NWSelected" if on else "","flag","Records tab "+id)
        tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
        tb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        tabs.add_child(tb)
    var box: PanelContainer = UI.panel("NWGlass","Records table")
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    row.add_child(box)
    var body := UI.vbox(8.0*u)
    box.add_child(body)
    if rows.is_empty():
        body.add_child(UI.label("NO TRACK DRIVEN YET","NWSection"))
        body.add_child(UI.label("Finish a run on any circuit to start your local leaderboard.","NWMuted",true))
    else:
        var head := UI.hbox(10.0*u,"Records head")
        var widths: Array = [50.0,0.0,170.0,90.0,110.0,110.0] if compact else [44.0,0.0,0.0,0.0,130.0,140.0]
        # a narrow desktop window drops the CAR column (it stays on the player card) instead of cutting the names
        var table_w: float = float(L.size.x)-float(L.margin_l)-float(L.margin_r)-(300.0+22.0+40.0)*u
        if compact and table_w < 760.0*u:
            widths[2] = 0.0
        var titles: Array = ["#","DRIVER","CAR","STARS","TIME","POINTS"]
        for i in range(titles.size()):
            if float(widths[i]) == 0.0 and i > 1:
                continue
            var hl := UI.label(str(titles[i]),"NWCaps")
            _col(hl,float(widths[i])*u,i >= 4)
            head.add_child(hl)
        body.add_child(head)
        body.add_child(UI.rule(L))
        var rank: int = 0
        for e in DATA.leaderboard(records_track,10):
            rank += 1
            var ed: Dictionary = e
            var line := UI.hbox(10.0*u,"Record %d" % rank)
            line.custom_minimum_size.y = (40.0 if compact else 72.0)*u
            var cells: Array = [str(rank),str(ed.driver),str(ed.car),"",DATA.clock(float(ed.seconds)),DATA.points(int(ed.points))]
            for i in range(cells.size()):
                if float(widths[i]) == 0.0 and i > 1:
                    continue
                if i == 3:
                    var st: Control = UI.stars(int(ed.stars),L,0.7)
                    st.custom_minimum_size.x = float(widths[i])*u
                    line.add_child(st)
                    continue
                var cl := UI.label(str(cells[i]),"NWData" if i == 5 else "NWBody")
                if i == 5 and rank == 1:
                    cl.add_theme_color_override("font_color",T.ACTION_HOT)
                _col(cl,float(widths[i])*u,i >= 4)
                line.add_child(cl)
            body.add_child(line)
        body.add_child(UI.spacer())
        body.add_child(UI.label("Points first; a faster time breaks ties. Multiplayer results are not stored. Historical runs without a driver or car show UNKNOWN.","NWSmall",true))
        if chosen_path != "":
            var go: Button = UI.button("DRIVE THIS TRACK",_pick_track.bind(chosen_path),L,"NWPrimary","flag","Records drive")
            body.add_child(go)
    _small("◀  BACK",func(): show_page("profile")).name = "Back"

func _col(l: Label, w: float, right: bool) -> void:
    l.clip_text = true
    if w > 0.0:
        l.custom_minimum_size.x = w
    else:
        # the DRIVER column: room for a full driver name (NitroDriverProfile max length) before anything else shrinks
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        l.custom_minimum_size.x = 170.0*ui_unit
    if right:
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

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

## A readable text field (theme: dark well, white focus ring, orange caret).
func _style_input(le: LineEdit) -> void:
    le.add_theme_font_override("font",T.FONT_BOLD)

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

## Page heading (orange slash + title + optional subtitle) as the first row of the page.
func _title(txt: String, subtitle: String = "") -> void:
    var h: Control = UI.heading(txt,subtitle,L,compact)
    page.add_child(h)

## A full-width page button (primary = orange action). Two-line captions get a taller row.
func _big(caption: String, action: Callable, primary: bool = false) -> Button:
    var b := Button.new()
    b.text = caption
    b.theme_type_variation = "NWPrimary" if primary else ""
    b.focus_mode = Control.FOCUS_ALL
    var two_lines: bool = caption.contains("\n")
    b.custom_minimum_size.y = ((70.0 if two_lines else 54.0) if compact else (128.0 if two_lines else 100.0))*ui_unit
    if two_lines:
        # multi-line captions (developer switches) use the body size so three lines stay one compact row
        b.add_theme_font_size_override("font_size",roundi((15.0 if compact else 24.0)*ui_unit))
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    b.pressed.connect(action)
    (_into if _into != null else page).add_child(b)
    return b

## A secondary button; captions starting with "◀" become the footer BACK (always on screen, thumb size).
func _small(caption: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = caption
    b.theme_type_variation = "NWGhost"
    b.focus_mode = Control.FOCUS_ALL
    b.custom_minimum_size = Vector2(170.0,46.0 if compact else 88.0)*ui_unit
    b.pressed.connect(action)
    if caption.begins_with("◀"):
        b.set_meta("nw_back",true)
        b.text = caption.trim_prefix("◀").strip_edges()
        b.theme_type_variation = ""
        b.custom_minimum_size = Vector2((200.0 if compact else 300.0)*ui_unit,(48.0 if compact else 96.0)*ui_unit)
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

## v0.1.65: on / off and selected states use the shared theme (orange selection, white focus ring).
func _mark(button: Button, on: bool) -> void:
    button.theme_type_variation = "NWSelected" if on else ""
