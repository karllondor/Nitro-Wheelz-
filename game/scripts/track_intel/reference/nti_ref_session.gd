extends Node
## NITRO REFERENCE DRIFT PACK 1.1 (#164) · in-race LAB session (child of scenes/labs/nti_ref_race.tscn).
##
## Adds, on top of the unchanged production race, everything the reference pack shows and records:
##  * 3D guide overlay (1.1): a continuous smooth driving line (the feasible vehicle-centre trajectory of the
##    official line) coloured by the map's accel / decel legend, route arrows, current / next visit shown in
##    full and every other stretch faded (shared asphalt), labels only for the next marks / zones in order,
##    deceleration (red) and adjustment (orange) tints, Outer Zones, Inner Zones, Touch & Go targets,
##    start / scoring start / finish lines, zone labels, the Phase A five-zone bands, and a marker on
##    the BODY / WHEEL point the next zone is judged with (never the car centre).
##    Unshaded meshes, no collision: the road, the car and every score are untouched.
##  * Compact HUD (Nitro UI 2.0 kit): next zone + type, PRO + CLASSIC, REC, colour legend; a collapsible LAB
##    drawer with independent toggles LINE / ZONES / BANDS / SCORE / DEBUG (DEBUG off by default) and the
##    debug readout.
##  * OWNER TRAINING RECORDER (opt-in, nti_training_recorder.gd).
##  * Results panel over the production results: reference score breakdown, run id, owner
##    classification GOOD / RETRY / DIFFICULT + note, EXPORT RUN (ZIP, Android storage chooser).
## Settings come from the reference LAB menu through ProjectSettings nitro/ref_lab/*.
##
## 1.6 (owner 2026-12-16: "trochę przycina na początku ... trasa powinna się załadować zanim skończymy ładowanie"):
## nothing drives before the track is warm. The race's physics is held from this node's _ready (no tick runs);
## when the venue is ready the overlay, HUD and recorder are built under the LOADING TRACK screen (the hub's
## handoff, or our own), then every material the run will draw is drawn once while the screen still covers it:
## the whole track from above (road, kerbs, walls, props, every overlay part, five bands, debug guide, labels),
## a skid-mark strip and both race cameras at the start. Only then the screen closes, the touch pedals and the
## race tick come back and `built` turns true. Headless (tests, tools) does the same build in one frame.

const RECORDER = preload("res://scripts/track_intel/reference/nti_training_recorder.gd")
const SCORE = preload("res://scripts/track_intel/reference/nti_reference_score.gd")
const RUNS = preload("res://scripts/track_intel/reference/nti_run_store.gd")
const ZOVERLAY = preload("res://scripts/track_intel/nti_zone_overlay.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const AI_DRIVER = preload("res://scripts/track_intel/driver/nti_ref_ai_driver.gd")
## REF LAB 1.9 PHYSICS LAB (PHYSICS EXPERIMENT 1.0): the owner's variant, applied to this race's car only
const PHYS = preload("res://scripts/track_intel/physics/nti_lab_physics.gd")
const PHYS_TEL = preload("res://scripts/track_intel/physics/nti_physics_telemetry.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME = preload("res://scripts/ui/v2/nw_theme.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")

const LINE_COLOURS := {"GREEN": Color("#2bd46b"), "ORANGE": Color("#ff9d2e"), "RED": Color("#ff3b3b"), "UNKNOWN": Color("#a9b0bd")}
const OZ_COLOUR := Color("#18e0ff")
const IZ_COLOUR := Color("#ff4fd8")
const TG_COLOUR := Color("#ffe14d")
const ANCHOR_COLOUR := Color("#ffffff")
const LIFT_LINE := 0.15
const LIFT_ZONE := 0.14
const LIFT_TINT := 0.135
const LINE_WIDTH := 0.4
const HANDOFF := "Ref LAB loading handoff"     # the hub's LOADING TRACK screen, kept on the root across the scene change
const SKID_SHADER = preload("res://assets/shaders/skid_marks.gdshader")
const RQ = preload("res://scripts/lighting/render_quality.gd")
const SETTLE_FRAMES := 45                      # frames measured per AUTO decision under the loading screen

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
var ai_driver = null              # 1.7: the LAB's AI DRIVER (nti_ref_ai_driver.gd) when the hub asked for one
var built := false                # 1.6: true only once the track is built AND warm and the car may move
var _building := false
var warmup := {}                  # 1.6 measurements: build / warm-up times, frames drawn, draw calls of the overview
var live_score := {}
var _score_clock := 0.0
var _hud_clock := 0.0
var export_status := ""
var _results_saved: Dictionary = {}
var zone_changes: Array = []

static func setting(key: String, default_value: Variant) -> Variant:
    return ProjectSettings.get_setting("nitro/ref_lab/" + key, default_value)

func _ready() -> void:
    settings = {"mode": str(setting("mode", "event")), "recorder": bool(setting("recorder", true)),
        "line": bool(setting("show_line", true)), "zones": bool(setting("show_zones", true)),
        "bands": bool(setting("show_bands", false)),
        "debug": bool(setting("show_debug", false)) and bool(setting("debug_session", false)),
        "score": bool(setting("show_score", true))}
    # 1.6: hold the race tick until the track is warm (children are ready before the race builds its track)
    race = get_parent()
    if race != null and race.get("venue_ready") != null:
        race.set_physics_process(false)
        # build as soon as the race's _ready returns: before the first frame is drawn, so the first frame
        # is already the covered warm-up (and the AUTO governor never times a compile frame as driving)
        race.ready.connect(_on_race_ready, CONNECT_ONE_SHOT)

func _on_race_ready() -> void:
    if not built and not _building and race.venue_ready and race.track != null and race.track.get("layout") != null:
        _build()

func _process(delta: float) -> void:
    if race == null:
        race = get_parent()
    if not built:
        if not _building and race != null and race.venue_ready and race.track != null and race.track.get("layout") != null:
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
    # 1.7 (owner: "Fix the persistent zero-score overlay"): a driver attached by the LAB (AI DRIVER, training,
    # capture) keeps the race's results flag set as its isolation (#157); that is not a result. While such a
    # driver is in the race the reference result appears only at the finish, labelled as the AI's run.
    var want_results: bool = race.results_open
    if want_results and race.get_node_or_null("Nitro Pro Driver") != null and not race.finished:
        want_results = false
    if want_results and results_layer == null:
        _show_results()
    elif not want_results and results_layer != null:
        results_layer.queue_free()
        results_layer = null
        results_panel = null

func _build() -> void:
    _building = true
    var t0 := Time.get_ticks_usec()
    var headless := DisplayServer.get_name() == "headless"
    var screen: NitroBusy = get_tree().root.get_node_or_null(HANDOFF) as NitroBusy
    if screen == null and not headless:
        screen = NitroBusy.open(self, "LOADING TRACK", false, true)
    if screen != null:
        screen.set_text("LOADING TRACK", str(race.track.get("display_name")).to_upper())
    if race.touch != null:
        race.touch.set_process_input(false)
    track = race.track
    layout = track.layout
    # 1.9: PHYSICS LAB variant (A STOCK = nothing changes). The same car serves the owner, the AI DRIVER and the
    # trainer; the AI's predictor mirrors it (nti_style_controller.gd). The report goes into every saved run.
    physics_lab = PHYS.apply(race.model, PHYS.current())
    race.set_meta("nti_physics_lab", physics_lab)
    if PHYS.telemetry_on():
        physics_telemetry = PHYS_TEL.new()
        physics_telemetry.setup(race, physics_lab)
        add_child(physics_telemetry)
    track.follow = race.model     # ordered route sampling follows the car (shared asphalt)
    # 1.5: outer zones span their whole corner (layout.apply_corner_spans), before anything judges them
    zone_changes = layout.apply_corner_spans()
    recorder = RECORDER.new()
    recorder.name = "Owner training recorder"
    add_child(recorder)
    recorder.setup(race, settings["recorder"], settings["mode"])
    recorder.on_run_saved = func(saved: Dictionary): _results_saved = saved
    overlay = Node3D.new()
    overlay.name = "Reference guide overlay"
    race.add_child(overlay)
    # the recorder's tick hooks wait with the race (no recorded tick without a race tick)
    recorder.process_mode = Node.PROCESS_MODE_DISABLED
    _build_overlay()
    _build_hud()
    # touches on the LAB HUD must never press the touch pedals underneath
    if race.touch != null:
        var prev: Callable = race.touch.panel_hit
        race.touch.panel_hit = func(p: Vector2) -> bool:
            return _hud_hit(p) or (prev.is_valid() and bool(prev.call(p)))
    warmup["build_ms"] = snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1)
    if not headless:
        await _warm_up()
    _apply_toggles()
    recorder.process_mode = Node.PROCESS_MODE_INHERIT
    if race.touch != null:
        race.touch.release_all()
        race.touch.set_process_input(true)
    race.set_physics_process(true)
    if screen != null:
        screen.close()
    warmup["ready_ms"] = snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1)
    built = true
    _building = false
    # 1.7: the hub's AI DRIVER mode (nti_ref_ai_driver.gd) takes the wheel once the track is ready
    if AI_DRIVER.requested() and ai_driver == null:
        ai_driver = AI_DRIVER.new()
        ai_driver.setup(race, self)
        add_child(ai_driver)

## 1.6: draw every material of the run once while the loading screen covers it (OpenGL compiles a shader
## the first time something with it is drawn; on a phone that was the stutter after the start).
func _warm_up() -> void:
    var t0 := Time.get_ticks_usec()
    var frames := 0
    # the AUTO governor must not judge the compile frames of the warm-up (it would step the quality down
    # for frames that are not driving): hold its window while the screen is up, _settle_auto_quality decides
    var env = race.get("race_environment")
    var gov = env.get("_gov") if env != null else null
    if gov is Dictionary and bool(gov.get("auto", false)) and not bool(gov.get("done", false)):
        gov["skip_until"] = Time.get_ticks_usec() + 600000000
    # every overlay part on, whatever the owner's toggles (they are applied after the warm-up)
    for k in parts:
        (parts[k] as Node3D).visible = true
    if bands != null:
        bands.visible = true
    if _debug_nodes != null:
        _debug_nodes.visible = true
    # a skid-mark strip in front of the car (the ribbons' own shader and vertex format)
    var skid := MeshInstance3D.new()
    skid.name = "warm-up skid strip"
    var im := ImmediateMesh.new()
    im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
    var p0: Vector2 = race.model.position
    var f: Vector2 = race.model.forward()
    var r := Vector2(-f.y, f.x)
    var y: float = float(race.road_y) + 0.1
    var quad := [p0 + f * 4.0 - r * 0.3, p0 + f * 4.0 + r * 0.3, p0 + f * 8.0 + r * 0.3, p0 + f * 4.0 - r * 0.3, p0 + f * 8.0 + r * 0.3, p0 + f * 8.0 - r * 0.3]
    for k in range(quad.size()):
        im.surface_set_normal(Vector3.UP)
        im.surface_set_uv(Vector2(float(k % 2), 0.0))
        im.surface_set_color(Color.WHITE)
        im.surface_add_vertex(Vector3(quad[k].x, y, quad[k].y))
    im.surface_end()
    skid.mesh = im
    var sm := ShaderMaterial.new()
    sm.shader = SKID_SHADER
    skid.material_override = sm
    race.add_child(skid)
    # the whole track from above: one camera that sees every chunk of road, kerb, wall, prop and overlay
    var lo := Vector2(INF, INF)
    var hi := Vector2(-INF, -INF)
    for q in track.centerline:
        lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
        hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
    var mid: Vector2 = (lo + hi) * 0.5
    var span: float = maxf(hi.x - lo.x, hi.y - lo.y) + 80.0
    var cams: Array[Camera3D] = []
    for c in [race.get("overhead"), race.get("chase")]:
        if c is Camera3D:
            cams.append(c)
    var was: Camera3D = get_viewport().get_camera_3d()
    var eye := Camera3D.new()
    eye.name = "warm-up overview"
    eye.fov = 60.0
    eye.far = span * 3.0
    race.add_child(eye)
    eye.global_position = Vector3(mid.x, span * 0.95, mid.y + span * 0.12)
    eye.look_at(Vector3(mid.x, 0.0, mid.y), Vector3.FORWARD)
    eye.current = true
    var calls := 0
    for k in 2:
        await RenderingServer.frame_post_draw
        frames += 1
        calls = maxi(calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
    # both race cameras at the start (the player's view of the first metres)
    for c in cams:
        c.current = true
        await RenderingServer.frame_post_draw
        frames += 1
    if was != null and is_instance_valid(was) and was != eye:
        was.current = true
    # AUTO render quality: the production governor (race_environment.gd) measures the first seconds of DRIVING
    # and may step the quality down twice; each step compiles new shader variants = a stutter a few seconds
    # into the run. 1.6 takes the same decisions here, under the loading screen, from frames of the start view:
    # our measured frame times go into the governor's own window and its own _govern() decides and applies.
    var auto := await _settle_auto_quality()
    if int(auto.get("steps", 0)) > 0:
        # new shadow / quality variants: draw the overview and both cameras again while still covered
        eye.current = true
        await RenderingServer.frame_post_draw
        frames += 1
        for c in cams:
            c.current = true
            await RenderingServer.frame_post_draw
            frames += 1
        if was != null and is_instance_valid(was) and was != eye:
            was.current = true
    warmup["auto_quality"] = auto
    eye.queue_free()
    skid.queue_free()
    # settle: the start view again until two frames in a row are quick (max 30 frames)
    var quick := 0
    var prev_dt := 1
    var last := Time.get_ticks_usec()
    for k in 30:
        await RenderingServer.frame_post_draw
        frames += 1
        var now := Time.get_ticks_usec()
        var dt := now - last
        quick = quick + 1 if dt < 40000 or absf(float(dt - prev_dt)) < 0.2 * float(prev_dt) else 0
        prev_dt = dt
        last = now
        if quick >= 3:
            break
    warmup.merge({"warm_ms": snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1), "warm_frames": frames + int(warmup.get("auto_quality", {}).get("frames", 0)),
        "overview_draw_calls": calls, "overview_span_m": snappedf(span, 0.1)}, true)

## 1.6: AUTO quality decided under the loading screen (at most the governor's own two steps). Returns
## {auto, steps, medians_ms, frames, done}. Fixed quality profiles: nothing to do.
func _settle_auto_quality() -> Dictionary:
    var env = race.get("race_environment")
    var gov = env.get("_gov") if env != null else null
    if not (gov is Dictionary) or not bool(gov.get("auto", false)) or bool(gov.get("done", false)):
        return {"auto": gov is Dictionary and bool(gov.get("auto", false)), "steps": 0, "frames": 0}
    var out := {"auto": true, "steps": 0, "medians_ms": [], "frames": 0, "to": []}
    for decision in 2:
        var samples := PackedFloat32Array()
        var last := Time.get_ticks_usec()
        for k in SETTLE_FRAMES + 5:
            await RenderingServer.frame_post_draw
            out["frames"] = int(out["frames"]) + 1
            var now := Time.get_ticks_usec()
            if k >= 5:
                samples.append(float(now - last) / 1000.0)
            last = now
        var before: int = (gov["steps"] as Array).size()
        var med := samples.duplicate()
        med.sort()
        (out["medians_ms"] as Array).append(snappedf(med[med.size() / 2], 0.1))
        # the governor's own window, filled with our samples; its next call decides and applies (or settles)
        gov["samples"] = samples
        gov["window_us"] = int(RQ.AUTO_WINDOW_S * 1000000.0)
        gov["skip_until"] = 0
        gov["last"] = Time.get_ticks_usec() - int(med[med.size() / 2] * 1000.0)
        env._govern()
        if not bool(gov.get("done", false)):
            gov["skip_until"] = Time.get_ticks_usec() + 600000000     # hold again: only this loop decides here
        if (gov["steps"] as Array).size() == before:
            break
        out["steps"] = int(out["steps"]) + 1
        (out["to"] as Array).append(str((gov["steps"] as Array).back().get("to", "")))
        # the switch compiles its variants on the next frames: let them pass before measuring again
        for k in 3:
            await RenderingServer.frame_post_draw
            out["frames"] = int(out["frames"]) + 1
    out["done"] = bool(gov.get("done", false))
    if not bool(gov.get("done", false)):
        # still undecided after two steps: the governor restarts its own warm-up when the car starts
        gov["last"] = 0
        gov["skip_until"] = 0
        gov["samples"] = PackedFloat32Array()
        gov["window_us"] = 0
    return out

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

## Is the road edge on `side` (+1 right / -1 left of travel) at station s a real boundary (kerb, wall)?
## Always on a single-pass track; on shared asphalt only the visible union edge intervals.
func _edge_real(s: float, side: float) -> bool:
    if not bool(track.get("physical_union")):
        return true
    var f: Dictionary = layout.frame_at(s)
    var i: int = int(f["index"])
    var arc: PackedFloat32Array = track.arc_lengths
    var t: float = clampf((s - arc[i]) / maxf(arc[i + 1] - arc[i], 0.000001), 0.0, 1.0)
    for iv in track.u_edge_intervals(i, side):
        if t >= iv.x - 0.0001 and t <= iv.y + 0.0001:
            return true
    return false

## A disc (or ring) clipped to the asphalt of the route around station s (+-r + 4 m), so a zone on the
## road edge never paints the kerb or the verge.
func _disc_on_road(st: SurfaceTool, c: Vector2, r: float, s: float, lift: float, col: Color, ring := false) -> void:
    var left := PackedVector2Array()
    var right := PackedVector2Array()
    var sa: float = s - r - 4.0
    while sa <= s + r + 4.0:
        var hw: float = layout.half_width_at(sa)
        left.append(_world(sa, -hw))
        right.append(_world(sa, hw))
        sa += 0.5
    right.reverse()
    var road: PackedVector2Array = left + right
    var shapes: Array = []
    var n := 48
    if ring:
        for k in n:
            var a0 := TAU * float(k) / float(n)
            var a1 := TAU * float(k + 1) / float(n)
            var quad := PackedVector2Array([c + Vector2.from_angle(a0) * r * 0.78, c + Vector2.from_angle(a0) * r,
                c + Vector2.from_angle(a1) * r, c + Vector2.from_angle(a1) * r * 0.78])
            shapes.append_array(Geometry2D.intersect_polygons(quad, road))
    else:
        var circle := PackedVector2Array()
        for k in n:
            circle.append(c + Vector2.from_angle(TAU * float(k) / float(n)) * r)
        shapes = Geometry2D.intersect_polygons(circle, road)
    for poly in shapes:
        if Geometry2D.is_polygon_clockwise(poly):
            poly.reverse()
        var tri: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
        for k in range(0, tri.size(), 3):
            for v in [poly[tri[k]], poly[tri[k + 1]], poly[tri[k + 2]]]:
                st.set_color(col)
                st.add_vertex(_y(v, lift))

func _label(holder: Node3D, text: String, at: Vector2, col: Color, size := 1.0, height := 2.2) -> Label3D:
    var l := Label3D.new()
    l.text = text
    l.modulate = col
    l.outline_modulate = Color(0, 0, 0, 0.9)
    l.outline_size = 12
    l.font = T.FONT_BOLD
    l.font_size = 64
    l.pixel_size = 0.03 * size
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.no_depth_test = true
    l.position = Vector3(at.x, height, at.y)
    holder.add_child(l)
    return l

## Overlay chunks along the route (station windows): the current and next visit are shown in full, every
## other stretch is faded, so a shared-asphalt crossing shows only the pass being driven.
const CHUNK_M := 12.0
const AHEAD_M := 150.0
const BEHIND_M := 10.0
const FADED := 0.16
const ARROW_EVERY_M := 18.0
var _chunks: Array = []           # [{s0, s1, mats: Array[StandardMaterial3D], base: Array[float]}]
var _zone_nodes: Array = []       # per zone: {mesh: MeshInstance3D, label: Label3D, base: float}
var _mark_labels: Array = []      # [{s, label: Label3D}]
var _debug_nodes: Node3D = null
var guide_points := PackedVector2Array()   # smooth guide of the official line (layout reference_line.guide_points_m)
var unresolved: Array = []                  # guide stretches the swept body cannot follow (layout)

func _chunk_of(s: float) -> int:
    return clampi(int(floor(s / CHUNK_M)), 0, _chunks.size() - 1)

func _chunk_st(kind: String, s: float) -> SurfaceTool:
    var c: Dictionary = _chunks[_chunk_of(s)]
    if not c["st"].has(kind):
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        c["st"][kind] = st
    return c["st"][kind]

## A continuous ribbon: one normal per vertex (mean of the two segment normals, mitre-limited), so the line
## has no steps or gaps between segments.
func _strip(pts: PackedVector2Array, ss: PackedFloat32Array, cols: Array, width: float, lift: float, kind: String) -> void:
    var n := pts.size()
    if n < 2:
        return
    var normals: Array[Vector2] = []
    for i in n:
        var t0: Vector2 = (pts[i] - pts[maxi(i - 1, 0)]).normalized() if i > 0 else Vector2.ZERO
        var t1: Vector2 = (pts[mini(i + 1, n - 1)] - pts[i]).normalized() if i < n - 1 else Vector2.ZERO
        var t: Vector2 = (t0 + t1).normalized()
        if t == Vector2.ZERO:
            t = t0 if t0 != Vector2.ZERO else Vector2.RIGHT
        var nrm := Vector2(-t.y, t.x)
        var scale: float = 1.0
        if t0 != Vector2.ZERO and t1 != Vector2.ZERO:
            scale = 1.0 / maxf(0.5, nrm.dot(Vector2(-t0.y, t0.x)))
        normals.append(nrm * width * 0.5 * scale)
    for i in range(n - 1):
        var st := _chunk_st(kind, ss[i])
        _quad(st, _y(pts[i] - normals[i], lift), _y(pts[i + 1] - normals[i + 1], lift), _y(pts[i + 1] + normals[i + 1], lift),
            _y(pts[i] + normals[i], lift), cols[i])

## Chevron on the road pointing along the route (route guidance through crossings).
func _arrow(st: SurfaceTool, at: Vector2, dir: Vector2, size: float, lift: float, col: Color) -> void:
    var nrm := Vector2(-dir.y, dir.x)
    var tip: Vector2 = at + dir * size * 0.5
    var back: Vector2 = at - dir * size * 0.5
    var w: float = size * 0.55
    var th: float = size * 0.28
    # two bars of a ">" shape
    for sgn in [-1.0, 1.0]:
        var o: Vector2 = back + nrm * sgn * w
        _quad(st, _y(o, lift), _y(tip, lift), _y(tip - dir * th, lift), _y(o - dir * th, lift), col)

func _build_overlay() -> void:
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(track.track_data_path.get_basename() + ".layout.json"))
    if raw is Dictionary:
        var rl: Dictionary = raw.get("reference_line", {})
        for q in rl.get("guide_points_m", []):
            guide_points.append(Vector2(float(q[0]), float(q[1])))
        unresolved = rl.get("unresolved_constraints", [])
    var length: float = float(track.length_metres)
    for i in range(int(ceil(length / CHUNK_M)) + 1):
        _chunks.append({"s0": i * CHUNK_M, "s1": (i + 1) * CHUNK_M, "st": {}, "mats": []})
    # the driving line (feasible vehicle-centre trajectory of the official line), coloured by the map's legend
    var cols: Array = []
    for k in range(layout.ref_world.size()):
        cols.append(LINE_COLOURS.get(layout.colour_at(layout.ref_s[k]), LINE_COLOURS["UNKNOWN"]))
    _strip(layout.ref_world, layout.ref_s, cols, LINE_WIDTH, LIFT_LINE, "line")
    # route arrows along the line
    var next_arrow := float(layout.start_s) + 6.0
    for k in range(1, layout.ref_world.size()):
        var sk: float = layout.ref_s[k]
        if sk >= next_arrow and sk <= float(layout.finish_s) + 20.0:
            var dir: Vector2 = (layout.ref_world[k] - layout.ref_world[k - 1]).normalized()
            if dir != Vector2.ZERO:
                _arrow(_chunk_st("line", sk), layout.ref_world[k] + Vector2(-dir.y, dir.x) * 0.0, dir, 1.6, LIFT_LINE + 0.004, Color(1, 1, 1, 0.9))
            next_arrow = sk + ARROW_EVERY_M
    # deceleration (RED) and adjustment (ORANGE) stretches as faint full-width road tints
    for r in layout.colour_runs:
        var c: String = r["colour"]
        if c != "RED" and c != "ORANGE":
            continue
        var col: Color = LINE_COLOURS[c]
        col.a = 0.20
        var s := float(r["from_s"])
        while s < float(r["to_s"]) - 0.01:
            var s2 := minf(s + 2.0, float(r["to_s"]))
            var h1: float = layout.half_width_at(s)
            var h2: float = layout.half_width_at(s2)
            _quad(_chunk_st("speed", s), _y(_world(s, -h1), LIFT_TINT), _y(_world(s2, -h2), LIFT_TINT), _y(_world(s2, h2), LIFT_TINT), _y(_world(s, h1), LIFT_TINT), col)
            s = s2
    for kind in ["line", "speed"]:
        var holder := Node3D.new()
        holder.name = kind
        overlay.add_child(holder)
        parts[kind] = holder
    for c in _chunks:
        for kind in c["st"]:
            var mi := MeshInstance3D.new()
            mi.name = "%s %.0f-%.0f m" % [kind, c["s0"], c["s1"]]
            mi.mesh = (c["st"][kind] as SurfaceTool).commit()
            var m := _material(0.999)
            mi.material_override = m
            mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            (parts[kind] as Node3D).add_child(mi)
            c["mats"].append(m)
        c.erase("st")
    # zones: one mesh + one label per zone (faded unless current / next)
    var zholder := Node3D.new()
    zholder.name = "zones"
    overlay.add_child(zholder)
    parts["zones"] = zholder
    for z in layout.zones:
        var kind: String = z["kind"]
        var zs := SurfaceTool.new()
        zs.begin(Mesh.PRIMITIVE_TRIANGLES)
        var colour: Color = OZ_COLOUR if kind == "OZ" else (IZ_COLOUR if kind == "IZ" else TG_COLOUR)
        var label_at: Vector2 = z["world"]
        if kind == "OZ":
            var col := OZ_COLOUR
            col.a = 0.55
            var side: float = float(z["side"])
            var s := float(z["s0"])
            while s < float(z["s1"]) - 0.01:
                var s2 := minf(s + 0.5, float(z["s1"]))
                # 1.5 (owner: "ta żona wystaje z poza tarki"): only along the real outer boundary - where
                # another pass's asphalt continues past this road's edge there is no kerb and no wall, and
                # the band is not drawn into that open asphalt
                if _edge_real(s, side) and _edge_real(s2, side):
                    var h1: float = layout.half_width_at(s)
                    var h2: float = layout.half_width_at(s2)
                    var in1: float = side * maxf(0.0, h1 - 2.0)
                    var in2: float = side * maxf(0.0, h2 - 2.0)
                    _quad(zs, _y(_world(s, in1), LIFT_ZONE), _y(_world(s2, in2), LIFT_ZONE), _y(_world(s2, side * h2), LIFT_ZONE), _y(_world(s, side * h1), LIFT_ZONE), col)
                s = s2
            label_at = _world(float(z["s"]), side * maxf(0.0, layout.half_width_at(float(z["s"])) - 1.0))
        else:
            var w: Vector2 = z["world"]
            var r: float = maxf(0.6, float(z["radius"]))
            var fill := colour
            fill.a = 0.35
            # 1.5: the disc is cut to the asphalt (an apex point on the road edge drew half of it on the kerb)
            _disc_on_road(zs, w, r, float(z["s"]), LIFT_ZONE, fill)
            _disc_on_road(zs, w, r, float(z["s"]), LIFT_ZONE + 0.005, colour, true)
        var mi := MeshInstance3D.new()
        mi.name = "zone %s" % z["id"]
        mi.mesh = zs.commit()
        mi.material_override = _material(0.6)
        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        zholder.add_child(mi)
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
            post.position = Vector3(label_at.x, 0.6, label_at.y)
            post.name = "TG post %s" % z["id"]
            mi.add_child(post)
        var l := _label(zholder, "%s · %s" % [z["id"], _kind_name(kind).to_upper()], label_at, colour)
        _zone_nodes.append({"mesh": mi, "label": l, "id": z["id"]})
    # start / scoring start / finish: chequered lines (one mesh each, faded outside the current window, so
    # a finish line on shared asphalt is not shown as "the finish" on the first pass); labels at the left
    # road edge, only the next mark in order and only when it is on the stretch being driven
    var mholder := Node3D.new()
    mholder.name = "marks"
    overlay.add_child(mholder)
    parts["marks"] = mholder
    for m in [[layout.start_s, "START", Color("#ffffff")], [layout.scoring_s, "SCORING START", TG_COLOUR], [layout.finish_s, "FINISH", Color("#ffffff")]]:
        var ms := SurfaceTool.new()
        ms.begin(Mesh.PRIMITIVE_TRIANGLES)
        var s: float = m[0]
        var hw: float = layout.half_width_at(s)
        var cells := 8
        for i in cells:
            var d0 := -hw + 2.0 * hw * float(i) / cells
            var d1 := -hw + 2.0 * hw * float(i + 1) / cells
            var c: Color = m[2] if i % 2 == 0 else Color(0.05, 0.05, 0.05)
            _quad(ms, _y(_world(s - 0.4, d0), LIFT_ZONE), _y(_world(s + 0.4, d0), LIFT_ZONE), _y(_world(s + 0.4, d1), LIFT_ZONE), _y(_world(s - 0.4, d1), LIFT_ZONE), c)
        var mm := MeshInstance3D.new()
        mm.name = "mark %s" % m[1]
        mm.mesh = ms.commit()
        mm.material_override = _material(0.999)
        mholder.add_child(mm)
        var l := _label(mholder, str(m[1]), _world(s, -(hw - 3.0)), m[2], 1.1, 3.4)
        _mark_labels.append({"s": s, "label": l, "mesh": mm})
    # Phase A five-zone bands (existing NTI overlay, unchanged)
    if recorder.geometry != null:
        bands = ZOVERLAY.new()
        bands.name = "Phase A five-zone bands"
        overlay.add_child(bands)
        bands.setup(recorder.geometry, {"band_alpha": 0.35, "labels": false})
    # DEBUG only: the smooth guide of the official line where it differs from the drivable line, and the
    # stretches the swept body cannot follow (flagged, not hidden)
    _debug_nodes = Node3D.new()
    _debug_nodes.name = "debug guide"
    overlay.add_child(_debug_nodes)
    if guide_points.size() >= 2:
        var gs := SurfaceTool.new()
        gs.begin(Mesh.PRIMITIVE_TRIANGLES)
        for i in range(guide_points.size() - 1):
            var a: Vector2 = guide_points[i]
            var b2: Vector2 = guide_points[i + 1]
            var t := (b2 - a).normalized()
            var nn := Vector2(-t.y, t.x) * 0.06
            _quad(gs, _y(a - nn, LIFT_LINE + 0.01), _y(b2 - nn, LIFT_LINE + 0.01), _y(b2 + nn, LIFT_LINE + 0.01), _y(a + nn, LIFT_LINE + 0.01), Color(1, 1, 1, 0.85))
        var gm := MeshInstance3D.new()
        gm.mesh = gs.commit()
        gm.material_override = _material()
        _debug_nodes.add_child(gm)
    for u in unresolved:
        var s0: float = float(u.get("from_s", 0.0))
        var s1: float = float(u.get("to_s", s0))
        _label(_debug_nodes, "LINE LIMITED %.0f-%.0f m" % [s0, s1], _world((s0 + s1) * 0.5, 0.0), LINE_COLOURS["ORANGE"], 0.45, 1.2)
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

## Current-pass emphasis: chunks in [s - BEHIND, s + AHEAD] full, others faded; zone labels only for the next
## two zones in order, mark labels only for the next mark; done zones faded.
func _update_emphasis() -> void:
    var s: float = float(recorder.judge.s)
    for c in _chunks:
        var on: bool = float(c["s1"]) >= s - BEHIND_M and float(c["s0"]) <= s + AHEAD_M
        for m in c["mats"]:
            (m as StandardMaterial3D).albedo_color.a = 1.0 if on else FADED
    var j = recorder.judge
    var shown := 0
    for i in range(_zone_nodes.size()):
        var zn: Dictionary = _zone_nodes[i]
        var done: bool = bool(j.zone_state[i]["done"]) if i < j.zone_state.size() else false
        var upcoming: bool = not done and shown < 2
        if upcoming:
            shown += 1
        var mat := (zn["mesh"] as MeshInstance3D).material_override as StandardMaterial3D
        mat.albedo_color.a = 1.0 if upcoming else FADED
        (zn["label"] as Label3D).visible = upcoming
    var next_mark := -1
    for k in range(_mark_labels.size()):
        if float(_mark_labels[k]["s"]) >= s - 3.0:
            next_mark = k
            break
    for k in range(_mark_labels.size()):
        var ms_: float = float(_mark_labels[k]["s"])
        var in_window: bool = ms_ >= s - BEHIND_M and ms_ <= s + AHEAD_M
        (_mark_labels[k]["label"] as Label3D).visible = k == next_mark and in_window
        ((_mark_labels[k]["mesh"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 1.0 if in_window else FADED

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
    if key == "debug":
        ProjectSettings.set_setting("nitro/ref_lab/debug_session", on)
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
    if _debug_nodes != null:
        _debug_nodes.visible = settings["debug"]
    for b in _toggle_buttons:
        UI.set_selected(b, bool(settings.get(str(b.get_meta("key")), false)), "NWSegment")
    if debug_label != null:
        debug_label.visible = settings["debug"] and drawer_open
    if score_label != null:
        score_label.visible = settings["score"] and settings["mode"] == "event"
    _layout_hud()

# ------------------------------------------------------------------ HUD (compact, Nitro UI 2.0 kit)

var L := {}
var next_label: Label
var next_kind: Label
var score_label: Label
var phys_label: Label
var physics_lab := {}
var physics_telemetry: Node = null
var rec_label: Label
var legend_box: HFlowContainer
var drawer: VBoxContainer
var drawer_button: Button
var debug_label: Label
var drawer_open := false
var _toggle_buttons: Array[Button] = []

## Compact LAB card beside the production HUD: next zone and type, PRO + CLASSIC, REC, colour legend, and a
## collapsible LAB drawer with independent toggles (LINE / ZONES / BANDS / SCORE / DEBUG; DEBUG off by
## default). Placed clear of the production header, minimap, score, pause / camera buttons, gauge and pedals.
func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    hud_layer.layer = 21
    hud_layer.name = "Reference LAB HUD"
    add_child(hud_layer)
    hud_panel = PanelContainer.new()
    hud_panel.name = "LAB card"
    hud_panel.theme_type_variation = "NWGlass"
    hud_layer.add_child(hud_panel)
    var box := VBoxContainer.new()
    box.name = "Box"
    hud_panel.add_child(box)
    next_label = UI.label("", "NWData")
    next_label.name = "Next zone"
    box.add_child(next_label)
    next_kind = UI.label("", "NWCaps", true)
    box.add_child(next_kind)
    score_label = UI.label("", "NWSmall")
    score_label.name = "Scores"
    box.add_child(score_label)
    # 1.9: the active PHYSICS LAB variant, always on the card (STOCK muted, any other variant in gold)
    phys_label = UI.label("", "NWSmall")
    phys_label.name = "Physics variant"
    box.add_child(phys_label)
    var rec_row := HBoxContainer.new()
    box.add_child(rec_row)
    rec_label = UI.label("", "NWSmall")
    rec_label.name = "Recorder"
    rec_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    rec_row.add_child(rec_label)
    drawer_button = Button.new()
    drawer_button.name = "LAB drawer"
    drawer_button.text = "LAB"
    drawer_button.theme_type_variation = "NWSegment"
    drawer_button.focus_mode = Control.FOCUS_NONE
    drawer_button.pressed.connect(func():
        drawer_open = not drawer_open
        _apply_toggles())
    rec_row.add_child(drawer_button)
    legend_box = HFlowContainer.new()
    legend_box.name = "Legend"
    box.add_child(legend_box)
    for it in [["GREEN", "ACCEL"], ["ORANGE", "ADJUST"], ["RED", "DECEL"]]:
        var item := HBoxContainer.new()
        legend_box.add_child(item)
        var sw := ColorRect.new()
        sw.color = LINE_COLOURS[it[0]]
        sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
        item.add_child(sw)
        item.add_child(UI.label(str(it[1]), "NWSmall"))
    drawer = VBoxContainer.new()
    drawer.name = "Drawer"
    box.add_child(drawer)
    var flow := HFlowContainer.new()
    flow.name = "Toggles"
    drawer.add_child(flow)
    toggle_box = HBoxContainer.new()   # kept for compatibility (empty)
    for k in [["line", "LINE"], ["zones", "ZONES"], ["bands", "BANDS"], ["score", "SCORE"], ["debug", "DEBUG"]]:
        var b := Button.new()
        b.text = k[1]
        b.theme_type_variation = "NWSegment"
        b.focus_mode = Control.FOCUS_NONE
        b.set_meta("key", k[0])
        var key: String = k[0]
        b.pressed.connect(func(): set_toggle(key, not bool(settings.get(key, false))))
        flow.add_child(b)
        _toggle_buttons.append(b)
    debug_label = UI.label("", "NWSmall", true)
    debug_label.name = "Debug"
    drawer.add_child(debug_label)
    hud_label = debug_label
    get_viewport().size_changed.connect(_layout_hud)
    _layout_hud()

func _layout_hud() -> void:
    if hud_panel == null:
        return
    L = T.layout(get_viewport())
    var u: float = float(L.u)
    var vp: Vector2 = L.size
    var portrait: bool = vp.y > vp.x
    hud_panel.theme = THEME.build(u, bool(L.mobile))
    # the production HUD's own live layout: the card sits under its header, left of the score / callout box
    # (portrait) and above the minimap (landscape), never over the pause / camera buttons or the pedals
    var m: Dictionary = STYLE.live_metrics(get_viewport())
    var header: Rect2 = m["header"]
    var score_r: Rect2 = m["score"]
    var gap: float = float(L.gap)
    var w: float = header.size.x
    if portrait and score_r.position.x > header.position.x:
        w = minf(w, score_r.position.x - header.position.x - gap)
    var pos := Vector2(header.position.x, header.end.y + gap)
    if drawer_open:
        w = maxf(w, minf(vp.x - 2.0 * float(L.margin_l), 560.0 * u))
    hud_panel.custom_minimum_size = Vector2(w, 0)
    hud_panel.size = Vector2(w, 0)
    hud_panel.position = pos
    var sw: float = 22.0 * u
    for item in legend_box.get_children():
        var c: Node = item.get_child(0)
        if c is ColorRect:
            (c as ColorRect).custom_minimum_size = Vector2(sw, sw * 0.5)
            (c as ColorRect).size_flags_vertical = Control.SIZE_SHRINK_CENTER
    drawer_button.custom_minimum_size = Vector2(float(L.target) * 1.1, float(L.target))
    for b in _toggle_buttons:
        b.custom_minimum_size = Vector2(0, float(L.target))
    drawer.visible = drawer_open
    drawer_button.text = "LAB ▴" if drawer_open else "LAB ▾"
    hud_panel.reset_size()

func _hud_hit(p: Vector2) -> bool:
    if hud_panel != null and hud_panel.visible and hud_panel.get_global_rect().has_point(p):
        return true
    return results_panel != null and results_panel.get_global_rect().has_point(p)

func _update_hud() -> void:
    _update_emphasis()
    var j = recorder.judge
    var z := _next_zone()
    if not j.scoring_started:
        next_label.text = "NEXT  " + (str(z["id"]) if not z.is_empty() else "—")
        next_kind.text = ("%s · SCORING AHEAD" % _kind_name(str(z["kind"])).to_upper()) if not z.is_empty() else "SCORING AHEAD"
    elif j.finished:
        next_label.text = "FINISHED"
        next_kind.text = "ALL ZONES JUDGED"
    elif z.is_empty():
        next_label.text = "TO FINISH"
        next_kind.text = "ALL ZONES VISITED"
    else:
        next_label.text = "NEXT  " + str(z["id"])
        next_kind.text = "%s · %s" % [_kind_name(str(z["kind"])).to_upper(), str(z["anchor_point"]).replace("_", " ").to_upper()]
    if settings["mode"] == "event":
        score_label.text = "PRO %.1f  ·  CLASSIC %d" % [float(live_score.get("total_before_status", 0.0)), int(race.lap_score)] if not live_score.is_empty() else "PRO —  ·  CLASSIC %d" % int(race.lap_score)
    else:
        score_label.text = "PRACTICE · CLASSIC %d" % int(race.lap_score)
    if phys_label != null:
        var pv: String = str(physics_lab.get("variant", "A"))
        phys_label.text = "PHYSICS " + PHYS.label(pv) + ("" if pv == "A" else " · LAB")
        phys_label.add_theme_color_override("font_color", T.MUTED if pv == "A" else TG_COLOUR)
    if recorder.enabled:
        rec_label.text = "● REC" if recorder._armed else "○ REC READY"
        rec_label.add_theme_color_override("font_color", LINE_COLOURS["RED"] if recorder._armed else T.MUTED)
    else:
        rec_label.text = "REC OFF"
        rec_label.add_theme_color_override("font_color", T.DISABLED)
    if settings["debug"] and drawer_open:
        var lines: PackedStringArray = []
        lines.append("%s %s · %s" % [layout.ref_id, track.display_name.to_upper(), "REFERENCE EVENT" if settings["mode"] == "event" else "PRACTICE"])
        if not z.is_empty():
            var tgt: Dictionary = j.target_info(race.model.position, race.model.heading)
            lines.append("target error %.1f m · %s" % [float(tgt["error_m"]), layout.colour_at(j.s)])
        if not live_score.is_empty():
            lines.append("LINE %.1f/60 · ANGLE %.1f/20 · STYLE %.1f/20 (%s, experimental)" % [float(live_score["line"]["points"]),
                float(live_score["angle"]["points"]), float(live_score["style"]["points"]), live_score["version"]])
        lines.append("PHYSICS %s · %s" % [PHYS.label(str(physics_lab.get("variant", "A"))), " · ".join(PHYS.tech_lines(physics_lab))])
        if PHYS.is_lab_model(race.model):
            lines.append("yaw ceiling %.0f°/s · gate %.2f · episodes %d" % [rad_to_deg(float(race.model.last_ceiling)), float(race.model.gate), int(race.model.episodes)])
        lines.append("LOCK %.1f / %.1f / %.1f° · %s" % [race.model.steer_lock_rest_deg, race.model.steer_lock_mid_deg, race.model.steer_lock_high_deg, "REVISED #149" if race.model.slide_drive_accel_limit > 0.0 else "ORIGINAL"])
        lines.append("s %.1f m · d %+.2f m · hw %.1f · scoring %.0f..%.0f m · angle %.0f° · contacts %d (hard %d)" % [j.s, j.d,
            layout.half_width_at(j.s), layout.scoring_s, layout.finish_s, race.model.drift_angle, j.contacts, j.hard_contacts])
        if recorder.enabled:
            lines.append("run %s · %d ticks" % [recorder.run_id, recorder._run_tick])
        var c: Dictionary = track.sequence_counters() if track.has_method("sequence_counters") else {}
        if not c.is_empty():
            lines.append("ordered sampling: %s" % JSON.stringify(c))
        lines.append("DNA %s · %s" % [track.dna_report.get("dna", ""), ("physical union · %d wall pieces" % int(track.wall_pieces)) if track.physical_union else
            ("walls %d built / %d skipped" % [int(track.get("walls_built")), int(track.get("walls_skipped"))])])
        if not unresolved.is_empty():
            lines.append("line limited by the swept body at %d stretches (white = official guide)" % unresolved.size())
        debug_label.text = "\n".join(lines)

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
    if race.has_meta("nti_ai_driver"):
        var ai: Dictionary = race.get_meta("nti_ai_driver")
        t.append("AI DRIVER RUN · %s · θ %s (trained on %s) · not the player's run, not recorded" % [ai.get("profile", ""), ai.get("verdict", ""), ai.get("trained_on", "-")])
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
