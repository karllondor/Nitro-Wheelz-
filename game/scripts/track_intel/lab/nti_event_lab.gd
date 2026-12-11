extends Node3D
## NITRO TRACK INTELLIGENCE 1.0 · Phase B (#159): DRIFT LINE DEBUG VIEW, an isolated READ-ONLY LAB.
## It builds the REAL track node for the selected event mode and direction (the production
## NitroDriftTrack path: unchanged event_layout.generate() + the real event paint), samples it with the
## Phase A contract and draws, as separately toggled layers:
##   five lateral bands Z1..Z5 + boundaries (Phase A NitroZoneOverlay, unchanged)
##   kerb strip · geometric manoeuvre candidates · judged event zones · Event Validator pins ·
##   static body footprint of the selected car · labels · the real event paint (visibility only)
## plus a legend, the validator report and the car / profile selectors. Trajectories and speed / angle
## readouts are NOT AVAILABLE (Phase C/D); nothing is invented. No car, no physics step, no judging,
## no saves, no records: nothing is written anywhere. Builder tracks are READ from their save files.
## Not linked from a production menu; start it with tools/track_intel/event_lab.sh.
##
## Keys: M mode, D direction, B bands, E edges, K kerbs, C candidates, J judged, P paint,
## V validator pins, O footprint, L labels, G legend, F fit, N next track. Touch: one finger pans,
## two fingers pinch-zoom (nti_touch_nav.gd).

const INTEL = preload("res://scripts/track_intel/event/nti_event_intel.gd")
const VALIDATOR = preload("res://scripts/track_intel/event/nti_event_validator.gd")
const PROFILES = preload("res://scripts/track_intel/event/nti_drift_profiles.gd")
const EOVERLAY = preload("res://scripts/track_intel/event/nti_event_overlay.gd")
const ZOVERLAY = preload("res://scripts/track_intel/nti_zone_overlay.gd")
const ZLAB = preload("res://scripts/track_intel/lab/nti_zones_lab.gd")
const GEOM = preload("res://scripts/track_intel/nti_geometry.gd")
const TOUCH = preload("res://scripts/track_intel/lab/nti_touch_nav.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const LAYOUT = preload("res://scripts/events/event_layout.gd")

## key -> [label, source]: "lab:<Phase A lab key>" or a Builder save file (read-only).
const TRACKS := [
    ["workshop", "WORKSHOP #29 · terrain road", "lab:workshop"],
    ["fuji", "FUJI SHORT · terrain circuit", "lab:fuji"],
    ["touge", "TOUGE T7/R7 · auto route", "lab:touge"],
    ["tiles", "TILE LOOP · seed 5", "lab:tiles"],
    ["sweepers", "SWEEPERS", "lab:sweepers"],
    ["driftwood", "DRIFTWOOD CIRCUIT", "lab:driftwood"],
    ["shin_kawa", "SHIN-KAWA", "lab:shin_kawa"],
    ["testandori", "TESTANDORI RACEWAY", "lab:testandori"],
    ["my_terrain", "MY TERRAIN TRACK · saved", "user://nitro_track_terrain_drive.json"],
    ["my_nodes", "MY NODE TRACK · saved", "user://nitro_custom_track.json"],
]
## [part, button label, group, explanation]. Groups: 0 SCORED, 1 GEOMETRY ONLY, 2 REPORTS & LABELS.
const LAYER_GROUPS := [
    ["SCORED · what the game judges", Color("#7dff9a")],
    ["GEOMETRY ONLY · never scored", Color("#8fd0ff")],
    ["REPORTS & LABELS · never scored", Color("#ffcf6b")],
]
const TOGGLES := [
    ["judged", "SCORED ZONES", 0, "The zones the real game judges for this event type (OUTSIDE, CLIP, INIT, FLICK), from the unchanged event layout generator. Solid translucent fills in the same colours as the road paint. The only layer that scores points. Practice has none."],
    ["paint", "GAME PAINT", 0, "The game's own road paint for those zones (visibility only, never edited). It must match SCORED ZONES exactly."],
    ["bands", "BANDS", 1, "Five lateral bands Z1 to Z5 across the road, left edge to right edge (Phase A geometry). A reference grid only: not a rule, not scored."],
    ["edges", "EDGES", 1, "The legal road edges, distance ticks and crossing strands. Hard = wall, soft = grass or gravel, virtual = open ground."],
    ["kerbs", "KERBS", 1, "The kerb strip along the edge on circuits, for orientation. Not a scoring zone."],
    ["candidates", "CANDIDATES", 1, "Geometric candidates: dashed outlines of where a manoeuvre could fit, found from the track curvature alone (INIT, FLICK, OUTSIDE, CLIP, EXIT). NOT scored and NOT validated. Compare them with SCORED ZONES to see what the game actually judges."],
    ["footprint", "FOOTPRINT", 1, "The static top-down body outline of the selected car on the centre line. No pose, no physics, no trajectory."],
    ["markers", "VALIDATOR", 2, "Pins from the Event Validator: FAIL (red), WARN (amber), INFO (small). It reports only; it never edits the track, the layout or the scoring. Details in CHECKS."],
    ["labels", "LABELS", 2, "Distances, corner names and zone names on the map."],
    ["legend", "LEGEND", 2, "Shows or hides the colour legend (tab LEGEND)."],
]

var key := ""
var data: Dictionary = {}
var mode := "club"
var direction := 1
var car := "e30"
var profile := "SAFE"
var with_terrain := true
var toggles := {"bands": true, "edges": true, "kerbs": true, "candidates": false, "judged": true, "paint": true,
    "markers": true, "footprint": false, "labels": true, "legend": true}
var analysis: Dictionary = {}
var track: Node3D
var geometry
var zone_overlay
var event_overlay
var camera: Camera3D
var ui_layer: CanvasLayer
var controls: PanelContainer
var side: PanelContainer
var legend_box: VBoxContainer
var report_box: VBoxContainer
var info: Label
var summary: Label
var title: Label
var title_row: HBoxContainer
var track_row: HBoxContainer
var car_row: HBoxContainer
var profile_note: Label
var layers_box: VBoxContainer
var setup_box: VBoxContainer
var groups := {}
## Set by the LAB hub (phone build): returns to the menu. A MENU button appears when valid.
var on_menu := Callable()
## Panel tab: 0 LAYERS, 1 LEGEND, 2 CHECKS (portrait only: 3 SETUP, 4 INFO).
var sheet_tab := 0
var touch := TOUCH.new()
var picker: OptionButton
var car_picker: OptionButton
var buttons := {}
var portrait := false
var _drag := false
## True while the map is "fitted" (not moved by the user): a layout change then refits it.
var _framed := true
var _bounds_cache := Rect2()

func _ready() -> void:
    name = "NitroEventIntelLab"
    camera = Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.rotation_degrees = Vector3(-90, 0, 0)
    camera.far = 4000.0
    camera.near = 0.5
    add_child(camera)
    camera.current = true
    if OS.has_feature("android") or OS.has_feature("ios"):
        with_terrain = false      # lighter first load on a phone; the SCENERY button turns it on
    _build_ui()
    get_viewport().size_changed.connect(_layout_ui)
    var first := ZLAB._arg("--track", "workshop")
    if not OS.get_cmdline_user_args().has("--no-autoload"):
        load_track(first)

# ------------------------------------------------------------------ data + rebuild

static func entry(k: String) -> Array:
    for t in TRACKS:
        if t[0] == k:
            return t
    return []

static func data_for(k: String) -> Dictionary:
    var e := entry(k)
    if e.is_empty():
        return {}
    var src: String = e[2]
    if src.begins_with("lab:"):
        return ZLAB.data_for(src.substr(4))
    if FileAccess.file_exists(src):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(src))
        return parsed if parsed is Dictionary else {}
    return {}

func load_track(k: String, keep_mode := false) -> void:
    var d := data_for(k)
    if d.is_empty():
        _say("%s: no saved track found (read-only; nothing created)" % k)
        return
    key = k
    data = d
    if not keep_mode:
        var prod := INTEL.production_event(data)
        mode = str(prod.mode) if bool(prod.event) and str(prod.mode) in INTEL.MODES else "club"
        direction = 1
    rebuild()
    fit()

func set_mode(m: String) -> void:
    if m in INTEL.MODES and m != mode:
        mode = m
        rebuild()

func set_direction(dir: int) -> void:
    if dir != direction:
        direction = 1 if dir > 0 else -1
        rebuild()

func set_car(c: String) -> void:
    car = c
    rebuild()

func set_profile(p: String) -> void:
    profile = p
    _refresh_panels()

## Scenery (terrain, props, environment) on / off: off is lighter on a phone; the road, paint and every
## overlay are the same.
func set_scenery(on: bool) -> void:
    if on != with_terrain:
        with_terrain = on
        rebuild()
    elif buttons.has("scenery"):
        (buttons["scenery"] as Button).set_pressed_no_signal(with_terrain)

func set_toggle(part: String, on: bool) -> void:
    toggles[part] = on
    _apply_toggles()

## Rebuild the real track for (mode, direction) and both overlays. The camera stays where it is,
## so Practice / Club / Pro are compared on identical framing.
func rebuild() -> void:
    if data.is_empty():
        return
    if track != null:
        remove_child(track)
        track.queue_free()
        track = null
    for o in [zone_overlay, event_overlay]:
        if o != null:
            remove_child(o)
            o.queue_free()
    var cars: Array[String] = VALIDATOR.DEFAULT_CARS.duplicate()
    if not cars.has(car):
        cars.append(car)
    analysis = INTEL.analyse(data, mode, direction, self, {"terrain": with_terrain, "props": with_terrain, "environment": with_terrain, "cars": cars})
    track = analysis.track
    geometry = analysis.geometry
    zone_overlay = ZOVERLAY.new()
    var extent := _bounds().size
    var scale_ := clampf(maxf(extent.x, extent.y) / 300.0, 0.6, 6.0)
    add_child(zone_overlay)
    zone_overlay.setup(geometry, {"label_size": scale_, "label_every_m": 100.0 if geometry.length < 2500.0 else 250.0})
    event_overlay = EOVERLAY.new()
    add_child(event_overlay)
    event_overlay.setup(analysis, {"car": car, "label_size": scale_})
    _apply_toggles()
    _refresh_panels()

func _apply_toggles() -> void:
    if zone_overlay != null:
        zone_overlay.set_layer_visible("bands", toggles.bands)
        for p in ["edges", "ticks", "crossing"]:
            zone_overlay.set_layer_visible(p, toggles.edges)
        zone_overlay.set_layer_visible("labels", toggles.labels)
    if event_overlay != null:
        for p in ["judged", "candidates", "kerbs", "markers", "footprint", "labels"]:
            event_overlay.set_part_visible(p, bool(toggles[p]))
    var paint := _paint_node()
    if paint != null:
        paint.visible = toggles.paint
    if legend_box != null:
        legend_box.visible = toggles.legend
    if buttons.has("scenery"):
        (buttons["scenery"] as Button).set_pressed_no_signal(with_terrain)
    for t in TOGGLES:
        if buttons.has("t_" + t[0]):
            (buttons["t_" + t[0]] as Button).set_pressed_no_signal(bool(toggles[t[0]]))
    _sync_labels()

## The production "Road paint" mesh of event_paint.gd (visibility only; never modified).
func _paint_node() -> Node3D:
    if track == null:
        return null
    return track.get_node_or_null("Road paint") as Node3D

# ------------------------------------------------------------------ camera

func _bounds() -> Rect2:
    var g = geometry
    if g == null:
        return Rect2()
    var r := Rect2(g.planar(0), Vector2.ZERO)
    for k in g.n:
        var c: Vector2 = g.planar(k)
        var w: float = maxf(g.left_legal[k], g.right_legal[k]) + 6.0
        r = r.expand(c + Vector2(w, w)).expand(c - Vector2(w, w))
    _bounds_cache = r
    return r

## Screen rectangle not covered by the panels (the map area).
func map_rect() -> Rect2:
    var vp := get_viewport().get_visible_rect().size
    var r := Rect2(Vector2.ZERO, vp)
    if ui_layer == null or not ui_layer.visible:
        return r
    if portrait:
        var top := controls.position.y + controls.size.y if controls != null else 0.0
        var bottom := side.position.y if side != null and side.visible else vp.y
        return Rect2(0, top, vp.x, maxf(bottom - top, 100.0))
    var left := controls.position.x + controls.size.x if controls != null else 0.0
    var right := side.position.x if side != null and side.visible else vp.x
    return Rect2(left, 0, maxf(right - left, 100.0), vp.y)

func fit() -> void:
    var b := _bounds()
    focus(b.get_center(), b.size * 1.04)
    _framed = true

## Panels settle one or two frames after a layout change: refit a map the user has not moved.
func _refit_soon() -> void:
    for i in 2:
        await get_tree().process_frame
        if not is_inside_tree():
            return
    if portrait and controls != null:
        controls.reset_size()       # shrink back to the content (wrapped labels may have inflated it)
    if _framed and geometry != null:
        fit()

## Top-down orthographic view centred (inside the map area) on planar `centre`, showing `extent` metres.
func focus(centre: Vector2, extent: Vector2) -> void:
    var vp := get_viewport().get_visible_rect().size
    var mr := map_rect()
    var mpp := maxf(extent.x / maxf(mr.size.x, 1.0), extent.y / maxf(mr.size.y, 1.0))
    camera.size = mpp * vp.y
    var off := (mr.get_center() - vp * 0.5) * mpp
    var top := 60.0
    if geometry != null:
        var ymax := -INF
        for k in geometry.n:
            ymax = maxf(ymax, geometry.y[k])
        top = ymax + 400.0
    camera.position = Vector3(centre.x - off.x, top, centre.y - off.y)
    _sync_labels()

## Focus on the road around arc s (this direction) with `span` metres of context.
func focus_s(s: float, span := 80.0) -> void:
    if geometry == null:
        return
    _framed = false
    var f: Dictionary = geometry.frame_at(s)
    var p: Vector3 = f.position
    focus(Vector2(p.x, p.z), Vector2(span, span))

func _sync_labels() -> void:
    if camera == null:
        return
    var vp := get_viewport().get_visible_rect().size
    var h := camera.size / maxf(vp.y, 1.0) * _label_px()
    var taken: Array[Rect2] = []
    if event_overlay != null and toggles.labels:
        event_overlay.set_label_height(h)
        for l in (event_overlay.parts.get("labels", Node3D.new()) as Node3D).get_children():
            if l is Label3D and l.visible:
                var lh: float = h * float(l.get_meta("rel", 1.0))
                taken.append(Rect2(l.position.x - lh * 0.28 * l.text.length(), l.position.z - lh * 0.5, lh * 0.56 * l.text.length(), lh))
    if zone_overlay != null and toggles.labels:
        zone_overlay.set_label_height(h * 0.9)
        # Phase A distance / corner labels give way to event labels (view only).
        for l in (zone_overlay.parts.get("labels", Node3D.new()) as Node3D).get_children():
            if l is Label3D and l.visible:
                var lh2: float = h * 0.9 * float(l.get_meta("rel", 1.0))
                var r := Rect2(l.position.x - lh2 * 0.28 * l.text.length(), l.position.z - lh2 * 0.5, lh2 * 0.56 * l.text.length(), lh2)
                for q in taken:
                    if q.intersects(r):
                        l.visible = false
                        break

# ------------------------------------------------------------------ UI

## Glyph size of the panels (px). Phone portrait gets big touch targets: about 1/28 of the screen
## width (≈ 2.4 mm on a 6.5 cm wide phone); landscape / desktop stays compact.
func _font_px() -> int:
    var vp := get_viewport().get_visible_rect().size
    return clampi(int(vp.x / 28.0), 16, 44) if vp.y > vp.x else clampi(int(vp.y / 62.0), 13, 22)

## Map label glyph height on screen (px).
func _label_px() -> float:
    var vp := get_viewport().get_visible_rect().size
    return clampf(vp.x / 36.0, 20.0, 40.0) if vp.y > vp.x else 19.0

func _panel_style() -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.07, 0.08, 0.10, 0.94)
    sb.border_color = Color(0.25, 0.27, 0.32)
    sb.set_border_width_all(1)
    sb.set_content_margin_all(8)
    return sb

## A toggle that is ON is clearly green (default Godot pressed buttons are barely distinguishable).
func _pressed_style(th: Theme) -> void:
    var on := StyleBoxFlat.new()
    on.bg_color = Color(0.12, 0.42, 0.24)
    on.border_color = Color(0.5, 0.95, 0.65)
    on.set_border_width_all(2)
    on.set_corner_radius_all(3)
    on.set_content_margin_all(6)
    for st in ["pressed", "hover_pressed"]:
        th.set_stylebox(st, "Button", on)

func _head_label(text: String, colour := Color("#ffe14d")) -> Label:
    var l := Label.new()
    l.text = text
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_color_override("font_color", colour)
    return l

## A labelled selector row: a small caption and an OptionButton that never clips its text.
func _picker_row(caption: String) -> Array:
    var row := HBoxContainer.new()
    var l := Label.new()
    l.text = caption
    l.add_theme_color_override("font_color", Color("#ffe14d"))
    row.add_child(l)
    var p := OptionButton.new()
    p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    p.clip_text = true
    p.fit_to_longest_item = false
    row.add_child(p)
    return [row, p]

## A captioned group of buttons: {head, grid}. Column counts are set by the layout.
func _group(id: String, caption: String) -> Dictionary:
    var g := {"head": _head_label(caption), "grid": GridContainer.new()}
    groups[id] = g
    return g

func _build_ui() -> void:
    ui_layer = CanvasLayer.new()
    ui_layer.layer = 40
    add_child(ui_layer)
    controls = PanelContainer.new()
    controls.name = "Controls"
    controls.add_theme_stylebox_override("panel", _panel_style())
    ui_layer.add_child(controls)
    side = PanelContainer.new()
    side.name = "Side"
    side.add_theme_stylebox_override("panel", _panel_style())
    ui_layer.add_child(side)
    title = _head_label("EVENT INTELLIGENCE LAB · read-only · NTI %s" % INTEL.VERSION)
    title_row = HBoxContainer.new()
    var pr = _picker_row("TRACK")
    track_row = pr[0]
    picker = pr[1]
    for t in TRACKS:
        picker.add_item(t[1])
    picker.item_selected.connect(func(i): load_track(TRACKS[i][0]))
    var cr = _picker_row("CAR")
    car_row = cr[0]
    car_picker = cr[1]
    for c in CARS.ORDER:
        car_picker.add_item("%s%s" % [str(CARS.info(c).get("short", c)), " · reference" if VALIDATOR.DEFAULT_CARS.has(c) else ""])
    car_picker.item_selected.connect(func(i): set_car(CARS.ORDER[i]))
    var g_event := _group("event", "EVENT TYPE")
    var mode_group := ButtonGroup.new()
    for m in INTEL.MODES:
        _button(g_event.grid, "m_" + m, str(m).to_upper(), func(): set_mode(m), mode_group)
    var g_dir := _group("dir", "DRIVING DIRECTION")
    var dir_group := ButtonGroup.new()
    _button(g_dir.grid, "d_1", "AUTHORED", func(): set_direction(1), dir_group)
    _button(g_dir.grid, "d_-1", "REVERSED", func(): set_direction(-1), dir_group)
    var g_prof := _group("profile", "DRIFT PROFILE (proposed)")
    var prof_group := ButtonGroup.new()
    for p in PROFILES.ORDER:
        _button(g_prof.grid, "p_" + p, p, func(): set_profile(p), prof_group)
    var g_view := _group("view", "VIEW")
    var sb := _button(g_view.grid, "scenery", "SCENERY", func(): set_scenery(not with_terrain))
    sb.toggle_mode = true
    sb.button_pressed = with_terrain
    _button(g_view.grid, "fit", "FIT MAP", fit)
    if on_menu.is_valid():
        _button(null, "menu", "MENU", on_menu)
    for t in TOGGLES:
        var part: String = t[0]
        var b := _button(null, "t_" + part, t[1], func(): set_toggle(part, not bool(toggles[part])))
        b.toggle_mode = true
    summary = Label.new()
    summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info = Label.new()
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    profile_note = Label.new()
    profile_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    legend_box = VBoxContainer.new()
    legend_box.name = "LEGEND"
    report_box = VBoxContainer.new()
    report_box.name = "CHECKS"
    layers_box = VBoxContainer.new()
    layers_box.name = "LAYERS"
    setup_box = VBoxContainer.new()
    setup_box.name = "SETUP"
    _layout_ui()

func _button(parent: Control, id: String, text: String, cb: Callable, group: ButtonGroup = null) -> Button:
    var b := Button.new()
    b.text = text
    b.clip_text = true
    b.pressed.connect(cb)
    if group != null:
        b.toggle_mode = true
        b.button_group = group
    if parent != null:
        parent.add_child(b)
    buttons[id] = b
    return b

func _scroll(child: Control, nm: String) -> ScrollContainer:
    var sc := ScrollContainer.new()
    sc.name = nm
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sc.add_child(child)
    return sc

func _detach(n: Node) -> void:
    if n != null and n.get_parent() != null:
        n.get_parent().remove_child(n)

func _clear(c: Node) -> void:
    for ch in c.get_children():
        c.remove_child(ch)
        ch.queue_free()

## Layer explanations: one row per diagnostic layer, grouped SCORED / GEOMETRY ONLY / REPORTS.
func _build_layers() -> void:
    for t in TOGGLES:
        _detach(buttons["t_" + t[0]])
    _clear(layers_box)
    var fpx := _font_px()
    layers_box.add_child(_head_label("SCORED ZONES are what the game judges. CANDIDATES are only geometry: dashed outlines of where a manoeuvre could fit. They are never scored or validated.", Color("#d8dde6")))
    for gi in LAYER_GROUPS.size():
        var grp: Array = LAYER_GROUPS[gi]
        layers_box.add_child(_head_label(str(grp[0]), grp[1]))
        for t in TOGGLES:
            if int(t[2]) != gi:
                continue
            var row := HBoxContainer.new()
            row.add_theme_constant_override("separation", 10)
            var b: Button = buttons["t_" + t[0]]
            b.custom_minimum_size = Vector2(fpx * 10.5, fpx * (2.3 if portrait else 1.8))
            b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
            b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
            row.add_child(b)
            var d := Label.new()
            d.text = str(t[3])
            d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            d.add_theme_color_override("font_color", Color("#c9ced8"))
            row.add_child(d)
            layers_box.add_child(row)

## Landscape: controls + details left; tabbed LAYERS / LEGEND / CHECKS panel right. Portrait (phone):
## track + event + direction on top, a tabbed bottom sheet (LAYERS / LEGEND / CHECKS / SETUP / INFO).
func _layout_ui() -> void:
    if controls == null or not is_inside_tree():
        return
    var vp := get_viewport().get_visible_rect().size
    portrait = vp.y > vp.x
    var fpx := _font_px()
    var th := Theme.new()
    th.default_font_size = fpx
    _pressed_style(th)
    controls.theme = th
    side.theme = th
    var bh := fpx * (2.3 if portrait else 1.8)
    for id in buttons:
        var b: Button = buttons[id]
        if not id.begins_with("t_"):
            b.custom_minimum_size = Vector2(0, bh)
            b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if buttons.has("menu"):
        _detach(buttons["menu"])
    var widgets: Array = [title, title_row, track_row, car_row, summary, info, profile_note, legend_box, report_box, layers_box, setup_box]
    for id in groups:
        widgets.append(groups[id].head)
        widgets.append(groups[id].grid)
    for w in widgets:
        _detach(w)
    _clear(controls)
    _clear(side)
    for id in groups:
        var cols := 3
        if id == "dir":
            cols = 2
        if id == "view":
            cols = 3
        groups[id].grid.columns = cols
        groups[id].head.visible = not (portrait and (id == "event" or id == "dir"))
    _build_layers()
    var box := VBoxContainer.new()
    box.name = "Box"
    controls.add_child(box)
    if portrait:
        controls.position = Vector2.ZERO
        controls.custom_minimum_size = Vector2(vp.x, 0)
        controls.size = Vector2(vp.x, 0)
        title.text = "EVENT INTELLIGENCE LAB · read-only"
        title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        title_row.add_child(title)
        if buttons.has("menu"):
            var mbtn: Button = buttons["menu"]
            mbtn.size_flags_horizontal = Control.SIZE_SHRINK_END
            mbtn.custom_minimum_size = Vector2(fpx * 6.0, bh)
            title_row.add_child(mbtn)
        box.add_child(title_row)
        box.add_child(track_row)
        box.add_child(groups.event.grid)
        box.add_child(groups.dir.grid)
        box.add_child(summary)
        summary.visible = true
        var h := vp.y * 0.46
        side.position = Vector2(0, vp.y - h)
        side.custom_minimum_size = Vector2(vp.x, h)
        side.size = Vector2(vp.x, h)
        var tabs := TabContainer.new()
        tabs.name = "Tabs"
        side.add_child(tabs)
        tabs.add_child(_scroll(layers_box, "LAYERS"))
        tabs.add_child(_scroll(legend_box, "LEGEND"))
        tabs.add_child(_scroll(report_box, "CHECKS"))
        setup_box.add_child(car_row)
        for id in ["profile", "view"]:
            setup_box.add_child(groups[id].head)
            setup_box.add_child(groups[id].grid)
            if id == "profile":
                setup_box.add_child(profile_note)
        tabs.add_child(_scroll(setup_box, "SETUP"))
        tabs.add_child(_scroll(info, "INFO"))
        tabs.current_tab = clampi(sheet_tab, 0, 4)
        tabs.tab_changed.connect(func(i): sheet_tab = i)
    else:
        var w := clampf(vp.x * 0.27, 320.0, 560.0)
        controls.position = Vector2(4, 4)
        controls.custom_minimum_size = Vector2(w, 0)
        controls.size = Vector2(w, vp.y - 8)
        title.text = "EVENT INTELLIGENCE LAB · read-only · NTI %s" % INTEL.VERSION
        box.add_child(title)
        box.add_child(track_row)
        box.add_child(car_row)
        for id in ["event", "dir", "profile"]:
            box.add_child(groups[id].head)
            box.add_child(groups[id].grid)
        box.add_child(profile_note)
        box.add_child(groups.view.head)
        box.add_child(groups.view.grid)
        if buttons.has("menu"):
            groups.view.grid.add_child(buttons["menu"])
        summary.visible = false
        var sc := _scroll(info, "Details")
        sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
        box.add_child(sc)
        side.position = Vector2(vp.x - w - 4, 4)
        side.custom_minimum_size = Vector2(w, vp.y - 8)
        side.size = Vector2(w, vp.y - 8)
        var tabs := TabContainer.new()
        tabs.name = "Tabs"
        side.add_child(tabs)
        tabs.add_child(_scroll(layers_box, "LAYERS"))
        tabs.add_child(_scroll(legend_box, "LEGEND"))
        tabs.add_child(_scroll(report_box, "CHECKS"))
        tabs.current_tab = clampi(sheet_tab, 0, 2)
        tabs.tab_changed.connect(func(i): sheet_tab = i)
    _build_legend()
    if not analysis.is_empty():
        _refresh_panels()
    _refit_soon.call_deferred()

func _legend_row(parent: Control, colours: Array, text: String, dashed := false) -> void:
    var row := HBoxContainer.new()
    var fpx := _font_px()
    var sw := HBoxContainer.new()
    sw.custom_minimum_size = Vector2(fpx * 1.8, fpx)
    sw.add_theme_constant_override("separation", 2 if dashed else 0)
    for c in colours:
        for piece in (3 if dashed else 1):
            var r := ColorRect.new()
            r.color = c
            r.custom_minimum_size = Vector2(fpx * (0.45 if dashed else 1.8 / float(colours.size())), fpx * 0.8)
            sw.add_child(r)
    row.add_child(sw)
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var l := Label.new()
    l.text = text
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(l)
    parent.add_child(row)

func _legend_head(parent: Control, text: String) -> void:
    var l := Label.new()
    l.text = text
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_color_override("font_color", Color("#ffe14d"))
    parent.add_child(l)

func _build_legend() -> void:
    for c in legend_box.get_children():
        legend_box.remove_child(c)
        c.queue_free()
    _legend_head(legend_box, "LEGEND · lateral bands (geometry only · not scored)")
    var g1 := _legend_grid()
    var names := ["Z1 left edge", "Z2 left", "Z3 centre", "Z4 right", "Z5 right edge"]
    for j in 5:
        _legend_row(g1, [ZOVERLAY.ZONE_COLOURS[j]], names[j])
    _legend_row(g1, [Color(0.08, 0.08, 0.08)], "▲ chevron = travel")
    _legend_head(legend_box, "Boundaries")
    var g2 := _legend_grid()
    _legend_row(g2, [ZOVERLAY.BOUNDARY_COLOURS[GEOM.B_HARD]], "legal edge · hard")
    _legend_row(g2, [ZOVERLAY.BOUNDARY_COLOURS[GEOM.B_SOFT]], "legal edge · soft", true)
    _legend_row(g2, [ZOVERLAY.BOUNDARY_COLOURS[GEOM.B_VIRTUAL]], "legal edge · virtual", true)
    _legend_row(g2, [ZOVERLAY.HARD_FACE_COLOUR], "hard face (wall)")
    _legend_row(g2, [EOVERLAY.KERB_COLOUR], "kerb strip (circuit)", true)
    _legend_row(g2, [ZOVERLAY.CROSSING_COLOUR], "crossing strand")
    _legend_head(legend_box, "SCORED ZONES · judged by the game (event_layout.gd) · %s" % str(LAYOUT.MODES.get(mode, mode)))
    var g3 := _legend_grid()
    for k in ["OUTSIDE", "CLIP", "INIT", "FLICK"]:
        _legend_row(g3, [EOVERLAY.kind_colour(k)], "%s (= paint)" % k)
    _legend_head(legend_box, "CANDIDATES · dashed · geometry only · NOT scored · NOT validated")
    var g4 := _legend_grid()
    _legend_row(g4, [EOVERLAY.kind_colour("INIT").lightened(0.25)], "INIT / FLICK", true)
    _legend_row(g4, [EOVERLAY.kind_colour("OUTSIDE").lightened(0.25)], "OUTSIDE", true)
    _legend_row(g4, [EOVERLAY.kind_colour("CLIP").lightened(0.25)], "CLIP", true)
    _legend_row(g4, [EOVERLAY.kind_colour("EXIT").lightened(0.25)], "EXIT", true)
    _legend_head(legend_box, "Validator · footprint · trajectory")
    var g5 := _legend_grid()
    _legend_row(g5, [EOVERLAY.SEVERITY_COLOURS.FAIL], "FAIL pin (left)")
    _legend_row(g5, [EOVERLAY.SEVERITY_COLOURS.WARN], "WARN pin (right)")
    _legend_row(g5, [EOVERLAY.SEVERITY_COLOURS.INFO], "INFO pin (small)")
    _legend_row(g5, [EOVERLAY.FOOTPRINT_COLOUR], "static body · no pose")
    _legend_row(g5, [Color(0.3, 0.3, 0.3)], "trajectory: NOT AVAILABLE")

func _legend_grid() -> GridContainer:
    var gr := GridContainer.new()
    gr.columns = 2
    gr.add_theme_constant_override("h_separation", 10)
    legend_box.add_child(gr)
    return gr

func _refresh_panels() -> void:
    for m in INTEL.MODES:
        if buttons.has("m_" + m):
            (buttons["m_" + m] as Button).set_pressed_no_signal(m == mode)
    for d in [1, -1]:
        (buttons["d_%d" % d] as Button).set_pressed_no_signal(d == direction)
    for p in PROFILES.ORDER:
        (buttons["p_" + p] as Button).set_pressed_no_signal(p == profile)
    var i := TRACKS.find(entry(key))
    if picker != null and i >= 0:
        picker.select(i)
    if car_picker != null:
        car_picker.select(CARS.ORDER.find(car))
    _refresh_info()
    _refresh_report()

func _refresh_info() -> void:
    if analysis.is_empty():
        return
    var g = geometry
    var v: Dictionary = analysis.validation
    var counts := {"OUTSIDE": 0, "CLIP": 0, "INIT": 0, "FLICK": 0}
    for z in analysis.layout.zones:
        counts[str(z.kind)] = int(counts.get(str(z.kind), 0)) + 1
    var prod := "PRODUCTION EVENT · saved mode %s" % str(LAYOUT.MODES.get(analysis.production_mode, analysis.production_mode)).to_upper() \
        if bool(analysis.production_event) else "NO PRODUCTION EVENT on this track"
    var view := "this exact view runs in the game" if not bool(analysis.lab_what_if) else "LAB what-if (same generator, real track node)"
    var judge := "Practice: no scored zones, no mandatory scoring · candidates = optional geometric guidance"
    if mode in VALIDATOR.JUDGE:
        var r: Dictionary = VALIDATOR.JUDGE[mode]
        judge = "Judge: drift angle %d–%d° against the turn · fill %d %% · reach %.1f m · claim +%d · wall kiss +%d (player only)" % [
            int(r.min_angle_deg), int(VALIDATOR.JUDGE_MAX_ANGLE_DEG), roundi(float(r.fill) * 100.0), float(r.reach_m), VALIDATOR.JUDGE_CLAIM_BONUS, VALIDATOR.JUDGE_WALL_KISS_BONUS]
    var pr: Dictionary = v.profiles.get(profile, {})
    var body: Dictionary = VALIDATOR.body(car)
    if summary != null:
        summary.text = "%s · %s · %d SCORED zones · %d geometric candidates (not scored)\nCHECKS: structural %s (%d FAIL · %d WARN) · profile %s vs bands %s" % [
            str(LAYOUT.MODES[mode]).to_upper(), "AUTHORED" if direction > 0 else "REVERSED",
            (analysis.layout.zones as Array).size(), (analysis.candidates as Array).size(), v.structural, int(v.counts.FAIL), int(v.counts.WARN),
            profile, str(pr.get("structural", "N/A"))]
    if profile_note != null:
        profile_note.text = PROFILES.describe(profile)
    _say("%s\n%s · %s DIRECTION\n%s · %s\n%.0f m · %s · road %s · layout v%d · %s\nSCORED zones %d: OUTSIDE %d · CLIP %d · INIT %d · FLICK %d · geometric candidates %d (not scored)\n%s\nVALIDATOR: STRUCTURAL %s (%d FAIL · %d WARN · %d INFO) · DYNAMIC %s\nCar %s %.2f×%.2f m · %s\nProfile envelope vs scored bands: %s (%s)\nTrajectory candidate / validated: NOT AVAILABLE (Phase D)\nSpeed / angle readouts: NOT AVAILABLE (Phase C calibration)" % [
        g.title, str(LAYOUT.MODES[mode]).to_upper(), "AUTHORED" if direction > 0 else "REVERSED (rebuilt, regenerated)",
        prod, view, g.length, "closed loop" if g.closed else "open route", str(g.road_style).to_upper(), int(analysis.layout.get("version", 0)),
        str(analysis.layout_hash).substr(0, 12), (analysis.layout.zones as Array).size(), counts.OUTSIDE, counts.CLIP, counts.INIT, counts.FLICK,
        (analysis.candidates as Array).size(), judge, v.structural, int(v.counts.FAIL), int(v.counts.WARN), int(v.counts.INFO), v.dynamic,
        str(CARS.info(car).get("short", car)), float(body.width_m), float(body.length_m), PROFILES.describe(profile),
        str(pr.get("structural", "N/A")), PROFILES.STATUS])

func _refresh_report() -> void:
    for c in report_box.get_children():
        c.queue_free()
    if analysis.is_empty():
        return
    var v: Dictionary = analysis.validation
    _legend_head(report_box, "EVENT VALIDATOR · structural %s · dynamic %s" % [v.structural, v.dynamic])
    var note := Label.new()
    note.text = "Reports only: never edits the track, the layout or scoring. Stations in metres along this direction."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    report_box.add_child(note)
    var shown := 0
    var kiss := 0
    for it in v.issues:
        if str(it.code) == "WALL_KISS":
            kiss += 1
    if kiss > 0:
        var kl := Label.new()
        kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        kl.text = "INFO WALL_KISS × %d OUTSIDE zones: the legacy PLAYER judge awards +%d for a light wall touch there. Never part of an AI acceptance." % [kiss, VALIDATOR.JUDGE_WALL_KISS_BONUS]
        kl.add_theme_color_override("font_color", EOVERLAY.SEVERITY_COLOURS.INFO.lightened(0.35))
        report_box.add_child(kl)
    for it in v.issues:
        if shown >= 60:
            break
        if str(it.code) == "WALL_KISS":
            continue
        shown += 1
        var b := Button.new()
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        b.text = "%s %s · %.1f m %s\n%s%s" % [it.severity, it.code, float(it.s_m), ("· " + str(it.zone_id)) if str(it.zone_id) != "" else "",
            it.reason, ("\n→ " + str(it.suggestion)) if str(it.suggestion) != "" else ""]
        b.add_theme_color_override("font_color", EOVERLAY.SEVERITY_COLOURS[str(it.severity)].lightened(0.35))
        var s := float(it.s_m)
        b.pressed.connect(func(): focus_s(s))
        report_box.add_child(b)
    var pr: Dictionary = v.profiles.get(profile, {})
    if not pr.is_empty():
        var l := Label.new()
        l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        var rows: Array[String] = []
        for c in (pr.conflicts as Array).slice(0, 6):
            rows.append("%s @ %.1f m (%s) needs %.2f–%.2f m edge clearance" % [c.zone_id, float(c.s_m), c.band, float(c.required_clearance_m[0]), float(c.required_clearance_m[1])])
        l.text = "PROFILE %s (%s) vs judged bands: %s\n%s\n%s" % [profile, PROFILES.STATUS, pr.structural, str(pr.get("meaning", "")), "\n".join(rows)]
        report_box.add_child(l)

func _say(t: String) -> void:
    if info != null:
        info.text = t

## Over a panel: a touch that starts there never pans the map.
func nav_blocked(pos: Vector2) -> bool:
    if ui_layer == null or not ui_layer.visible:
        return false
    for p in [controls, side]:
        if p != null and p.visible and (p as Control).get_global_rect().has_point(pos):
            return true
    return false

func nav_changed() -> void:
    _framed = false
    _sync_labels()

func _unhandled_input(event: InputEvent) -> void:
    if touch.handle(event, self):
        return
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_M: set_mode(INTEL.MODES[(INTEL.MODES.find(mode) + 1) % INTEL.MODES.size()])
            KEY_D: set_direction(-direction)
            KEY_B: set_toggle("bands", not toggles.bands)
            KEY_E: set_toggle("edges", not toggles.edges)
            KEY_K: set_toggle("kerbs", not toggles.kerbs)
            KEY_C: set_toggle("candidates", not toggles.candidates)
            KEY_J: set_toggle("judged", not toggles.judged)
            KEY_P: set_toggle("paint", not toggles.paint)
            KEY_V: set_toggle("markers", not toggles.markers)
            KEY_O: set_toggle("footprint", not toggles.footprint)
            KEY_L: set_toggle("labels", not toggles.labels)
            KEY_G: set_toggle("legend", not toggles.legend)
            KEY_F: fit()
            KEY_N: load_track(TRACKS[(TRACKS.find(entry(key)) + 1) % TRACKS.size()][0])
    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP:
            camera.size *= 0.85
            _framed = false
            _sync_labels()
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            camera.size /= 0.85
            _framed = false
            _sync_labels()
        elif event.button_index == MOUSE_BUTTON_LEFT:
            _drag = event.pressed
    elif event is InputEventMouseMotion and _drag:
        _framed = false
        var per_px: float = camera.size / maxf(get_viewport().get_visible_rect().size.y, 1.0)
        camera.position -= Vector3(event.relative.x, 0, event.relative.y) * per_px
