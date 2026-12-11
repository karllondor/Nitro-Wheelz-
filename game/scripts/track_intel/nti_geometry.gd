extends RefCounted
class_name NitroTrackGeometry
## NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): the common, versioned, READ-ONLY route geometry
## contract. One instance describes ONE drivable route in ONE direction, sampled uniformly along
## the travel direction from the game's own compiled geometry (see nti_adapters.gd). Nothing here
## changes a track, a collider, an event layout, a score or a save: it only measures.
##
## Conventions (identical to NitroProRoute #157 and NitroDriveModel; see docs/dev/track_intel/CONTRACT.md):
##   * World metres. Planar x = world X (east), planar z = world Z (south), y = world Y (up).
##   * Station s (metres) increases in the travel direction. Closed loops: s in [0, length).
##   * Unit tangent t = (tx, tz) points along travel. Right normal r = (-tz, tx) (driver's right).
##   * Lateral offset n > 0 = right of the travel direction (event_layout.gd `d` uses the same sign).
##   * Signed curvature kappa > 0 = right-hand corner (heading increases), < 0 = left-hand corner.
##   * grade = dy/ds in the travel direction (positive = uphill).
##   * Five normalized lateral bands Z1 (leftmost) .. Z5 (rightmost) split the LEGAL drivable width
##     [-left_legal, +right_legal] into five equal parts at every station. They are geometry only:
##     not lanes, not judged zones, independent of car, profile and event.
##   * Left/right, Z1/Z5 and the sign of kappa are relative to the travel direction, so reversed()
##     swaps them; the five bands of a reversed route are the original bands mirrored.

const CONTRACT := "nitro-track-geometry"
## Bump on ANY change to sampling, conventions, adapters' semantics or hashing.
const VERSION := "1.0.0"
const ZONE_COUNT := 5
const ZONE_NAMES: Array[String] = ["Z1", "Z2", "Z3", "Z4", "Z5"]

## Boundary semantics of a side (legal edge). HARD = solid wall / barrier (contact is a collision);
## SOFT = painted or asphalt edge with no wall (leaving = off-track); VIRTUAL = painted/virtual
## training boundary (breach = invalid practice run, never an artificial collision); NONE = no limit.
const B_HARD := 0
const B_SOFT := 1
const B_VIRTUAL := 2
const B_NONE := 3
const BOUNDARY_NAMES: Array[String] = ["hard", "soft", "virtual", "none"]
## Distance value meaning "no hard boundary on this side".
const NO_LIMIT := -1.0

## Per-station flags. Structural flags (hashed): IN_ROUTE, JUMP, DECK. Derived (not hashed): the rest.
const F_IN_ROUTE := 1      # between start and finish (always set on closed loops)
const F_JUMP := 2          # airborne/jump zone (no drift line)
const F_DECK := 4          # raised deck / ramp surface
const F_SEAM := 8          # closed-loop seam station (k = 0) or open-route end
const F_CROSSING := 16     # another, distant part of this route overlaps here in plan (crossing / parallel strand)
const F_BOUNDS_STEP := 32  # legal width jumps by more than BOUNDS_STEP_M between neighbours
const STRUCTURAL_FLAGS := F_IN_ROUTE | F_JUMP | F_DECK
const BOUNDS_STEP_M := 0.75
## A point is attributed to a layer only within this vertical distance of its surface.
const LAYER_TOLERANCE_M := 2.5

# ------------------------------------------------------------------ identity / metadata
var track_id := ""
var title := ""
var source_kind := ""      # builtin | nodes | tiles | terrain | data | park_exercise | cargo | layered | synthetic
var adapter := ""          # adapter that produced this view (nti_adapters.gd)
var source_key := ""       # SHA-256 of the canonical source data (cache key, see NitroTrackAdapters.source_key)
var road_style := ""       # circuit | road | park | cargo | layered (existing style of the source)
var nominal_width_m := 0.0 # existing nominal preset of the source (TRACK 24 / ROAD 12 / ...); NOT used for zones
var closed := true
var direction := 1         # +1 authored direction, -1 reversed view of the same source
var notes := PackedStringArray()
var stats := {}            # adapter diagnostics (not hashed; deterministic for a given source)

# ------------------------------------------------------------------ uniform sampling
var n := 0
var step := 1.0
var length := 0.0
var x := PackedFloat32Array()
var z := PackedFloat32Array()
var y := PackedFloat32Array()
var tx := PackedFloat32Array()
var tz := PackedFloat32Array()
var kappa := PackedFloat32Array()
var grade := PackedFloat32Array()
## Legal (drivable) boundary distance from the centre line, metres, >= 0, per side.
var left_legal := PackedFloat32Array()
var right_legal := PackedFloat32Array()
## Hard boundary (solid face) distance from the centre line, or NO_LIMIT.
var left_hard := PackedFloat32Array()
var right_hard := PackedFloat32Array()
## Boundary semantics of each legal edge (B_*).
var left_type := PackedByteArray()
var right_type := PackedByteArray()
## Branch / layer identity (index into layer_names), source segment (index into segment_names) and
## surface (index into surface_names).
var layer := PackedInt32Array()
var segment := PackedInt32Array()
var surface := PackedInt32Array()
var flags := PackedInt32Array()
var layer_names := PackedStringArray(["main"])
var segment_names := PackedStringArray()
var segment_kind := ""     # knot (Track DNA control point) | part (Park eight part) | span (layered) | ""
var surface_names := PackedStringArray(["asphalt"])

# ------------------------------------------------------------------ route structure
var start_s := 0.0
var finish_s := 0.0
## Ordered gates (start, checkpoints, finish) as stations where the source defines them.
var gates := PackedFloat32Array()
## Open routes: hard end caps as stations ({} when none).
var end_caps := {}
## The #157 resampled view these arrays were taken from (authored direction only; null otherwise).
var route = null

# ================================================================== construction helpers

func alloc(count: int) -> void:
    n = count
    # Explicit per member: packed arrays held in a temporary Array may be copies.
    x.resize(count); z.resize(count); y.resize(count); tx.resize(count); tz.resize(count)
    kappa.resize(count); grade.resize(count)
    left_legal.resize(count); right_legal.resize(count); left_hard.resize(count); right_hard.resize(count)
    x.fill(0.0); z.fill(0.0); y.fill(0.0); tx.fill(0.0); tz.fill(0.0); kappa.fill(0.0); grade.fill(0.0)
    left_legal.fill(0.0); right_legal.fill(0.0); left_hard.fill(NO_LIMIT); right_hard.fill(NO_LIMIT)
    left_type.resize(count); right_type.resize(count)
    left_type.fill(B_SOFT); right_type.fill(B_SOFT)
    layer.resize(count); segment.resize(count); surface.resize(count); flags.resize(count)
    layer.fill(0); segment.fill(0); surface.fill(0); flags.fill(0)

## Uniform-sampling helpers. Closed: s_k = k * L / n, k in [0, n). Open: s_k = k * L / (n - 1).
func s_of(k: int) -> float:
    return float(k) * step

func idx(k: int) -> int:
    return posmod(k, n) if closed else clampi(k, 0, n - 1)

func index_of_s(s: float) -> int:
    return idx(int(round(wrap_s(s) / step)))

func wrap_s(s: float) -> float:
    return fposmod(s, length) if closed else clampf(s, 0.0, length)

## Signed forward distance from a to b (shortest way round on a loop).
func ds_between(a: float, b: float) -> float:
    var d := b - a
    if closed:
        d = fposmod(d + length * 0.5, length) - length * 0.5
    return d

func position(k: int) -> Vector3:
    var i := idx(k)
    return Vector3(x[i], y[i], z[i])

func planar(k: int) -> Vector2:
    var i := idx(k)
    return Vector2(x[i], z[i])

func tangent(k: int) -> Vector2:
    var i := idx(k)
    return Vector2(tx[i], tz[i])

func right(k: int) -> Vector2:
    var i := idx(k)
    return Vector2(-tz[i], tx[i])

func layer_name(k: int) -> String:
    return layer_names[layer[idx(k)]]

## Stable station identity for this geometry: "<layer>:<centimetres>". Stable while geometry_hash() is.
func station_id(k: int) -> String:
    var i := idx(k)
    return "%s:%d" % [layer_names[layer[i]], roundi(s_of(i) * 100.0)]

# ================================================================== lateral bands

func legal_width(k: int) -> float:
    var i := idx(k)
    return left_legal[i] + right_legal[i]

## The six band edges (lateral offsets, left to right) Z1 = [e0, e1] ... Z5 = [e4, e5].
func zone_edges(k: int) -> PackedFloat32Array:
    var i := idx(k)
    return edges_between(left_legal[i], right_legal[i])

## The six band edges (signed offsets, Z1 left .. Z5 right) of a legal interval [-left, +right].
static func edges_between(left: float, right: float) -> PackedFloat32Array:
    var e := PackedFloat32Array()
    e.resize(ZONE_COUNT + 1)
    for j in ZONE_COUNT + 1:
        e[j] = -left + (left + right) * float(j) / float(ZONE_COUNT)
    e[ZONE_COUNT] = right
    return e

## Normalized lateral coordinate: 0 = left legal edge, 1 = right legal edge (may leave [0, 1]).
func u_of(k: int, offset: float) -> float:
    var i := idx(k)
    return u_between(left_legal[i], right_legal[i], offset)

## Normalized lateral coordinate of an offset in the legal interval [-left, +right] (0 = left edge).
static func u_between(left: float, right: float, offset: float) -> float:
    return (offset + left) / maxf(left + right, 0.001)

## 1..5 for u in [0, 1]; 0 beyond the left legal edge, 6 beyond the right one.
static func zone_for_u(u: float) -> int:
    if u < 0.0:
        return 0
    if u > 1.0:
        return ZONE_COUNT + 1
    return mini(int(floor(u * ZONE_COUNT)), ZONE_COUNT - 1) + 1

func offset_of_u(k: int, u: float) -> float:
    var i := idx(k)
    return -left_legal[i] + u * (left_legal[i] + right_legal[i])

## 1..5 inside the legal width; 0 = beyond the left legal edge, 6 = beyond the right one.
func zone_of(k: int, offset: float) -> int:
    return zone_for_u(u_of(k, offset))

func zone_centre(k: int, zone: int) -> float:
    return offset_of_u(k, (float(zone) - 0.5) / ZONE_COUNT)

## Geometric static-footprint helper (NOT a swept-body or dynamic check): the interval of car-centre
## lateral offsets at station k for a rectangle of the given half extents yawed rel_yaw (radians)
## from the local tangent, against the hard faces (use_hard) or the legal edges. Empty -> x > y.
func centre_interval(k: int, half_length: float, half_width: float, rel_yaw: float, use_hard := true,
        skin := 0.05) -> Vector2:
    var i := idx(k)
    var e := absf(sin(rel_yaw)) * half_length + absf(cos(rel_yaw)) * half_width + skin
    var l: float = left_legal[i]
    var r: float = right_legal[i]
    if use_hard:
        l = left_hard[i] if left_hard[i] >= 0.0 else 1.0e5
        r = right_hard[i] if right_hard[i] >= 0.0 else 1.0e5
    return Vector2(-l + e, r - e)

# ================================================================== interpolated frame

func frame_at(s: float) -> Dictionary:
    var ss := wrap_s(s)
    var f := ss / step
    var i := idx(int(floor(f)))
    var j := idx(i + 1)
    var t := clampf(f - floor(f), 0.0, 1.0)
    if not closed and i >= n - 1:
        j = i
        t = 0.0
    var tan := Vector2(lerpf(tx[i], tx[j], t), lerpf(tz[i], tz[j], t)).normalized()
    return {"s": ss, "index": i, "t": t,
        "position": Vector3(lerpf(x[i], x[j], t), lerpf(y[i], y[j], t), lerpf(z[i], z[j], t)),
        "tangent": tan, "right": Vector2(-tan.y, tan.x),
        "kappa": lerpf(kappa[i], kappa[j], t), "grade": lerpf(grade[i], grade[j], t),
        "left_legal": lerpf(left_legal[i], left_legal[j], t), "right_legal": lerpf(right_legal[i], right_legal[j], t),
        "zone_edges": edges_between(lerpf(left_legal[i], left_legal[j], t), lerpf(right_legal[i], right_legal[j], t)),
        "left_type": BOUNDARY_NAMES[left_type[i]], "right_type": BOUNDARY_NAMES[right_type[i]],
        "layer": layer_names[layer[i]], "station_id": station_id(i)}

# ================================================================== projection

## Projection onto segment [k, k+1]. Returns {k, t, s, offset, dy, plane_d, inside} or {} when the
## foot of the perpendicular falls outside the segment by more than the step.
func _project_segment(p: Vector3, k: int) -> Dictionary:
    var i := idx(k)
    var j := idx(i + 1)
    if not closed and i >= n - 1:
        return {}
    var a := Vector2(x[i], z[i])
    var b := Vector2(x[j], z[j])
    var d := b - a
    var l2 := maxf(d.length_squared(), 1.0e-9)
    var q := Vector2(p.x, p.z)
    var t := (q - a).dot(d) / l2
    if t < -0.5 or t > 1.5:
        return {}
    var tc := clampf(t, 0.0, 1.0)
    var foot := a + d * tc
    var tan := d / sqrt(l2)
    var off := (q - foot).dot(Vector2(-tan.y, tan.x))
    var along := maxf(0.0, -t) + maxf(0.0, t - 1.0)
    var surface_y := lerpf(y[i], y[j], tc)
    var ll := lerpf(left_legal[i], left_legal[j], tc)
    var rl := lerpf(right_legal[i], right_legal[j], tc)
    return {"k": i, "t": tc, "s": wrap_s(s_of(i) + sqrt(l2) * tc), "offset": off, "dy": p.y - surface_y,
        "plane_d": q.distance_to(foot) + along * sqrt(l2), "left_legal": ll, "right_legal": rl,
        "inside": off >= -ll - 0.001 and off <= rl + 0.001 and along * sqrt(l2) < 0.01}

func _finish_projection(best: Dictionary) -> Dictionary:
    if best.is_empty():
        return {"valid": false}
    # Identity of the nearer station of the segment (t = 1 on the closing segment is station 0);
    # u / zone from the legal interval interpolated at the foot, not from either end station.
    var k: int = best.k if float(best.t) < 0.5 else idx(int(best.k) + 1)
    var out := best.duplicate()
    out["valid"] = true
    out["station"] = k
    out["u"] = u_between(float(best.left_legal), float(best.right_legal), float(best.offset))
    out["zone"] = zone_for_u(float(out.u))
    out["layer"] = layer_names[layer[k]]
    out["station_id"] = station_id(k)
    return out

func _cost(c: Dictionary, margin: float) -> float:
    if absf(c.dy) > LAYER_TOLERANCE_M:
        return INF
    var k: int = c.k
    var reach := maxf(left_legal[k], right_legal[k]) + margin
    if absf(c.offset) > reach or c.plane_d > reach + step:
        return INF
    return c.plane_d + absf(c.dy) * 2.0

## Cold (global) projection of a 3D point. Never guesses between overlapping strands: when two
## distant parts of the route contain the point (figure-eight crossing, layered crossing at similar
## height, parallel strands) the result is flagged ambiguous and lists every candidate station.
## Use a NitroTrackCursor (continuity window) for a moving car.
func project_global(p: Vector3, margin := 2.0) -> Dictionary:
    var cands: Array[Dictionary] = []
    var segs := n if closed else n - 1
    for k in segs:
        var c := _project_segment(p, k)
        if c.is_empty():
            continue
        var cost := _cost(c, margin)
        if cost == INF:
            continue
        c["cost"] = cost
        cands.append(c)
    if cands.is_empty():
        return {"valid": false, "ambiguous": false, "candidates": []}
    cands.sort_custom(func(a, b): return a.cost < b.cost)
    var best: Dictionary = cands[0]
    # Distinct strands: candidates further apart along the route than the local corridor.
    var strands: Array[Dictionary] = [best]
    for c in cands:
        var distinct := true
        for sd in strands:
            if absf(ds_between(float(sd.s), float(c.s))) <= maxf(legal_width(int(c.k)) * 1.5, 6.0):
                distinct = false
                break
        if distinct and bool(c.inside):
            strands.append(c)
    var out := _finish_projection(best)
    out["ambiguous"] = strands.size() > 1 and bool(best.inside)
    var list: Array = []
    for sd in strands:
        var sk: int = int(sd.k) if float(sd.t) < 0.5 else idx(int(sd.k) + 1)
        list.append({"s": snappedf(float(sd.s), 0.01), "layer": layer_names[layer[sk]], "offset": snappedf(float(sd.offset), 0.01)})
    out["candidates"] = list
    return out

## Windowed projection around a hint station (continuity): only stations within +-window_m of the
## hint along the route are considered, so the result can never jump to another strand.
func project_near(p: Vector3, hint_s: float, window_m: float, margin := 2.0) -> Dictionary:
    var hk := index_of_s(hint_s)
    var w := int(ceil(window_m / step)) + 1
    var best := {}
    var best_cost := INF
    for d in range(-w, w + 1):
        var k := hk + d
        if not closed and (k < 0 or k > n - 2):
            continue
        var c := _project_segment(p, k)
        if c.is_empty():
            continue
        if absf(ds_between(hint_s, float(c.s))) > window_m + step:
            continue
        var cost := _cost(c, margin)
        if cost < best_cost:
            best_cost = cost
            best = c
    var out := _finish_projection(best)
    out["ambiguous"] = false
    return out

# ================================================================== corners (geometry only)

## Geometric corner runs from the signed curvature: contiguous stretches with |kappa| >= kappa_min,
## same sign, gaps < merge_m joined, total turn >= min_turn_deg. Closed loops are scanned from a
## straight so a corner across the start/finish seam is ONE run (crosses_seam = true).
## Geometry only: no event, drift or scoring semantics (those stay in event_layout.gd).
func corner_runs(kappa_min := 1.0 / 300.0, merge_m := 8.0, min_turn_deg := 12.0) -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    if n < 4:
        return out
    var origin := 0
    if closed:
        # Start the scan in the middle of the longest straight, so no corner is split at the origin.
        origin = -1
        var best_len := 0
        var run_len := 0
        for r in 2 * n:
            if absf(kappa[r % n]) < kappa_min:
                run_len += 1
                if run_len > best_len and run_len <= n:
                    best_len = run_len
                    origin = posmod(r - run_len / 2, n)
            else:
                run_len = 0
        if origin < 0:
            # No straight at all (a donut ring): one continuous corner.
            var turn := 0.0
            var kmax := 0.0
            var apex := 0
            for k in n:
                turn += kappa[k] * step
                if absf(kappa[k]) > kmax:
                    kmax = absf(kappa[k])
                    apex = k
            out.append(_corner_dict(0, 0.0, length, apex, kmax, turn, false, true))
            return out
    var runs: Array = []   # [first_rel, last_rel, sign]
    var cur := []
    for r in n:
        var k := idx(origin + r) if closed else r
        var kv := kappa[k]
        var sg := 0 if absf(kv) < kappa_min else (1 if kv > 0.0 else -1)
        if sg == 0:
            continue
        if not cur.is_empty() and cur[2] == sg and float(r - int(cur[1])) * step <= merge_m:
            cur[1] = r
        else:
            if not cur.is_empty():
                runs.append(cur)
            cur = [r, r, sg]
    if not cur.is_empty():
        runs.append(cur)
    var count := 0
    for run in runs:
        var turn := 0.0
        var kmax := 0.0
        var apex := 0
        for r in range(int(run[0]), int(run[1]) + 1):
            var k := idx(origin + r) if closed else r
            turn += kappa[k] * step
            if absf(kappa[k]) > kmax:
                kmax = absf(kappa[k])
                apex = k
        if absf(rad_to_deg(turn)) < min_turn_deg:
            continue
        var k0 := idx(origin + int(run[0])) if closed else int(run[0])
        var k1 := idx(origin + int(run[1])) if closed else int(run[1])
        var seam := closed and k1 < k0
        count += 1
        out.append(_corner_dict(count, s_of(k0), minf(s_of(k1) + step, length), apex, kmax, turn, seam, false))
    return out

func _corner_dict(number: int, s0: float, s1: float, apex: int, kmax: float, turn: float, seam: bool,
        ring: bool) -> Dictionary:
    var dir := 1 if turn > 0.0 else -1
    var span := s1 - s0 if not seam else (length - s0) + s1
    if ring:
        span = length
    return {"id": "C%02d" % number if number > 0 else "RING", "dir": dir, "hand": "right" if dir > 0 else "left",
        "s_from": snappedf(s0, 0.01), "s_to": snappedf(s1, 0.01), "length_m": snappedf(span, 0.01),
        "apex_s": snappedf(s_of(apex), 0.01), "min_radius_m": snappedf(1.0 / maxf(kmax, 1.0e-5), 0.1),
        "turn_deg": snappedf(rad_to_deg(turn), 0.1), "crosses_seam": seam, "continuous_ring": ring,
        "inside_zone": "Z5" if dir > 0 else "Z1", "outside_zone": "Z1" if dir > 0 else "Z5"}

# ================================================================== reverse view

## The same source driven the other way round: s' = L - s (closed: start line stays at s = 0),
## tangent and right normal negated, left/right boundaries, types and bands swapped, kappa and
## grade negated, gates reversed. Exact index mapping (no re-interpolation).
func reversed():
    var g = get_script().new()
    g.track_id = track_id
    g.title = title
    g.source_kind = source_kind
    g.adapter = adapter
    g.source_key = source_key
    g.road_style = road_style
    g.nominal_width_m = nominal_width_m
    g.closed = closed
    g.direction = -direction
    g.notes = notes.duplicate()
    g.stats = stats.duplicate(true)
    g.step = step
    g.length = length
    g.alloc(n)
    g.layer_names = layer_names.duplicate()
    g.segment_names = segment_names.duplicate()
    g.segment_kind = segment_kind
    g.surface_names = surface_names.duplicate()
    for k2 in n:
        var k := posmod(n - k2, n) if closed else n - 1 - k2
        g.x[k2] = x[k]
        g.z[k2] = z[k]
        g.y[k2] = y[k]
        g.tx[k2] = -tx[k]
        g.tz[k2] = -tz[k]
        g.kappa[k2] = -kappa[k]
        g.grade[k2] = -grade[k]
        g.left_legal[k2] = right_legal[k]
        g.right_legal[k2] = left_legal[k]
        g.left_hard[k2] = right_hard[k]
        g.right_hard[k2] = left_hard[k]
        g.left_type[k2] = right_type[k]
        g.right_type[k2] = left_type[k]
        g.layer[k2] = layer[k]
        g.segment[k2] = segment[k]
        g.surface[k2] = surface[k]
        g.flags[k2] = flags[k] & ~F_SEAM
    if closed:
        g.start_s = 0.0
        g.finish_s = length
    else:
        g.start_s = length - finish_s
        g.finish_s = length - start_s
    var gs := PackedFloat32Array()
    for i in range(gates.size() - 1, -1, -1):
        gs.append(fposmod(length - gates[i], length) if closed else length - gates[i])
    g.gates = gs
    if not end_caps.is_empty():
        g.end_caps = {"start_s": length - float(end_caps.finish_s), "finish_s": length - float(end_caps.start_s),
            "type": end_caps.get("type", "hard")}
    g.mark_derived_flags()
    return g

# ================================================================== derived flags / validation

## Seam/end flags, crossing / parallel-strand detection and legal-bound discontinuities.
func mark_derived_flags() -> void:
    var keep := STRUCTURAL_FLAGS
    for k in n:
        flags[k] &= keep
    if n == 0:
        return
    flags[0] |= F_SEAM
    if not closed:
        flags[n - 1] |= F_SEAM
    for k in n:
        var a := idx(k - 1)
        if (closed or k > 0) and (absf(left_legal[k] - left_legal[a]) > BOUNDS_STEP_M or absf(right_legal[k] - right_legal[a]) > BOUNDS_STEP_M):
            flags[k] |= F_BOUNDS_STEP
    # Spatial hash over stations; a station is CROSSING when a station far along the route lies
    # within both corridors in plan (any height: layered crossings are flagged too).
    var cell := 12.0
    var grid := {}
    for k in n:
        var key := Vector2i(int(floor(x[k] / cell)), int(floor(z[k] / cell)))
        if not grid.has(key):
            grid[key] = []
        (grid[key] as Array).append(k)
    for k in n:
        var reach := maxf(left_legal[k], right_legal[k])
        var ck := Vector2i(int(floor(x[k] / cell)), int(floor(z[k] / cell)))
        var hit := false
        for dx in range(-3, 4):
            for dz in range(-3, 4):
                var list: Variant = grid.get(ck + Vector2i(dx, dz))
                if list == null:
                    continue
                for j in (list as Array):
                    var along := absf(ds_between(s_of(k), s_of(j)))
                    var rj := maxf(left_legal[j], right_legal[j])
                    if along <= (reach + rj) * 2.0 + 4.0:
                        continue
                    if Vector2(x[k], z[k]).distance_to(Vector2(x[j], z[j])) < reach + rj:
                        hit = true
                        break
                if hit:
                    break
            if hit:
                break
        if hit:
            flags[k] |= F_CROSSING

## Structural self-check of the contract arrays. errors = contract violated; warnings = source
## properties worth reporting (missing hard bounds, discontinuous widths, crossings ...).
func validate() -> Dictionary:
    var errors := PackedStringArray()
    var warnings := PackedStringArray()
    if n < 4:
        errors.append("fewer than 4 stations")
        return {"ok": false, "errors": errors, "warnings": warnings}
    var expected := length / float(n if closed else n - 1)
    if absf(expected - step) > 1.0e-4:
        errors.append("step %.6f != length / samples %.6f" % [step, expected])
    var gap_max := 0.0
    var segs := n if closed else n - 1
    for k in segs:
        var g := planar(k).distance_to(planar(k + 1))
        gap_max = maxf(gap_max, g)
    if gap_max > step * 1.05 + 0.01:
        errors.append("station gap %.3f m > step %.3f m (discontinuous route)" % [gap_max, step])
    var bad_tan := 0
    var bad_w := 0
    var bad_hard := 0
    var missing_hard := 0
    var steps := 0
    var crossing := 0
    for k in n:
        if absf(Vector2(tx[k], tz[k]).length() - 1.0) > 1.0e-3:
            bad_tan += 1
        if not (left_legal[k] > 0.0 and right_legal[k] > 0.0) or not is_finite(left_legal[k] + right_legal[k]):
            bad_w += 1
        for side in 2:
            var legal: float = left_legal[k] if side == 0 else right_legal[k]
            var hard: float = left_hard[k] if side == 0 else right_hard[k]
            if hard == NO_LIMIT:
                missing_hard += 1
            elif hard + 1.0e-3 < legal - 0.05:
                bad_hard += 1
        if flags[k] & F_BOUNDS_STEP:
            steps += 1
        if flags[k] & F_CROSSING:
            crossing += 1
        if not is_finite(kappa[k]) or not is_finite(grade[k]) or not is_finite(y[k]):
            errors.append("non-finite sample at station %d" % k)
            break
    if bad_tan > 0:
        errors.append("%d stations with a non-unit tangent" % bad_tan)
    if bad_w > 0:
        errors.append("%d stations with a missing / non-positive legal width" % bad_w)
    if bad_hard > 0:
        warnings.append("%d side-stations where the hard face is inside the legal edge (rails on the paint)" % bad_hard)
    if missing_hard > 0:
        warnings.append("%d side-stations without a hard boundary (virtual/soft only)" % missing_hard)
    if steps > 0:
        warnings.append("%d stations with a discontinuous legal width (> %.2f m step)" % [steps, BOUNDS_STEP_M])
    if crossing > 0:
        warnings.append("%d stations overlap another part of the route in plan (crossing / parallel strand)" % crossing)
    if closed:
        var seam := planar(n - 1).distance_to(planar(0))
        if seam > step * 1.05 + 0.01:
            errors.append("closed-loop seam gap %.3f m" % seam)
    else:
        if not (start_s >= 0.0 and start_s < finish_s and finish_s <= length + 1.0e-3):
            errors.append("open route start/finish out of order")
    # Zone partition: five bands exactly tile the legal width.
    for k in range(0, n, maxi(1, n / 64)):
        var e := zone_edges(k)
        if absf(e[0] + left_legal[k]) > 1.0e-4 or absf(e[ZONE_COUNT] - right_legal[k]) > 1.0e-4:
            errors.append("zone edges do not span the legal width at station %d" % k)
            break
        for j in ZONE_COUNT:
            if e[j + 1] <= e[j]:
                errors.append("zone %d collapsed at station %d" % [j + 1, k])
                break
    return {"ok": errors.is_empty(), "errors": errors, "warnings": warnings}

# ================================================================== hashing (determinism)

static func _mm(v: float) -> int:
    return roundi(v * 1000.0)

func _header() -> String:
    return "%s/%s|closed=%s|dir=%d|n=%d|step=%d|len=%d|start=%d|finish=%d|layers=%s|surfaces=%s|segkind=%s|segs=%s|gates=%s|caps=%s" % [
        CONTRACT, VERSION, closed, direction, n, roundi(step * 1.0e6), _mm(length), _mm(start_s), _mm(finish_s),
        ",".join(layer_names), ",".join(surface_names), segment_kind, ",".join(segment_names),
        ",".join(Array(gates).map(func(v): return str(_mm(v)))),
        "" if end_caps.is_empty() else "%d,%d" % [_mm(float(end_caps.start_s)), _mm(float(end_caps.finish_s))]]

## SHA-256 of the quantized (1 mm) structural content in this direction: positions, heights,
## legal/hard bounds, boundary types, layers, segments, surfaces, structural flags and route
## structure. Derived quantities (tangent, curvature, grade, bands) are functions of these.
func geometry_hash() -> String:
    var ints := PackedInt32Array()
    ints.resize(n * 12)
    for k in n:
        var o := k * 12
        ints[o] = _mm(x[k])
        ints[o + 1] = _mm(z[k])
        ints[o + 2] = _mm(y[k])
        ints[o + 3] = _mm(left_legal[k])
        ints[o + 4] = _mm(right_legal[k])
        ints[o + 5] = _mm(left_hard[k]) if left_hard[k] != NO_LIMIT else -1
        ints[o + 6] = _mm(right_hard[k]) if right_hard[k] != NO_LIMIT else -1
        ints[o + 7] = left_type[k] | (right_type[k] << 8)
        ints[o + 8] = layer[k]
        ints[o + 9] = segment[k]
        ints[o + 10] = surface[k]
        ints[o + 11] = flags[k] & STRUCTURAL_FLAGS
    return _sha(_header(), ints)

## SHA-256 of the five-band edges (1 mm) at every station, in this direction.
func zones_hash() -> String:
    var ints := PackedInt32Array()
    ints.resize(n * (ZONE_COUNT + 1))
    for k in n:
        var e := zone_edges(k)
        for j in ZONE_COUNT + 1:
            ints[k * (ZONE_COUNT + 1) + j] = _mm(e[j])
    return _sha("zones/%s/%d/%d" % [VERSION, ZONE_COUNT, direction], ints)

static func _sha(header: String, ints: PackedInt32Array) -> String:
    var ctx := HashingContext.new()
    ctx.start(HashingContext.HASH_SHA256)
    ctx.update(header.to_utf8_buffer())
    ctx.update(ints.to_byte_array())
    return ctx.finish().hex_encode()

# ================================================================== summary / export

func summary() -> Dictionary:
    var kmax := 0.0
    var wmin := INF
    var wmax := 0.0
    var ymin := INF
    var ymax := -INF
    var gmax := 0.0
    var turn := 0.0
    var hard_sides := 0
    var virtual_sides := 0
    var crossing := 0
    for k in n:
        kmax = maxf(kmax, absf(kappa[k]))
        var w := left_legal[k] + right_legal[k]
        wmin = minf(wmin, w)
        wmax = maxf(wmax, w)
        ymin = minf(ymin, y[k])
        ymax = maxf(ymax, y[k])
        gmax = maxf(gmax, absf(grade[k]))
        turn += kappa[k] * step
        hard_sides += int(left_type[k] == B_HARD) + int(right_type[k] == B_HARD)
        virtual_sides += int(left_type[k] == B_VIRTUAL) + int(right_type[k] == B_VIRTUAL)
        crossing += int((flags[k] & F_CROSSING) != 0)
    return {"contract": CONTRACT, "version": VERSION, "track_id": track_id, "title": title,
        "source_kind": source_kind, "adapter": adapter, "road_style": road_style,
        "nominal_width_m": nominal_width_m, "closed": closed, "direction": direction,
        "length_m": snappedf(length, 0.001), "stations": n, "step_m": snappedf(step, 0.000001),
        "legal_width_min_m": snappedf(wmin, 0.001), "legal_width_max_m": snappedf(wmax, 0.001),
        "min_radius_m": snappedf(1.0 / maxf(kmax, 1.0e-5), 0.1), "net_turn_deg": snappedf(rad_to_deg(turn), 0.1),
        "elevation_min_m": snappedf(ymin, 0.001), "elevation_max_m": snappedf(ymax, 0.001),
        "max_abs_grade": snappedf(gmax, 0.0001), "hard_side_share": snappedf(hard_sides / maxf(2.0 * n, 1.0), 0.0001),
        "virtual_side_share": snappedf(virtual_sides / maxf(2.0 * n, 1.0), 0.0001),
        "crossing_stations": crossing, "start_s": snappedf(start_s, 0.001), "finish_s": snappedf(finish_s, 0.001),
        "gates": gates.size(), "layers": layer_names, "surfaces": surface_names, "corners": corner_runs().size(),
        "geometry_hash": geometry_hash(), "zones_hash": zones_hash(), "source_key": source_key,
        "notes": notes, "adapter_stats": stats}

## Map data export (the contract as JSON-ready data). Arrays are per station, rounded to 1 mm /
## 1e-5 1/m / 1e-4; every value is derived from the live arrays, never stored back to a track.
func to_dict() -> Dictionary:
    var st := []
    for k in n:
        var e := zone_edges(k)
        st.append([snappedf(s_of(k), 0.001), snappedf(x[k], 0.001), snappedf(z[k], 0.001), snappedf(y[k], 0.001),
            snappedf(tx[k], 0.00001), snappedf(tz[k], 0.00001), snappedf(kappa[k], 0.00001), snappedf(grade[k], 0.0001),
            snappedf(left_legal[k], 0.001), snappedf(right_legal[k], 0.001),
            snappedf(left_hard[k], 0.001) if left_hard[k] != NO_LIMIT else null,
            snappedf(right_hard[k], 0.001) if right_hard[k] != NO_LIMIT else null,
            BOUNDARY_NAMES[left_type[k]], BOUNDARY_NAMES[right_type[k]], layer_names[layer[k]],
            segment[k], surface_names[surface[k]], flags[k], Array(e).map(func(v): return snappedf(v, 0.001))])
    return {"summary": summary(), "frame": {"x": "world X (east)", "z": "world Z (south)", "y": "world Y (up)",
            "right_normal": "(-tz, tx)", "offset": "+ = right of travel", "kappa": "+ = right-hand corner",
            "zones": "Z1 leftmost .. Z5 rightmost, equal fifths of the legal width"},
        "columns": ["s", "x", "z", "y", "tx", "tz", "kappa", "grade", "left_legal", "right_legal", "left_hard",
            "right_hard", "left_type", "right_type", "layer", "segment", "surface", "flags", "zone_edges"],
        "segment_kind": segment_kind, "segment_names": segment_names, "gates": Array(gates),
        "end_caps": end_caps, "corners": corner_runs(), "stations": st}
