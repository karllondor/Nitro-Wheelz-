extends RefCounted
class_name NitroProRoute
## NITRO PRO DRIVER LAB (#157): a read-only, uniformly resampled view of a real course.
## Built from the game's own geometry (NitroDriftTrack centre line + wall edges, or the
## Cargo Crossover data in park_site.gd). Nothing here changes a track: it only measures it.
## Frame: x east, y = world z (south); right normal of a tangent t is (-t.y, t.x), the same
## convention as NitroDriveModel.right(). Lateral offset n > 0 = right of the travel direction.
## Signed curvature kappa > 0 = right-hand corner (heading increases, model yaw_rate > 0).

const SITE = preload("res://scripts/park/park_site.gd")
const DS := 1.0

var id := ""
var title := ""
var kind := "circuit"          # circuit | open_route | cargo
var closed := true
var n := 0
var length := 0.0
var cx := PackedFloat32Array()
var cy := PackedFloat32Array()
var tx := PackedFloat32Array()
var ty := PackedFloat32Array()
var kappa := PackedFloat32Array()
## Hard boundary (wall / barrier face) distance from the centre line, left and right.
var wl := PackedFloat32Array()
var wr := PackedFloat32Array()
## Soft boundary (painted road edge: leaving it = off-track). Equal to the walls on circuits.
var pl := PackedFloat32Array()
var pr := PackedFloat32Array()
var hz := PackedFloat32Array()
## Bit flags per sample: 1 = jump / airborne zone (no drift, straight line), 2 = ramp deck.
var flags := PackedInt32Array()
var s_start := 0.0
var s_finish := 0.0
## Ordered checkpoint stations (s) where the course defines them (Cargo gates).
var gates := PackedFloat32Array()

const FLAG_JUMP := 1
const FLAG_DECK := 2

## Centre line + edges of a race-scene NitroDriftTrack (circuits and open terrain routes).
static func from_track(track) -> NitroProRoute:
    var r := NitroProRoute.new()
    r.id = str(track.track_id)
    r.title = str(track.display_name)
    r.closed = bool(track.closed_loop)
    r.kind = "circuit" if r.closed else "open_route"
    var src: Array[Vector2] = track.centerline
    var left: Array[Vector2] = track.left_edge
    var right: Array[Vector2] = track.right_edge
    var heights: PackedFloat32Array = track.heights
    var m := src.size()
    # Arc length of the source samples.
    var arcs := PackedFloat32Array()
    arcs.resize(m + (1 if r.closed else 0))
    arcs[0] = 0.0
    for i in range(1, arcs.size()):
        arcs[i] = arcs[i - 1] + src[i % m].distance_to(src[i - 1])
    var total: float = arcs[arcs.size() - 1]
    r.length = total
    r.n = maxi(8, int(floor(total / DS)) + (0 if r.closed else 1))
    var step := total / float(r.n if r.closed else r.n - 1)
    r._alloc()
    var j := 0
    for k in r.n:
        var s := float(k) * step
        while j < arcs.size() - 2 and arcs[j + 1] < s:
            j += 1
        var a := j % m
        var b := (j + 1) % m
        var seg := maxf(arcs[j + 1] - arcs[j], 0.0001)
        var t := clampf((s - arcs[j]) / seg, 0.0, 1.0)
        var c: Vector2 = src[a].lerp(src[b], t)
        var le: Vector2 = left[a].lerp(left[b], t)
        var ri: Vector2 = right[a].lerp(right[b], t)
        r.cx[k] = c.x
        r.cy[k] = c.y
        r.hz[k] = lerpf(heights[a], heights[b], t) if heights.size() == m else 0.0
        r._tmp_left.append(le)
        r._tmp_right.append(ri)
    r._finish_geometry(step)
    # Walls are the drawn edges (barrier face 0.10 m outside, probes stop 0.05 m past the edge).
    for k in r.n:
        var c := Vector2(r.cx[k], r.cy[k])
        var nr := Vector2(-r.ty[k], r.tx[k])
        var dl: float = (r._tmp_left[k] - c).dot(nr)
        var dr: float = (r._tmp_right[k] - c).dot(nr)
        # The DNA edges are centre -/+ normal * halfwidth; identify which one lies right.
        r.wl[k] = -minf(dl, dr)
        r.wr[k] = maxf(dl, dr)
        r.pl[k] = r.wl[k]
        r.pr[k] = r.wr[k]
    r._tmp_left.clear()
    r._tmp_right.clear()
    if r.closed:
        r.s_start = 0.0
        r.s_finish = r.length
    else:
        r.s_start = float(track.arc_lengths[track.start_index])
        r.s_finish = float(track.finish_progress) * float(track.length_metres)
    return r

## The Cargo Crossover V6 one-way course (#155): G1 START west gate -> ... -> G2 finish.
## The painted road is 7 m wide; containers stand 0.75 m off the paint, so the hard boundary is
## the paint edge + 0.75 m except on the railed ramps and the tunnel roof (rails at the paint).
static func from_cargo() -> NitroProRoute:
    var r := NitroProRoute.new()
    r.id = "nitro_wheelz_park/cargo_crossover_v6"
    r.title = "Drift Park · Cargo Crossover V6"
    r.kind = "cargo"
    r.closed = false
    var pts := PackedVector2Array()
    pts.append_array(SITE.cargo_route("in", 0.5))
    var out_pts: PackedVector2Array = SITE.cargo_route("out", 0.5)
    pts.append_array(out_pts)
    var dense: PackedVector2Array = _dedupe(pts)
    var arcs := PackedFloat32Array()
    arcs.resize(dense.size())
    arcs[0] = 0.0
    for i in range(1, dense.size()):
        arcs[i] = arcs[i - 1] + dense[i].distance_to(dense[i - 1])
    r.length = arcs[arcs.size() - 1]
    r.n = int(floor(r.length / DS)) + 1
    var step := r.length / float(r.n - 1)
    r._alloc()
    var j := 0
    for k in r.n:
        var s := float(k) * step
        while j < dense.size() - 2 and arcs[j + 1] < s:
            j += 1
        var t := clampf((s - arcs[j]) / maxf(arcs[j + 1] - arcs[j], 0.0001), 0.0, 1.0)
        var c: Vector2 = dense[j].lerp(dense[j + 1], t)
        r.cx[k] = c.x
        r.cy[k] = c.y
    r._finish_geometry(step)
    var half := SITE.CARGO_ROAD_WIDTH * 0.5
    for k in r.n:
        var c := Vector2(r.cx[k], r.cy[k])
        r.pl[k] = half
        r.pr[k] = half
        var hard := half + 0.75
        # Guard rails stand at the paint edge on the raised upper road (ramps, tunnel roof).
        var rail: int = SITE._barrier_zone(c, Vector2(r.tx[k], r.ty[k]))
        var deck_h := SITE.cargo_deck_height(c)
        if deck_h > 0.05 or SITE.CARGO_GAP.has_point(c):
            r.flags[k] |= FLAG_DECK
        if SITE.CARGO_JUMP_ZONE.has_point(c) and absf(c.y - SITE.CARGO_UPPER_Z) < half + 1.0:
            r.flags[k] |= FLAG_JUMP
        r.wl[k] = hard
        r.wr[k] = hard
        r.hz[k] = deck_h
        if rail >= 0:
            r.wl[k] = half - 0.02
            r.wr[k] = half - 0.02
    # Gates in driving order (start, checkpoints, finish) as route stations.
    var hint := 0
    for g in SITE.cargo_run_gates():
        var loc := r.locate(Vector2(g.at), hint, 400)
        r.gates.append(loc.z)
        hint = int(loc.x)
    r.s_start = r.gates[0]
    r.s_finish = r.gates[r.gates.size() - 1]
    return r

static func _dedupe(pts: PackedVector2Array) -> PackedVector2Array:
    var out := PackedVector2Array()
    for p in pts:
        if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.05:
            out.append(p)
    return out

var _tmp_left: Array[Vector2] = []
var _tmp_right: Array[Vector2] = []

func _alloc() -> void:
    cx.resize(n); cy.resize(n); tx.resize(n); ty.resize(n); kappa.resize(n)
    wl.resize(n); wr.resize(n); pl.resize(n); pr.resize(n); hz.resize(n)
    flags.resize(n)
    flags.fill(0)
    hz.fill(0.0)

func _finish_geometry(step: float) -> void:
    for k in n:
        var a := _idx(k - 1)
        var b := _idx(k + 1)
        var t := Vector2(cx[b] - cx[a], cy[b] - cy[a]).normalized()
        tx[k] = t.x
        ty[k] = t.y
    # Signed curvature from the heading change over +-3 m (smoothed).
    var raw := PackedFloat32Array()
    raw.resize(n)
    for k in n:
        var a := _idx(k - 3)
        var b := _idx(k + 3)
        var ha := atan2(tx[a], -ty[a])
        var hb := atan2(tx[b], -ty[b])
        var span := float(b - a) * step if (b > a) else 6.0 * step
        raw[k] = angle_difference(ha, hb) / maxf(span, 0.5)
    for k in n:
        var acc := 0.0
        var w := 0.0
        for d in range(-2, 3):
            acc += raw[_idx(k + d)]
            w += 1.0
        kappa[k] = acc / w
    length = step * float(n if closed else n - 1)

func _idx(k: int) -> int:
    return posmod(k, n) if closed else clampi(k, 0, n - 1)

func s_of(k: int) -> float:
    return float(k) * (length / float(n if closed else n - 1))

func step_m() -> float:
    return length / float(n if closed else n - 1)

func index_of_s(s: float) -> int:
    var k := int(round(s / step_m()))
    return _idx(k)

func wrap_s(s: float) -> float:
    return fposmod(s, length) if closed else clampf(s, 0.0, length)

## Signed forward distance from s_a to s_b (shortest way round on a loop).
func ds_between(s_a: float, s_b: float) -> float:
    var d := s_b - s_a
    if closed:
        d = fposmod(d + length * 0.5, length) - length * 0.5
    return d

func point(k: int) -> Vector2:
    var i := _idx(k)
    return Vector2(cx[i], cy[i])

func tangent(k: int) -> Vector2:
    var i := _idx(k)
    return Vector2(tx[i], ty[i])

func right(k: int) -> Vector2:
    var i := _idx(k)
    return Vector2(-ty[i], tx[i])

## Nearest station to p searched within +-window samples of hint.
## Returns Vector4(index, t-along-segment, s, n).
func locate(p: Vector2, hint: int, window: int = 12) -> Vector4:
    var best := INF
    var bi := hint
    var bt := 0.0
    var lo := hint - window
    var hi := hint + window
    if not closed:
        lo = maxi(0, lo)
        hi = mini(n - 2, hi)
    for k in range(lo, hi + 1):
        var a := _idx(k)
        var b := _idx(k + 1)
        var ax := cx[a]
        var ay := cy[a]
        var dx := cx[b] - ax
        var dy := cy[b] - ay
        var l2 := dx * dx + dy * dy
        var t := clampf(((p.x - ax) * dx + (p.y - ay) * dy) / maxf(l2, 1e-6), 0.0, 1.0)
        var qx := ax + dx * t - p.x
        var qy := ay + dy * t - p.y
        var d2 := qx * qx + qy * qy
        if d2 < best:
            best = d2
            bi = a
            bt = t
    var c := Vector2(cx[bi], cy[bi])
    var nxt := _idx(bi + 1)
    var seg := Vector2(cx[nxt], cy[nxt]) - c
    var q := c + seg * bt
    var tan := seg.normalized()
    var lateral := (p - q).dot(Vector2(-tan.y, tan.x))
    var s := s_of(bi) + seg.length() * bt
    return Vector4(bi, bt, s, lateral)

func locate_global(p: Vector2) -> Vector4:
    var best := INF
    var bi := 0
    for k in n:
        var d := Vector2(cx[k], cy[k]).distance_squared_to(p)
        if d < best:
            best = d
            bi = k
    return locate(p, bi, 6)

## Interpolated boundary distances at a fractional station.
func walls_at(i: int, t: float) -> Vector2:
    var j := _idx(i + 1)
    return Vector2(lerpf(wl[i], wl[j], t), lerpf(wr[i], wr[j], t))

func paint_at(i: int, t: float) -> Vector2:
    var j := _idx(i + 1)
    return Vector2(lerpf(pl[i], pl[j], t), lerpf(pr[i], pr[j], t))

## Tighten the hard boundaries with a real solid-geometry probe (e.g. the Park site's own
## resolve_contact with a point-sized body). probe(p: Vector2) -> bool (true = solid).
func refine_hard_bounds(probe: Callable, reach: float = 6.0, step: float = 0.1) -> void:
    for k in n:
        var c := point(k)
        var nr := right(k)
        for side in [-1.0, 1.0]:
            var limit: float = wl[k] if side < 0.0 else wr[k]
            var d := 0.0
            while d < minf(reach, limit):
                if probe.call(c + nr * side * d):
                    limit = maxf(0.0, d - step)
                    break
                d += step
            if side < 0.0:
                wl[k] = limit
            else:
                wr[k] = limit

func summary() -> Dictionary:
    var kmax := 0.0
    var wmin := INF
    var wmax := 0.0
    var turn := 0.0
    for k in n:
        kmax = maxf(kmax, absf(kappa[k]))
        wmin = minf(wmin, pl[k] + pr[k])
        wmax = maxf(wmax, pl[k] + pr[k])
        turn += absf(kappa[k]) * step_m()
    var zmin := INF
    var zmax := -INF
    for z in hz:
        zmin = minf(zmin, z)
        zmax = maxf(zmax, z)
    return {"id": id, "kind": kind, "closed": closed, "length_m": snappedf(length, 0.01), "samples": n,
        "min_radius_m": snappedf(1.0 / maxf(kmax, 1e-4), 0.1), "width_min_m": snappedf(wmin, 0.01),
        "width_max_m": snappedf(wmax, 0.01), "total_turn_deg": snappedf(rad_to_deg(turn), 1.0),
        "elevation_range_m": snappedf(zmax - zmin, 0.01), "s_start": snappedf(s_start, 0.01),
        "s_finish": snappedf(s_finish, 0.01), "gates": gates.size()}
