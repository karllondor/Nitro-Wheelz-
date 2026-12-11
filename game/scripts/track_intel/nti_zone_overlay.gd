extends Node3D
class_name NitroZoneOverlay
## NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): basic READ-ONLY debug view of a
## NitroTrackGeometry drawn on the actual road: the five lateral bands Z1..Z5, the legal edges by
## boundary type (hard / soft / virtual), station ticks, travel-direction chevrons, start / finish,
## crossing stations and corner apexes. Unshaded, no shadows, no collision objects, no physics:
## adding or removing it never changes the track, the car, the event paint or any score.
## Toggle with `visible` (or set_layer_visible for one part).

const GEOM = preload("res://scripts/track_intel/nti_geometry.gd")

## Z1 (left) .. Z5 (right): left warm, centre neutral, right cool. Deliberately different from the
## event paint palette (event_paint.gd COLORS) so the two can never be confused.
const ZONE_COLOURS: Array[Color] = [Color("#d7263d"), Color("#f49d37"), Color("#efe9d8"), Color("#3f88c5"), Color("#1b3b8b")]
const BOUNDARY_COLOURS: Array[Color] = [Color("#ff2a2a"), Color("#ffffff"), Color("#ff4fd8"), Color("#9a9a9a")]
const HARD_FACE_COLOUR := Color("#7a0000")
const CROSSING_COLOUR := Color("#ffe14d")
const LIFT_M := 0.12          # above asphalt (0.05) and event paint (<= 0.081)
const BAND_ALPHA := 0.55

var geometry
var band_alpha := BAND_ALPHA
var tick_every_m := 25.0
var label_every_m := 100.0
var label_size := 1.0
var show_labels := true
var parts := {}

func setup(g, options := {}) -> void:
    geometry = g
    band_alpha = float(options.get("band_alpha", BAND_ALPHA))
    tick_every_m = float(options.get("tick_every_m", 25.0))
    label_every_m = float(options.get("label_every_m", 100.0))
    label_size = float(options.get("label_size", 1.0))
    show_labels = bool(options.get("labels", true))
    rebuild()

## Keep labels legible at any zoom: glyph cell height in metres (a top-down view passes a share of
## its visible extent). Only Label3D sizes change; positions and every mesh stay as built.
## Overlapping labels are hidden greedily (start, then corners, then distances; ties in build order),
## so the result is deterministic and zooming in brings them back.
func set_label_height(metres: float) -> void:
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
    var placed: Array[Rect2] = []
    for l in items:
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

func set_layer_visible(part: String, on: bool) -> void:
    if parts.has(part):
        (parts[part] as Node3D).visible = on

func rebuild() -> void:
    for c in get_children():
        remove_child(c)
        c.queue_free()
    parts.clear()
    if geometry == null or geometry.n < 2:
        return
    name = "NTI zone overlay"
    _add_part("bands", _bands_mesh())
    _add_part("edges", _edges_mesh())
    _add_part("ticks", _ticks_mesh())
    _add_part("crossing", _crossing_mesh())
    if show_labels:
        var labels := Node3D.new()
        labels.name = "labels"
        add_child(labels)
        parts["labels"] = labels
        _labels(labels)

func _material(alpha := 1.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.vertex_color_use_as_albedo = true
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    if alpha < 1.0:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.no_depth_test = false
    m.render_priority = 2
    return m

func _add_part(label: String, mesh: ArrayMesh) -> void:
    var mi := MeshInstance3D.new()
    mi.name = label
    mi.mesh = mesh
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    parts[label] = mi

func _segs() -> int:
    return geometry.n if geometry.closed else geometry.n - 1

func _p(k: int, offset: float, lift := LIFT_M) -> Vector3:
    var g = geometry
    var i: int = g.idx(k)
    var r: Vector2 = g.right(i)
    return Vector3(g.x[i] + r.x * offset, g.y[i] + lift, g.z[i] + r.y * offset)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
    st.set_color(col)
    st.add_vertex(a)
    st.add_vertex(b)
    st.add_vertex(c)
    st.add_vertex(a)
    st.add_vertex(c)
    st.add_vertex(d)

func _bands_mesh() -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var g = geometry
    for k in _segs():
        var e0: PackedFloat32Array = g.zone_edges(k)
        var e1: PackedFloat32Array = g.zone_edges(k + 1)
        for j in GEOM.ZONE_COUNT:
            var col: Color = ZONE_COLOURS[j]
            col.a = band_alpha
            # 6 cm dark separator inside each band edge keeps the five bands readable from above.
            _quad(st, _p(k, e0[j] + 0.03), _p(k + 1, e1[j] + 0.03), _p(k + 1, e1[j + 1] - 0.03), _p(k, e0[j + 1] - 0.03), col)
    var mesh := st.commit()
    mesh.surface_set_material(0, _material(band_alpha))
    return mesh

func _edges_mesh() -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var g = geometry
    for k in _segs():
        var j: int = g.idx(k + 1)
        for side in [-1, 1]:
            var t: int = g.left_type[k] if side < 0 else g.right_type[k]
            var a: float = -g.left_legal[k] if side < 0 else g.right_legal[k]
            var b: float = -g.left_legal[j] if side < 0 else g.right_legal[j]
            var col: Color = BOUNDARY_COLOURS[t]
            # Soft / virtual edges are dashed (2 m on, 1 m off), hard edges solid.
            if t != GEOM.B_HARD and int(floor(g.s_of(k) / 1.0)) % 3 == 2:
                continue
            var w := 0.30
            _quad(st, _p(k, a, 0.14), _p(k + 1, b, 0.14), _p(k + 1, b - side * w, 0.14), _p(k, a - side * w, 0.14), col)
            var hard: float = g.left_hard[k] if side < 0 else g.right_hard[k]
            var hard2: float = g.left_hard[j] if side < 0 else g.right_hard[j]
            if hard >= 0.0 and hard2 >= 0.0 and absf(hard - (absf(a))) > 0.05:
                _quad(st, _p(k, hard * side, 0.15), _p(k + 1, hard2 * side, 0.15),
                    _p(k + 1, hard2 * side - side * 0.12, 0.15), _p(k, hard * side - side * 0.12, 0.15), HARD_FACE_COLOUR)
    var mesh := st.commit()
    mesh.surface_set_material(0, _material())
    return mesh

func _ticks_mesh() -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var g = geometry
    var every := maxi(1, int(round(tick_every_m / g.step)))
    for k in range(0, g.n, every):
        var e: PackedFloat32Array = g.zone_edges(k)
        var major: bool = fmod(g.s_of(k) + 0.01, label_every_m) < g.step
        var w := 0.5 if major else 0.25
        var t: Vector2 = g.tangent(k)
        var a := _p(k, e[0], 0.16)
        var b := _p(k, e[GEOM.ZONE_COUNT], 0.16)
        var dv := Vector3(t.x, 0, t.y) * w * 0.5
        _quad(st, a - dv, b - dv, b + dv, a + dv, Color(0.05, 0.05, 0.05, 1.0) if not major else Color(1, 1, 1, 1))
    # Travel-direction chevrons on Z3 every 50 m.
    var chev := maxi(1, int(round(50.0 / g.step)))
    for k in range(chev / 2, g.n, chev):
        var c := _p(k, g.zone_centre(k, 3), 0.17)
        var t2: Vector2 = g.tangent(k)
        var f := Vector3(t2.x, 0, t2.y)
        var r := Vector3(-t2.y, 0, t2.x)
        var size: float = clampf(g.legal_width(k) * 0.12, 0.8, 3.0)
        for side in [-1.0, 1.0]:
            var tip := c + f * size
            var tail: Vector3 = c - f * size * 0.6 + r * float(side) * size
            var dn: Vector3 = (tip - tail).normalized().cross(Vector3.UP) * 0.18 * size
            _quad(st, tail - dn, tip - dn, tip + dn, tail + dn, Color(0.08, 0.08, 0.08, 1.0))
    # Start (green) and finish (chequer white) bars across the legal width.
    for item in [[g.start_s, Color("#22c55e")], [g.finish_s, Color("#ffffff")]]:
        if not g.closed or item[0] == g.start_s:
            var k2: int = g.index_of_s(float(item[0]))
            var e2: PackedFloat32Array = g.zone_edges(k2)
            var t3: Vector2 = g.tangent(k2)
            var dv2 := Vector3(t3.x, 0, t3.y) * 0.6
            _quad(st, _p(k2, e2[0], 0.18) - dv2, _p(k2, e2[5], 0.18) - dv2, _p(k2, e2[5], 0.18) + dv2,
                _p(k2, e2[0], 0.18) + dv2, item[1])
    var mesh := st.commit()
    mesh.surface_set_material(0, _material())
    return mesh

func _crossing_mesh() -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var g = geometry
    var any := false
    for k in g.n:
        if (g.flags[k] & GEOM.F_CROSSING) == 0 or k % 2 == 1:
            continue
        any = true
        var c := _p(k, 0.0, 0.19)
        var t: Vector2 = g.tangent(k)
        var f := Vector3(t.x, 0, t.y) * 0.35
        var r := Vector3(-t.y, 0, t.x) * 0.35
        _quad(st, c - f - r, c + f - r, c + f + r, c - f + r, CROSSING_COLOUR)
    if not any:
        _quad(st, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Color(0, 0, 0, 0))
    var mesh := st.commit()
    mesh.surface_set_material(0, _material())
    return mesh

func _labels(holder: Node3D) -> void:
    var g = geometry
    var every := maxi(1, int(round(label_every_m / g.step)))
    for k in range(0, g.n, every):
        var e: PackedFloat32Array = g.zone_edges(k)
        _label(holder, "%d m" % roundi(g.s_of(k)), _p(k, e[GEOM.ZONE_COUNT] + 3.0 * label_size, 0.3), Color.WHITE, 1.0, 0 if k == 0 else 2)
    for c in g.corner_runs():
        var k2: int = g.index_of_s(float(c.apex_s))
        var inside: float = g.zone_centre(k2, 5 if int(c.dir) > 0 else 1)
        _label(holder, "%s %s R%d" % [c.id, "R" if int(c.dir) > 0 else "L", roundi(float(c.min_radius_m))],
            _p(k2, inside + float(c.dir) * 5.0 * label_size, 0.3), Color("#ffe14d"), 1.2, 1)

## prio: 0 start, 1 corner, 2 station distance (lower survives decluttering).
func _label(holder: Node3D, text: String, at: Vector3, col: Color, scale_: float, prio := 2) -> void:
    var l := Label3D.new()
    l.set_meta("prio", prio)
    l.set_meta("order", holder.get_child_count())
    # Drawn after the translucent bands (otherwise the bands tint the glyphs they overlap).
    l.render_priority = 20
    l.outline_render_priority = 19
    l.text = text
    l.position = at
    l.rotation_degrees = Vector3(-90, 0, 0)
    l.pixel_size = 0.02 * label_size * scale_
    l.set_meta("rel", scale_)
    l.font_size = 64
    l.outline_size = 12
    l.modulate = col
    l.shaded = false
    l.double_sided = true
    l.no_depth_test = true
    holder.add_child(l)
