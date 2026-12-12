extends NitroDriftTrack
class_name NtiReferenceTrack
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · LAB track for the seven official 2026 reference layouts.
##
## The road is the production NitroDriftTrack built from a Node-Editor track file (schema 1, open
## route, per-knot widths) by the production Track DNA compiler. Three LAB-only additions, nothing in
## the production class changes:
##  1. SHARED ASPHALT. Mondello (the last loop rejoins the entry) and Warsaw (figure eight with a
##     crossing, OZ1/OZ7 and scoring start/finish on the same asphalt) are not single corridors. The
##     DNA compiler rightly rejects them as games tracks. When - and only when - the track's reference
##     layout DECLARES shared asphalt, the same DNA sampler is used and every DNA rule is still checked
##     except "corridors overlap / self-intersection", which is reported (dna_report) instead.
##  2. ORDERED PROGRESS. sample_info() of the driven car follows the route in order (a hint window
##     around the previous match), never jumps to another pass of the same asphalt; other queries
##     (cameras, marks) keep the production global nearest-point behaviour.
##  3. NO PHANTOM BARRIER. A wall contact is only real where no other part of the route covers the
##     asphalt; walls are drawn only there.
## Physics, car model, cameras, replay format and scoring code are the production ones.

const REF_LAYOUT = preload("res://scripts/track_intel/reference/nti_reference_layout.gd")
const SEQ_BACK: int = 40         # samples searched behind the hint
const SEQ_AHEAD: int = 80        # samples searched ahead of the hint
const SEQ_FOLLOW_M: float = 4.0  # a query this close to the followed car is "the car"
const SEQ_TELEPORT_M: float = 25.0
const OTHER_EXCLUDE_M: float = 45.0

var layout: RefCounted = null          # NtiReferenceLayout bound to the compiled route
var dna_report: Dictionary = {}
var shared_asphalt: bool = false
var follow: Object = null              # the drive model whose queries are ordered (optional)
var _seq_hint: int = -1
var _seq_last: Vector2 = Vector2.INF
var ordered_queries: int = 0
var global_queries: int = 0
var _marks: Dictionary = {}           # official start / scoring start / finish marks of the layout

func build() -> void:
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(track_data_path)) if FileAccess.file_exists(track_data_path) else null
    if not (raw is Dictionary):
        track_valid = false
        validation_errors = PackedStringArray(["Reference track file missing or not JSON: " + track_data_path])
        return
    road_style = str(raw.get("road_style", "road"))
    event_mode = ""            # production Club/Pro event judging stays off: the LAB judge is separate
    var lay_path: String = track_data_path.get_base_dir().path_join(str((raw.get("nti_reference", {}) as Dictionary).get("layout", "")))
    var lay_raw: Dictionary = REF_LAYOUT.read(lay_path)
    _marks = lay_raw.get("marks", {})
    shared_asphalt = not (lay_raw.get("shared_asphalt", []) as Array).is_empty()
    var compiled: Dictionary = compile_reference(raw, shared_asphalt)
    dna_report = compiled.get("dna_report", {})
    _apply_compiled(compiled)
    if track_valid:
        layout = REF_LAYOUT.new()
        layout.bind(lay_raw, self)

## Production DNA first. Only a layout that declares shared asphalt may fall back to the relaxed
## check (same sampler, same width / spacing / radius / length rules, overlaps reported).
static func compile_reference(raw: Dictionary, allow_shared: bool) -> Dictionary:
    var c: Dictionary = DNA.compile(raw)
    if bool(c.get("ok", false)):
        c["dna_report"] = {"dna": "PASS", "errors": [], "relaxed": false}
        return c
    var dna_errors: Array = Array(c.get("errors", PackedStringArray()))
    if not allow_shared:
        c["dna_report"] = {"dna": "FAIL", "errors": dna_errors, "relaxed": false}
        return c
    var errors := PackedStringArray()
    var pts: Array[Vector2] = []
    for item in raw.get("control_points", []):
        pts.append(Vector2(float(item[0]), float(item[1])))
    if pts.size() < 4 or bool(raw.get("closed", false)) or str(raw.get("topology", "")) != "open":
        errors.append("Reference compile needs an open route with at least four knots")
    for i in range(pts.size() - 1):
        if pts[i].distance_to(pts[i + 1]) < 8.0:
            errors.append("Duplicate or too-close control points at %d" % i)
            break
    var widths := PackedFloat32Array()
    for w in raw.get("widths_m", []):
        if float(w) < 12.0 or float(w) > 34.0:
            errors.append("Road width outside 12–34 m")
            break
        widths.append(float(w))
    if widths.size() != pts.size():
        errors.append("Width profile must equal control point count")
    if not errors.is_empty():
        return {"ok": false, "errors": errors, "dna_report": {"dna": "FAIL", "errors": dna_errors, "relaxed": true}}
    var curve: Dictionary = DNA.sample_curve_open(pts, widths)
    var center: Array[Vector2] = curve["centerline"]
    var hw: PackedFloat32Array = curve["halfwidths"]
    for i in range(2, center.size() - 2):
        var a: Vector2 = center[i - 2]
        var b: Vector2 = center[i]
        var cc: Vector2 = center[i + 2]
        var cross: float = absf((b - a).cross(cc - a))
        if cross > 0.00001:
            var radius: float = a.distance_to(b) * b.distance_to(cc) * cc.distance_to(a) / (2.0 * cross)
            if radius < maxf(DNA.MIN_RADIUS_M, hw[i] + 2.0):
                errors.append("Curve radius %.1f m too small at sample %d" % [radius, i])
                break
    if float(curve["length_metres"]) < 150.0:
        errors.append("Open route shorter than 150 m")
    var relaxed: Array = []
    for e in dna_errors:
        var s := str(e)
        if s.begins_with("Road corridors overlap") or s.begins_with("Self-intersecting"):
            relaxed.append(s)
        else:
            errors.append(s)
    return {"ok": errors.is_empty(), "errors": errors,
        "centerline": center, "left_edge": curve["left_edge"], "right_edge": curve["right_edge"],
        "halfwidths": hw, "arc_lengths": curve["arc_lengths"], "length_metres": float(curve["length_metres"]),
        "track_id": str(raw.get("id", "unnamed")), "track_name": str(raw.get("name", raw.get("id", "unnamed"))),
        "seed": int(raw.get("seed", 0)), "control_points": pts, "closed": false, "heights": PackedFloat32Array(),
        "dna_report": {"dna": "SHARED_ASPHALT", "errors": dna_errors, "relaxed": true,
            "note": "DNA overlap/self-intersection accepted ONLY because the reference layout declares shared asphalt; all other DNA rules enforced"}}

## Production places an open route's start 18 m after its first sample and its finish 30 m before its
## last; the reference layout puts both lines on the OFFICIAL marks instead (the digitiser built the
## route with those margins, so they normally agree within a sample; a bend in the last 30 m can shift
## the production rule by a few metres). Visuals, race start pose, finish detection and the judge all
## read start_index / finish_index / finish_progress, so they stay one consistent line.
func _layout_ends() -> void:
    super._layout_ends()
    var n: int = centerline.size()
    if not _marks.is_empty() and not closed_loop and n > 8:
        var st: int = _mark_index(_marks.get("start", {}), 5.0, 60.0)
        var fi: int = _mark_index(_marks.get("finish", {}), length_metres - 60.0, length_metres - 5.0)
        if st >= 1 and fi > st:
            start_index = st
            finish_index = fi
            finish_progress = arc_lengths[finish_index] / maxf(length_metres, 1.0)
    reset_sequence()

func _mark_index(mark: Dictionary, arc_lo: float, arc_hi: float) -> int:
    var pr: Array = mark.get("position_m", [])
    if pr.size() < 2:
        return -1
    var p := Vector2(float(pr[0]), float(pr[1]))
    var best := -1
    var best_d := INF
    for i in range(centerline.size()):
        if arc_lengths[i] < arc_lo or arc_lengths[i] > arc_hi:
            continue
        var d: float = centerline[i].distance_squared_to(p)
        if d < best_d:
            best_d = d
            best = i
    return best

func reset_sequence() -> void:
    _seq_hint = start_index
    _seq_last = Vector2.INF

## Production nearest-point query over the whole route (no ordering).
func sample_info_global(pos: Vector2) -> Dictionary:
    global_queries += 1
    return super.sample_info(pos)

func sample_info(pos: Vector2) -> Dictionary:
    var mine := false
    if follow != null and is_instance_valid(follow):
        mine = pos.distance_to(follow.get("position")) <= SEQ_FOLLOW_M
    if not mine and not centerline.is_empty():
        mine = pos.distance_to(centerline[start_index]) <= 3.0 or (_seq_last.is_finite() and pos.distance_to(_seq_last) <= SEQ_FOLLOW_M)
    if not mine or centerline.size() < 3:
        return sample_info_global(pos)
    if not _seq_last.is_finite() or pos.distance_to(_seq_last) > SEQ_TELEPORT_M:
        # (re)acquire: at the start line the run begins at the start index; elsewhere the global match
        if pos.distance_to(centerline[start_index]) <= 3.0:
            _seq_hint = start_index
        else:
            _seq_hint = int(sample_info_global(pos)["index"])
    var info: Dictionary = _ordered(pos, _seq_hint)
    if float(info["distance"]) > float(info["width"]) + 10.0:
        info = sample_info_global(pos)     # lost (off the map): production behaviour
    _seq_hint = int(info["index"])
    _seq_last = pos
    ordered_queries += 1
    return info

func _ordered(pos: Vector2, hint: int) -> Dictionary:
    var n: int = centerline.size()
    var best_sq: float = INF
    var index: int = clampi(hint, 0, n - 2)
    var nearest: Vector2 = centerline[index]
    var seg_t: float = 0.0
    for i in range(maxi(0, hint - SEQ_BACK), mini(n - 1, hint + SEQ_AHEAD)):
        var a: Vector2 = centerline[i]
        var d: Vector2 = centerline[i + 1] - a
        var t: float = clampf((pos - a).dot(d) / maxf(d.length_squared(), 0.000001), 0.0, 1.0)
        var p: Vector2 = a + d * t
        var dsq: float = pos.distance_squared_to(p)
        if dsq < best_sq:
            best_sq = dsq
            index = i
            nearest = p
            seg_t = t
    var seg: Vector2 = centerline[index + 1] - centerline[index]
    var width: float = lerpf(halfwidths[index], halfwidths[index + 1], seg_t)
    var progress: float = (arc_lengths[index] + seg.length() * seg_t) / maxf(length_metres, 1.0)
    return {"distance": sqrt(best_sq), "point": nearest, "index": index, "t": seg_t, "width": width,
        "progress": progress, "tangent": seg.normalized()}

## Distance from pos to the nearest road edge of any part of the route MORE than exclude_m of route
## away from sample `near` (negative = on that other asphalt). INF when none within search_m.
func other_road_clearance(pos: Vector2, near: int, exclude_m: float = OTHER_EXCLUDE_M, search_m: float = 40.0) -> float:
    var best: float = INF
    var n: int = centerline.size()
    var reach: int = int(ceil(search_m / CLEARANCE_CELL_M))
    var cell := Vector2i(int(floor(pos.x / CLEARANCE_CELL_M)), int(floor(pos.y / CLEARANCE_CELL_M)))
    var s_near: float = arc_lengths[clampi(near, 0, n - 1)]
    for dx in range(-reach, reach + 1):
        for dy in range(-reach, reach + 1):
            var key := cell + Vector2i(dx, dy)
            if not _clearance_grid.has(key):
                continue
            for i in _clearance_grid[key]:
                if absf(arc_lengths[i] - s_near) < exclude_m:
                    continue
                var a: Vector2 = centerline[i]
                var b: Vector2 = centerline[mini(i + 1, n - 1)]
                var ab: Vector2 = b - a
                var t: float = clampf((pos - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
                # segment interior only: round end caps of a far segment are not asphalt
                var lat: float = pos.distance_to(a + ab * t)
                if (t <= 0.0 and i > 0) or (t >= 1.0 and i < n - 2):
                    continue
                best = minf(best, lat - lerpf(halfwidths[i], halfwidths[mini(i + 1, n - 1)], t))
    return best

func resolve_wall(pos: Vector2, travel_velocity: Vector2) -> Dictionary:
    var r: Dictionary = super.resolve_wall(pos, travel_velocity)
    if bool(r["hit"]) and shared_asphalt:
        var near: int = int(sample_info(pos)["index"])
        if other_road_clearance(pos, near) < -(CAR_WALL_CLEARANCE + 0.10):
            return {"hit": false, "position": pos, "velocity": travel_velocity, "impact_speed": 0.0, "normal": Vector2.ZERO}
    return r

func _probe_penetration(q: Vector2, hint: int) -> Vector3:
    var r: Vector3 = super._probe_penetration(q, hint)
    if r.z > 0.0 and shared_asphalt and other_road_clearance(q, hint) < -0.25:
        return Vector3(r.x, r.y, -1.0)
    return r

## Body clearance (m) of a world point to the walls that are really there (union of the route).
func wall_clearance(q: Vector2, hint: int) -> float:
    var r: Vector3 = _probe_penetration(q, hint)
    return -r.z

## Shared asphalt: the driving surface is split in stretches at slightly different heights (mm) so
## overlapping passes do not z-fight; edge lines across shared asphalt are not drawn.
func _add_corridor(label: String, a: Array[Vector2], b: Array[Vector2], height: float, tint: Color,
        texture: Texture2D = null, tile_m: float = 7.0) -> void:
    if not shared_asphalt:
        super._add_corridor(label, a, b, height, tint, texture, tile_m)
        return
    if label.begins_with("White edge"):
        return
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(_segment_count()):
        var lift: float = 0.0015 * float(int(arc_lengths[i] / 60.0) % 8)
        _corridor_segment(st, i, a, b, height + lift, tint, tile_m)
    var arr: ArrayMesh = st.commit()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    if texture != null:
        mat.albedo_texture = texture
        mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    arr.surface_set_material(0, mat)
    var mesh := MeshInstance3D.new()
    mesh.name = label
    mesh.mesh = arr
    add_child(mesh)

## Production barrier builder, except: a wall segment (or end cap) is left out where its face lies on
## another part of the route's asphalt (no phantom barrier on shared asphalt / at the crossing).
var walls_skipped: int = 0
var walls_built: int = 0
func _build_barriers() -> void:
    if not shared_asphalt:
        super._build_barriers()
        return
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var triangles := PackedVector3Array()
    var count: int = centerline.size()
    for i in range(_segment_count()):
        var next_i: int = i + 1
        var panel: bool = int(i / 3) % 2 == 0
        var colour: Color = BARRIER_FACE_A if panel else BARRIER_FACE_B
        var top_colour: Color = BARRIER_TOP_A if panel else BARRIER_TOP_B
        var n0: Vector2 = (right_edge[i] - left_edge[i]).normalized()
        var n1: Vector2 = (right_edge[next_i] - left_edge[next_i]).normalized()
        for side in [-1.0, 1.0]:
            var p: Vector2 = (left_edge[i] if side < 0 else right_edge[i]) + n0 * side * 0.10
            var q: Vector2 = (left_edge[next_i] if side < 0 else right_edge[next_i]) + n1 * side * 0.10
            var mid: Vector2 = (p + q) * 0.5 + (n0 + n1).normalized() * side * 0.3
            if other_road_clearance(mid, i) < -0.5:
                walls_skipped += 1
                continue
            walls_built += 1
            var bottom_a := Vector3(p.x, 0.055, p.y)
            var bottom_b := Vector3(q.x, 0.055, q.y)
            var top_a := Vector3(p.x, WALL_HEIGHT, p.y)
            var top_b := Vector3(q.x, WALL_HEIGHT, q.y)
            var outer_p: Vector2 = p + n0 * side * WALL_THICKNESS
            var outer_q: Vector2 = q + n1 * side * WALL_THICKNESS
            var outside_a := Vector3(outer_p.x, WALL_HEIGHT, outer_p.y)
            var outside_b := Vector3(outer_q.x, WALL_HEIGHT, outer_q.y)
            _wall_tri(st, triangles, bottom_a, bottom_b, top_a, colour)
            _wall_tri(st, triangles, top_a, bottom_b, top_b, colour)
            _wall_tri(st, triangles, top_a, top_b, outside_a, top_colour)
            _wall_tri(st, triangles, outside_a, top_b, outside_b, top_colour)
    for end in [0, count - 1]:
        var tan: Vector2 = (centerline[1] - centerline[0]).normalized() if end == 0 else (centerline[count - 1] - centerline[count - 2]).normalized()
        var dir: float = -1.0 if end == 0 else 1.0
        if other_road_clearance(centerline[end] + tan * dir * 1.0, end) < -0.5:
            walls_skipped += 1
            continue
        var l: Vector2 = left_edge[end] + (left_edge[end] - right_edge[end]).normalized() * 0.5 + tan * dir * 0.10
        var r: Vector2 = right_edge[end] + (right_edge[end] - left_edge[end]).normalized() * 0.5 + tan * dir * 0.10
        var lo: Vector2 = l + tan * dir * WALL_THICKNESS
        var ro: Vector2 = r + tan * dir * WALL_THICKNESS
        _wall_tri(st, triangles, Vector3(l.x, 0.055, l.y), Vector3(r.x, 0.055, r.y), Vector3(r.x, WALL_HEIGHT, r.y), KERB_BLUE)
        _wall_tri(st, triangles, Vector3(l.x, 0.055, l.y), Vector3(r.x, WALL_HEIGHT, r.y), Vector3(l.x, WALL_HEIGHT, l.y), KERB_BLUE)
        _wall_tri(st, triangles, Vector3(l.x, WALL_HEIGHT, l.y), Vector3(r.x, WALL_HEIGHT, r.y), Vector3(ro.x, WALL_HEIGHT, ro.y), BARRIER_TOP_A)
        _wall_tri(st, triangles, Vector3(l.x, WALL_HEIGHT, l.y), Vector3(ro.x, WALL_HEIGHT, ro.y), Vector3(lo.x, WALL_HEIGHT, lo.y), BARRIER_TOP_A)
    var mesh: ArrayMesh = st.commit()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    if mesh.get_surface_count() > 0:
        mesh.surface_set_material(0, mat)
    var visual := MeshInstance3D.new()
    visual.name = "Walls from Track DNA edges (no phantom barrier)"
    visual.mesh = mesh
    add_child(visual)
    var body := StaticBody3D.new()
    body.name = "Exactly matched wall triangle collision mesh"
    var collider := CollisionShape3D.new()
    var shape := ConcavePolygonShape3D.new()
    shape.data = triangles
    collider.shape = shape
    body.add_child(collider)
    add_child(body)

## Diagnostic counters of the ordered route sampling (Debug View, recorder manifest).
func sequence_counters() -> Dictionary:
    return {"ordered": ordered_queries, "global": global_queries, "hint": _seq_hint}
