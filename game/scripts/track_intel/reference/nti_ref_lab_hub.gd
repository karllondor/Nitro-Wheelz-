extends Node
## NITRO REFERENCE DRIFT PACK 1.1 (#164) · start screen of the standalone REFERENCE LAB app, built from the
## Nitro Wheelz UI 2.0 kit (NWTokens / NWTheme / NWUI: Exo 2, slanted faces, track outlines, car thumbnails).
##
##   DRIVE            choose one of the seven official 2026 layouts (1.1 circuit rebuild), any car, PRACTICE or
##                    REFERENCE EVENT, guide toggles (DEBUG off by default), recorder on/off, camera; DRIVE
##                    opens the unchanged production race on it
##   VALIDATOR        per track: layout validator (order, zones on road, reference line) + the existing
##                    Phase B Event Validator on the official zones against the Phase A five-zone geometry
##   RUNS & EXPORT    recorded runs, GOOD / RETRY / DIFFICULT + note, EXPORT RUN / EXPORT ALL (ZIP through
##                    the Android storage chooser), delete
##   PHASE A / B      the existing read-only TRACK ZONES and EVENT INTELLIGENCE labs
##   DRIVER ACADEMY   (1.4, #160) five practice exercises on the real Drift Park, each in its own space, drawn as
##                    a LAB overlay (one active at a time, virtual boundary, no collision, nothing painted)
## 1.5: the track cards draw the road centre line of each file as one smooth stroke (RouteMap).
## Android BACK: a page returns to the menu; on the menu a second BACK within 2 s closes the app.
## Every production "back to menu" lands here (the LAB build redirects res://scenes/boot.tscn).

const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const ACADEMY_SCENE := "res://scenes/labs/nti_ref_academy.tscn"
const ACADEMY = preload("res://scripts/track_intel/academy/nti_academy_session.gd")
const PARK_TRACK_PATH := "res://tracks/nitro_wheelz_park.json"   # park_layout.gd TRACK_PATH
const EVENT_SCENE := "res://scenes/labs/event_intel_lab.tscn"
const ZONES_MOBILE := "res://scripts/track_intel/lab/nti_zones_lab_mobile.gd"
const BUILD_FILE := "res://nti_lab_build.json"
const REF_TRACK = preload("res://scripts/track_intel/reference/nti_reference_track.gd")
const RUNS = preload("res://scripts/track_intel/reference/nti_run_store.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const REF_SETUP = preload("res://scripts/track_intel/reference/nti_vehicle_setup.gd")
const SESSION = preload("res://scripts/track_intel/reference/nti_ref_session.gd")
const AI_DRIVER = preload("res://scripts/track_intel/driver/nti_ref_ai_driver.gd")
const STANCE = preload("res://scripts/track_intel/reference/nti_ref_stance.gd")
## 1.9: PHYSICS LAB (PHYSICS EXPERIMENT 1.0) - LAB-only physics variants, STOCK by default
const PHYS = preload("res://scripts/track_intel/physics/nti_lab_physics.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME = preload("res://scripts/ui/v2/nw_theme.gd")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")
const GEOM_ADAPTERS = preload("res://scripts/track_intel/nti_adapters.gd")
const DNA = preload("res://scripts/world/track_dna.gd")
const CAMERA_PATH := "user://nitro_camera.cfg"
const CAMERA_NAMES := ["TOP-DOWN", "CHASE", "CHASE CLOSE"]   # race.gd CAMERA_NAMES (unchanged)
## The seven official layouts in season order (Round 1..7): the 1.1 circuit rebuild (constant 24 m, kerbs,
## shared-asphalt union). `v1` is the 1.0 track, kept unchanged for the replay / identity of old runs.
const TRACKS := [
    {"ref": "REF-03", "round": 1, "name": "VALLELUNGA", "country": "ITALY", "path": "res://tracks/reference/v11/ref03_vallelunga_v11.json", "v1": "res://tracks/reference/ref03_vallelunga.json"},
    {"ref": "REF-02", "round": 2, "name": "JARAMA", "country": "SPAIN", "path": "res://tracks/reference/v11/ref02_jarama_v11.json", "v1": "res://tracks/reference/ref02_jarama.json"},
    {"ref": "REF-04", "round": 3, "name": "MONDELLO PARK", "country": "IRELAND", "path": "res://tracks/reference/v14/ref04_mondello_v14.json", "v1": "res://tracks/reference/ref04_mondello.json", "v11": "res://tracks/reference/v11/ref04_mondello_v11.json"},
    {"ref": "REF-06", "round": 4, "name": "AHVENISTO", "country": "FINLAND", "path": "res://tracks/reference/v11/ref06_ahvenisto_v11.json", "v1": "res://tracks/reference/ref06_ahvenisto.json"},
    {"ref": "REF-07", "round": 5, "name": "BIKERNIEKI", "country": "LATVIA", "path": "res://tracks/reference/v11/ref07_bikernieki_v11.json", "v1": "res://tracks/reference/ref07_bikernieki.json"},
    {"ref": "REF-01", "round": 6, "name": "FERROPOLIS", "country": "GERMANY", "path": "res://tracks/reference/v11/ref01_ferropolis_v11.json", "v1": "res://tracks/reference/ref01_ferropolis.json"},
    {"ref": "REF-05", "round": 7, "name": "WARSAW NARODOWY", "country": "POLAND", "path": "res://tracks/reference/v14/ref05_warsaw_v14.json", "v1": "res://tracks/reference/ref05_warsaw.json", "v11": "res://tracks/reference/v11/ref05_warsaw_v11.json", "v13": "res://tracks/reference/v13/ref05_warsaw_v13.json"},
]
const BACK_DEBOUNCE_MS := 700
const QUIT_CONFIRM_MS := 2000

var build := {}
var layer: CanvasLayer
var root_ui: Control
var panel: PanelContainer
var scroll: ScrollContainer
var content: VBoxContainer
var page := "menu"
var lab: Node = null
var status: Label
var L := {}
var cfg := {"track": 0, "car": "a86_kitsune", "mode": "event", "recorder": true, "line": true, "zones": true,
    "bands": false, "debug": false, "score": true, "camera": 1}
var _last_back_ms := -100000
var _quit_armed_ms := -100000
var _validator_index := 0

func _ready() -> void:
    name = "NitroRefLabHub"
    # 1.6: a LOADING TRACK screen left over from a run that never reached its start (never stays over the hub)
    var stale := get_tree().root.get_node_or_null(SESSION.HANDOFF)
    if stale != null:
        stale.queue_free()
    add_to_group("own_go_back")
    get_tree().set_auto_accept_quit(false)
    build = _read_build()
    _load_cfg()
    _build_frame()
    get_viewport().size_changed.connect(_on_resize)
    show_menu()
    var a := OS.get_cmdline_user_args()
    var i := a.find("--page")
    if i >= 0 and i + 1 < a.size():
        match a[i + 1]:
            "pack": show_pack()
            "runs": show_runs()
            "academy": show_academy()
            "validator": show_validator(0)

func _read_build() -> Dictionary:
    if FileAccess.file_exists(BUILD_FILE):
        var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUILD_FILE))
        if d is Dictionary:
            return d
    return {"commit": "development tree", "version_name": "dev", "version_code": 0, "package": "", "label": "REF LAB"}

# ------------------------------------------------------------------ settings (LAB package only)

func _load_cfg() -> void:
    cfg["car"] = CARS.selected()
    for k in ["mode", "recorder"]:
        cfg[k] = ProjectSettings.get_setting("nitro/ref_lab/" + k, cfg[k])
    for k in ["line", "zones", "bands", "debug", "score"]:
        cfg[k] = ProjectSettings.get_setting("nitro/ref_lab/show_" + k, cfg[k])
    # 1.1: DEBUG starts OFF on every app start (owner QA); it is a per-session choice
    cfg["debug"] = bool(ProjectSettings.get_setting("nitro/ref_lab/debug_session", false)) and bool(cfg["debug"])
    cfg["track"] = clampi(int(ProjectSettings.get_setting("nitro/ref_lab/track_index", 0)), 0, TRACKS.size() - 1)
    var c := ConfigFile.new()
    if c.load(CAMERA_PATH) == OK:
        cfg["camera"] = clampi(int(c.get_value("camera", "mode", 1)), 0, 2)

func _apply_cfg() -> void:
    var t: Dictionary = TRACKS[int(cfg["track"])]
    ProjectSettings.set_setting("nitro/selected_track", t["path"])
    ProjectSettings.set_setting("nitro/ref_lab/track_index", int(cfg["track"]))
    CARS.select(str(cfg["car"]))
    for k in ["mode", "recorder"]:
        ProjectSettings.set_setting("nitro/ref_lab/" + k, cfg[k])
    for k in ["line", "zones", "bands", "debug", "score"]:
        ProjectSettings.set_setting("nitro/ref_lab/show_" + k, cfg[k])
    ProjectSettings.set_setting("nitro/ref_lab/debug_session", bool(cfg["debug"]))
    var c := ConfigFile.new()
    c.set_value("camera", "mode", int(cfg["camera"]))
    c.save(CAMERA_PATH)

# ------------------------------------------------------------------ frame (Nitro Wheelz UI 2.0 kit)

func _build_frame() -> void:
    layer = CanvasLayer.new()
    layer.layer = 60
    add_child(layer)
    root_ui = Control.new()
    root_ui.name = "Ref LAB UI"
    root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(root_ui)
    var bg := ColorRect.new()
    bg.name = "Carbon"
    bg.color = T.CARBON
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root_ui.add_child(bg)
    var glow := TextureRect.new()
    glow.name = "Brand glow"
    var g := Gradient.new()
    g.set_color(0, Color(T.BRAND, 0.22))
    g.set_color(1, Color(T.BRAND, 0.0))
    var gt := GradientTexture2D.new()
    gt.gradient = g
    gt.fill = GradientTexture2D.FILL_RADIAL
    gt.fill_from = Vector2(0.5, 0.0)
    gt.fill_to = Vector2(0.5, 0.9)
    glow.texture = gt
    glow.stretch_mode = TextureRect.STRETCH_SCALE
    glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root_ui.add_child(glow)
    panel = PanelContainer.new()
    panel.name = "Page"
    panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
    root_ui.add_child(panel)
    scroll = ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    panel.add_child(scroll)
    content = VBoxContainer.new()
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(content)
    _layout()

func _on_resize() -> void:
    var before: bool = bool(L.get("mobile", false))
    _layout()
    if bool(L.get("mobile", false)) != before:
        _rebuild_page()

func _layout() -> void:
    if panel == null:
        return
    L = T.layout(get_viewport())
    var u: float = float(L.u)
    root_ui.theme = THEME.build(u, bool(L.mobile))
    content.add_theme_constant_override("separation", roundi(float(L.gap)))
    var vp: Vector2 = L.size
    var w: float = vp.x - float(L.margin_l) - float(L.margin_r)
    if not bool(L.mobile):
        w = minf(w, 1060.0 * u)
    panel.position = Vector2((vp.x - w) * 0.5, float(L.margin_t))
    panel.size = Vector2(w, vp.y - float(L.margin_t) - float(L.margin_b))
    scroll.custom_minimum_size = panel.size

func _rebuild_page() -> void:
    match page:
        "pack": show_pack()
        "setup": show_setup()
        "runs": show_runs()
        "academy": show_academy()
        "physics": show_physics()
        "validator": show_validator(_validator_index)
        _: show_menu()

func _clear() -> void:
    for c in content.get_children():
        content.remove_child(c)
        c.queue_free()
    status = null
    scroll.scroll_vertical = 0

func _heading(title: String, subtitle: String) -> void:
    var h := UI.heading(title, subtitle, L)
    content.add_child(h)

func _text(text: String, variation := "NWBody", parent: Node = null) -> Label:
    var t := UI.label(text, variation, true)
    (parent if parent != null else content).add_child(t)
    return t

func _caption(text: String, parent: Node = null) -> void:
    (parent if parent != null else content).add_child(UI.caption(text, L))

func _button(text: String, cb: Callable, nm := "", variation := "", icon_name := "", parent: Node = null) -> Button:
    var b := UI.button(text, cb, L, variation, icon_name, nm)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    (parent if parent != null else content).add_child(b)
    return b

func _back_button() -> void:
    _button("MENU", show_menu, "BackButton", "NWGhost", "back")

## Segment row (NWSegment / NWSegmentOn): one choice of `options`.
func _segments(label: String, options: Array, current: int, cb: Callable, nm: String) -> HFlowContainer:
    _caption(label)
    var row := HFlowContainer.new()
    row.name = nm
    row.add_theme_constant_override("h_separation", roundi(float(L.gap)))
    row.add_theme_constant_override("v_separation", roundi(float(L.gap)))
    content.add_child(row)
    for i in options.size():
        var b := UI.button(str(options[i]), func(): pass, L, "NWSegment", "", "%s %d" % [nm, i])
        UI.set_selected(b, i == current, "NWSegment")
        var idx: int = i
        b.pressed.connect(func():
            for k in row.get_child_count():
                UI.set_selected(row.get_child(k) as Button, k == idx, "NWSegment")
            cb.call(idx))
        row.add_child(b)
    return row

## On / off chips for the guides (independent toggles; DEBUG off by default).
func _toggles(items: Array) -> HFlowContainer:
    var row := HFlowContainer.new()
    row.name = "Toggles"
    row.add_theme_constant_override("h_separation", roundi(float(L.gap)))
    row.add_theme_constant_override("v_separation", roundi(float(L.gap)))
    content.add_child(row)
    for it in items:
        var key: String = it[0]
        var b := UI.button(str(it[1]), func(): pass, L, "NWSegment", "", "Toggle " + key)
        UI.set_selected(b, bool(cfg[key]), "NWSegment")
        b.pressed.connect(func():
            cfg[key] = not bool(cfg[key])
            UI.set_selected(b, bool(cfg[key]), "NWSegment"))
        row.add_child(b)
    return row

func _card_button(node_name: String, cb: Callable, selected: bool, h: float) -> Button:
    var b := Button.new()
    b.name = node_name
    b.theme_type_variation = "NWCardSelected" if selected else "NWCardButton"
    b.focus_mode = Control.FOCUS_ALL
    b.custom_minimum_size = Vector2(0, h)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.pressed.connect(cb)
    return b

func _card_body(b: Button, vertical := true) -> BoxContainer:
    var col: BoxContainer = UI.vbox(4.0 * float(L.u)) if vertical else UI.hbox(10.0 * float(L.u))
    col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    UI.pad_to_face(col, root_ui.theme, "NWCardButton", float(L.u))
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    b.add_child(col)
    return col

# ------------------------------------------------------------------ pages

func show_menu() -> void:
    page = "menu"
    _clear()
    _heading("REF LAB 1.9", "NITRO REFERENCE DRIFT PACK · OWNER FEASIBILITY")
    _text("Seven official Drift Masters 2026 layouts rebuilt as Nitro circuits (constant 24 m, kerbs, walls on the real edge; APPROXIMATE scale). Stock handling unchanged. Optional steering and KAIJU A/B settings in CAR SETUP. 1.9 PHYSICS LAB: optional LAB physics variants (STOCK by default) for DRIVE, AI DRIVER and the ACADEMY. DRIVER ACADEMY: five practice exercises on the Drift Park (overlay only). Diagnostic LAB only.", "NWMuted")
    _physics_badge()
    for it in [["DRIVE", "drift", show_pack, "PackButton"], ["AI DRIVER", "drift", show_ai, "AIDriverButton"],
            ["PHYSICS LAB", "diagnostics", show_physics, "PhysicsLabButton"],
            ["DRIVER ACADEMY", "route", show_academy, "AcademyButton"],
            ["RUNS & EXPORT", "folder", show_runs, "RunsButton"],
            ["VALIDATOR", "diagnostics", func(): show_validator(int(cfg["track"])), "ValidatorButton"],
            ["PHASE A · ZONES LAB", "map", open_zones, "ZonesButton"], ["PHASE B · EVENT LAB", "route", open_event, "EventButton"]]:
        var b: Button = UI.nav(str(it[0]), str(it[1]), it[2], L, false, str(it[3]))
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        content.add_child(b)
    var q: Dictionary = RUNS.quota()
    _text("RECORDER STORAGE %.1f MB OF %.0f MB%s" % [q["used_mb"], q["quota_mb"], " · EXPORT AND DELETE RUNS SOON" if bool(q["warn"]) else ""],
        "NWError" if bool(q["warn"]) else "NWCaps")
    _button("CLOSE APP", func(): get_tree().quit(), "QuitButton", "NWGhost", "exit")
    var info := _text("%s · v%s (code %s) · %s · source %s" % [str(build.get("label", "REF LAB")), str(build.get("version_name", "")),
        str(int(build.get("version_code", 0))), str(build.get("package", "")), str(build.get("commit", "")).substr(0, 12)], "NWSmall")
    info.name = "Build"
    for c in content.get_children():
        if c is Control:
            UI.enter(c)

func show_pack() -> void:
    page = "pack"
    _clear()
    _heading("DRIVE", "CHOOSE A TRACK, A CAR AND GO")
    _physics_badge()
    var u: float = float(L.u)
    var mobile: bool = bool(L.mobile)
    _caption("TRACK · OFFICIAL 2026 LAYOUT, START → FINISH")
    var grid := GridContainer.new()
    grid.name = "TrackRow"
    grid.columns = 2 if mobile else 4
    grid.add_theme_constant_override("h_separation", roundi(float(L.gap)))
    grid.add_theme_constant_override("v_separation", roundi(float(L.gap)))
    content.add_child(grid)
    for i in TRACKS.size():
        var t: Dictionary = TRACKS[i]
        var idx: int = i
        var b := _card_button("Track %s" % t["ref"], func():
            cfg["track"] = idx
            show_pack(), i == int(cfg["track"]), (210.0 if mobile else 170.0) * u)
        var col := _card_body(b)
        # 1.5 (owner: "wyglądają jak by kura pazurem je narysowała"): every card draws the ROAD centre line of
        # the track file (the same Catmull-Rom the race compiles), one smooth stroke with round joins,
        # never the racing guide line (on shared asphalt its passes ran side by side: double strands)
        var rp: Dictionary = _route_points(str(t["path"]))
        var map: Control = RouteMap.new(rp["points"], 3.0 * u, bool(rp["closed"]))
        map.size_flags_vertical = Control.SIZE_EXPAND_FILL
        col.add_child(map)
        var n := UI.label("R%d %s" % [t["round"], t["name"]], "NWBody")
        n.add_theme_font_override("font", T.FONT_BOLD)
        n.clip_text = true
        n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        col.add_child(n)
        var c := UI.label(str(t["country"]), "NWSmall")
        c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        col.add_child(c)
        grid.add_child(b)
    var t: Dictionary = TRACKS[int(cfg["track"])]
    var lay := _layout_meta(t["path"])
    var detail := UI.card("", L, "", "NWInset", "Track detail")
    content.add_child(detail)
    var db := UI.body(detail)
    _text("%s · %s · %s" % [t["ref"], t["name"], t["country"]], "NWSection", db)
    _text("ZONES  %s" % " › ".join(PackedStringArray(lay.get("zone_order", []))), "NWData", db)
    _text("1.1 circuit · width %s m · kerbs %s m · scale %s (%s)%s" % [str(lay.get("width", "?")), str(lay.get("kerb", "?")),
        str(lay.get("status", "")), str(lay.get("uncertainty", "")), " · shared asphalt: one physical union" if bool(lay.get("union", false)) else ""], "NWSmall", db)
    _caption("CAR · SELECTABLE LAB SETUP")
    var cars := GridContainer.new()
    cars.name = "CarRow"
    cars.columns = 4 if mobile else 7
    cars.add_theme_constant_override("h_separation", roundi(float(L.gap)))
    cars.add_theme_constant_override("v_separation", roundi(float(L.gap)))
    content.add_child(cars)
    for v in CARS.ORDER:
        var vv: String = v
        var b := _card_button("Car " + v, func():
            cfg["car"] = vv
            for k in cars.get_child_count():
                var cb := cars.get_child(k) as Button
                cb.theme_type_variation = "NWCardSelected" if cb.name == "Car " + vv else "NWCardButton", v == cfg["car"], (150.0 if mobile else 120.0) * u)
        var col := _card_body(b)
        var art := TextureRect.new()
        art.texture = DATA.car_thumb(v)
        art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        art.size_flags_vertical = Control.SIZE_EXPAND_FILL
        art.mouse_filter = Control.MOUSE_FILTER_IGNORE
        col.add_child(art)
        var n := UI.label(str(CARS.info(v).get("short", v)).replace(" • ", " "), "NWSmall")
        n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        n.clip_text = true
        col.add_child(n)
        cars.add_child(b)
    _button("CAR SETUP · STEERING / TYRES", show_setup, "CarSetupButton", "NWPrimary")
    _segments("MODE", ["REFERENCE EVENT", "PRACTICE"], 0 if cfg["mode"] == "event" else 1, func(i: int): cfg["mode"] = "event" if i == 0 else "practice", "ModeRow")
    _segments("CAMERA", CAMERA_NAMES, int(cfg["camera"]), func(i: int): cfg["camera"] = i, "CameraRow")
    _caption("ON TRACK")
    _toggles([["line", "GUIDE LINE"], ["zones", "ZONES"], ["score", "LIVE SCORE"], ["recorder", "RECORDER"], ["bands", "PHASE A BANDS"], ["debug", "DEBUG"]])
    _text("RECORDER on: inputs + telemetry at 120 Hz, the genuine NWR replay, zones, contacts and scores of every run; FINISH, RETRY or leaving saves it with its reason. Nothing is overwritten or uploaded. DEBUG shows the diagnostic readout in the race (off by default).", "NWSmall")
    var go := UI.button("DRIVE", drive, L, "NWPrimary", "play", "DriveButton")
    go.theme_type_variation = "NWPrimary"
    go.custom_minimum_size.y = (120.0 if mobile else 76.0) * u
    go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.add_child(go)
    _back_button()

## The road centre line of a track file, start -> finish, sampled exactly like the race compiles it
## (track_dna Catmull-Rom, closed or open), for the card outline. Cached per path.
static var _route_cache: Dictionary = {}
static func _route_points(track_path: String) -> Dictionary:
    if _route_cache.has(track_path):
        return _route_cache[track_path]
    var out := {"points": PackedVector2Array(), "closed": false}
    var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(track_path))
    if d is Dictionary:
        var knots: Array[Vector2] = []
        for c in (d.get("control_points", []) as Array):
            knots.append(Vector2(float(c[0]), float(c[1])))
        var widths := PackedFloat32Array()
        for k in knots.size():
            widths.append(24.0)
        if knots.size() >= 4:
            var closed: bool = bool(d.get("closed", false))
            var c2: Dictionary = DNA.sample_curve(knots, widths) if closed else DNA.sample_curve_open(knots, widths)
            out = {"points": PackedVector2Array(c2["centerline"]), "closed": closed}
    _route_cache[track_path] = out
    return out

## Card outline of a route: a smooth single stroke (brand casing under a light core, both opaque so the
## shared-asphalt stretches and crossings do not darken), round joins and caps, start dot (orange) and,
## on open routes, a finish dot. Points closer than 1.5 px on screen are merged (no jagged micro-steps).
class RouteMap extends Control:
    var pts: PackedVector2Array
    var line_width: float
    var closed: bool
    func _init(p: PackedVector2Array, w: float, is_closed: bool = false) -> void:
        pts = p
        line_width = w
        closed = is_closed
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        resized.connect(queue_redraw)
    func has_shape() -> bool:
        return pts.size() >= 2
    func screen_points() -> PackedVector2Array:
        var out := PackedVector2Array()
        if pts.size() < 2:
            return out
        var lo := Vector2(INF, INF)
        var hi := Vector2(-INF, -INF)
        for p in pts:
            lo = lo.min(p)
            hi = hi.max(p)
        var ext: Vector2 = (hi - lo).max(Vector2(1.0, 1.0))
        var pad: float = line_width * 3.0
        var box: Vector2 = (size - Vector2(pad, pad) * 2.0).max(Vector2(4.0, 4.0))
        var k: float = minf(box.x / ext.x, box.y / ext.y)
        var off: Vector2 = (size - ext * k) * 0.5
        for i in pts.size():
            var q: Vector2 = off + (pts[i] - lo) * k
            if out.is_empty() or q.distance_to(out[out.size() - 1]) >= 1.5 or i == pts.size() - 1:
                out.append(q)
        if closed:
            out.append(out[0])
        return out
    func _stroke(out: PackedVector2Array, colour: Color, width: float) -> void:
        draw_polyline(out, colour, width, true)
        for q in out:                   # round joins and caps
            draw_circle(q, width * 0.5, colour, true, -1.0, true)
    func _draw() -> void:
        var out := screen_points()
        if out.size() < 2:
            return
        var core: float = maxf(line_width * 1.15, 2.5)
        _stroke(out, T.BRAND, core * 2.3)
        _stroke(out, T.TEXT, core)
        draw_circle(out[0], core * 1.45, T.CARBON, true, -1.0, true)
        draw_circle(out[0], core * 1.1, T.ACTION, true, -1.0, true)
        if not closed:
            draw_circle(out[out.size() - 1], core * 1.3, T.BRAND, true, -1.0, true)
            draw_circle(out[out.size() - 1], core * 0.85, T.TEXT, true, -1.0, true)

func _layout_meta(track_path: String) -> Dictionary:
    var p := track_path.get_basename() + ".layout.json"
    var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
    if not (d is Dictionary):
        return {}
    var s: Dictionary = d.get("scale", {})
    var g: Dictionary = d.get("geometry", {})
    return {"m_per_px": s.get("m_per_px"), "uncertainty": s.get("uncertainty", ""), "status": s.get("status", ""), "zone_order": d.get("zone_order", []),
        "width": g.get("width_m", ""), "kerb": g.get("kerb_m", ""),
        "union": track_path.contains("mondello") or track_path.contains("warsaw")}

func show_setup() -> void:
    page = "setup"
    _clear()
    var v: String = str(cfg["car"])
    var data: Dictionary = CARS.ref_stance_model(v)
    var st: Dictionary = STANCE.current(v, data)
    _heading("CAR SETUP", str(CARS.info(v)["name"]))
    if CARS.baseline_physics_forced():
        _text("BASELINE PHYSICS is ON; upgrades are inactive.", "NWError")
        _button("USE CAR PHYSICS", func():
            CARS.set_baseline_physics_forced(false)
            show_setup(), "DisableBaseline", "NWPrimary")
    _segments("STEERING ANGLE KIT", ["STANDARD", "ODESSA CNC", "WISEFAB"], maxi(0, STANCE.KIT_ORDER.find(str(st["steering_kit"]))), func(i: int):
        st["steering_kit"] = STANCE.KIT_ORDER[i]
        STANCE.save(v, st, data)
        show_setup(), "RefKitRow")
    var handling: Dictionary = CARS.handling(v, CARS.physics_mode())
    var add: Dictionary = STANCE.kit_lock_add(str(st["steering_kit"]))
    _text("Nominal max lock: %.1f° / %.1f° / %.1f° (0 / 72 / 162 km/h)" % [
        float(handling.get("steer_lock_rest_deg", 35.5)) + float(add["rest"]),
        float(handling.get("steer_lock_mid_deg", 22.0)) + float(add["mid"]),
        float(handling.get("steer_lock_high_deg", 8.5)) + float(add["high"])], "NWData")
    if v == "a86_kaiju":
        _segments("KAIJU HANDLING", ["ORIGINAL", "REVISED #149"], 1 if REF_SETUP.handling_choice(v) == "revised" else 0, func(i: int):
            REF_SETUP.set_handling(v, "revised" if i == 1 else "original")
            show_setup(), "KaijuHandlingRow")
        _button("WISEFAB + REVISED #149", func():
            st["steering_kit"] = "wisefab_angle"
            STANCE.save(v, st, data)
            REF_SETUP.set_handling(v, "revised")
            show_setup(), "KaijuProPreset", "NWPrimary")
    _caption("WHEEL & TYRE SETUP")
    var cp: Dictionary = CARS.cosmetic_profile(v)
    var choice: Dictionary = CARS.COSMETICS.current(v, cp)
    var choices: Array = CARS.COSMETICS.block(cp).get("wheels", [])
    var picker := OptionButton.new()
    picker.name = "RefWheelPicker"
    var ids: Array[String] = []
    for id in choices:
        if CARS.COSMETICS.wheels().has(str(id)):
            ids.append(str(id))
            var item: Dictionary = choice.duplicate()
            item["wheel_asset_id"] = str(id)
            picker.add_item(CARS.COSMETICS.wheel_name(item))
    if not ids.is_empty():
        picker.select(maxi(0, ids.find(str(choice.get("wheel_asset_id", "")))))
        picker.custom_minimum_size.y = 60.0 * float(L.u)
        picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        picker.item_selected.connect(func(i: int):
            choice["wheel_asset_id"] = ids[i]
            CARS.COSMETICS.save(v, CARS.COSMETICS.sanitize(choice, cp)))
        content.add_child(picker)
    else:
        picker.free()
        _text("Fixed wheel appearance for this model.", "NWSmall")
    var fit: Dictionary = data.get("wheel_fitment", {})
    _text("TYRES · FRONT %s · REAR %s" % [str(fit.get("front", "model default")), str(fit.get("rear", "model default"))], "NWSmall")
    _text("Wheel designs are cosmetic. Camber and spacers use the existing experimental axle grip factors. No new tyre compounds.", "NWSmall")
    _setup_slider(v, data, st, "camber_front", "FRONT CAMBER", -9.0, 0.0, 0.5)
    _setup_slider(v, data, st, "camber_rear", "REAR CAMBER", -9.0, 0.0, 0.5)
    _setup_slider(v, data, st, "spacer_mm_front", "FRONT SPACER (mm)", 0.0, 40.0, 5.0)
    _setup_slider(v, data, st, "spacer_mm_rear", "REAR SPACER (mm)", 0.0, 40.0, 5.0)
    _button("RESET STOCK SETUP", func():
        STANCE.reset(v)
        REF_SETUP.set_handling(v, "original")
        show_setup(), "ResetRefSetup", "NWGhost")
    _button("BACK TO TRACKS", show_pack, "SetupBack", "NWPrimary", "back")

func _setup_slider(v: String, data: Dictionary, st: Dictionary, key: String, title: String, lo: float, hi: float, step: float) -> void:
    var label := _text("%s   %.1f" % [title, float(st[key])], "NWData")
    var slider := HSlider.new()
    slider.name = key
    slider.min_value = lo
    slider.max_value = hi
    slider.step = step
    slider.value = float(st[key])
    slider.custom_minimum_size.y = 54.0 * float(L.u)
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.value_changed.connect(func(value: float):
        st[key] = value
        STANCE.save(v, st, data)
        label.text = "%s   %.1f" % [title, value])
    content.add_child(slider)

## 1.8 (#161 Phase D V3, owner phone QA "DRIVING STYLE FEEDBACK"): the bundled checkpoints are the V3 ones (31 general
## numbers, amendment 2); the page and the driver are otherwise the 1.7 ones.
## 1.7 (#161 Phase D, owner: "a selectable AI DRIVER mode so I can watch the trained driver in the LAB"):
## car, profile, camera, optional telemetry. The trained driver's θ was learned on Ferropolis (REF-01) with the
## stock setup; other tracks are a generalisation test; Mondello and Warsaw are held-out tests (locked).
const AI_CARS := ["a86_kitsune", "red", "a86_kaiju"]
const AI_CAR_NAMES := ["KITSUNE", "LADA", "KAIJU"]
const AI_PROFILES := ["SAFE", "PRO", "CONTENT"]
const AI_HOLDOUT := ["REF-04", "REF-05"]

func show_ai() -> void:
    page = "ai"
    _clear()
    _heading("AI DRIVER", "WATCH THE TRAINED DRIVER · LAB ONLY")
    _physics_badge()
    _text("The driver presses the same controls you do (no teleport; the car runs the PHYSICS LAB variant shown above, STOCK by default). Its few general numbers (angle, wall gap, speed, transitions) were trained on FERROPOLIS with the stock setup; every run it reads this track's layout and briefing again. On other tracks it is a generalisation test. MONDELLO and WARSAW stay locked: they are the held-out tests. Recorder off; the result panel appears at the finish, labelled AI. A key, a pad button or TAKE OVER gives you the car. 1.8: driving style V3 (faster changes of direction, throttle and revs kept between corners; each driver's verdict is shown on its run).", "NWMuted")
    if str(TRACKS[int(cfg["track"])]["ref"]) in AI_HOLDOUT:
        cfg["track"] = TRACKS.size() - 2      # REF-01 Ferropolis (the trained track)
    var names := []
    var idx_map := []
    var cur := 0
    for i in TRACKS.size():
        var t: Dictionary = TRACKS[i]
        if str(t["ref"]) in AI_HOLDOUT:
            continue
        if i == int(cfg["track"]):
            cur = names.size()
        names.append("%s%s" % [t["name"], " ★" if str(t["ref"]) == "REF-01" else ""])
        idx_map.append(i)
    _segments("TRACK · ★ = TRAINED HERE", names, cur, func(k: int): cfg["track"] = int(idx_map[k]), "AITrack")
    var ci: int = maxi(0, AI_CARS.find(str(cfg["car"])))
    cfg["car"] = AI_CARS[ci]
    _segments("CAR", AI_CAR_NAMES, ci, func(k: int):
        cfg["car"] = AI_CARS[k]
        show_ai(), "AICar")
    var pi: int = maxi(0, AI_PROFILES.find(str(cfg.get("ai_profile", "PRO"))))
    _segments("PROFILE", AI_PROFILES, pi, func(k: int):
        cfg["ai_profile"] = AI_PROFILES[k]
        show_ai(), "AIProfile")
    var lines := []
    for k in AI_PROFILES.size():
        var v: String = AI_DRIVER.checkpoint_verdict(str(cfg["car"]), AI_PROFILES[k])
        lines.append("%s: %s" % [AI_PROFILES[k], v if v != "" else "no checkpoint (untrained starting values)"])
    _text("TRAINED θ · " + " · ".join(lines), "NWSmall")
    _segments("CAMERA", CAMERA_NAMES, int(cfg["camera"]), func(k: int): cfg["camera"] = k, "AICamera")
    if not cfg.has("ai_telemetry"):
        cfg["ai_telemetry"] = true
    _toggles([["ai_telemetry", "TELEMETRY"]])
    _button("START AI RUN", drive_ai, "AIStart", "NWPrimary", "drift")
    _back_button()

func drive_ai() -> void:
    if str(TRACKS[int(cfg["track"])]["ref"]) in AI_HOLDOUT:
        return
    _apply_cfg()
    ProjectSettings.set_setting(REF_SETUP.ACTIVE, false)          # the setup the driver was trained with: stock
    ProjectSettings.set_setting("nitro/ref_lab/recorder", false)  # an AI run is never stored as the owner's run
    ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
    ProjectSettings.set_setting(AI_DRIVER.SETTING, true)
    ProjectSettings.set_setting(AI_DRIVER.SETTING_PROFILE, str(cfg.get("ai_profile", "PRO")))
    ProjectSettings.set_setting(AI_DRIVER.SETTING_TELEMETRY, bool(cfg.get("ai_telemetry", true)))
    await _open_race()

func drive() -> void:
    ProjectSettings.set_setting(AI_DRIVER.SETTING, false)
    _apply_cfg()
    ProjectSettings.set_setting(REF_SETUP.ACTIVE, true)
    await _open_race()

func _open_race() -> void:
    # 1.6: the LOADING TRACK screen opens here and stays up (on the root, across the scene change) until the
    # race session has built the track, the guide and the HUD and drawn every material once (nti_ref_session.gd)
    if DisplayServer.get_name() != "headless" and get_tree().root.get_node_or_null(SESSION.HANDOFF) == null:
        var screen: NitroBusy = NitroBusy.open(get_tree().root, "LOADING TRACK", false, true)
        screen.name = SESSION.HANDOFF
        screen.set_text("LOADING TRACK", "%s · %s" % [str(TRACKS[int(cfg["track"])]["name"]), str(cfg["car"]).to_upper().replace("_", " ")])
        await RenderingServer.frame_post_draw
        await RenderingServer.frame_post_draw
    get_tree().change_scene_to_file(RACE_SCENE)

## 1.9 PHYSICS LAB (PHYSICS EXPERIMENT 1.0, #164 / #161 / #157): choose the physics variant of the next DRIVE or
## AI DRIVER run. A STOCK (production physics) is the default and is restored on every app start; the choice is
## shown on every page, on the race card and in every saved run. Only the LAB race's car changes (production,
## QA70 and the game are untouched); the AI driver's predictor uses the same variant.
func show_physics() -> void:
    page = "physics"
    _clear()
    _heading("PHYSICS LAB", "PHYSICS EXPERIMENT 1.0 · LAB ONLY · STOCK BY DEFAULT")
    _text("Pick the physics of your next DRIVE or AI DRIVER run. Each variant changes only what the panel below lists, only in this LAB, for you and the AI driver alike (no teleport, no forced angle, no hidden grip or power). STOCK = the production game. The choice returns to STOCK when the app restarts. Runs recorded with a variant carry its name and are never replayed under another one.", "NWMuted")
    var cur: String = PHYS.current()
    var basic := []
    var adv := []
    for id in PHYS.order():
        (basic if str(PHYS.info(id)["group"]) == "basic" else adv).append(id)
    _segments("VARIANT", basic.map(func(id): return PHYS.label(id)), basic.find(cur), func(k: int):
        PHYS.select(str(basic[k]))
        show_physics(), "PhysicsBasic")
    if not cfg.has("phys_adv"):
        cfg["phys_adv"] = adv.has(cur)
    _button("ADVANCED PHYSICS LAB %s" % ("▴" if bool(cfg["phys_adv"]) else "▾"), func():
        cfg["phys_adv"] = not bool(cfg["phys_adv"])
        show_physics(), "PhysicsAdvancedToggle", "NWGhost", "")
    if bool(cfg["phys_adv"]):
        _segments("ADVANCED · ONE EXISTING PARAMETER EACH (E-I), J = COMBINATION", adv.map(func(id): return PHYS.label(id)), adv.find(cur), func(k: int):
            PHYS.select(str(adv[k]))
            show_physics(), "PhysicsAdvanced")
    _button("RESET TO STOCK", func():
        PHYS.reset_to_stock()
        show_physics(), "PhysicsReset", "NWSelected" if cur != PHYS.STOCK else "NWGhost", "erase")
    # the compact technical panel: the parameters this variant actually changes on the selected car
    var card := UI.card("", L, "", "NWCard", "PhysicsTech")
    content.add_child(card)
    var box := UI.body(card)
    var car: String = str(cfg["car"])
    _text("ACTIVE · %s · %s" % [PHYS.label(cur), str(CARS.info(car).get("short", car)).get_slice(" • ", 0)], "NWSection", box)
    _text(str(PHYS.info(cur)["desc"]), "NWSmall", box)
    var probe := NitroDriveModel.new()
    CARS.configure_model(probe, car)
    var rep: Dictionary = PHYS.apply(probe, cur)
    var tl := _text("\n".join(PHYS.tech_lines(rep)), "NWData", box)
    tl.name = "PhysicsTechLines"
    if str(rep.get("note", "")) != "":
        _text(str(rep["note"]), "NWError", box)
    if not cfg.has("phys_tel"):
        cfg["phys_tel"] = PHYS.telemetry_on()
    _caption("PHYSICS TELEMETRY (OFF BY DEFAULT) · 30 Hz yaw / ceiling / gate / inputs to user://ref_lab/physics_telemetry")
    var tr := _toggles([["phys_tel", "TELEMETRY"]])
    for b in tr.get_children():
        (b as Button).pressed.connect(func(): ProjectSettings.set_setting(PHYS.SETTING_TELEMETRY, bool(cfg["phys_tel"])))
    _button("DRIVE WITH THIS PHYSICS", show_pack, "PhysicsDrive", "NWPrimary", "drift")
    _button("AI DRIVER WITH THIS PHYSICS", show_ai, "PhysicsAI", "", "drift")
    _back_button()

## The active PHYSICS LAB variant on a page (gold when it is not STOCK).
func _physics_badge() -> void:
    var cur: String = PHYS.current()
    var t := _text("PHYSICS · %s%s" % [PHYS.label(cur), "" if cur == PHYS.STOCK else " · LAB VARIANT ACTIVE"], "NWDataGold" if cur != PHYS.STOCK else "NWCaps")
    t.name = "PhysicsBadge"

## 1.4 (#160): DRIVER ACADEMY - pick one exercise; it opens on the real Drift Park (free drive) with only
## that exercise drawn. The car is the one chosen in DRIVE (CAR SETUP applies).
func show_academy() -> void:
    page = "academy"
    _clear()
    _heading("DRIVER ACADEMY", "ONE EXERCISE AT A TIME · ON THE DRIFT PARK")
    var d: Dictionary = ACADEMY.load_layout()
    _text("Each exercise has its own space on the Park (>= %s m from the donuts, eights, route, logo and every other exercise; >= %s m from the pad edge). It is drawn as a LAB overlay only: crossing an edge marks the run INVALID, nothing blocks or pushes the car. Donuts, eights and the route stay as they are." % [str(d.get("runoff_target_m", 10)), str(d.get("pad_edge_target_m", 6))], "NWMuted")
    _caption("CAR · %s (CHANGE IN DRIVE)" % str(cfg["car"]).to_upper().replace("_", " "))
    for e in d.get("exercises", []):
        var id: String = str(e.get("id", ""))
        var b: Button = UI.nav("%s · %s" % [str(e.get("title", "")), str(e.get("label", "")).get_slice("·", 1).strip_edges()], "route",
            func(): drive_academy(id), L, false, "Academy " + id)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        content.add_child(b)
        _text(str(e.get("goal", "")), "NWSmall")
    for n in d.get("not_placed", []):
        _text("NOT PLACED: %s - no space with the approved margins (the same R28 corner is the HAIRPIN at road width)." % str(n.get("label", "")), "NWSmall")
    _back_button()

func drive_academy(exercise_id: String) -> void:
    ProjectSettings.set_setting(AI_DRIVER.SETTING, false)
    _apply_cfg()
    ProjectSettings.set_setting("nitro/selected_track", PARK_TRACK_PATH)
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting(ACADEMY.SETTING_EXERCISE, exercise_id)
    ProjectSettings.set_setting(REF_SETUP.ACTIVE, true)
    get_tree().change_scene_to_file(ACADEMY_SCENE)

func show_validator(index: int) -> void:
    page = "validator"
    _validator_index = index
    _clear()
    _heading("VALIDATOR", "LAYOUT CHECKS · PHASE B EVENT VALIDATOR")
    var names: Array = []
    for t in TRACKS:
        names.append(str(t["ref"]))
    _segments("TRACK", names, index, func(i: int): show_validator(i), "ValidatorTrackRow")
    var t: Dictionary = TRACKS[index]
    var rep := validate_track(t["path"])
    var box := UI.card("", L, "", "NWInset", "Validator report")
    content.add_child(box)
    for line in str(rep["text"]).split("\n"):
        var v := "NWBody"
        if line.begins_with("FAIL") or line.begins_with("  FAIL"):
            v = "NWError"
        elif line.begins_with("PASS"):
            v = "NWSmall"
        _text(line, v, UI.body(box))
    _back_button()

## Build the reference track off-screen and run both validators. Returns {ok, text, layout_checks, phase_b}.
static func validate_track(track_path: String) -> Dictionary:
    var tr = REF_TRACK.new()
    tr.track_data_path = track_path
    tr.with_props = false
    tr.with_environment = false
    tr.build()
    var lines: PackedStringArray = []
    var out := {"ok": false}
    if not tr.track_valid or tr.layout == null:
        lines.append("TRACK INVALID: " + ", ".join(tr.validation_errors))
        out["text"] = "\n".join(lines)
        tr.free()
        return out
    lines.append("%s · %s · %.1f m route · DNA %s · %s%s" % [tr.layout.ref_id, tr.display_name, tr.length_metres, tr.dna_report.get("dna", ""),
        ("1.4 circuit" if tr.track_data_path.contains("/v14/") else ("1.3 circuit" if tr.track_data_path.contains("/v13/") else "1.1 circuit")) + (" · physical union" if tr.physical_union else "") if tr.ref_version == "1.1" else "1.0 (kept for old runs)",
        (" (" + "; ".join(PackedStringArray(tr.dna_report.get("errors", []))) + ")") if not (tr.dna_report.get("errors", []) as Array).is_empty() else ""])
    var checks: Array[Dictionary] = tr.layout.validate()
    var all_ok := true
    for c in checks:
        all_ok = all_ok and bool(c["pass"])
        lines.append("%s  %s · %s" % ["PASS" if c["pass"] else "FAIL", c["check"], c["detail"]])
    var g = GEOM_ADAPTERS.from_track(tr)
    var pb: Dictionary = tr.layout.validate_phase_b(g) if g != null else {}
    if not pb.is_empty():
        lines.append("Phase B Event Validator (pro rules, structural): %s · FAIL %d · WARN %d · INFO %d · dynamic %s" % [pb["structural"],
            int(pb["counts"]["FAIL"]), int(pb["counts"]["WARN"]), int(pb["counts"]["INFO"]), pb["dynamic"]])
        for it in pb["issues"]:
            if it["severity"] != "INFO":
                lines.append("  %s %s %s @ %.0f m: %s" % [it["severity"], it["code"], it["zone_id"], float(it["s_m"]), it["reason"]])
    if tr.physical_union:
        lines.append("shared asphalt: one physical union · %d wall pieces · %d corner joins" % [int(tr.wall_pieces), int(tr.corner_joins)])
    elif tr.has_method("sequence_counters"):
        lines.append("walls: %d built, %d skipped inside shared asphalt" % [int(tr.walls_built), int(tr.walls_skipped)])
    for z in tr.layout.zones:
        lines.append("%s #%d %s · s %.1f m · lateral %+.2f m (%s) · anchor %s%s" % [z["id"], int(z["order"]), z["kind"], float(z["s"]), float(z["lateral"]),
            "RIGHT" if int(z["side"]) > 0 else "LEFT", z["anchor_point"], " · length estimated" if bool(z.get("length_estimated", false)) else ""])
    out = {"ok": all_ok, "text": "\n".join(lines), "layout_checks": checks, "phase_b": pb}
    tr.free()
    return out

func show_runs() -> void:
    page = "runs"
    _clear()
    _heading("RUNS & EXPORT", "RECORDED RUNS ON THIS PHONE")
    var runs := RUNS.list_runs()
    var q: Dictionary = RUNS.quota()
    _text("%d RUNS · %.1f MB OF %.0f MB" % [runs.size(), q["used_mb"], q["quota_mb"]], "NWError" if bool(q["warn"]) else "NWCaps")
    status = _text("", "NWDataGold")
    status.name = "ExportStatus"
    if not runs.is_empty():
        _button("EXPORT ALL (%d RUNS, ZIP)" % runs.size(), export_all, "ExportAllButton", "NWSelected", "save")
    var u: float = float(L.u)
    for r in runs:
        var card := UI.card("", L, "", "NWCard", "Run " + str(r["run_id"]))
        content.add_child(card)
        var box := UI.body(card)
        _text("%s · %s · %s" % [r["ref_id"], str(CARS.info(str(r["car"])).get("short", r["car"])).get_slice(" • ", 0), "REFERENCE EVENT" if r["mode"] == "event" else "PRACTICE"], "NWSection", box)
        _text("PRO %.1f · CLASSIC %d · %.1f s · %s" % [float(r["reference"]), int(r["classic"]), float(r["time_s"]), r["status"]], "NWData", box)
        _text("%s · reference %s · [%s]%s" % [r["run_id"], r["reference_status"], r["classification"],
            (" · " + str(r["note"])) if str(r["note"]) != "" else ""], "NWSmall", box)
        var row := HFlowContainer.new()
        row.add_theme_constant_override("h_separation", roundi(float(L.gap)))
        row.add_theme_constant_override("v_separation", roundi(float(L.gap)))
        box.add_child(row)
        var note := LineEdit.new()
        note.text = str(r["note"])
        note.placeholder_text = "note"
        note.custom_minimum_size = Vector2(260.0 * u, float(L.target))
        var id: String = r["run_id"]
        for cls in ["GOOD", "RETRY", "DIFFICULT"]:
            var c: String = cls
            var b := UI.button(cls, func():
                RUNS.set_owner(id, c, note.text)
                show_runs(), L, "NWSegment", "", "")
            UI.set_selected(b, str(r["classification"]) == cls, "NWSegment")
            row.add_child(b)
        row.add_child(note)
        row.add_child(UI.button("EXPORT RUN", func(): export_runs([id]), L, "", "save", ""))
        row.add_child(UI.button("DELETE", func(): _confirm_delete(id), L, "NWDanger", "erase", ""))
    if runs.is_empty():
        _text("No runs yet. Turn the RECORDER on in DRIVE and drive.", "NWMuted")
    _back_button()

func _confirm_delete(id: String) -> void:
    var d := ConfirmationDialog.new()
    d.dialog_text = "Delete run %s from this phone? Export it first if you need it." % id
    d.confirmed.connect(func():
        RUNS.delete_run(id)
        show_runs())
    add_child(d)
    d.popup_centered()

func export_all() -> Dictionary:
    var z := RUNS.export_all()
    _deliver(z)
    return z

func export_runs(ids: Array) -> Dictionary:
    var z := RUNS.export_zip(ids)
    _deliver(z)
    return z

func _deliver(z: Dictionary) -> void:
    if status == null:
        return
    if not bool(z.get("ok", false)):
        status.text = "EXPORT FAILED: %s" % z.get("error", "")
        return
    status.text = "ZIP ready: %s (%d bytes) · choose where to save" % [z["name"], int(z["bytes"])]
    RUNS.deliver(z["path"], func(r: Dictionary):
        if status == null or not is_instance_valid(status):
            return
        if bool(r.get("ok", false)):
            status.text = "EXPORTED %s · %d bytes · sha256 %s · %s" % [z["name"], int(z["bytes"]), z["sha256"], "read back OK" if bool(r.get("verified", false)) else str(r.get("note", ""))]
        else:
            status.text = "%s · %s" % [r.get("error", ""), r.get("absolute", r.get("path", ""))])

# ------------------------------------------------------------------ Phase A / B labs (unchanged)

func open_zones() -> void:
    var n := Node3D.new()
    n.set_script(load(ZONES_MOBILE))
    n.set("on_menu", Callable(self, "close_lab"))
    _open(n)

func open_event() -> void:
    var n := (load(EVENT_SCENE) as PackedScene).instantiate()
    n.on_menu = Callable(self, "close_lab")
    _open(n)

func _open(n: Node) -> void:
    close_lab()
    lab = n
    add_child(lab)
    layer.visible = false

func close_lab() -> void:
    if lab != null:
        remove_child(lab)
        lab.queue_free()
        lab = null
    if layer != null:
        layer.visible = true

# ------------------------------------------------------------------ BACK

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        back()
    elif what == NOTIFICATION_WM_CLOSE_REQUEST:
        get_tree().quit()

func back() -> String:
    var now := Time.get_ticks_msec()
    if now - _last_back_ms < BACK_DEBOUNCE_MS:
        return "ignored"
    _last_back_ms = now
    if lab != null:
        close_lab()
        return "menu"
    if page == "setup":
        show_pack()
        return "pack"
    if page != "menu":
        show_menu()
        return "menu"
    if now - _quit_armed_ms < QUIT_CONFIRM_MS:
        get_tree().quit()
        return "quit"
    _quit_armed_ms = now
    if content != null:
        _text("PRESS BACK AGAIN TO CLOSE THE APP.", "NWError")
    return "armed"

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        back()
