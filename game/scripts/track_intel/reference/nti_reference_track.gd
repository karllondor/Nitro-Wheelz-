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
##
## 1.1 (#164 Owner QA correction). Track files with nti_reference.version "1.1" (game/tracks/reference/
## v11/, written by tools/track_intel/reference/fit_circuit_v11.py) are production circuits: smooth
## fitted centreline, constant 24 m, road_style "circuit" (production kerbs, edge lines, walls). Where the
## layout declares shared asphalt (Warsaw, Mondello) the 1.1 file sets nti_reference.physical_union and
## the road is ONE PHYSICAL UNION of the route's corridors (the passes that drive one road use the same
## knots, so they are one road): the asphalt is tiled without overlaps, kerbs / edge lines / barriers
## exist only on the union's boundary, and wall contact is the signed distance to that same union
## (the barrier mesh and the collision come from one definition). No collision is hidden, lowered or
## forgiven: the 1.0 clearance suppression (other_road_clearance) is NOT used by 1.1 tracks. 1.0 track
## files keep the 1.0 behaviour unchanged (old runs replay on the geometry they were driven on).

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
var ref_version: String = "1.0"
var physical_union: bool = false      # 1.1 shared-asphalt union (see header)

func build() -> void:
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(track_data_path)) if FileAccess.file_exists(track_data_path) else null
    if not (raw is Dictionary):
        track_valid = false
        validation_errors = PackedStringArray(["Reference track file missing or not JSON: " + track_data_path])
        return
    road_style = str(raw.get("road_style", "road"))
    var nti: Dictionary = raw.get("nti_reference", {})
    ref_version = str(nti.get("version", "1.0"))
    physical_union = ref_version == "1.1" and bool(nti.get("physical_union", false))
    junction_fillet_spec = (nti.get("junction_fillets", []) as Array).duplicate(true) if physical_union else []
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
    if physical_union:
        return _u_resolve_wall(pos, travel_velocity)
    var r: Dictionary = super.resolve_wall(pos, travel_velocity)
    if bool(r["hit"]) and shared_asphalt:
        var near: int = int(sample_info(pos)["index"])
        if other_road_clearance(pos, near) < -(CAR_WALL_CLEARANCE + 0.10):
            return {"hit": false, "position": pos, "velocity": travel_velocity, "impact_speed": 0.0, "normal": Vector2.ZERO}
    return r

func _probe_penetration(q: Vector2, hint: int) -> Vector3:
    if physical_union:
        var u: Vector3 = union_sdn(q)
        return Vector3(u.x, u.y, u.z - (0.10 - BODY_SKIN))
    var r: Vector3 = super._probe_penetration(q, hint)
    if r.z > 0.0 and shared_asphalt and other_road_clearance(q, hint) < -0.25:
        return Vector3(r.x, r.y, -1.0)
    return r

## Body clearance (m) of a world point to the walls that are really there (union of the route).
func wall_clearance(q: Vector2, hint: int) -> float:
    if physical_union:
        return -(union_true_sdn(q, 6.0).z - (0.10 - BODY_SKIN))   # exact to 6 m (contact needs < 0.3 m)
    var r: Vector3 = _probe_penetration(q, hint)
    return -r.z

## REF LAB 1.5 (owner: "przycina klatka po klatce" on Warsaw / Mondello): the minimum body clearance over
## several points to the walls that are really there, for the recorder (telemetry + contact) every tick.
## 1.4 asked the 48-ray sphere-traced true-depth search (union_true_sdn, up to 6 m) for all ten body
## probes every tick, everywhere on a union route: 2-4 ms a tick on a desktop, 100 ms spikes, far over a
## phone's 8.3 ms tick. 1.5 measures inside R the distance to the union boundary itself, built once with
## the track from the SAME visible-edge intervals that draw the edge lines, kerbs and walls (plus the
## junction noses and the open-route end caps), in a 2 m grid: a few segment distances per point. Outside
## R and on single-pass tracks nothing changes. Car physics (resolve_body / _u_resolve_wall) is untouched.
func wall_clearance_min(points: PackedVector2Array, hint: int) -> float:
    var best: float = INF
    if not physical_union or _u_bcells.is_empty():
        for q in points:
            best = minf(best, wall_clearance(q, hint))
        return best
    var c0: float = 0.10 - BODY_SKIN
    for q in points:
        var u: Vector3 = union_sdn(q)
        if u.z >= 0.0 or u.z <= -6.0:
            best = minf(best, -(u.z - c0))      # outside R, or deeper than the 6 m search: as in 1.4
        elif -u.z + c0 < best:                   # the deepest single pass is a lower bound of the true depth
            best = minf(best, maxf(union_boundary_depth(q, 6.0), -u.z) + c0)
    return best

## Inside R: distance (m) from q to the union boundary, searched to rmax (returns rmax + 0.01 beyond).
func union_boundary_depth(q: Vector2, rmax: float) -> float:
    var cell: int = _u_cell_of(q)
    if cell < 0 or _u_bcells.is_empty():
        return -union_true_sdn(q, rmax).z
    var best_sq: float = (rmax + 0.01) * (rmax + 0.01)
    var best: float = rmax + 0.01
    var lst: PackedInt32Array = _u_bcells[cell]
    for k in lst:
        var p: Vector2 = Geometry2D.get_closest_point_to_segment(q, _u_ba[k], _u_bb[k])
        var dsq: float = p.distance_squared_to(q)
        if dsq < best_sq:
            best_sq = dsq
    if best_sq < (rmax + 0.01) * (rmax + 0.01):
        best = sqrt(best_sq)
    return best

## Visible sub-intervals of the road edge of segment i / side (after the junction noses), cached: the
## edge lines, the kerbs and the boundary below all read the same intervals.
var _u_vis: Dictionary = {}
func u_edge_intervals(i: int, side: float) -> Array:
    var key := Vector2i(i, int(side))
    if not _u_vis.has(key):
        _u_vis[key] = _u_intervals(0.0, 1.0, func(t: float) -> bool: return u_edge_visible(i, side, t))
    return _u_vis[key]

## The union boundary as straight pieces: visible road-edge intervals, the junction nose arcs and the
## open-route end lines where no other pass covers them; each 2 m cell lists the pieces within
## 6 m + the cell's half diagonal of its centre (any piece within 6 m of a point of the cell).
const U_BND_REACH: float = 6.0 + 1.4143
var _u_ba := PackedVector2Array()
var _u_bb := PackedVector2Array()
var _u_bcells: Array = []
func _u_boundary_build() -> void:
    var t0: int = Time.get_ticks_msec()
    _u_ba = PackedVector2Array()
    _u_bb = PackedVector2Array()
    for i in range(_segment_count()):
        for side in [-1.0, 1.0]:
            for iv in u_edge_intervals(i, side):
                _u_ba.append(_edge_point(i, side, iv.x))
                _u_bb.append(_edge_point(i, side, iv.y))
    for f in u_fillets:
        var arc: PackedVector2Array = f.arc
        for k in range(arc.size() - 1):
            _u_ba.append(arc[k])
            _u_bb.append(arc[k + 1])
    var count: int = centerline.size()
    for end in [0, count - 1]:
        var tan: Vector2 = (centerline[1] - centerline[0]).normalized() if end == 0 else (centerline[count - 1] - centerline[count - 2]).normalized()
        var dir: float = -1.0 if end == 0 else 1.0
        var l: Vector2 = left_edge[end]
        var r: Vector2 = right_edge[end]
        var s_end: float = arc_lengths[end]
        var open_end := func(t: float) -> bool:
            var o: Vector2 = _u_other_sd(l.lerp(r, t) + tan * dir * 0.01, s_end)
            return minf(o.x, o.y) > 0.0
        for iv in _u_intervals(0.0, 1.0, open_end):
            _u_ba.append(l.lerp(r, iv.x))
            _u_bb.append(l.lerp(r, iv.y))
    _u_bcells = []
    _u_bcells.resize(_u_nx * _u_ny)
    for c in range(_u_bcells.size()):
        _u_bcells[c] = PackedInt32Array()
    var entries: int = 0
    for k in range(_u_ba.size()):
        var a: Vector2 = _u_ba[k]
        var b: Vector2 = _u_bb[k]
        var cx0: int = maxi(0, int(floor((minf(a.x, b.x) - U_BND_REACH - _u_origin.x) / U_CELL)))
        var cy0: int = maxi(0, int(floor((minf(a.y, b.y) - U_BND_REACH - _u_origin.y) / U_CELL)))
        var cx1: int = mini(_u_nx - 1, int(floor((maxf(a.x, b.x) + U_BND_REACH - _u_origin.x) / U_CELL)))
        var cy1: int = mini(_u_ny - 1, int(floor((maxf(a.y, b.y) + U_BND_REACH - _u_origin.y) / U_CELL)))
        for cy in range(cy0, cy1 + 1):
            for cx in range(cx0, cx1 + 1):
                var c := _u_origin + Vector2((cx + 0.5) * U_CELL, (cy + 0.5) * U_CELL)
                if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) <= U_BND_REACH:
                    var cell: int = cy * _u_nx + cx
                    var lst: PackedInt32Array = _u_bcells[cell]
                    lst.append(k)
                    _u_bcells[cell] = lst
                    entries += 1
    union_stats["boundary_pieces"] = _u_ba.size()
    union_stats["boundary_cell_entries"] = entries
    union_stats["boundary_build_ms"] = Time.get_ticks_msec() - t0

## Shared asphalt: the driving surface is split in stretches at slightly different heights (mm) so
## overlapping passes do not z-fight; edge lines across shared asphalt are not drawn.
func _add_corridor(label: String, a: Array[Vector2], b: Array[Vector2], height: float, tint: Color,
        texture: Texture2D = null, tile_m: float = 7.0) -> void:
    if physical_union:
        if label.begins_with("White edge"):
            _u_edge_line(label, a, b, height, tint, -1.0 if label.ends_with("left") else 1.0)
        else:
            _u_surface(label, a, b, height, tint, texture, tile_m)
        return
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
    if physical_union:
        _u_barriers()
        return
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


# ==================================================================================================
# 1.1 PHYSICAL UNION (shared asphalt: Warsaw, Mondello)
# Region R = union over route segments of {q : distance to the segment's axis <= half width}, with flat
# ends at the two route ends (production open-route caps). Signed distance sd(q) = min over segments.
# Everything is derived from R: asphalt / shoulder tiles (chunk polygons minus earlier chunks), edge
# visibility (an edge point is boundary unless another part of the route covers it; where two passes
# share a road exactly, the earlier pass owns the edge), kerbs and edge lines (boundary only), barriers
# (boundary only, never inside R: inner face >= 0.09 m outside every other pass, later passes' barriers
# also outside earlier passes' barriers - no overlapping barriers), wall contact = sd (car centre and
# body probes, the production clearances 1.28 m / face +0.10 m - skin 0.05 m).
# ==================================================================================================
const U_CELL: float = 2.0
const U_EXCL_M: float = 40.0          # route distance within which a segment is "own road"
const U_SAFE: float = -3.0            # cell centre deeper than this: whole cell is safely inside R
const U_CHUNK: int = 24               # samples per surface chunk
const U_END_CUT_M: float = 14.0       # segments this close to an open route end are cut flat at the end
const U_TIE_M: float = 0.02           # edges of two passes closer than this are one edge (earlier pass owns it)
var _u_origin := Vector2.ZERO
var _u_nx: int = 0
var _u_ny: int = 0
var _u_far := PackedFloat32Array()
var _u_lists: Dictionary = {}         # cell -> PackedInt32Array of segments that can be nearest there
var union_stats: Dictionary = {}

func _build_visuals() -> void:
    if physical_union:
        _u_build()
        _u_find_fillets()
    super._build_visuals()
    if physical_union:
        _u_boundary_build()
        union_stats["kerb_pieces"] = _u_kerb_pieces
        union_stats["line_pieces"] = _u_line_pieces

func _build_barrier_ads() -> void:
    if not physical_union:
        super._build_barrier_ads()

func _build_road_logos() -> void:
    if not physical_union:
        super._build_road_logos()

## Signed distance (m, + outside) of q to segment i of the route, with the outward unit normal.
func _seg_sdn(i: int, q: Vector2) -> Vector3:
    var a: Vector2 = centerline[i]
    var d: Vector2 = centerline[i + 1] - a
    var l2: float = maxf(d.length_squared(), 0.000001)
    var traw: float = (q - a).dot(d) / l2
    var t: float = clampf(traw, 0.0, 1.0)
    var hw: float = lerpf(halfwidths[i], halfwidths[i + 1], t)
    var n: int = centerline.size()
    if (i == 0 and traw < 0.0) or (i == n - 2 and traw > 1.0):
        var u: Vector2 = d / sqrt(l2)
        var nrm := Vector2(-u.y, u.x)
        var base: Vector2 = a if traw < 0.0 else centerline[i + 1]
        var along: float = (base - q).dot(u) if traw < 0.0 else (q - base).dot(u)
        var latv: float = (q - base).dot(nrm)
        var lat: float = absf(latv) - hw
        var out_u: Vector2 = -u if traw < 0.0 else u
        if lat > 0.0:
            var dd: float = sqrt(along * along + lat * lat)
            var g: Vector2 = (out_u * along + nrm * signf(latv) * lat) / maxf(dd, 0.000001)
            return Vector3(g.x, g.y, dd)
        return Vector3(out_u.x, out_u.y, along)
    var p: Vector2 = a + d * t
    var v: Vector2 = q - p
    var dist: float = v.length()
    var g2: Vector2 = v / dist if dist > 0.000001 else Vector2(-d.y, d.x).normalized()
    var r := Vector3(g2.x, g2.y, dist - hw)
    # the round end of a segment near an open route end must not poke past the end: the road there is
    # cut flat at the start / finish cross-section (intersection with the half plane of the end)
    if arc_lengths[i] < U_END_CUT_M:
        var u0: Vector2 = (centerline[1] - centerline[0]).normalized()
        var behind: float = (centerline[0] - q).dot(u0)
        if behind > r.z:
            r = Vector3(-u0.x, -u0.y, behind)
    if arc_lengths[n - 1] - arc_lengths[i + 1] < U_END_CUT_M:
        var u1: Vector2 = (centerline[n - 1] - centerline[n - 2]).normalized()
        var past: float = (q - centerline[n - 1]).dot(u1)
        if past > r.z:
            r = Vector3(u1.x, u1.y, past)
    return r

func _u_cell_of(q: Vector2) -> int:
    var cx: int = int(floor((q.x - _u_origin.x) / U_CELL))
    var cy: int = int(floor((q.y - _u_origin.y) / U_CELL))
    if cx < 0 or cy < 0 or cx >= _u_nx or cy >= _u_ny:
        return -1
    return cy * _u_nx + cx

func _u_build() -> void:
    var t0: int = Time.get_ticks_msec()
    var n: int = centerline.size()
    var lo := Vector2(INF, INF)
    var hi := Vector2(-INF, -INF)
    var hw_max: float = 0.0
    for i in range(n):
        for p in [left_edge[i], right_edge[i]]:
            lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
            hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
        hw_max = maxf(hw_max, halfwidths[i])
    _u_origin = lo - Vector2(12.0, 12.0)
    _u_nx = int(ceil((hi.x - lo.x + 24.0) / U_CELL)) + 1
    _u_ny = int(ceil((hi.y - lo.y + 24.0) / U_CELL)) + 1
    _u_far = PackedFloat32Array()
    _u_far.resize(_u_nx * _u_ny)
    _u_far.fill(INF)
    _u_lists.clear()
    var reach: float = hw_max + 6.0
    var cand := {}                       # cell -> PackedInt32Array (all segments within reach)
    for i in range(n - 1):
        var a: Vector2 = centerline[i]
        var b: Vector2 = centerline[i + 1]
        var c0 := Vector2i(int(floor((minf(a.x, b.x) - reach - _u_origin.x) / U_CELL)), int(floor((minf(a.y, b.y) - reach - _u_origin.y) / U_CELL)))
        var c1 := Vector2i(int(floor((maxf(a.x, b.x) + reach - _u_origin.x) / U_CELL)), int(floor((maxf(a.y, b.y) + reach - _u_origin.y) / U_CELL)))
        for cy in range(maxi(0, c0.y), mini(_u_ny - 1, c1.y) + 1):
            for cx in range(maxi(0, c0.x), mini(_u_nx - 1, c1.x) + 1):
                var cell: int = cy * _u_nx + cx
                var c := _u_origin + Vector2((cx + 0.5) * U_CELL, (cy + 0.5) * U_CELL)
                var sd: float = _seg_sdn(i, c).z
                if sd > 4.5:
                    continue
                if sd < _u_far[cell]:
                    _u_far[cell] = sd
                if not cand.has(cell):
                    cand[cell] = PackedInt32Array()
                var lst: PackedInt32Array = cand[cell]
                lst.append(i)
                cand[cell] = lst
    var listed: int = 0
    for cell in cand:
        if _u_far[cell] < U_SAFE:
            continue
        var cx: int = int(cell) % _u_nx
        var cy: int = int(cell) / _u_nx
        var c := _u_origin + Vector2((cx + 0.5) * U_CELL, (cy + 0.5) * U_CELL)
        var keep := PackedInt32Array()
        for i in cand[cell]:
            if _seg_sdn(i, c).z <= _u_far[cell] + 3.0:
                keep.append(i)
        _u_lists[cell] = keep
        listed += keep.size()
    union_stats = {"cells": _u_nx * _u_ny, "boundary_cells": _u_lists.size(), "mean_list": float(listed) / maxf(1.0, float(_u_lists.size())),
        "build_ms": Time.get_ticks_msec() - t0}

## Signed distance of q to the union R (+ outside) with the outward normal (x, y, sd).
## 1.4: R also holds the junction fillets (rounded infield noses), so visuals and collision agree.
func union_sdn(q: Vector2) -> Vector3:
    var u: Vector3 = _union_sdn_passes(q)
    if u_fillets.is_empty() or u.z <= U_SAFE:
        return u
    for f in u_fillets:
        var w: Vector3 = _u_fillet_sdn(f, q)
        if w.z < u.z:
            u = w
    return u

func _union_sdn_passes(q: Vector2) -> Vector3:
    var cell: int = _u_cell_of(q)
    if cell < 0:
        return _u_sdn_brute(q)
    if _u_far[cell] < U_SAFE:
        return Vector3(0.0, 0.0, U_SAFE)
    if not _u_lists.has(cell):
        return _u_sdn_brute(q) if _u_far[cell] < INF else Vector3(0.0, 0.0, 99.0)
    var best := Vector3(0.0, 0.0, INF)
    for i in _u_lists[cell]:
        var r: Vector3 = _seg_sdn(i, q)
        if r.z < best.z:
            best = r
    return best

func _u_sdn_brute(q: Vector2) -> Vector3:
    var best := Vector3(0.0, 0.0, INF)
    for i in range(centerline.size() - 1):
        var r: Vector3 = _seg_sdn(i, q)
        if r.z < best.z:
            best = r
    return best

## sd of q to the parts of the route MORE than U_EXCL_M (route distance) away from arc s:
## x = min over earlier parts, y = min over later parts.
func _u_other_sd(q: Vector2, s: float) -> Vector2:
    var cell: int = _u_cell_of(q)
    var lst: PackedInt32Array
    if cell >= 0 and _u_lists.has(cell):
        lst = _u_lists[cell]
    else:
        lst = PackedInt32Array()
        for i in range(centerline.size() - 1):
            lst.append(i)
    var e: float = INF
    var l: float = INF
    for i in lst:
        var si: float = arc_lengths[i]
        if absf(si - s) <= U_EXCL_M:
            continue
        var d: float = _seg_sdn(i, q).z
        if si < s:
            e = minf(e, d)
        else:
            l = minf(l, d)
    return Vector2(e, l)

func _edge_point(i: int, side: float, t: float, offset: float = 0.0) -> Vector2:
    var e0: Vector2 = left_edge[i] if side < 0.0 else right_edge[i]
    var e1: Vector2 = left_edge[i + 1] if side < 0.0 else right_edge[i + 1]
    var n0: Vector2 = (right_edge[i] - left_edge[i]).normalized() * side
    var n1: Vector2 = (right_edge[i + 1] - left_edge[i + 1]).normalized() * side
    return (e0 + n0 * offset).lerp(e1 + n1 * offset, t)

## Is the road edge of segment i (side -1 left, +1 right) at t a boundary of the union? An edge point
## covered by another part of the route is not; where two passes share one road exactly (their edges
## coincide within 2 cm) the EARLIER pass owns the edge.
func u_edge_visible(i: int, side: float, t: float) -> bool:
    if not u_fillets.is_empty() and _u_fillet_cover(_edge_point(i, side, t)) < -0.01:
        return false          # 1.4: this edge stretch now lies inside a rounded junction nose (asphalt)
    var s: float = lerpf(arc_lengths[i], arc_lengths[i + 1], t)
    var o: Vector2 = _u_other_sd(_edge_point(i, side, t), s)
    return o.x > U_TIE_M and o.y > -U_TIE_M

## Barrier at segment i / side / t: on the boundary, its inner face (+0.10) and outer face (+0.50)
## outside every other pass (within the U_TIE_M edge tie: never inside the driving area). Where an earlier
## pass's road lies within one barrier thickness, its barrier (when built there) is the one barrier and
## this one is not built (never two overlapping barriers); otherwise this one is built.
func u_wall_visible(i: int, side: float, t: float) -> bool:
    if not u_edge_visible(i, side, t):
        return false
    var s: float = lerpf(arc_lengths[i], arc_lengths[i + 1], t)
    for off in [0.10, 0.50]:
        var q: Vector2 = _edge_point(i, side, t, off)
        if not u_fillets.is_empty() and _u_fillet_cover(q) < off - 0.005:
            return false
        var o: Vector2 = _u_other_sd(q, s)
        if o.x < off - U_TIE_M - 0.005 or o.y < off - U_TIE_M - 0.005:
            return false
        if o.x < 0.10 + WALL_THICKNESS + 0.09:
            var j: Vector3 = _u_nearest_earlier(q, s)
            if j.x >= 0.0 and u_wall_visible(int(j.x), j.z, j.y):
                return false
    return true

## Nearest earlier part of the route (more than U_EXCL_M before arc s): (segment, t, side), segment -1 if none.
func _u_nearest_earlier(q: Vector2, s: float) -> Vector3:
    var cell: int = _u_cell_of(q)
    var lst: PackedInt32Array
    if cell >= 0 and _u_lists.has(cell):
        lst = _u_lists[cell]
    else:
        lst = PackedInt32Array()
        for k in range(centerline.size() - 1):
            lst.append(k)
    var best := INF
    var out := Vector3(-1.0, 0.0, 1.0)
    for k in lst:
        if arc_lengths[k] >= s - U_EXCL_M:
            continue
        var d: float = _seg_sdn(k, q).z
        if d < best:
            best = d
            var a: Vector2 = centerline[k]
            var ab: Vector2 = centerline[k + 1] - a
            var tt: float = clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
            var across: Vector2 = right_edge[k].lerp(right_edge[k + 1], tt) - left_edge[k].lerp(left_edge[k + 1], tt)
            out = Vector3(float(k), tt, 1.0 if (q - (a + ab * tt)).dot(across) >= 0.0 else -1.0)
    return out

## Visible sub-intervals [t0, t1] of [lo, hi] for a visibility test f(t) (bisection, ~1 mm).
func _u_intervals(lo: float, hi: float, f: Callable) -> Array:
    var ts: Array[float] = [lo, (lo + hi) * 0.5, hi]
    var vis: Array[bool] = [f.call(ts[0]), f.call(ts[1]), f.call(ts[2])]
    var cuts: Array[float] = [lo]
    var states: Array[bool] = [vis[0]]
    for k in range(2):
        if vis[k] != vis[k + 1]:
            var a: float = ts[k]
            var b: float = ts[k + 1]
            for _it in range(10):
                var m: float = (a + b) * 0.5
                if f.call(m) == vis[k]:
                    a = m
                else:
                    b = m
            cuts.append((a + b) * 0.5)
            states.append(vis[k + 1])
    cuts.append(hi)
    var out: Array = []
    for k in range(states.size()):
        if states[k] and cuts[k + 1] - cuts[k] > 0.0005:
            out.append(Vector2(cuts[k], cuts[k + 1]))
    return out

var _u_kerb_pieces: int = 0
var _u_line_pieces: int = 0

## Union surface: the corridor between a and b in chunks of U_CHUNK samples, each chunk minus every
## earlier chunk (Clipper), triangulated: one layer, no overlapping triangles (no z-fighting).
func _u_surface(label: String, a: Array[Vector2], b: Array[Vector2], height: float, tint: Color,
        texture: Texture2D, tile_m: float) -> void:
    var n: int = centerline.size()
    var chunks: Array[PackedVector2Array] = []
    var boxes: Array[Rect2] = []
    var k0: int = 0
    while k0 < n - 1:
        var k1: int = mini(k0 + U_CHUNK, n - 1)
        var poly := PackedVector2Array()
        for i in range(k0, k1 + 1):
            poly.append(a[i])
        for i in range(k1, k0 - 1, -1):
            poly.append(b[i])
        chunks.append(poly)
        var r := Rect2(poly[0], Vector2.ZERO)
        for p in poly:
            r = r.expand(p)
        boxes.append(r)
        k0 = k1
    if label == "Single continuous driving surface":
        for f in u_fillets:            # 1.4: the rounded junction noses are asphalt (clipped like any chunk)
            chunks.append(f.poly)
            boxes.append(f.box)
    elif label == "Compacted shoulder":
        for f in u_fillets:            # 1.4: ... and the verge behind them follows the same round nose
            var sp: PackedVector2Array = f.shoulder_poly
            if sp.size() >= 3:
                chunks.append(sp)
                var sb := Rect2(sp[0], Vector2.ZERO)
                for p in sp:
                    sb = sb.expand(p)
                boxes.append(sb)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var tris: int = 0
    var holes: int = 0
    var failed: int = 0
    var area: float = 0.0
    for k in range(chunks.size()):
        var pieces: Array = [chunks[k]]
        for j in range(k):
            if not boxes[j].intersects(boxes[k]):
                continue
            var next: Array = []
            for pc in pieces:
                var res_all: Array = Geometry2D.clip_polygons(pc, chunks[j])
                # outer pieces share the orientation of the largest result; the opposite one is a hole
                # (an earlier chunk strictly inside this one - not expected for 24 m strips, counted)
                var big: float = 0.0
                var big_cw: bool = false
                for res in res_all:
                    var ar: float = absf(_poly_area(res))
                    if ar > big:
                        big = ar
                        big_cw = Geometry2D.is_polygon_clockwise(res)
                for res in res_all:
                    if Geometry2D.is_polygon_clockwise(res) != big_cw:
                        holes += 1
                        continue
                    next.append(res)
            pieces = next
            if pieces.is_empty():
                break
        for pc in pieces:
            var poly: PackedVector2Array = pc
            if poly.size() < 3 or absf(_poly_area(poly)) < 0.0005:
                continue
            area += absf(_poly_area(poly))
            var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
            if idx.is_empty():
                failed += 1
                for cv in Geometry2D.decompose_polygon_in_convex(poly):
                    for m in range(1, (cv as PackedVector2Array).size() - 1):
                        _u_tri(st, cv[0], cv[m], cv[m + 1], height, tint, tile_m)
                        tris += 1
                continue
            for m in range(0, idx.size(), 3):
                _u_tri(st, poly[idx[m]], poly[idx[m + 1]], poly[idx[m + 2]], height, tint, tile_m)
                tris += 1
    var arr: ArrayMesh = st.commit()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    if texture != null:
        mat.albedo_texture = texture
        mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    if arr.get_surface_count() > 0:
        arr.surface_set_material(0, mat)
    var mesh := MeshInstance3D.new()
    mesh.name = label + " (physical union, no overlaps)"
    mesh.mesh = arr
    add_child(mesh)
    union_stats[label] = {"triangles": tris, "holes_dropped": holes, "triangulation_fallbacks": failed, "area_m2": snappedf(area, 0.1)}

func _poly_area(p: PackedVector2Array) -> float:
    var acc: float = 0.0
    for i in range(p.size()):
        acc += p[i].cross(p[(i + 1) % p.size()])
    return acc * 0.5

func _u_tri(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, height: float, tint: Color, tile_m: float) -> void:
    for p in [a, b, c]:
        st.set_color(tint)
        st.set_normal(Vector3.UP)
        st.set_uv(Vector2(p.x, p.y) / tile_m)
        st.add_vertex(Vector3(p.x, height, p.y))

## White edge line (production inset / width) only where the road edge is a union boundary.
func _u_edge_line(label: String, a: Array[Vector2], b: Array[Vector2], height: float, tint: Color, side: float) -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(_segment_count()):
        for iv in u_edge_intervals(i, side):
            var t0: float = iv.x
            var t1: float = iv.y
            var p0: Vector2 = a[i].lerp(a[i + 1], t0)
            var p1: Vector2 = a[i].lerp(a[i + 1], t1)
            var q0: Vector2 = b[i].lerp(b[i + 1], t0)
            var q1: Vector2 = b[i].lerp(b[i + 1], t1)
            _u_tri(st, p0, p1, q0, height, tint, 7.0)
            _u_tri(st, q0, p1, q1, height, tint, 7.0)
            _u_line_pieces += 1
    if side > 0.0:
        var inset: float = 0.32 if road_style == "road" else LINE_INSET
        for f in u_fillets:
            var la: PackedVector2Array = _u_arc_offset(f, inset)
            var lb: PackedVector2Array = _u_arc_offset(f, inset + LINE_WIDTH)
            for k in range(la.size() - 1):
                _u_tri(st, la[k], la[k + 1], lb[k], height, tint, 7.0)
                _u_tri(st, lb[k], la[k + 1], lb[k + 1], height, tint, 7.0)
                _u_line_pieces += 1
    var arr: ArrayMesh = st.commit()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    if arr.get_surface_count() > 0:
        arr.surface_set_material(0, mat)
    var mesh := MeshInstance3D.new()
    mesh.name = label + " (union boundary only)"
    mesh.mesh = arr
    add_child(mesh)

## Production kerbs (1.25 m blue / white blocks, 0.42 m to the barrier) on the union boundary only.
func _build_kerbs() -> void:
    if not physical_union:
        super._build_kerbs()
        return
    var n: int = centerline.size()
    var blocks: int = maxi(2, int(round(length_metres / (KERB_BLOCK_M * 2.0))) * 2)
    var block_len: float = length_metres / float(blocks)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var top_y: float = 0.074
    var low_y: float = 0.054
    for side in [-1.0, 1.0]:
        var edge: Array[Vector2] = left_edge if side < 0.0 else right_edge
        var inward: float = 1.0 if side < 0.0 else -1.0
        var outer: Array[Vector2] = _shift_edge(edge, inward * KERB_INSET)
        var inner: Array[Vector2] = _shift_edge(edge, inward * (KERB_INSET + KERB_WIDTH))
        var lip: Array[Vector2] = _shift_edge(edge, inward * (KERB_INSET + KERB_WIDTH + 0.16))
        var back: Array[Vector2] = _shift_edge(edge, inward * (KERB_INSET - 0.10))
        for i in range(_segment_count()):
            var j: int = i + 1
            var s0: float = arc_lengths[i]
            var s1: float = arc_lengths[j]
            var vis: Array = u_edge_intervals(i, side)
            if vis.is_empty():
                continue
            var cuts: Array[float] = [0.0]
            var k: int = int(floor(s0 / block_len)) + 1
            while float(k) * block_len < s1 - 0.0001:
                cuts.append((float(k) * block_len - s0) / maxf(s1 - s0, 0.0001))
                k += 1
            cuts.append(1.0)
            for c in range(cuts.size() - 1):
                for iv in vis:
                    var t0: float = maxf(cuts[c], iv.x)
                    var t1: float = minf(cuts[c + 1], iv.y)
                    if t1 - t0 < 0.0005:
                        continue
                    var mid_s: float = s0 + (s1 - s0) * (cuts[c] + cuts[c + 1]) * 0.5
                    var colour: Color = kerb_a if int(floor(mid_s / block_len)) % 2 == 0 else kerb_b
                    var o0: Vector2 = outer[i].lerp(outer[j], t0)
                    var o1: Vector2 = outer[i].lerp(outer[j], t1)
                    var i0: Vector2 = inner[i].lerp(inner[j], t0)
                    var i1: Vector2 = inner[i].lerp(inner[j], t1)
                    _kerb_quad(st, o0, o1, i0, i1, top_y, top_y, colour, 0.0, 0.0, road_lighting_normal(i, j, t0), road_lighting_normal(i, j, t1))
                    _kerb_quad(st, i0, i1, lip[i].lerp(lip[j], t0), lip[i].lerp(lip[j], t1), top_y, low_y, colour.darkened(0.45), 0.0, 0.0)
                    _kerb_quad(st, back[i].lerp(back[j], t0), back[i].lerp(back[j], t1), o0, o1, low_y, top_y, KERB_BEVEL, 0.0, 0.0)
                    _u_kerb_pieces += 1
    for f in u_fillets:
        var ko: PackedVector2Array = _u_arc_offset(f, KERB_INSET)
        var ki: PackedVector2Array = _u_arc_offset(f, KERB_INSET + KERB_WIDTH)
        var kl: PackedVector2Array = _u_arc_offset(f, KERB_INSET + KERB_WIDTH + 0.16)
        var kb: PackedVector2Array = _u_arc_offset(f, KERB_INSET - 0.10)
        var along: float = 0.0
        for k in range(ko.size() - 1):
            var colour: Color = kerb_a if int(floor(along / block_len)) % 2 == 0 else kerb_b
            along += ko[k].distance_to(ko[k + 1])
            _kerb_quad(st, ko[k], ko[k + 1], ki[k], ki[k + 1], top_y, top_y, colour, 0.0, 0.0)
            _kerb_quad(st, ki[k], ki[k + 1], kl[k], kl[k + 1], top_y, low_y, colour.darkened(0.45), 0.0, 0.0)
            _kerb_quad(st, kb[k], kb[k + 1], ko[k], ko[k + 1], low_y, top_y, KERB_BEVEL, 0.0, 0.0)
            _u_kerb_pieces += 1
    var mesh: ArrayMesh = st.commit()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    if mesh.get_surface_count() > 0:
        mesh.surface_set_material(0, mat)
    var node := MeshInstance3D.new()
    node.name = "Blue white kerbs (union boundary only)"
    node.mesh = mesh
    add_child(node)

## Barriers on the union boundary (production section: face +0.10 m, 0.40 m thick, 1.30 m high), open
## ends closed with an end face; the collision mesh is the same triangles.
var wall_pieces: int = 0
var wall_footprints: Array[PackedVector2Array] = []
func _u_barriers() -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var triangles := PackedVector3Array()
    wall_footprints.clear()
    wall_pieces = 0
    var open_ends: Array = []          # [inner face point, outer face point] where a wall stops mid-segment
    for i in range(_segment_count()):
        var panel: bool = int(i / 3) % 2 == 0
        var colour: Color = BARRIER_FACE_A if panel else BARRIER_FACE_B
        var top_colour: Color = BARRIER_TOP_A if panel else BARRIER_TOP_B
        for side in [-1.0, 1.0]:
            for iv in _u_intervals(0.0, 1.0, func(t: float) -> bool: return u_wall_visible(i, side, t)):
                var p0: Vector2 = _edge_point(i, side, iv.x, 0.10)
                var p1: Vector2 = _edge_point(i, side, iv.y, 0.10)
                var o0: Vector2 = _edge_point(i, side, iv.x, 0.10 + WALL_THICKNESS)
                var o1: Vector2 = _edge_point(i, side, iv.y, 0.10 + WALL_THICKNESS)
                _u_wall_piece(st, triangles, p0, p1, o0, o1, colour, top_colour, iv.x > 0.0005, iv.y < 0.9995)
                if iv.x > 0.0005:
                    open_ends.append([p0, o0])
                if iv.y < 0.9995:
                    open_ends.append([p1, o1])
    for f in u_fillets:
        var inner: PackedVector2Array = _u_arc_offset(f, -0.10)
        var outer: PackedVector2Array = _u_arc_offset(f, -0.10 - WALL_THICKNESS)
        for k in range(inner.size() - 1):
            _u_wall_piece(st, triangles, inner[k], inner[k + 1], outer[k], outer[k + 1], BARRIER_FACE_A if k % 6 < 3 else BARRIER_FACE_B,
                BARRIER_TOP_A, false, false)
    _u_corner_joins(st, triangles, open_ends)
    # open-route ends: a cap across the road, only where no other pass covers it
    var count: int = centerline.size()
    for end in [0, count - 1]:
        var tan: Vector2 = (centerline[1] - centerline[0]).normalized() if end == 0 else (centerline[count - 1] - centerline[count - 2]).normalized()
        var dir: float = -1.0 if end == 0 else 1.0
        var l: Vector2 = left_edge[end] + (left_edge[end] - right_edge[end]).normalized() * 0.5 + tan * dir * 0.10
        var r: Vector2 = right_edge[end] + (right_edge[end] - left_edge[end]).normalized() * 0.5 + tan * dir * 0.10
        var s_end: float = arc_lengths[end]
        var cap_ok := func(t: float) -> bool:
            var p: Vector2 = l.lerp(r, t)
            for off in [0.0, WALL_THICKNESS]:
                var o: Vector2 = _u_other_sd(p + tan * dir * off, s_end)
                if minf(o.x, o.y) < 0.09:
                    return false
            return true
        for iv in _u_intervals(0.0, 1.0, cap_ok):
            var a0: Vector2 = l.lerp(r, iv.x)
            var a1: Vector2 = l.lerp(r, iv.y)
            _u_wall_piece(st, triangles, a0, a1, a0 + tan * dir * WALL_THICKNESS, a1 + tan * dir * WALL_THICKNESS, KERB_BLUE, BARRIER_TOP_A, true, true)
        # the corner between the cap and a side barrier (side barrier ends on the end line, cap 0.10 m past it)
        var seg: int = 0 if end == 0 else count - 2
        var te: float = 0.0 if end == 0 else 1.0
        for side in [-1.0, 1.0]:
            if not cap_ok.call(0.0 if side < 0.0 else 1.0) or not u_wall_visible(seg, side, te):
                continue
            var e: Vector2 = left_edge[end] if side < 0.0 else right_edge[end]
            var nn: Vector2 = (right_edge[end] - left_edge[end]).normalized() * side
            var c0: Vector2 = e + nn * 0.10
            var c1: Vector2 = e + nn * (0.10 + WALL_THICKNESS)
            _u_wall_piece(st, triangles, c0, c1, c0 + tan * dir * 0.10, c1 + tan * dir * 0.10, BARRIER_FACE_A, BARRIER_TOP_A, true, true)
    var mesh: ArrayMesh = st.commit()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    if mesh.get_surface_count() > 0:
        mesh.surface_set_material(0, mat)
    var visual := MeshInstance3D.new()
    visual.name = "Walls on the physical union boundary"
    visual.mesh = mesh
    add_child(visual)
    var body := StaticBody3D.new()
    body.name = "Exactly matched wall triangle collision mesh"
    var collider := CollisionShape3D.new()
    var shape := ConcavePolygonShape3D.new()
    shape.backface_collision = true   # two-sided: the wall stops a body from either side
    shape.data = triangles
    collider.shape = shape
    body.add_child(collider)
    add_child(body)
    union_stats["wall_pieces"] = wall_pieces
    union_stats["wall_triangles"] = triangles.size() / 3

func _u_wall_piece(st: SurfaceTool, triangles: PackedVector3Array, p0: Vector2, p1: Vector2, o0: Vector2, o1: Vector2,
        face: Color, top: Color, close_start: bool, close_end: bool) -> void:
    var b0 := Vector3(p0.x, 0.055, p0.y)
    var b1 := Vector3(p1.x, 0.055, p1.y)
    var t0 := Vector3(p0.x, WALL_HEIGHT, p0.y)
    var t1 := Vector3(p1.x, WALL_HEIGHT, p1.y)
    var u0 := Vector3(o0.x, WALL_HEIGHT, o0.y)
    var u1 := Vector3(o1.x, WALL_HEIGHT, o1.y)
    _wall_tri(st, triangles, b0, b1, t0, face)
    _wall_tri(st, triangles, t0, b1, t1, face)
    _wall_tri(st, triangles, t0, t1, u0, top)
    _wall_tri(st, triangles, u0, t1, u1, top)
    var g0 := Vector3(o0.x, 0.055, o0.y)
    var g1 := Vector3(o1.x, 0.055, o1.y)
    if close_start:
        _wall_tri(st, triangles, b0, t0, u0, face.darkened(0.15))
        _wall_tri(st, triangles, b0, u0, g0, face.darkened(0.15))
    if close_end:
        _wall_tri(st, triangles, b1, t1, u1, face.darkened(0.15))
        _wall_tri(st, triangles, b1, u1, g1, face.darkened(0.15))
    wall_pieces += 1
    wall_footprints.append(PackedVector2Array([p0, p1, o1, o0]))

## Where two passes' barriers meet at a corner of the union, each stops where the other pass's road
## begins; the small wedge between their end faces is closed by a joint post (convex hull of the two end
## faces and the barrier-face contour between them), built only when it stays outside the driving area.
var corner_joins: int = 0
var tip_posts: int = 0
func _u_corner_joins(st: SurfaceTool, triangles: PackedVector3Array, ends: Array) -> void:
    corner_joins = 0
    tip_posts = 0
    var used := {}
    for a in range(ends.size()):
        if used.has(a):
            continue
        var best := -1
        var best_d := 1.5
        for b in range(ends.size()):
            if b == a or used.has(b):
                continue
            var d: float = Vector2(ends[a][0]).distance_to(ends[b][0])
            if d < best_d and d > 0.01:
                best = b
                best_d = d
        if best < 0:
            continue
        var pts := PackedVector2Array([ends[a][0], ends[a][1], ends[best][0], ends[best][1]])
        # the barrier face contour (+0.10 m) between the two inner face ends: round a convex union corner
        for k in range(1, 8):
            var c: Vector2 = Vector2(ends[a][0]).lerp(Vector2(ends[best][0]), float(k) / 8.0)
            for _it in range(3):
                var u: Vector3 = union_sdn(c)
                c -= Vector2(u.x, u.y) * (u.z - 0.10)
            pts.append(c)
        # 1.3: where the two barriers converge on a sharp tip of the infield (the union's reflex corner at
        # a junction, e.g. Warsaw's waist), the solid tip runs on past both wall ends: the post follows the
        # face contour out to the tip (sd 0.085 m), so no part of the tip is solid without a visible wall.
        var tip_dir: Vector2 = (Vector2(ends[a][0]) - Vector2(ends[a][1])).normalized() + (Vector2(ends[best][0]) - Vector2(ends[best][1])).normalized()
        if tip_dir.length() > 0.2:
            tip_dir = tip_dir.normalized()
            var m0: Vector2 = (Vector2(ends[a][0]) + Vector2(ends[best][0])) * 0.5
            var tip := Vector2.INF
            var r := 0.0
            while r < 3.0 and union_sdn(m0 + tip_dir * r).z >= 0.085:
                tip = m0 + tip_dir * r
                r += 0.01
            if tip != Vector2.INF and r > 0.02:
                pts.append(tip)
                tip_posts += 1
        var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
        if hull.size() < 4:
            continue
        var ok := true
        for k in range(hull.size() - 1):
            for t in [0.0, 0.5]:
                if union_sdn(hull[k].lerp(hull[k + 1], t)).z < 0.10 - U_TIE_M - 0.005:
                    ok = false
        if not ok:
            continue
        used[a] = true
        used[best] = true
        var c := Vector3.ZERO
        for k in range(hull.size() - 1):
            c += Vector3(hull[k].x, WALL_HEIGHT, hull[k].y)
        c /= float(hull.size() - 1)
        for k in range(hull.size() - 1):
            var p := hull[k]
            var q := hull[k + 1]
            var b0 := Vector3(p.x, 0.055, p.y)
            var b1 := Vector3(q.x, 0.055, q.y)
            var t0 := Vector3(p.x, WALL_HEIGHT, p.y)
            var t1 := Vector3(q.x, WALL_HEIGHT, q.y)
            _wall_tri(st, triangles, b0, b1, t0, BARRIER_FACE_A)
            _wall_tri(st, triangles, t0, b1, t1, BARRIER_FACE_A)
            _wall_tri(st, triangles, t0, t1, c, BARRIER_TOP_A)
        wall_footprints.append(hull.slice(0, hull.size() - 1))
        corner_joins += 1
    union_stats["corner_joins"] = corner_joins
    union_stats["tip_posts"] = tip_posts

## 1.3 (#164 Owner QA, Warsaw waist junction): inside R, min over segments of the segment signed
## distance is only the depth inside the DEEPEST single pass - where two passes' edges cross inside the
## shared asphalt it reports an edge that another pass covers (no wall there: an invisible wall for the
## car-centre clearance). True signed distance (+ outside, - inside) to the boundary of R, exact to
## 5 mm, searched up to rmax; outside R union_sdn is already exact.
const U_DEPTH_RAYS: int = 48
func union_true_sdn(q: Vector2, rmax: float) -> Vector3:
    var u: Vector3 = union_sdn(q)
    if u.z >= 0.0 or u.z <= -rmax:
        return u
    # the nearest single-pass edge is a real boundary when just past it lies outside R
    var n := Vector2(u.x, u.y)
    if n != Vector2.ZERO and union_sdn(q + n * (-u.z + 0.01)).z > 0.0:
        return u
    true_depth_queries += 1
    var best := rmax + 0.01
    var best_dir := Vector2.ZERO
    for k in range(U_DEPTH_RAYS):
        var dir := Vector2.from_angle(TAU * float(k) / float(U_DEPTH_RAYS))
        var r: float = -u.z               # every point closer than the deepest pass's depth is inside R
        while r < best:
            var z: float = union_sdn(q + dir * r).z
            if z >= -0.005:
                best = r
                best_dir = dir
                break
            r += maxf(-z, 0.005)          # sphere tracing: -z is a safe step inside R
    if best_dir == Vector2.ZERO:
        return Vector3(0.0, 0.0, -best)
    return Vector3(best_dir.x, best_dir.y, -best)
var true_depth_queries: int = 0

## Car centre against the union (production clearance 1.18 + 0.10 m, production reflection), measured
## to the real boundary of R (union_true_sdn), never to an edge covered by another pass.
func _u_resolve_wall(pos: Vector2, travel_velocity: Vector2) -> Dictionary:
    var u: Vector3 = union_true_sdn(pos, CAR_WALL_CLEARANCE + 0.10)
    var penetration: float = u.z + CAR_WALL_CLEARANCE + 0.10
    if penetration <= 0.0:
        return {"hit": false, "position": pos, "velocity": travel_velocity, "impact_speed": 0.0, "normal": Vector2.ZERO}
    var outward := Vector2(u.x, u.y)
    var outward_speed: float = maxf(travel_velocity.dot(outward), 0.0)
    var reflected: Vector2 = (travel_velocity - outward * (1.18 * outward_speed)) * 0.80
    var corrected: Vector2 = pos - outward * (penetration + 0.005)
    return {"hit": true, "position": corrected, "velocity": reflected, "impact_speed": outward_speed, "normal": outward}


# ------------------------------------------------------------------ 1.4 junction fillets
## #164 REF LAB 1.4 (Owner: "round the protruding tip at ~(80, 9) like the original track"). Where two
## passes' road edges meet at a sharp infield tip, the tip is replaced by a circular nose of the radius
## the official map shows, tangent to both edges. The asphalt between the old tip and the nose becomes
## part of R (union_sdn), so the surface, kerbs, edge line, walls and the car collision all follow the
## same nose. Only files that list junction_fillets get them (earlier files and recordings unchanged).
var junction_fillet_spec: Array = []
var u_fillets: Array = []

func _u_find_fillets() -> void:
    u_fillets.clear()
    if junction_fillet_spec.is_empty():
        return
    var ends: Array = []
    for i in range(_segment_count()):
        for side in [-1.0, 1.0]:
            for iv in _u_intervals(0.0, 1.0, func(t: float) -> bool: return u_edge_visible(i, side, t)):
                if iv.x > 0.0005:
                    ends.append([_edge_point(i, side, iv.x), i, side, iv.x, 1])
                if iv.y < 0.9995:
                    ends.append([_edge_point(i, side, iv.y), i, side, iv.y, -1])
    var used := {}
    for a in range(ends.size()):
        for b in range(a + 1, ends.size()):
            if used.has(a) or used.has(b):
                continue
            if Vector2(ends[a][0]).distance_to(ends[b][0]) > 0.5:
                continue
            if absf(arc_lengths[int(ends[a][1])] - arc_lengths[int(ends[b][1])]) < U_EXCL_M:
                continue
            var tip: Vector2 = (Vector2(ends[a][0]) + Vector2(ends[b][0])) * 0.5
            var spec: Dictionary = {}
            for sp in junction_fillet_spec:
                var near := Vector2(float(sp["near"][0]), float(sp["near"][1]))
                if near.distance_to(tip) < float(sp.get("match_m", 12.0)):
                    spec = sp
            if spec.is_empty():
                continue
            var f: Dictionary = _u_make_fillet(tip, ends[a], ends[b], float(spec["radius_m"]))
            if f.is_empty():
                continue
            f["spec"] = spec
            u_fillets.append(f)
            used[a] = true
            used[b] = true
    union_stats["junction_fillets"] = u_fillets.size()
    _u_vis.clear()            # visibility changes with the noses: recompute after them

## Edge stations walked from (i, t) along the route (dir +1 / -1) for length_m: [[seg, t], ...] and their points.
func _u_edge_stations(i: int, side: float, t: float, dir: int, length_m: float) -> Array:
    var st: Array = [[i, t]]
    var pts := PackedVector2Array([_edge_point(i, side, t)])
    var acc: float = 0.0
    var k: int = i
    var tt: float = t
    while acc < length_m:
        var nt: float = tt + 0.1 * float(dir)
        if nt > 1.0 or nt < 0.0:
            k += dir
            if k < 0 or k >= _segment_count():
                break
            tt = 0.0 if dir > 0 else 1.0
            continue
        tt = nt
        var p: Vector2 = _edge_point(k, side, tt)
        acc += p.distance_to(pts[pts.size() - 1])
        st.append([k, tt])
        pts.append(p)
    return [st, pts]

func _u_offset_line(st: Array, side: float, off: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    for s in st:
        out.append(_edge_point(int(s[0]), side, float(s[1]), off))
    return out

## First crossing of two polylines (smallest index along a): [ia, ua, ib, ub, point] or [].
func _u_first_crossing(a: PackedVector2Array, b: PackedVector2Array) -> Array:
    for ia in range(a.size() - 1):
        for ib in range(b.size() - 1):
            var x: Variant = Geometry2D.segment_intersects_segment(a[ia], a[ia + 1], b[ib], b[ib + 1])
            if x != null:
                var p: Vector2 = x
                var la: float = maxf(a[ia].distance_to(a[ia + 1]), 1e-6)
                var lb: float = maxf(b[ib].distance_to(b[ib + 1]), 1e-6)
                return [ia, a[ia].distance_to(p) / la, ib, b[ib].distance_to(p) / lb, p]
    return []

func _u_arc_points(c: Vector2, r: float, a1: float, da: float) -> PackedVector2Array:
    var n: int = maxi(8, int(ceil(absf(da) * maxf(r, 0.5) / 0.5)))
    var arc := PackedVector2Array()
    for k in range(n + 1):
        arc.append(c + Vector2.from_angle(a1 + da * float(k) / float(n)) * r)
    return arc

## The circle of `radius` tangent to both road edges that meet at `tip`: its centre is where the two
## edges, each offset `radius` into the infield, cross (exact tangency on curved edges too).
func _u_make_fillet(tip: Vector2, ea: Array, eb: Array, radius: float) -> Dictionary:
    var ia: int = int(ea[1])
    var ib: int = int(eb[1])
    var sa: float = float(ea[2])
    var sb: float = float(eb[2])
    var short_a: Array = _u_edge_stations(ia, sa, float(ea[3]), int(ea[4]), 3.0)
    var short_b: Array = _u_edge_stations(ib, sb, float(eb[3]), int(eb[4]), 3.0)
    var pa3: PackedVector2Array = short_a[1]
    var pb3: PackedVector2Array = short_b[1]
    if pa3.size() < 3 or pb3.size() < 3:
        return {}
    var d1: Vector2 = (pa3[pa3.size() - 1] - tip).normalized()
    var d2: Vector2 = (pb3[pb3.size() - 1] - tip).normalized()
    var theta: float = acos(clampf(d1.dot(d2), -1.0, 1.0))
    if theta < deg_to_rad(5.0) or theta > deg_to_rad(160.0):
        return {}
    var walk: float = radius / tan(theta * 0.5) * 2.5 + 8.0
    var wa: Array = _u_edge_stations(ia, sa, float(ea[3]), int(ea[4]), walk)
    var wb: Array = _u_edge_stations(ib, sb, float(eb[3]), int(eb[4]), walk)
    var x: Array = _u_first_crossing(_u_offset_line(wa[0], sa, radius), _u_offset_line(wb[0], sb, radius))
    if x.is_empty():
        return {}
    var c: Vector2 = x[4]
    var ea_pts: PackedVector2Array = wa[1]
    var eb_pts: PackedVector2Array = wb[1]
    var ka: int = int(x[0])
    var kb: int = int(x[2])
    var t1: Vector2 = ea_pts[ka].lerp(ea_pts[ka + 1], float(x[1]))
    var t2: Vector2 = eb_pts[kb].lerp(eb_pts[kb + 1], float(x[3]))
    var a1: float = (t1 - c).angle()
    var a2: float = (t2 - c).angle()
    var da: float = wrapf(a2 - a1, -PI, PI)
    if (c + Vector2.from_angle(a1 + da * 0.5) * radius).distance_to(tip) > c.distance_to(tip):
        da = da - TAU * signf(da)
    var arc: PackedVector2Array = _u_arc_points(c, radius, a1, da)
    arc[0] = t1
    arc[arc.size() - 1] = t2
    # the filled region (core): old tip -> edge a -> nose arc -> edge b, a simple polygon on the exact
    # road edges. The asphalt tile is the core grown 5 cm (no hairline cracks against the road tiles).
    var core := PackedVector2Array([tip])
    for k in range(1, ka + 1):
        core.append(ea_pts[k])
    core.append_array(arc)
    for k in range(kb, 0, -1):
        core.append(eb_pts[k])
    if Geometry2D.is_polygon_clockwise(core):
        core.reverse()
    var poly := core
    var big: float = 0.0
    for g in Geometry2D.offset_polygon(core, 0.05):
        if absf(_poly_area(g)) > big:
            big = absf(_poly_area(g))
            poly = g
    if Geometry2D.is_polygon_clockwise(poly):
        poly.reverse()
    var box := Rect2(poly[0], Vector2.ZERO)
    for p in poly:
        box = box.expand(p)
    # the shoulder (verge) behind the nose follows the same centre: grass corner rounded at radius - verge
    var spoly := PackedVector2Array()
    var oa: PackedVector2Array = _u_offset_line(wa[0], sa, VERGE_WIDTH)
    var ob: PackedVector2Array = _u_offset_line(wb[0], sb, VERGE_WIDTH)
    var xs: Array = _u_first_crossing(oa, ob)
    if not xs.is_empty() and int(xs[0]) < ka and int(xs[2]) < kb:
        spoly.append(xs[4])
        for k in range(int(xs[0]) + 1, ka + 1):
            spoly.append(oa[k])
        spoly.append_array(_u_arc_points(c, maxf(radius - VERGE_WIDTH, 0.05), a1, da))
        for k in range(kb, int(xs[2]), -1):
            spoly.append(ob[k])
        if Geometry2D.is_polygon_clockwise(spoly):
            spoly.reverse()
    return {"tip": tip, "c": c, "r": radius, "a1": a1, "da": da, "arc": arc, "core": core, "poly": poly, "box": box, "shoulder_poly": spoly,
        "tangent_m": t1.distance_to(tip), "tangent_b_m": t2.distance_to(tip), "angle_deg": rad_to_deg(theta),
        "retreat_m": c.distance_to(tip) - radius, "tangent_error_m": absf(c.distance_to(t1) - radius) + absf(c.distance_to(t2) - radius)}

## Signed distance (+ outside) of q to one fillet region, with the outward normal. Inside, only the
## nose arc is a boundary (the core's other sides border the road it was cut from), so the depth is the
## distance to the arc; a point counts as inside when it is in the grown tile and not inside the circle.
func _u_fillet_sdn(f: Dictionary, q: Vector2) -> Vector3:
    if not Rect2(f.box).grow(8.0).has_point(q):
        return Vector3(0.0, 0.0, 99.0)
    var c: Vector2 = f.c
    var inside: bool = q.distance_to(c) >= float(f.r) and _u_in_poly(q, f.poly)
    var ring: PackedVector2Array = f.arc if inside else f.core
    var best: float = INF
    var bp := q
    var nseg: int = ring.size() - 1 if inside else ring.size()
    for k in range(nseg):
        var p: Vector2 = Geometry2D.get_closest_point_to_segment(q, ring[k], ring[(k + 1) % ring.size()])
        var d: float = p.distance_squared_to(q)
        if d < best:
            best = d
            bp = p
    var dist: float = sqrt(best)
    var nrm: Vector2 = (q - bp) / dist if dist > 1e-6 else Vector2.ZERO
    if inside:
        return Vector3(-nrm.x, -nrm.y, -dist)
    return Vector3(nrm.x, nrm.y, dist)

## Point in polygon, half-open crossing rule (PNPOLY): exact on vertex-dense arcs, where a ray through a
## shared vertex must count once.
func _u_in_poly(q: Vector2, poly: PackedVector2Array) -> bool:
    var inside := false
    var j: int = poly.size() - 1
    for i in range(poly.size()):
        var a: Vector2 = poly[i]
        var b: Vector2 = poly[j]
        if (a.y > q.y) != (b.y > q.y) and q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y) + a.x:
            inside = not inside
        j = i
    return inside

func _u_fillet_cover(q: Vector2) -> float:
    var m: float = 99.0
    for f in u_fillets:
        m = minf(m, _u_fillet_sdn(f, q).z)
    return m

## The nose arc moved `off` metres into the asphalt (negative: into the infield).
func _u_arc_offset(f: Dictionary, off: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    var c: Vector2 = f.c
    for p in f.arc:
        out.append(c + (p - c).normalized() * (float(f.r) + off))
    return out
