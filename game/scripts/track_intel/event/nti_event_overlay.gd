extends Node3D
class_name NitroEventOverlay
## NITRO TRACK INTELLIGENCE 1.0 · Phase B (#159): DRIFT LINE DEBUG VIEW layers drawn above the Phase A
## zone overlay (NitroZoneOverlay: five bands, boundaries, ticks). Separate, individually toggled parts:
##
##   judged      the judged zones of the CURRENT event (unchanged event_layout.gd output), outlined in
##               the event paint colours, so they can be compared with the real paint underneath
##   candidates  geometric manoeuvre candidates (dashed outline; not judged, not validated)
##   kerbs       circuit kerb strip inside the legal edge (production kerb constants)
##   markers     Event Validator issues as pins at their station (FAIL / WARN / INFO)
##   footprint   static body rectangle of the selected car at each judged zone: a scale and clearance
##               reference with no drift angle and no speed; NOT a pose and NOT a trajectory
##   labels      zone / candidate / issue labels (decluttered)
##
## Read-only: unshaded meshes and Label3D only; no collision, no physics, no writes. There is no
## trajectory layer: candidate / validated trajectories are NOT AVAILABLE until Phase D.

const GEOM = preload("res://scripts/track_intel/nti_geometry.gd")
const PAINT = preload("res://scripts/events/event_paint.gd")
const VALIDATOR = preload("res://scripts/track_intel/event/nti_event_validator.gd")

const PARTS: Array[String] = ["judged", "candidates", "kerbs", "markers", "footprint", "labels"]
## Judged kinds use the production event paint palette (event_paint.gd COLORS) so overlay and paint match;
## EXIT exists only as a geometric candidate.
const EXIT_COLOUR := Color("#9be15d")
const SEVERITY_COLOURS := {"FAIL": Color("#ff1744"), "WARN": Color("#ff9100"), "INFO": Color("#40c4ff")}
const KERB_COLOUR := Color("#35e0ff")
const FOOTPRINT_COLOUR := Color("#f5f5f5")
const OUTLINE_DARK := Color(0.04, 0.04, 0.05, 1.0)
const LIFT_FILL := 0.22
const LIFT_LINE := 0.24
const LIFT_TOP := 0.27

var result := {}
var geometry
var car := "e30"
var label_size := 1.0
var parts := {}

## `analysis` = NitroEventIntel.analyse(...) of the track this overlay sits on.
func setup(analysis: Dictionary, options := {}) -> void:
    result = analysis
    geometry = analysis.get("geometry")
    car = str(options.get("car", "e30"))
    label_size = float(options.get("label_size", 1.0))
    rebuild()

func rebuild() -> void:
    for c in get_children():
        remove_child(c)
        c.queue_free()
    parts.clear()
    if geometry == null or geometry.n < 2:
        return
    name = "NTI event overlay"
    var holder := Node3D.new()
    holder.name = "labels"
    _add_part("judged", _judged_mesh(holder))
    _add_part("candidates", _candidates_mesh(holder))
    _add_part("kerbs", _kerbs_mesh())
    _add_part("markers", _markers_mesh(holder))
    _add_part("footprint", _footprint_mesh(holder))
    add_child(holder)
    parts["labels"] = holder

static func kind_colour(kind: String) -> Color:
    return PAINT.COLORS[kind] if PAINT.COLORS.has(kind) else EXIT_COLOUR

func set_part_visible(part: String, on: bool) -> void:
    if parts.has(part):
        (parts[part] as Node3D).visible = on

func is_part_visible(part: String) -> bool:
    return parts.has(part) and (parts[part] as Node3D).visible

# ------------------------------------------------------------------ meshes

func _material(alpha := 1.0, priority := 4) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.vertex_color_use_as_albedo = true
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    if alpha < 1.0:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.render_priority = priority
    return m

func _add_part(label: String, mesh: ArrayMesh) -> void:
    var mi := MeshInstance3D.new()
    mi.name = label
    mi.mesh = mesh
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    parts[label] = mi

## World point at arc s (this direction; wraps on loops) and lateral offset (right positive).
func _at(s: float, offset: float, lift: float) -> Vector3:
    var f: Dictionary = geometry.frame_at(s)
    var p: Vector3 = f.position
    var r: Vector2 = f.right
    return Vector3(p.x + r.x * offset, p.y + lift, p.z + r.y * offset)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
    st.set_color(col)
    for v in [a, b, c, a, c, d]:
        st.add_vertex(v)

func _samples(a: float, b: float) -> PackedFloat32Array:
    var out := PackedFloat32Array([a])
    var step: float = geometry.step
    var s := (floorf(a / step) + 1.0) * step
    while s < b - 1.0e-4:
        out.append(s)
        s += step
    out.append(b)
    return out

## Filled strip [lo, hi] over a..b.
func _strip(st: SurfaceTool, a: float, b: float, lo: float, hi: float, col: Color, lift: float) -> void:
    var ss := _samples(a, b)
    for i in ss.size() - 1:
        _quad(st, _at(ss[i], lo, lift), _at(ss[i + 1], lo, lift), _at(ss[i + 1], hi, lift), _at(ss[i], hi, lift), col)

## Line of width w along offset `off` over a..b; dash = [on, off] metres or empty for solid.
func _rail(st: SurfaceTool, a: float, b: float, off: float, w: float, col: Color, lift: float, dash := Vector2.ZERO) -> void:
    var ss := _samples(a, b)
    for i in ss.size() - 1:
        if dash != Vector2.ZERO and fmod(ss[i] - a, dash.x + dash.y) >= dash.x:
            continue
        _quad(st, _at(ss[i], off - w * 0.5, lift), _at(ss[i + 1], off - w * 0.5, lift),
            _at(ss[i + 1], off + w * 0.5, lift), _at(ss[i], off + w * 0.5, lift), col)

func _cap(st: SurfaceTool, s: float, lo: float, hi: float, w: float, col: Color, lift: float) -> void:
    var t: Vector2 = geometry.frame_at(s).tangent
    var dv := Vector3(t.x, 0, t.y) * w * 0.5
    var p0 := _at(s, lo, lift)
    var p1 := _at(s, hi, lift)
    _quad(st, p0 - dv, p1 - dv, p1 + dv, p0 + dv, col)

func _finish(st: SurfaceTool, alpha: float, priority: int) -> ArrayMesh:
    # An empty part still gets one degenerate triangle, so every part exists and can be toggled.
    _quad(st, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Color(0, 0, 0, 0))
    var mesh := st.commit()
    mesh.surface_set_material(0, _material(alpha, priority))
    return mesh

func _judged_mesh(labels: Node3D) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var mapped := {}
    for m in result.get("mapped", []):
        mapped[str(m.id)] = m
    var order := 0
    for z in (result.get("layout", {}) as Dictionary).get("zones", []):
        var col: Color = kind_colour(str(z.kind))
        var a := float(z.a)
        var b := float(z.b)
        var lo := float(z.d) - float(z.band) * 0.5
        var hi := float(z.d) + float(z.band) * 0.5
        var fill := col
        fill.a = 0.30
        _strip(st, a, b, lo, hi, fill, LIFT_FILL)
        for off in [lo, hi]:
            _rail(st, a, b, off, 0.42, OUTLINE_DARK, LIFT_LINE)
            _rail(st, a, b, off, 0.24, col, LIFT_LINE + 0.01)
        for s in [a, b]:
            _cap(st, s, lo, hi, 0.42, OUTLINE_DARK, LIFT_LINE)
            _cap(st, s, lo, hi, 0.24, col, LIFT_LINE + 0.01)
        var m: Dictionary = mapped.get(str(z.id), {})
        var bands := "Z%d–Z%d" % [int(m.get("zone_mid_first", 0)), int(m.get("zone_mid_last", 0))] if not m.is_empty() else ""
        order += 1
        _label(labels, "%s %d · %s" % [str(z.kind), order, bands], _at((a + b) * 0.5, float(z.d), LIFT_TOP + 0.1), col, 1.0, 1)
    # Translucent fill (alpha < 1 enables blending) so the real event paint stays visible underneath.
    return _finish(st, 0.99, 6)

func _candidates_mesh(labels: Node3D) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var g = geometry
    var seen := {}
    for c in result.get("candidates", []):
        var col: Color = kind_colour(str(c.kind)).lightened(0.25)
        var a := float(c.a)
        var b := float(c.b)
        var mid_k: int = g.index_of_s(g.wrap_s((a + b) * 0.5))
        var e: PackedFloat32Array = g.zone_edges(mid_k)
        var lo: float = e[int(c.zone_lo) - 1]
        var hi: float = e[int(c.zone_hi)]
        # Inset so a candidate never hides the band edges; dashed 2 m on / 1.5 m off.
        _rail(st, a, b, lo + 0.3, 0.32, col, LIFT_LINE - 0.005, Vector2(2.0, 1.5))
        _rail(st, a, b, hi - 0.3, 0.32, col, LIFT_LINE - 0.005, Vector2(2.0, 1.5))
        if not seen.has(str(c.group)):
            seen[str(c.group)] = true
            _label(labels, "cand %s %s" % [str(c.group), "R" if int(c.turn) > 0 else "L"],
                _at(float(c.a), (lo + hi) * 0.5, LIFT_TOP), Color("#d9d9d9"), 0.8, 3, "candidates")
    return _finish(st, 1.0, 5)

func _kerbs_mesh() -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var g = geometry
    var strip: Vector2 = VALIDATOR.kerb_strip(str(g.road_style))
    if strip.x >= 0.0:
        for k in (g.n if g.closed else g.n - 1):
            if k % 3 == 2:
                continue
            var s0: float = g.s_of(k)
            var s1: float = s0 + g.step
            for side in [-1.0, 1.0]:
                for inset in [strip.x, strip.y]:
                    var e0: float = (g.right_legal[k] if side > 0 else -g.left_legal[k]) - side * inset
                    var j: int = g.idx(k + 1)
                    var e1: float = (g.right_legal[j] if side > 0 else -g.left_legal[j]) - side * inset
                    var a := _at(s0, e0, LIFT_LINE - 0.01)
                    var b := _at(s1, e1, LIFT_LINE - 0.01)
                    var r := Vector3(g.right(k).x, 0, g.right(k).y) * 0.12
                    _quad(st, a - r, b - r, b + r, a + r, KERB_COLOUR)
    return _finish(st, 1.0, 5)

func _markers_mesh(labels: Node3D) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var g = geometry
    var n_by := {"FAIL": 0, "WARN": 0, "INFO": 0}
    var issues: Array = (result.get("validation", {}) as Dictionary).get("issues", [])
    for it in issues:
        var sev := str(it.severity)
        n_by[sev] += 1
        # Map pins for located findings; mode notes and the per-zone wall-kiss note stay in the list.
        if str(it.code) in ["PRACTICE", "GUIDANCE", "WALL_KISS"]:
            continue
        var s := float(it.s_m)
        var k: int = g.index_of_s(g.wrap_s(s))
        var off: float = -g.left_legal[k] - 2.5 if sev == "FAIL" else (g.right_legal[k] + 2.5 if sev == "WARN" else -g.left_legal[k] - 4.5)
        var c := _at(s, off, LIFT_TOP)
        var size := 1.6 if sev != "INFO" else 1.0
        var col: Color = SEVERITY_COLOURS[sev]
        # Diamond with a dark rim, plus a thin leader to the road edge.
        for pass_ in [[size + 0.35, OUTLINE_DARK], [size, col]]:
            var h: float = pass_[0]
            _quad(st, c + Vector3(-h, 0, 0), c + Vector3(0, 0, -h), c + Vector3(h, 0, 0), c + Vector3(0, 0, h), pass_[1])
        var edge := _at(s, -g.left_legal[k] if off < 0.0 else g.right_legal[k], LIFT_TOP - 0.01)
        var dir := (edge - c)
        var nrm := Vector3(-dir.z, 0, dir.x).normalized() * 0.08
        _quad(st, c - nrm, edge - nrm, edge + nrm, c + nrm, col)
        if sev != "INFO":
            _label(labels, "%s%d %s" % [sev.substr(0, 1), n_by[sev], str(it.code)], c + Vector3(0, 0.1, -size * 1.6), col, 0.9, 0, "markers")
    return _finish(st, 1.0, 7)

func _footprint_mesh(labels: Node3D) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var b: Dictionary = VALIDATOR.body(car)
    var hl := float(b.length_m) * 0.5
    var hw := float(b.width_m) * 0.5
    var first := true
    for z in (result.get("layout", {}) as Dictionary).get("zones", []):
        var s := (float(z.a) + float(z.b)) * 0.5
        var d := float(z.d)
        var side := signf(d)
        # Outer body side on the band centre for OUTSIDE / CLIP, centred for INIT / FLICK. Zero drift angle.
        var centre_off := d - side * hw
        var f: Dictionary = geometry.frame_at(s)
        var t: Vector2 = f.tangent
        var fwd := Vector3(t.x, 0, t.y)
        var c := _at(s, centre_off, LIFT_TOP - 0.02)
        var rgt := Vector3(-t.y, 0, t.x)
        var corners := [c - fwd * hl - rgt * hw, c + fwd * hl - rgt * hw, c + fwd * hl + rgt * hw, c - fwd * hl + rgt * hw]
        var body_fill := FOOTPRINT_COLOUR
        body_fill.a = 0.35
        _quad(st, corners[0], corners[1], corners[2], corners[3], body_fill)
        for pass_ in [[0.24, OUTLINE_DARK, 0.004], [0.13, FOOTPRINT_COLOUR, 0.008]]:
            for e in 4:
                var p0: Vector3 = corners[e] + Vector3(0, pass_[2], 0)
                var p1: Vector3 = corners[(e + 1) % 4] + Vector3(0, pass_[2], 0)
                var nrm := (p1 - p0).cross(Vector3.UP).normalized() * float(pass_[0])
                _quad(st, p0 - nrm, p1 - nrm, p1 + nrm, p0 + nrm, pass_[1])
        var col := FOOTPRINT_COLOUR
        # Nose marker.
        _quad(st, c + fwd * (hl - 0.5) - rgt * 0.2, c + fwd * hl - rgt * 0.2, c + fwd * hl + rgt * 0.2, c + fwd * (hl - 0.5) + rgt * 0.2, col)
        if first:
            first = false
            _label(labels, "static body %s %.2f×%.2f m (no pose)" % [car, float(b.width_m), float(b.length_m)], c + rgt * (hw + 3.0), FOOTPRINT_COLOUR, 0.8, 2, "footprint")
    return _finish(st, 0.99, 8)

# ------------------------------------------------------------------ labels (same declutter as Phase A)

func _label(holder: Node3D, text: String, at: Vector3, col: Color, scale_: float, prio := 2, part := "judged") -> void:
    var l := Label3D.new()
    l.set_meta("part", part)
    l.set_meta("prio", prio)
    l.set_meta("order", holder.get_child_count())
    l.set_meta("rel", scale_)
    l.render_priority = 22
    l.outline_render_priority = 21
    l.text = text
    l.position = at
    l.rotation_degrees = Vector3(-90, 0, 0)
    l.pixel_size = 0.02 * label_size * scale_
    l.font_size = 64
    l.outline_size = 14
    l.modulate = col
    l.shaded = false
    l.double_sided = true
    l.no_depth_test = true
    holder.add_child(l)

## Glyph height in metres; overlapping labels hidden greedily (issues, zones, footprint, candidates).
## `taken` = screen-space rectangles (x, z metres) already used by other overlays' labels.
func set_label_height(metres: float, taken: Array[Rect2] = []) -> void:
    if not parts.has("labels"):
        return
    var items: Array[Label3D] = []
    for l in (parts["labels"] as Node3D).get_children():
        if l is Label3D:
            (l as Label3D).pixel_size = metres / 64.0 * float(l.get_meta("rel", 1.0))
            items.append(l)
    items.sort_custom(func(a: Label3D, b: Label3D) -> bool:
        var pa := int(a.get_meta("prio", 2))
        var pb := int(b.get_meta("prio", 2))
        return pa < pb if pa != pb else int(a.get_meta("order", 0)) < int(b.get_meta("order", 0)))
    var placed: Array[Rect2] = taken.duplicate()
    for l in items:
        # A label follows its layer: hidden layer, hidden label.
        if not is_part_visible(str(l.get_meta("part", "judged"))):
            l.visible = false
            continue
        var h: float = metres * float(l.get_meta("rel", 1.0))
        var w: float = h * 0.56 * float(l.text.length())
        var r := Rect2(l.position.x - w * 0.5, l.position.z - h * 0.5, w, h).grow(h * 0.15)
        var free := true
        for q in placed:
            if q.intersects(r):
                free = false
                break
        l.visible = free
        if free:
            placed.append(r)
