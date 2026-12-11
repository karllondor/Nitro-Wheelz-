extends Node3D
## NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): TRACK ZONES LAB, an isolated READ-ONLY viewer.
## It builds the REAL track node the race builds (NitroDriftTrack for built-ins, Node Editor, Tile
## Builder and Terrain Builder data; NitroParkTrack + its site for the Drift Park and Cargo), samples
## it through NitroTrackAdapters, and draws NitroZoneOverlay on top. No car, no physics step, no
## event judging, no saves, no records: nothing is written anywhere. Not linked from a production
## menu; start it with tools/track_intel/lab.sh.
##
## Keys: Z zones, E edges/ticks, L labels, R reverse, F fit, N / P next / previous track,
## mouse wheel / pinch zoom, drag to pan. The panel buttons do the same on touch screens.

const A = preload("res://scripts/track_intel/nti_adapters.gd")
const GEOM = preload("res://scripts/track_intel/nti_geometry.gd")
const OVERLAY = preload("res://scripts/track_intel/nti_zone_overlay.gd")
const DRIFT = preload("res://scripts/world/drift_track.gd")
const PARK = preload("res://scripts/park/park_track.gd")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const CAT = preload("res://scripts/world/terrain/terrain_catalog.gd")
const FIELD = preload("res://scripts/world/terrain/terrain_field.gd")
const GRID = preload("res://scripts/world/track_grid.gd")
const LABEL_SHARE := 0.03

## key -> [label, source]. source: res:// path, "tiles:<seed>", "touge:<terrain>/<route>",
## "park:<exercise>", "cargo".
const TRACKS := [
    ["sweepers", "SWEEPERS (built-in)", "res://tracks/benchmark_sweepers.json"],
    ["oval", "OVAL (built-in)", "res://tracks/benchmark_oval.json"],
    ["shin_kawa", "SHIN-KAWA (built-in, variable width)", "res://tracks/shin_kawa_v2.json"],
    ["shin_kawa_full", "SHIN-KAWA FULL CIRCUIT (built-in)", "res://tracks/shin_kawa_full_circuit.json"],
    ["driftwood", "DRIFTWOOD CIRCUIT (built-in)", "res://tracks/driftwood_circuit.json"],
    ["testandori", "TESTANDORI RACEWAY (built-in)", "res://tracks/testandori_raceway.json"],
    ["fuji", "FUJI SPEEDWAY SHORT (Node Editor, terrain)", "res://tracks/fuji_speedway_short.json"],
    ["workshop", "EVENT WORKSHOP #29 (Terrain Builder ROAD)", "res://tracks/event_workshop_29.json"],
    ["touge", "TOUGE T7/R7 (Terrain Builder AUTO route)", "touge:7/7"],
    ["tiles", "TILE BUILDER loop (seed 5)", "tiles:5"],
    ["park_route", "DRIFT PARK · route (7 m corridor)", "park:route"],
    ["park_eight_large", "DRIFT PARK · large eight R19", "park:eight_large"],
    ["park_eight_small", "DRIFT PARK · small eight R9", "park:eight_small"],
    ["park_donut_left", "DRIFT PARK · donut left R10", "park:donut_left"],
    ["cargo", "DRIFT PARK · Cargo Crossover V6 (read-only)", "cargo"],
]

var track: Node3D
var geometry
var forward_geometry
var overlay
var camera: Camera3D
var ui_layer: CanvasLayer
var key := ""
var reversed_view := false
var with_terrain := true
var with_environment := true
var info: Label
var picker: OptionButton
var _drag := false
var _built_data: Dictionary = {}

func _ready() -> void:
    name = "NitroTrackZonesLab"
    camera = Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.rotation_degrees = Vector3(-90, 0, 0)
    camera.far = 4000.0
    camera.near = 0.5
    add_child(camera)
    camera.current = true
    _build_ui()
    var first := _arg("--track", "sweepers")
    if not OS.get_cmdline_user_args().has("--no-autoload"):
        load_track(first)

static func _arg(n: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(n)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

# ------------------------------------------------------------------ track building

static func entry(k: String) -> Array:
    for t in TRACKS:
        if t[0] == k:
            return t
    return []

## Saved/generated track data for a non-Park key (the exact Dictionary the game would load).
static func data_for(k: String) -> Dictionary:
    var e := entry(k)
    if e.is_empty():
        return {}
    var src: String = e[2]
    if src.begins_with("res://"):
        return JSON.parse_string(FileAccess.get_file_as_string(src))
    if src.begins_with("tiles:"):
        var grid = GRID.new(9, 14)
        if not grid.generate(int(src.substr(6))):
            return {}
        return grid.to_track_data("Tile Builder seed " + src.substr(6), "tiles_" + src.substr(6), int(src.substr(6)))
    if src.begins_with("touge:"):
        var seeds := src.substr(6).split("/")
        var desc: Dictionary = CAT.descriptor("jp_touge", int(seeds[0]))
        desc["road_style"] = "road"
        var field = FIELD.new("jp_touge", int(seeds[0]))
        field.bake()
        var gen: Dictionary = TT.generate_route(TT.new_grid(), field, desc, int(seeds[1]))
        return gen.get("data", {}) if bool(gen.get("ok", false)) else {}
    return {}

func load_track(k: String) -> void:
    var e := entry(k)
    if e.is_empty():
        _say("unknown track " + k)
        return
    key = k
    if track != null:
        remove_child(track)
        track.queue_free()
        track = null
    var src: String = e[2]
    if src.begins_with("park:") or src == "cargo":
        var park = PARK.new()
        park.with_environment = with_environment
        add_child(park)
        track = park
        forward_geometry = A.from_cargo() if src == "cargo" else A.from_park_exercise(src.substr(5))
    else:
        var data := data_for(k)
        _built_data = data
        var t = DRIFT.new()
        t.name = "Track"
        t.defer_terrain = true
        if src.begins_with("res://"):
            t.track_data_path = src
            add_child(t)          # _ready -> build(): the race's own load path
        else:
            # Generated in memory: the same steps as NitroDriftTrack.build(), without a file.
            var tdesc: Dictionary = TT.world_of(data)
            if not tdesc.is_empty():
                t.with_props = false
                t.with_environment = false
                t.apply_region_style(tdesc)
                if int(data.get("event_version", 0)) == 1:
                    t.road_style = str(data.get("road_style", "circuit"))
                    t.event_mode = str(tdesc.get("event_mode", "practice"))
            else:
                t.with_props = false
            t.rebuild_from_data(data)
            t.pending_terrain = tdesc
            add_child(t)
        if with_terrain and not t.pending_terrain.is_empty():
            t.build_terrain(t.pending_terrain)
        track = t
        forward_geometry = A.from_track(t, A.data_kind(data) if not data.is_empty() else "track")
    _apply_view()
    fit()

func set_reversed(on: bool) -> void:
    reversed_view = on
    _apply_view()

func _apply_view() -> void:
    if forward_geometry == null:
        return
    geometry = forward_geometry.reversed() if reversed_view else forward_geometry
    if overlay != null:
        remove_child(overlay)
        overlay.queue_free()
    overlay = OVERLAY.new()
    var extent := _bounds().size
    var scale_ := clampf(maxf(extent.x, extent.y) / 300.0, 0.6, 6.0)
    add_child(overlay)
    overlay.setup(geometry, {"label_size": scale_, "label_every_m": 100.0 if geometry.length < 2500.0 else 250.0})
    _sync_labels()
    _refresh_info()

func _bounds() -> Rect2:
    var g = forward_geometry
    var r := Rect2(g.planar(0), Vector2.ZERO)
    for k in g.n:
        var c: Vector2 = g.planar(k)
        var w: float = maxf(g.left_legal[k], g.right_legal[k]) + 4.0
        r = r.expand(c + Vector2(w, w)).expand(c - Vector2(w, w))
    return r

func fit() -> void:
    var b := _bounds()
    focus(b.get_center(), b.size * 1.06)

## Top-down orthographic view centred on `centre` (planar x, z) showing at least `extent` metres.
func focus(centre: Vector2, extent: Vector2) -> void:
    var vp := get_viewport().get_visible_rect().size
    var aspect := vp.x / maxf(vp.y, 1.0)
    camera.size = maxf(extent.y, extent.x / aspect) * 1.06
    var top := 60.0
    if geometry != null:
        var ymax := -INF
        for k in geometry.n:
            ymax = maxf(ymax, geometry.y[k])
        top = ymax + 400.0
    camera.position = Vector3(centre.x, top, centre.y)
    _sync_labels()

## Labels at about 2.2 % of the visible height (ortho camera size = visible height in metres).
func _sync_labels() -> void:
    if overlay != null and camera != null:
        overlay.set_label_height(camera.size * LABEL_SHARE)

# ------------------------------------------------------------------ UI

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 40
    add_child(layer)
    ui_layer = layer
    var panel := PanelContainer.new()
    panel.position = Vector2(8, 8)
    layer.add_child(panel)
    var box := VBoxContainer.new()
    panel.add_child(box)
    var title := Label.new()
    title.text = "TRACK ZONES LAB · read-only · NTI " + GEOM.VERSION
    box.add_child(title)
    picker = OptionButton.new()
    for t in TRACKS:
        picker.add_item(t[1])
    picker.item_selected.connect(func(i): load_track(TRACKS[i][0]))
    box.add_child(picker)
    var row := HBoxContainer.new()
    box.add_child(row)
    for b in [["ZONES", func(): _toggle("bands")], ["EDGES", func(): _toggle("edges"); _toggle("ticks")],
            ["LABELS", func(): _toggle("labels")], ["REVERSE", func(): set_reversed(not reversed_view)], ["FIT", fit]]:
        var btn := Button.new()
        btn.text = b[0]
        btn.pressed.connect(b[1])
        btn.custom_minimum_size = Vector2(64, 40)
        row.add_child(btn)
    info = Label.new()
    box.add_child(info)
    if _arg("--hide-ui", "0") == "1":
        layer.visible = false

func _toggle(part: String) -> void:
    if overlay != null and overlay.parts.has(part):
        overlay.parts[part].visible = not overlay.parts[part].visible

func _say(t: String) -> void:
    if info != null:
        info.text = t

func _refresh_info() -> void:
    var sm: Dictionary = geometry.summary()
    var i := TRACKS.find(entry(key))
    if picker != null and i >= 0:
        picker.select(i)
    _say("%s\n%s · %s · %.0f m · %s\nlegal width %.1f–%.1f m · min R %.0f m · hash %s" % [
        geometry.title, "REVERSED" if geometry.direction < 0 else "authored direction",
        "closed loop" if geometry.closed else "open route", geometry.length, geometry.source_kind,
        sm.legal_width_min_m, sm.legal_width_max_m, sm.min_radius_m, str(sm.geometry_hash).substr(0, 12)])

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_Z: _toggle("bands")
            KEY_E: _toggle("edges"); _toggle("ticks")
            KEY_L: _toggle("labels")
            KEY_R: set_reversed(not reversed_view)
            KEY_F: fit()
            KEY_N: load_track(TRACKS[(TRACKS.find(entry(key)) + 1) % TRACKS.size()][0])
            KEY_P: load_track(TRACKS[posmod(TRACKS.find(entry(key)) - 1, TRACKS.size())][0])
    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP:
            camera.size *= 0.85
            _sync_labels()
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            camera.size /= 0.85
            _sync_labels()
        elif event.button_index == MOUSE_BUTTON_LEFT:
            _drag = event.pressed
    elif event is InputEventMagnifyGesture:
        camera.size /= maxf(event.factor, 0.01)
        _sync_labels()
    elif (event is InputEventMouseMotion and _drag) or event is InputEventScreenDrag:
        var per_px: float = camera.size / maxf(get_viewport().get_visible_rect().size.y, 1.0)
        camera.position -= Vector3(event.relative.x, 0, event.relative.y) * per_px
