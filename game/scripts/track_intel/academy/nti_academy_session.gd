extends Node
## #160 Phase C · REF LAB 1.4 · DRIVER ACADEMY overlay on the real Drift Park (free drive).
##
## Scene: res://scenes/labs/nti_ref_academy.tscn (nti_ref_race.gd root + this child). The Park, the car,
## its physics, cameras, donuts, eights, route, logo, paint, props, repair and LAN are the production ones,
## untouched. This node only DRAWS the active exercise (one at a time) from academy_layout.json and judges
## it with the VIRTUAL boundary (nti_academy_boundary.gd): a breach marks the run INVALID, nothing is ever
## pushed, blocked or collided. No new physical obstacle, no persistent progression.

const BOUNDARY = preload("res://scripts/track_intel/academy/nti_academy_boundary.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME = preload("res://scripts/ui/v2/nw_theme.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
## REF LAB 1.9 PHYSICS LAB: the owner's physics variant (STOCK by default) on the Academy car too
const PHYS = preload("res://scripts/track_intel/physics/nti_lab_physics.gd")
var physics_lab := {}
const LAYOUT_PATH := "res://scripts/track_intel/academy/academy_layout.json"
const SETTING_EXERCISE := "nitro/ref_lab/academy_exercise"

const FILL := Color(1.0, 0.55, 0.1, 0.16)
const EDGE := Color(1, 1, 1, 0.95)
const CENTRE := Color(1.0, 0.88, 0.3, 0.9)
const WALL_A := Color("#ff3b3b")
const WALL_B := Color(1, 1, 1)
const START := Color("#2bd46b")
const LIFT := 0.06
const ARM_M := 0.8           # the run starts once the car is this far down the corridor
const LOST_M := 25.0         # further than this from the corridor: OFF COURSE (run void)

var race: Node = null
var data := {}
var exercises: Array = []
var current := 0
var boundary = null
var overlay: Node3D = null
var built := false

## run state: "TO START" -> "RUNNING" -> "DONE" (or "OFF COURSE")
var state := "TO START"
var run_t := 0.0
var angle_sum := 0.0
var angle_n := 0
var angle_max := 0.0
var speed_sum := 0.0
var last_result := {}

var hud_layer: CanvasLayer
var hud_panel: PanelContainer
var title_label: Label
var status_label: Label
var stats_label: Label
var buttons: Array = []
var _hud_clock := 0.0

func _ready() -> void:
    var f := FileAccess.open(LAYOUT_PATH, FileAccess.READ)
    if f != null:
        var parsed = JSON.parse_string(f.get_as_text())
        if parsed is Dictionary:
            data = parsed
            exercises = data.get("exercises", [])
    var want := str(ProjectSettings.get_setting(SETTING_EXERCISE, ""))
    for i in exercises.size():
        if str(exercises[i].get("id", "")) == want:
            current = i

static func load_layout() -> Dictionary:
    var f := FileAccess.open(LAYOUT_PATH, FileAccess.READ)
    if f == null:
        return {}
    var parsed = JSON.parse_string(f.get_as_text())
    return parsed if parsed is Dictionary else {}

func exercise() -> Dictionary:
    return exercises[current] if current >= 0 and current < exercises.size() else {}

func _process(delta: float) -> void:
    if race == null:
        race = get_parent()
    if not built:
        if race != null and race.get("venue_ready") and race.get("model") != null and not exercises.is_empty():
            _build()
        return
    _hud_clock += delta
    if _hud_clock >= 0.1:
        _hud_clock = 0.0
        _update_hud()

func _physics_process(delta: float) -> void:
    if not built or boundary == null:
        return
    tick(delta)

## One judging tick from the real car state (also called by tests).
func tick(delta: float) -> void:
    var m = race.model
    var pos: Vector2 = m.position
    var hl: float = 2.0
    var hw: float = 0.9
    if race.track != null and race.track.get("body_half_length") != null and float(race.track.body_half_length) > 0.0:
        hl = float(race.track.body_half_length)
        hw = float(race.track.body_half_width)
    var pr: Dictionary = boundary.project(pos)
    var dist: float = float(pr.get("dist", INF))
    match state:
        "TO START", "DONE", "OFF COURSE":
            # arm when the car is inside the corridor near the start and moving forward along it
            if dist <= float(boundary.half_width) and float(pr.get("s", 1e9)) <= ARM_M + 6.0 and float(pr.get("s", 0.0)) >= ARM_M \
                    and m.velocity.length() > 1.0:
                _begin_run(int(pr.get("index", 0)))
        "RUNNING":
            run_t += delta
            var st: Dictionary = boundary.update(run_t, pos, m.heading, hl, hw)
            var a: float = absf(float(m.drift_angle))
            angle_max = maxf(angle_max, a)
            angle_sum += a
            speed_sum += m.velocity.length()
            angle_n += 1
            if dist > LOST_M:
                state = "OFF COURSE"
                last_result = _result("OFF COURSE")
            elif float(st.get("s", 0.0)) >= boundary.length() - 0.6:
                state = "DONE"
                last_result = _result("VALID" if boundary.valid else "INVALID")

func _begin_run(index: int) -> void:
    boundary.reset(index)
    state = "RUNNING"
    run_t = 0.0
    angle_sum = 0.0
    angle_n = 0
    angle_max = 0.0
    speed_sum = 0.0
    last_result = {}

func _result(verdict: String) -> Dictionary:
    var r := {"exercise": str(exercise().get("id", "")), "verdict": verdict, "time_s": snappedf(run_t, 0.01),
        "mean_angle_deg": snappedf(angle_sum / maxf(1.0, angle_n), 0.1), "max_angle_deg": snappedf(angle_max, 0.1),
        "mean_speed_kmh": snappedf(speed_sum / maxf(1.0, angle_n) * 3.6, 0.1), "breach": boundary.breach}
    if int(boundary.virtual_wall_side) != 0:
        r["best_clip_m"] = snappedf(boundary.best_clip_m, 0.01) if boundary.best_clip_m < INF else -1.0
        r["clip_samples"] = boundary.clip_samples
    return r

# ------------------------------------------------------------------ build

func _build() -> void:
    built = true
    physics_lab = PHYS.apply(race.model, PHYS.current())
    race.set_meta("nti_physics_lab", physics_lab)
    overlay = Node3D.new()
    overlay.name = "Academy exercise overlay (LAB, no collision)"
    race.add_child(overlay)
    _build_hud()
    select(current, true)
    if race.get("touch") != null:
        var prev: Callable = race.touch.panel_hit
        race.touch.panel_hit = func(p: Vector2) -> bool:
            return _hud_hit(p) or (prev.is_valid() and bool(prev.call(p)))

func select(index: int, move_car := true) -> void:
    if exercises.is_empty():
        return
    current = posmod(index, exercises.size())
    var e := exercise()
    ProjectSettings.set_setting(SETTING_EXERCISE, str(e.get("id", "")))
    var pts := PackedVector2Array()
    for p in e.get("centreline", []):
        pts.append(Vector2(float(p[0]), float(p[1])))
    boundary = BOUNDARY.new()
    boundary.setup(pts, float(e.get("width_m", 12.0)), false, int(e.get("virtual_wall_side", 0)))
    var cw: Array = e.get("clip_window_m", [])
    if cw.size() == 2:
        boundary.clip_window_m = Vector2(float(cw[0]), float(cw[1]))
    _draw_exercise(pts, e)
    state = "TO START"
    last_result = {}
    if move_car:
        to_start()
    _update_hud()

## Park recovery pattern: the car stands still on the start line, facing down the corridor.
func to_start() -> void:
    var e := exercise()
    if e.is_empty() or race == null or race.get("model") == null:
        return
    var st: Array = e.get("start", [0, 0])
    var h := deg_to_rad(float(e.get("start_heading_deg", 0.0)))
    race.model.reset(Vector2(float(st[0]), float(st[1])), h)
    race.car_y = 0.0
    race.car_y_vel = 0.0
    race.had_skid = false
    if race.has_method("_snap_cameras"):
        race._snap_cameras()
    state = "TO START"
    boundary.reset(0)

func _y(p: Vector2, lift: float) -> Vector3:
    return Vector3(p.x, lift, p.y)

func _material() -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.vertex_color_use_as_albedo = true
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.disable_receive_shadows = true
    return m

func _mesh(label: String, st: SurfaceTool) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.name = label
    mi.mesh = st.commit()
    mi.material_override = _material()
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    overlay.add_child(mi)
    return mi

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
    for v in [a, b, c, a, c, d]:
        st.set_color(col)
        st.add_vertex(v)

func _normal(pts: PackedVector2Array, i: int) -> Vector2:
    var a: Vector2 = pts[maxi(i - 1, 0)]
    var b: Vector2 = pts[mini(i + 1, pts.size() - 1)]
    var t := (b - a).normalized()
    return Vector2(-t.y, t.x)   # right of travel (x east, z south)

## A strip between lateral offsets d0..d1 (right of travel positive) for stations [i0, i1).
func _strip(st: SurfaceTool, pts: PackedVector2Array, d0: float, d1: float, lift: float, col_fn: Callable) -> void:
    for i in range(pts.size() - 1):
        var n0 := _normal(pts, i)
        var n1 := _normal(pts, i + 1)
        var col: Color = col_fn.call(i)
        if col.a <= 0.0:
            continue
        _quad(st, _y(pts[i] + n0 * d0, lift), _y(pts[i + 1] + n1 * d0, lift), _y(pts[i + 1] + n1 * d1, lift), _y(pts[i] + n0 * d1, lift), col)

func _draw_exercise(pts: PackedVector2Array, e: Dictionary) -> void:
    for c in overlay.get_children():
        overlay.remove_child(c)
        c.queue_free()
    var hw: float = float(e.get("width_m", 12.0)) * 0.5
    var wall: int = int(e.get("virtual_wall_side", 0))
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    _strip(st, pts, -hw, hw, LIFT, func(_i): return FILL)
    _mesh("Corridor (virtual)", st)
    st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for side in [-1, 1]:
        if side == wall:
            continue
        _strip(st, pts, side * hw - 0.15, side * hw + 0.15, LIFT + 0.01, func(_i): return EDGE)
    # dashed centreline: 2 m on, 2 m off
    _strip(st, pts, -0.12, 0.12, LIFT + 0.01, func(i): return CENTRE if ((i >> 2) & 1) == 0 else Color(0, 0, 0, 0))
    _mesh("Edges and centreline", st)
    if wall != 0:
        # VIRTUAL wall: red / white 1 m blocks on the outer edge and a low see-through curtain. No collision.
        st = SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        _strip(st, pts, wall * hw - 0.25 * wall, wall * hw + 0.25 * wall, LIFT + 0.02,
            func(i): return WALL_A if ((i >> 1) & 1) == 0 else WALL_B)
        for i in range(pts.size() - 1):
            var p0: Vector2 = pts[i] + _normal(pts, i) * hw * wall
            var p1: Vector2 = pts[i + 1] + _normal(pts, i + 1) * hw * wall
            var col := Color(WALL_A.r, WALL_A.g, WALL_A.b, 0.28)
            _quad(st, _y(p0, LIFT), _y(p1, LIFT), _y(p1, 0.7), _y(p0, 0.7), col)
        _mesh("VIRTUAL wall (overlay, no collision)", st)
        # clip window guide: 0.25-1.0 m inside the virtual wall
        st = SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        _strip(st, pts, wall * (hw - 1.0), wall * (hw - 0.25), LIFT + 0.015, func(_i): return Color(1, 0.88, 0.3, 0.35))
        _mesh("Clip window 0.25-1.0 m", st)
    # start (green) and finish (chequered) lines
    st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var n_s := _normal(pts, 0)
    var t_s: Vector2 = (pts[1] - pts[0]).normalized()
    _quad(st, _y(pts[0] - n_s * hw, LIFT + 0.02), _y(pts[0] + n_s * hw, LIFT + 0.02),
        _y(pts[0] + n_s * hw + t_s * 0.8, LIFT + 0.02), _y(pts[0] - n_s * hw + t_s * 0.8, LIFT + 0.02), START)
    var last := pts.size() - 1
    var n_f := _normal(pts, last)
    var t_f: Vector2 = (pts[last] - pts[last - 1]).normalized()
    var cells := int(ceil(hw * 2.0))
    for k in range(cells):
        for r in range(2):
            var d0 := -hw + float(k) * (2.0 * hw / cells)
            var d1 := d0 + 2.0 * hw / cells
            var col := Color(1, 1, 1) if (k + r) % 2 == 0 else Color(0.05, 0.05, 0.05)
            var b0: Vector2 = pts[last] - t_f * (r + 1) * 0.6
            var b1: Vector2 = pts[last] - t_f * r * 0.6
            _quad(st, _y(b0 + n_f * d0, LIFT + 0.02), _y(b1 + n_f * d0, LIFT + 0.02), _y(b1 + n_f * d1, LIFT + 0.02), _y(b0 + n_f * d1, LIFT + 0.02), col)
    _mesh("Start and finish", st)
    var l := Label3D.new()
    l.name = "Exercise label"
    l.text = str(e.get("label", ""))
    l.font = T.FONT_BOLD
    l.font_size = 64
    l.pixel_size = 0.03
    l.outline_size = 12
    l.outline_modulate = Color(0, 0, 0, 0.9)
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.no_depth_test = true
    l.position = Vector3(pts[0].x, 2.6, pts[0].y)
    overlay.add_child(l)

# ------------------------------------------------------------------ HUD

func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    hud_layer.layer = 21
    hud_layer.name = "Academy HUD"
    add_child(hud_layer)
    hud_panel = PanelContainer.new()
    hud_panel.name = "Academy card"
    hud_panel.theme_type_variation = "NWGlass"
    hud_layer.add_child(hud_panel)
    var box := VBoxContainer.new()
    hud_panel.add_child(box)
    title_label = UI.label("", "NWData")
    title_label.name = "Exercise"
    box.add_child(title_label)
    status_label = UI.label("", "NWCaps", true)
    status_label.name = "Status"
    box.add_child(status_label)
    stats_label = UI.label("", "NWSmall", true)
    stats_label.name = "Stats"
    box.add_child(stats_label)
    var pv: String = str(physics_lab.get("variant", "A"))
    var phys := UI.label("PHYSICS " + PHYS.label(pv) + ("" if pv == "A" else " · LAB"), "NWSmall")
    phys.name = "Physics variant"
    phys.add_theme_color_override("font_color", T.MUTED if pv == "A" else Color("#ffe14d"))
    box.add_child(phys)
    var row := HBoxContainer.new()
    row.name = "Buttons"
    box.add_child(row)
    for it in [["◀", func(): select(current - 1)], ["TO START", func(): to_start()], ["▶", func(): select(current + 1)]]:
        var b := Button.new()
        b.text = str(it[0])
        b.name = "Academy " + str(it[0])
        b.theme_type_variation = "NWSegment"
        b.focus_mode = Control.FOCUS_NONE
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.pressed.connect(it[1])
        row.add_child(b)
        buttons.append(b)
    get_viewport().size_changed.connect(_layout_hud)
    _layout_hud()

func _layout_hud() -> void:
    if hud_panel == null:
        return
    var L: Dictionary = T.layout(get_viewport())
    var u: float = float(L.u)
    hud_panel.theme = THEME.build(u, bool(L.mobile))
    var m: Dictionary = STYLE.live_metrics(get_viewport())
    var header: Rect2 = m["header"]
    var w: float = minf(maxf(header.size.x, 300.0 * u), 460.0 * u)
    hud_panel.custom_minimum_size = Vector2(w, 0)
    hud_panel.position = Vector2(header.position.x, header.end.y + float(L.gap))
    for b in buttons:
        b.custom_minimum_size = Vector2(0, float(L.target))
    hud_panel.reset_size()

func _hud_hit(p: Vector2) -> bool:
    return hud_panel != null and hud_panel.visible and hud_panel.get_global_rect().has_point(p)

func status_text() -> String:
    match state:
        "RUNNING":
            return "RUNNING · " + ("VALID" if boundary.valid else "INVALID · " + str(boundary.breach.get("body_point", "")).to_upper().replace("_", " ") + " OVER THE LINE")
        "DONE":
            return "FINISHED · " + str(last_result.get("verdict", ""))
        "OFF COURSE":
            return "OFF COURSE · TAP TO START"
    return "DRIVE THROUGH THE GREEN START LINE"

func _update_hud() -> void:
    if title_label == null:
        return
    var e := exercise()
    title_label.text = "ACADEMY %d/%d · %s" % [current + 1, exercises.size(), str(e.get("title", ""))]
    status_label.text = status_text()
    var bad: bool = (state == "RUNNING" and not boundary.valid) or (state == "DONE" and str(last_result.get("verdict", "")) != "VALID") or state == "OFF COURSE"
    status_label.theme_type_variation = "NWError" if bad else "NWCaps"
    var m = race.model
    var lines: Array = []
    if state == "RUNNING":
        lines.append("PROGRESS %d%% · ANGLE %d° · %d KM/H" % [int(100.0 * boundary.s / maxf(1.0, boundary.length())),
            int(absf(float(m.drift_angle))), int(m.velocity.length() * 3.6)])
    elif not last_result.is_empty():
        lines.append("TIME %.2f s · MEAN ANGLE %.0f° · MAX %.0f° · %.0f KM/H" % [float(last_result.time_s),
            float(last_result.mean_angle_deg), float(last_result.max_angle_deg), float(last_result.mean_speed_kmh)])
    else:
        lines.append(str(e.get("goal", "")).to_upper())
    if int(e.get("virtual_wall_side", 0)) != 0 and boundary.best_clip_m < INF:
        lines.append("CLOSEST TO THE VIRTUAL WALL %.2f m (TARGET 0.25-1.00)" % boundary.best_clip_m)
    stats_label.text = "\n".join(lines)
