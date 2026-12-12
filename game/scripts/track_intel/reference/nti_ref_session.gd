extends Node
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · in-race LAB session (child of scenes/labs/nti_ref_race.tscn).
##
## Adds, on top of the unchanged production race, everything the reference pack shows and records:
##  * 3D guide overlay: the official reference line coloured by the map's accel / decel legend,
##    deceleration (red) and adjustment (orange) tints, Outer Zones, Inner Zones, Touch & Go targets,
##    start / scoring start / finish lines, zone labels, the Phase A five-zone bands, and a marker on
##    the BODY / WHEEL point the next zone is judged with (never the car centre).
##    Unshaded meshes, no collision: the road, the car and every score are untouched.
##  * HUD: track / mode, next target and its error, live experimental NITRO PRO SCORE
##    (LINE 60 / ANGLE 20 / STYLE 20), recorder state, toggles LINE / ZONES / BANDS / DEBUG.
##  * OWNER TRAINING RECORDER (opt-in, nti_training_recorder.gd).
##  * Results panel over the production results: reference score breakdown, run id, owner
##    classification GOOD / RETRY / DIFFICULT + note, EXPORT RUN (ZIP, Android storage chooser).
## Settings come from the reference LAB menu through ProjectSettings nitro/ref_lab/*.

const RECORDER = preload("res://scripts/track_intel/reference/nti_training_recorder.gd")
const SCORE = preload("res://scripts/track_intel/reference/nti_reference_score.gd")
const RUNS = preload("res://scripts/track_intel/reference/nti_run_store.gd")
const ZOVERLAY = preload("res://scripts/track_intel/nti_zone_overlay.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")

const LINE_COLOURS := {"GREEN": Color("#2bd46b"), "ORANGE": Color("#ff9d2e"), "RED": Color("#ff3b3b"), "UNKNOWN": Color("#a9b0bd")}
const OZ_COLOUR := Color("#18e0ff")
const IZ_COLOUR := Color("#ff4fd8")
const TG_COLOUR := Color("#ffe14d")
const ANCHOR_COLOUR := Color("#ffffff")
const LIFT_LINE := 0.15
const LIFT_ZONE := 0.14
const LIFT_TINT := 0.135
const LINE_WIDTH := 0.4

var race: Node = null
var track = null
var layout = null
var recorder = null
var settings := {}
var overlay: Node3D
var parts := {}
var bands: Node3D = null
var anchor_marker: MeshInstance3D
var hud_layer: CanvasLayer
var hud_panel: PanelContainer
var hud_label: Label
var toggle_box: HBoxContainer
var results_layer: CanvasLayer = null
var results_panel: PanelContainer = null
var built := false
var live_score := {}
var _score_clock := 0.0
var _hud_clock := 0.0
var export_status := ""
var _results_saved: Dictionary = {}

static func setting(key: String, default_value: Variant) -> Variant:
    return ProjectSettings.get_setting("nitro/ref_lab/" + key, default_value)

func _ready() -> void:
    settings = {"mode": str(setting("mode", "event")), "recorder": bool(setting("recorder", true)),
        "line": bool(setting("show_line", true)), "zones": bool(setting("show_zones", true)),
        "bands": bool(setting("show_bands", false)), "debug": bool(setting("show_debug", false)),
        "score": bool(setting("show_score", true))}

func _process(delta: float) -> void:
    if race == null:
        race = get_parent()
    if not built:
        if race != null and race.venue_ready and race.track != null and race.track.get("layout") != null:
            _build()
        return
    _score_clock += delta
    _hud_clock += delta
    if _score_clock >= 0.5:
        _score_clock = 0.0
        live_score = SCORE.compute(recorder.judge)
    if _hud_clock >= 0.1:
        _hud_clock = 0.0
        _update_hud()
    _update_anchor()
    if race.results_open and results_layer == null:
        _show_results()
    elif not race.results_open and results_layer != null:
        results_layer.queue_free()
        results_layer = null
        results_panel = null

func _build() -> void:
    built = true
    track = race.track
    layout = track.layout
    track.follow = race.model     # ordered route sampling follows the car (shared asphalt)
    recorder = RECORDER.new()
    recorder.name = "Owner training recorder"
    add_child(recorder)
    recorder.setup(race, settings["recorder"], settings["mode"])
    recorder.on_run_saved = func(saved: Dictionary): _results_saved = saved
    overlay = Node3D.new()
    overlay.name = "Reference guide overlay"
    race.add_child(overlay)
    _build_overlay()
    _build_hud()
    _apply_toggles()
    # touches on the LAB HUD must never press the touch pedals underneath
    if race.touch != null:
        var prev: Callable = race.touch.panel_hit
        race.touch.panel_hit = func(p: Vector2) -> bool:
            return _hud_hit(p) or (prev.is_valid() and bool(prev.call(p)))

# ------------------------------------------------------------------ overlay

func _y(p: Vector2, lift: float) -> Vector3:
    return Vector3(p.x, lift, p.y)

func _material(alpha := 1.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.vertex_color_use_as_albedo = true
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    if alpha < 1.0:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.no_depth_test = false
    m.disable_receive_shadows = true
    return m

func _part(label: String, st: SurfaceTool, alpha := 1.0) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.name = label
    var mesh := st.commit()
    mi.mesh = mesh
    mi.material_override = _material(alpha)
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if not parts.has(label):
        var holder := Node3D.new()
        holder.name = label
        overlay.add_child(holder)
        parts[label] = holder
    (parts[label] as Node3D).add_child(mi)
    return mi

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
    for v in [a, b, c, a, c, d]:
        st.set_color(col)
        st.add_vertex(v)

func _ribbon(st: SurfaceTool, pts: PackedVector2Array, cols: Array, width: float, lift: float) -> void:
    for i in range(pts.size() - 1):
        var a: Vector2 = pts[i]
        var b: Vector2 = pts[i + 1]
        var t := (b - a).normalized()
        if t == Vector2.ZERO:
            continue
        var n := Vector2(-t.y, t.x) * width * 0.5
        _quad(st, _y(a - n, lift), _y(b - n, lift), _y(b + n, lift), _y(a + n, lift), cols[i])

func _world(s: float, d: float) -> Vector2:
    return layout.point_at(s, d)

func _disc(st: SurfaceTool, c: Vector2, r: float, lift: float, col: Color, ring := false) -> void:
    var seg := 28
    for i in seg:
        var a0 := TAU * float(i) / seg
        var a1 := TAU * float(i + 1) / seg
        var p0 := c + Vector2(cos(a0), sin(a0)) * r
        var p1 := c + Vector2(cos(a1), sin(a1)) * r
        if ring:
            var q0 := c + Vector2(cos(a0), sin(a0)) * r * 0.78
            var q1 := c + Vector2(cos(a1), sin(a1)) * r * 0.78
            _quad(st, _y(q0, lift), _y(p0, lift), _y(p1, lift), _y(q1, lift), col)
        else:
            for v in [_y(c, lift), _y(p0, lift), _y(p1, lift)]:
                st.set_color(col)
                st.add_vertex(v)

func _label(holder: Node3D, text: String, at: Vector2, col: Color, size := 1.0) -> void:
    var l := Label3D.new()
    l.text = text
    l.modulate = col
    l.outline_modulate = Color(0, 0, 0, 0.9)
    l.outline_size = 12
    l.font_size = 64
    l.pixel_size = 0.03 * size
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.no_depth_test = true
    l.position = Vector3(at.x, 2.2, at.y)
    holder.add_child(l)

func _build_overlay() -> void:
    # reference line, coloured by the official accel / decel legend
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var cols: Array = []
    for k in range(layout.ref_world.size()):
        cols.append(LINE_COLOURS.get(layout.colour_at(layout.ref_s[k]), LINE_COLOURS["UNKNOWN"]))
    _ribbon(st, layout.ref_world, cols, LINE_WIDTH, LIFT_LINE)
    _part("line", st)
    # deceleration (RED) and adjustment (ORANGE) zones as faint full-width road tints
    var tint := SurfaceTool.new()
    tint.begin(Mesh.PRIMITIVE_TRIANGLES)
    for r in layout.colour_runs:
        var c: String = r["colour"]
        if c != "RED" and c != "ORANGE":
            continue
        var col: Color = LINE_COLOURS[c]
        col.a = 0.22
        var s := float(r["from_s"])
        while s < float(r["to_s"]) - 0.01:
            var s2 := minf(s + 2.0, float(r["to_s"]))
            var h1: float = layout.half_width_at(s)
            var h2: float = layout.half_width_at(s2)
            _quad(tint, _y(_world(s, -h1), LIFT_TINT), _y(_world(s2, -h2), LIFT_TINT), _y(_world(s2, h2), LIFT_TINT), _y(_world(s, h1), LIFT_TINT), col)
            s = s2
    _part("speed", tint, 0.5)
    # zones
    var zs := SurfaceTool.new()
    zs.begin(Mesh.PRIMITIVE_TRIANGLES)
    var labels := Node3D.new()
    labels.name = "zone labels"
    for z in layout.zones:
        var kind: String = z["kind"]
        if kind == "OZ":
            var col := OZ_COLOUR
            col.a = 0.55
            var side: float = float(z["side"])
            var s := float(z["s0"])
            while s < float(z["s1"]) - 0.01:
                var s2 := minf(s + 1.0, float(z["s1"]))
                var h1: float = layout.half_width_at(s)
                var h2: float = layout.half_width_at(s2)
                var in1: float = side * maxf(0.0, h1 - 2.0)
                var in2: float = side * maxf(0.0, h2 - 2.0)
                _quad(zs, _y(_world(s, in1), LIFT_ZONE), _y(_world(s2, in2), LIFT_ZONE), _y(_world(s2, side * h2), LIFT_ZONE), _y(_world(s, side * h1), LIFT_ZONE), col)
                s = s2
            _label(labels, "%s  #%d" % [z["id"], int(z["order"])], _world(float(z["s"]), side * maxf(0.0, layout.half_width_at(float(z["s"])) - 1.0)), OZ_COLOUR)
        else:
            var col2 := IZ_COLOUR if kind == "IZ" else TG_COLOUR
            var w: Vector2 = z["world"]
            var r: float = maxf(0.6, float(z["radius"]))
            var fill := col2
            fill.a = 0.35
            _disc(zs, w, r, LIFT_ZONE, fill)
            _disc(zs, w, r, LIFT_ZONE + 0.005, col2, true)
            if kind == "TG":
                # visual post only (no collider): the physical scene is unchanged
                var post := MeshInstance3D.new()
                var cyl := CylinderMesh.new()
                cyl.top_radius = 0.12
                cyl.bottom_radius = 0.12
                cyl.height = 1.2
                post.mesh = cyl
                var pm := _material()
                pm.vertex_color_use_as_albedo = false
                pm.albedo_color = TG_COLOUR
                post.material_override = pm
                post.position = Vector3(w.x, 0.6, w.y)
                post.name = "TG post %s" % z["id"]
                labels.add_child(post)
            _label(labels, "%s  #%d" % [z["id"], int(z["order"])], w, col2)
    _part("zones", zs, 0.6)
    (parts["zones"] as Node3D).add_child(labels)
    # start / scoring start / finish
    var ms := SurfaceTool.new()
    ms.begin(Mesh.PRIMITIVE_TRIANGLES)
    var marks := Node3D.new()
    marks.name = "mark labels"
    for m in [[layout.start_s, "START", Color("#ffffff")], [layout.scoring_s, "SCORING START", TG_COLOUR], [layout.finish_s, "FINISH", Color("#ffffff")]]:
        var s: float = m[0]
        var hw: float = layout.half_width_at(s)
        var cells := 8
        for i in cells:
            var d0 := -hw + 2.0 * hw * float(i) / cells
            var d1 := -hw + 2.0 * hw * float(i + 1) / cells
            var c: Color = m[2] if i % 2 == 0 else Color(0.05, 0.05, 0.05)
            _quad(ms, _y(_world(s - 0.4, d0), LIFT_ZONE), _y(_world(s + 0.4, d0), LIFT_ZONE), _y(_world(s + 0.4, d1), LIFT_ZONE), _y(_world(s - 0.4, d1), LIFT_ZONE), c)
        _label(marks, str(m[1]), _world(s, 0.0), m[2], 1.2)
    _part("marks", ms)
    (parts["marks"] as Node3D).add_child(marks)
    # Phase A five-zone bands (existing NTI overlay, unchanged)
    if recorder.geometry != null:
        bands = ZOVERLAY.new()
        bands.name = "Phase A five-zone bands"
        overlay.add_child(bands)
        bands.setup(recorder.geometry, {"band_alpha": 0.35, "labels": false})
    # body / wheel target marker of the next zone
    anchor_marker = MeshInstance3D.new()
    var sph := SphereMesh.new()
    sph.radius = 0.22
    sph.height = 0.44
    anchor_marker.mesh = sph
    var am := _material()
    am.vertex_color_use_as_albedo = false
    am.albedo_color = ANCHOR_COLOUR
    am.no_depth_test = true
    anchor_marker.material_override = am
    anchor_marker.name = "judged body point"
    overlay.add_child(anchor_marker)

func _update_anchor() -> void:
    if anchor_marker == null:
        return
    var z := _next_zone()
    if z.is_empty():
        anchor_marker.visible = false
        return
    anchor_marker.visible = settings["zones"]
    var p: Vector2 = recorder.judge.body_point(race.model.position, race.model.heading, str(z["anchor_point"]))
    anchor_marker.position = Vector3(p.x, 0.75, p.y)
    (anchor_marker.material_override as StandardMaterial3D).albedo_color = OZ_COLOUR if z["kind"] == "OZ" else (IZ_COLOUR if z["kind"] == "IZ" else TG_COLOUR)

func _next_zone() -> Dictionary:
    var j = recorder.judge
    for i in range(j.zone_state.size()):
        if not j.zone_state[i]["done"]:
            return layout.zones[i]
    return {}

func set_toggle(key: String, on: bool) -> void:
    settings[key] = on
    ProjectSettings.set_setting("nitro/ref_lab/show_" + key, on)
    _apply_toggles()

func _apply_toggles() -> void:
    for k in ["line", "speed"]:
        if parts.has(k):
            parts[k].visible = settings["line"]
    for k in ["zones", "marks"]:
        if parts.has(k):
            parts[k].visible = settings["zones"]
    if bands != null:
        bands.visible = settings["bands"]
    if toggle_box != null:
        for b in toggle_box.get_children():
            if b is Button and b.has_meta("key"):
                (b as Button).button_pressed = bool(settings.get(str(b.get_meta("key")), false))

# ------------------------------------------------------------------ HUD

func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    hud_layer.layer = 21
    hud_layer.name = "Reference LAB HUD"
    add_child(hud_layer)
    hud_panel = PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.03, 0.04, 0.06, 0.72)
    sb.set_content_margin_all(8)
    sb.corner_radius_bottom_left = 8
    sb.corner_radius_bottom_right = 8
    hud_panel.add_theme_stylebox_override("panel", sb)
    hud_layer.add_child(hud_panel)
    var box := VBoxContainer.new()
    hud_panel.add_child(box)
    toggle_box = HBoxContainer.new()
    toggle_box.add_theme_constant_override("separation", 6)
    box.add_child(toggle_box)
    for k in [["line", "LINE"], ["zones", "ZONES"], ["bands", "BANDS"], ["debug", "DEBUG"], ["score", "SCORE"]]:
        var b := Button.new()
        b.text = k[1]
        b.toggle_mode = true
        b.focus_mode = Control.FOCUS_NONE
        b.set_meta("key", k[0])
        var key: String = k[0]
        b.toggled.connect(func(on: bool): set_toggle(key, on))
        toggle_box.add_child(b)
    hud_label = Label.new()
    hud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hud_label.add_theme_color_override("font_color", Color("#eef2f8"))
    box.add_child(hud_label)
    get_viewport().size_changed.connect(_layout_hud)
    _layout_hud()

func _layout_hud() -> void:
    if hud_panel == null:
        return
    var vp := get_viewport().get_visible_rect().size
    var portrait := vp.y > vp.x
    var fpx := clampi(int(vp.x / 40.0), 12, 30) if portrait else clampi(int(vp.y / 46.0), 12, 22)
    var th := Theme.new()
    th.default_font_size = fpx
    hud_panel.theme = th
    var w := vp.x * (0.62 if portrait else 0.34)
    hud_panel.custom_minimum_size = Vector2(w, 0)
    hud_panel.size = Vector2(w, 0)
    # below the production HUD strip, right side
    hud_panel.position = Vector2(vp.x - w - 6.0, vp.y * (0.13 if portrait else 0.16))

func _hud_hit(p: Vector2) -> bool:
    if hud_panel != null and hud_panel.visible and hud_panel.get_global_rect().has_point(p):
        return true
    return results_panel != null and results_panel.get_global_rect().has_point(p)

func _update_hud() -> void:
    var j = recorder.judge
    var lines: PackedStringArray = []
    lines.append("%s %s · %s" % [layout.ref_id, track.display_name.to_upper(), "REFERENCE EVENT" if settings["mode"] == "event" else "PRACTICE (not scored)"])
    var z := _next_zone()
    var gate := "before scoring start" if not j.scoring_started else ("FINISHED" if j.finished else "scoring")
    if not z.is_empty():
        var tgt: Dictionary = j.target_info(race.model.position, race.model.heading)
        lines.append("NEXT %s (%s, %s) · %s · err %.1f m · %s" % [z["id"], _kind_name(z["kind"]), str(z["anchor_point"]).replace("_", " "),
            gate, float(tgt["error_m"]), layout.colour_at(j.s)])
    else:
        lines.append("all zones visited · %s · %s" % [gate, layout.colour_at(j.s)])
    if settings["score"] and settings["mode"] == "event" and not live_score.is_empty():
        lines.append("PRO %.1f  LINE %.1f/60  ANGLE %.1f/20  STYLE %.1f/20  (%s, experimental)" % [float(live_score["total_before_status"]),
            float(live_score["line"]["points"]), float(live_score["angle"]["points"]), float(live_score["style"]["points"]), live_score["version"]])
        lines.append("CLASSIC %d (production scorer, unchanged)" % int(race.lap_score))
    if recorder.enabled:
        lines.append("REC ● %s · %d ticks · %s" % [recorder.run_id, recorder._run_tick, "live" if recorder._armed else "idle"])
    else:
        lines.append("REC off" + (" · " + recorder.status_text if recorder.status_text != "" else ""))
    if settings["debug"]:
        lines.append("s %.1f m · d %+.2f m · hw %.1f · scoring %.0f..%.0f m · angle %.0f° · contacts %d (hard %d)" % [j.s, j.d,
            layout.half_width_at(j.s), layout.scoring_s, layout.finish_s, race.model.drift_angle, j.contacts, j.hard_contacts])
        var c: Dictionary = track.sequence_counters() if track.has_method("sequence_counters") else {}
        if not c.is_empty():
            lines.append("ordered sampling: %s" % JSON.stringify(c))
        lines.append("track DNA %s · walls %d built / %d skipped on shared asphalt" % [track.dna_report.get("dna", ""), int(track.get("walls_built")), int(track.get("walls_skipped"))])
    hud_label.text = "\n".join(lines)

static func _kind_name(k: String) -> String:
    return {"OZ": "Outer Zone", "IZ": "Inner Zone", "TG": "Touch & Go"}.get(k, k)

# ------------------------------------------------------------------ results

func _show_results() -> void:
    results_layer = CanvasLayer.new()
    results_layer.layer = 26
    results_layer.name = "Reference result"
    add_child(results_layer)
    results_panel = PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.05, 0.06, 0.09, 0.94)
    sb.set_content_margin_all(12)
    results_panel.add_theme_stylebox_override("panel", sb)
    results_layer.add_child(results_panel)
    var vp := get_viewport().get_visible_rect().size
    var portrait := vp.y > vp.x
    var fpx := clampi(int(vp.x / 34.0), 12, 34) if portrait else clampi(int(vp.y / 40.0), 12, 24)
    var th := Theme.new()
    th.default_font_size = fpx
    results_panel.theme = th
    var w := vp.x if portrait else vp.x * 0.42
    results_panel.position = Vector2(0, 0)
    results_panel.custom_minimum_size = Vector2(w, 0)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 6)
    results_panel.add_child(box)
    var body := Label.new()
    body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var rep: Dictionary = recorder.reference_report()
    var t: PackedStringArray = []
    t.append("REFERENCE RESULT · %s %s · %s" % [layout.ref_id, track.display_name, CARS.info(CARS.selected()).get("name", CARS.selected())])
    if settings["mode"] == "event":
        t.append("NITRO PRO SCORE %.1f / 100 (%s) · status %s" % [float(rep["total"]), rep["version"], rep["status"]])
        t.append("LINE %.1f/60 · ANGLE %.1f/20 · STYLE %.1f/20 (init %.1f, fluidity %.1f, commitment %.1f) · penalties %.0f" % [
            float(rep["line"]["points"]), float(rep["angle"]["points"]), float(rep["style"]["points"]), float(rep["style"]["initiation"]["points"]),
            float(rep["style"]["fluidity"]["points"]), float(rep["style"]["commitment"]["points"]), float(rep["penalties"]["points"])])
        var zl: PackedStringArray = []
        for zz in rep["line"]["zones"]:
            zl.append("%s %.0f%%" % [zz["zone"], float(zz["quality"]) * 100.0])
        t.append("zones: " + ", ".join(zl))
    else:
        t.append("PRACTICE · not scored (the experimental score is still in report.json)")
    t.append("NITRO CLASSIC %d (production, unchanged)" % int(race.lap_score))
    t.append("Experimental diagnostic, not the judges' score and not certification.")
    var saved: Dictionary = _results_saved if not _results_saved.is_empty() else recorder.last_saved
    if bool(saved.get("ok", false)):
        t.append("SAVED run %s" % saved["run_id"])
    elif recorder.enabled:
        t.append("recorder: " + recorder.status_text)
    body.text = "\n".join(t)
    box.add_child(body)
    if bool(saved.get("ok", false)):
        var run_id: String = saved["run_id"]
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 6)
        box.add_child(row)
        var note := LineEdit.new()
        note.placeholder_text = "note (optional)"
        note.custom_minimum_size = Vector2(0, fpx * 2.0)
        var status := Label.new()
        status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        for cls in ["GOOD", "RETRY", "DIFFICULT"]:
            var b := Button.new()
            b.text = cls
            b.custom_minimum_size = Vector2(0, fpx * 2.2)
            b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            var c: String = cls
            b.pressed.connect(func():
                var ok := RUNS.set_owner(run_id, c, note.text)
                status.text = ("marked %s" % c) if ok else "could not save the classification")
            row.add_child(b)
        box.add_child(note)
        var ex := Button.new()
        ex.text = "EXPORT RUN (ZIP)"
        ex.custom_minimum_size = Vector2(0, fpx * 2.2)
        ex.pressed.connect(func():
            if note.text != "":
                RUNS.set_owner(run_id, str(RUNS.owner(run_id).get("classification", "UNCLASSIFIED")), note.text)
            var z := RUNS.export_zip([run_id])
            if not bool(z.get("ok", false)):
                status.text = "export failed: %s" % z.get("error", "")
                return
            status.text = "ZIP ready (%d bytes) · choose where to save" % int(z["bytes"])
            RUNS.deliver(z["path"], func(r: Dictionary): status.text = _delivery_text(r, z)))
        box.add_child(ex)
        box.add_child(status)
    var hide := Button.new()
    hide.text = "HIDE THIS PANEL (production result below)"
    hide.pressed.connect(func(): results_panel.visible = false)
    box.add_child(hide)

static func _delivery_text(r: Dictionary, z: Dictionary) -> String:
    if bool(r.get("ok", false)):
        return "EXPORTED %s · %d bytes · sha256 %s… · %s" % [z["name"], int(z["bytes"]), str(z["sha256"]).substr(0, 12),
            "read back OK" if bool(r.get("verified", false)) else str(r.get("note", ""))]
    return "%s · kept in app storage: %s" % [r.get("error", ""), r.get("absolute", r.get("path", ""))]
