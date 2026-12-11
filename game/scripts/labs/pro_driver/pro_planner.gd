extends RefCounted
class_name NitroProPlan
## NITRO PRO DRIVER LAB (#157): offline course plan, computed once before a run from the real
## course geometry, the car's own handling numbers and the chosen profile.
##  1. corridor: hard walls / paint minus the body's lateral extent at the planned drift angle,
##     minus the profile clearance (actual footprint, not a centre-line distance);
##  2. line: minimum-curvature lateral offset inside that corridor (elastic band, projected);
##  3. corners: heading change, apex, direction; driftable or grip by profile and feasibility;
##  4. drift reference: signed angle build-up before turn-in, hold, release or linked transition;
##  5. speed: lateral-acceleration limit (grip or drift capability) + forward/backward passes.
## Planning is separate from the fast input control (NitroProController), which only tracks it.

const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const RACE_CAR_SCALE := 1.15

var route: NitroProRoute
var profile: Dictionary
var caps: Dictionary
var line_n := PackedFloat32Array()
var line_kappa := PackedFloat32Array()
var v_ref := PackedFloat32Array()
var beta_ref := PackedFloat32Array()   # signed deg, sign convention of NitroDriveModel.drift_angle
var zone := PackedInt32Array()         # 0 grip, 1 drift build/hold, 2 transition, 3 release, 4 jump
var corners: Array[Dictionary] = []
var target_n := PackedFloat32Array()   # drift line target (outside-inside-outside)
var lo := PackedFloat32Array()         # planned corridor bounds for the car centre
var hi := PackedFloat32Array()
var plan_ms := 0.0

const ZONE_GRIP := 0
const ZONE_DRIFT := 1
const ZONE_TRANSITION := 2
const ZONE_RELEASE := 3
const ZONE_JUMP := 4

## Capability of a car from its real handling profile in the current physics mode (ARCADE_PLUS default).
static func car_caps(variant: String) -> Dictionary:
    var m := NitroDriveModel.new()
    CARS.configure_model(m, variant)
    var info: Dictionary = CARS.info(variant)
    var hl := float(info["length"]) * RACE_CAR_SCALE * 0.5 - 0.095
    var hw := float(info["width"]) * RACE_CAR_SCALE * 0.5 - 0.048
    return {"variant": variant, "half_length": hl, "half_width": hw, "wheelbase": m.wheelbase,
        "a_grip": minf(m.front_grip + m.rear_grip, m.yaw_lateral_budget) * 0.86,
        "drive": m.drive_accel, "brake": m.brake_accel, "top": m.top_speed_mps,
        "drag": m.drag_coeff, "knee": m.drag_knee_mps, "drag_high": m.drag_high_scale,
        "rolling": m.rolling_drag, "lock_mid": m.steer_lock_mid_deg, "lock_high": m.steer_lock_high_deg,
        "lock_rest": m.steer_lock_rest_deg}.merged(identify_drift(variant))

static var _drift_cache := {}

## The car's steady drift envelope, identified from its OWN drive model (no hand-authored table):
## flick at several speeds, then hold constant steering/throttle for 2.5 s; settled drifts
## (angle stable within 6 deg over the last second) give the sustainable lateral acceleration and
## the angle the car naturally holds there. Deterministic, ~0.1 s per car, cached.
static func identify_drift(variant: String) -> Dictionary:
    if _drift_cache.has(variant):
        return _drift_cache[variant]
    var best_a := 0.0
    var best_beta := 15.0
    var best_v := 15.0
    var settled := 0
    var dt := 1.0 / 60.0
    # Lateral acceleration versus held angle under drive (g >= 0.8), including the slowly
    # diverging (driver-stabilised) slides: a(beta) = c0 + c1 * beta, least squares.
    var sx := 0.0
    var sy := 0.0
    var sxx := 0.0
    var sxy := 0.0
    var npts := 0
    for v0 in [12.0, 17.0, 22.0, 27.0]:
        for st in [0.15, 0.3, 0.45, 0.6]:
            for g in [0.6, 0.8, 1.0]:
                var m := NitroDriveModel.new()
                CARS.configure_model(m, variant)
                m.reset(Vector2.ZERO, 0.0)
                m.velocity = Vector2(0.0, -v0)
                for i in 12:
                    m.step(dt, 0.9, 0.0, 0.0, 1.0)
                var ok := true
                var prev := atan2(m.velocity.x, -m.velocity.y)
                var a_sum := 0.0
                var n_sum := 0
                var b_first := -1.0
                for i in 150:
                    m.step(dt, st, g, 0.0, 0.0)
                    var vh := atan2(m.velocity.x, -m.velocity.y)
                    if i >= 90:
                        if b_first < 0.0:
                            b_first = absf(m.drift_angle)
                        a_sum += angle_difference(prev, vh) / dt * m.speed_mps()
                        n_sum += 1
                    prev = vh
                    if absf(m.drift_angle) > 75.0 or m.signed_forward_speed_mps() < 1.0:
                        ok = false
                        break
                var b_last := absf(m.drift_angle)
                if ok and n_sum > 0 and g >= 0.8 and b_first >= 12.0 and b_last <= 50.0:
                    var bm := 0.5 * (b_first + b_last)
                    var am := absf(a_sum / float(n_sum))
                    sx += bm; sy += am; sxx += bm * bm; sxy += bm * am; npts += 1
                if not ok or n_sum == 0 or b_last < 10.0 or absf(b_last - b_first) > 6.0:
                    continue
                settled += 1
                var a := absf(a_sum / float(n_sum))
                if a > best_a:
                    best_a = a
                    best_beta = b_last
                    best_v = m.speed_mps()
    var c1 := 0.0
    var c0 := maxf(best_a, 5.0)
    if npts >= 4:
        var den := float(npts) * sxx - sx * sx
        if absf(den) > 1e-6:
            c1 = clampf((float(npts) * sxy - sx * sy) / den, 0.0, 0.4)
            c0 = (sy - c1 * sx) / float(npts)
    var out := {"a_drift": maxf(best_a, 5.0), "beta_natural": best_beta, "v_drift_ident": best_v,
        "drift_settled_cases": settled, "a_beta_c0": c0, "a_beta_c1": c1, "a_beta_points": npts}
    _drift_cache[variant] = out
    return out

## Identified lateral acceleration of a held drift at angle beta (deg).
static func a_at(c: Dictionary, beta_deg: float) -> float:
    var a := float(c.get("a_beta_c0", c.a_drift)) + float(c.get("a_beta_c1", 0.0)) * absf(beta_deg)
    return clampf(a, 0.8 * float(c.a_drift), 1.7 * float(c.a_drift))

static func drag_at(c: Dictionary, v: float) -> float:
    var knee := float(c.knee)
    if v > knee:
        return float(c.drag) * (knee * knee + float(c.drag_high) * (v * v - knee * knee))
    return float(c.drag) * v * v

## Body lateral half-extent at a drift angle (deg).
static func lateral_extent(c: Dictionary, beta_deg: float) -> float:
    var b := deg_to_rad(absf(beta_deg))
    return float(c.half_length) * sin(b) + float(c.half_width) * cos(b)

func build(r: NitroProRoute, variant: String, prof: Dictionary) -> NitroProPlan:
    var t0 := Time.get_ticks_usec()
    route = r
    profile = prof
    caps = car_caps(variant)
    var n := r.n
    line_n.resize(n); line_kappa.resize(n); v_ref.resize(n); beta_ref.resize(n); lo.resize(n); hi.resize(n)
    zone.resize(n)
    line_n.fill(0.0)
    beta_ref.fill(0.0)
    zone.fill(ZONE_GRIP)
    # Corners come from the course's own centre line (never from a line we invented).
    _find_corners()
    # Pass 1: corridor for the expected angle on curved road, then the line.
    var expect := PackedFloat32Array()
    expect.resize(n)
    var drift_on := bool(profile.drift)
    for k in n:
        expect[k] = float(profile.beta_base) * 0.8 if drift_on and absf(r.kappa[k]) > 1.0 / 140.0 else 0.0
    _corridor(expect)
    _target_line()
    _optimise_line(900)
    _line_curvature()
    _drift_reference()
    # Pass 2: corridor for the planned angle, refine the line, then the final speed profile.
    var abs_beta := PackedFloat32Array()
    abs_beta.resize(n)
    for k in n:
        abs_beta[k] = absf(beta_ref[k])
    _corridor(abs_beta)
    _target_line()
    _optimise_line(500)
    _line_curvature()
    _speed_profile()
    plan_ms = float(Time.get_ticks_usec() - t0) / 1000.0
    return self

func _corridor(beta_abs: PackedFloat32Array) -> void:
    var clear := float(profile.clearance_m)
    var paint := float(profile.paint_margin_m)
    for k in route.n:
        var e := lateral_extent(caps, beta_abs[k])
        var lw := minf(route.wl[k] - e - clear, route.pl[k] - paint - (0.0 if route.kind == "cargo" else e))
        var rw := minf(route.wr[k] - e - clear, route.pr[k] - paint - (0.0 if route.kind == "cargo" else e))
        if route.flags[k] & NitroProRoute.FLAG_JUMP:
            lw = minf(lw, 0.6)
            rw = minf(rw, 0.6)
        if lw + rw < 0.2:
            var mid := (rw - lw) * 0.5
            lw = 0.1 - mid
            rw = 0.1 + mid
        lo[k] = -lw
        hi[k] = rw

## Elastic band inside the corridor: curvature smoothing plus a pull toward the target line
## (drift profiles: outside-inside-outside per corner; SAFE: no pull = minimum curvature).
func _optimise_line(iterations: int) -> void:
    var n := route.n
    var px := PackedFloat32Array()
    var py := PackedFloat32Array()
    px.resize(n)
    py.resize(n)
    var pull := float(profile.get("line_pull", 0.0))
    for k in n:
        line_n[k] = clampf(line_n[k], lo[k], hi[k])
    for it in iterations:
        for k in n:
            px[k] = route.cx[k] - route.ty[k] * line_n[k]
            py[k] = route.cy[k] + route.tx[k] * line_n[k]
        for k in n:
            if not route.closed and (k < 2 or k > n - 3):
                line_n[k] = clampf(target_n[k] if pull > 0.0 else 0.0, lo[k], hi[k])
                continue
            var a := route._idx(k - 1)
            var b := route._idx(k + 1)
            var qx := (px[a] + px[b]) * 0.5 - px[k]
            var qy := (py[a] + py[b]) * 0.5 - py[k]
            var move := qx * -route.ty[k] + qy * route.tx[k]
            line_n[k] = clampf(line_n[k] + 0.9 * move + pull * (target_n[k] - line_n[k]), lo[k], hi[k])

func _line_curvature() -> void:
    var n := route.n
    var h := PackedFloat32Array()
    h.resize(n)
    var px := PackedFloat32Array()
    var py := PackedFloat32Array()
    px.resize(n)
    py.resize(n)
    for k in n:
        px[k] = route.cx[k] - route.ty[k] * line_n[k]
        py[k] = route.cy[k] + route.tx[k] * line_n[k]
    for k in n:
        var a := route._idx(k - 2)
        var b := route._idx(k + 2)
        var d1 := Vector2(px[k] - px[a], py[k] - py[a])
        var d2 := Vector2(px[b] - px[k], py[b] - py[k])
        var ang := angle_difference(atan2(d1.x, -d1.y), atan2(d2.x, -d2.y))
        var span := (d1.length() + d2.length()) * 0.5
        h[k] = ang / maxf(span, 0.3) if span > 0.05 else 0.0
    for k in n:
        var acc := 0.0
        for d in range(-3, 4):
            acc += h[route._idx(k + d)]
        line_kappa[k] = acc / 7.0

## Corners of the real centre line: runs of same-sign curvature (R < 110 m) with a real heading
## change, split where the curvature falls to a clear minimum between two bends (Sweepers'
## "five bends" are five corners, not one long arc), tiny gaps bridged.
func _find_corners() -> void:
    corners.clear()
    var n := route.n
    var ds := route.step_m()
    var on := 1.0 / 110.0
    var sg := PackedInt32Array()
    sg.resize(n)
    for k in n:
        sg[k] = int(signf(route.kappa[k])) if absf(route.kappa[k]) >= on else 0
    # Scan origin: a straight sample (closed loops) so no corner is split at the seam.
    var origin := 0
    if route.closed:
        var best := INF
        for k in n:
            if absf(route.kappa[k]) < best:
                best = absf(route.kappa[k])
                origin = k
    var runs: Array[Vector3i] = []   # (first, last, sign) in unwrapped indices
    var k := 0
    while k < n:
        var i := origin + k
        var v := sg[route._idx(i)]
        if v == 0:
            k += 1
            continue
        var first := i
        while k < n and sg[route._idx(origin + k)] == v:
            k += 1
        runs.append(Vector3i(first, origin + k - 1, v))
    # Bridge gaps shorter than 5 m between runs of the same sign.
    var merged: Array[Vector3i] = []
    for r in runs:
        if not merged.is_empty():
            var last: Vector3i = merged[merged.size() - 1]
            if last.z == r.z and float(r.x - last.y - 1) * ds <= 5.0:
                merged[merged.size() - 1] = Vector3i(last.x, r.y, r.z)
                continue
        merged.append(r)
    # Split at clear curvature minima.
    var split: Array[Vector3i] = []
    for r in merged:
        split.append_array(_split_run(r, ds))
    for r in split:
        var turn := 0.0
        var peak := 0.0
        for i in range(r.x, r.y + 1):
            turn += route.kappa[route._idx(i)] * ds
            peak = maxf(peak, absf(route.kappa[route._idx(i)]))
        if absf(rad_to_deg(turn)) < 15.0:
            continue
        # Apex: where 55 % of the turn is done (a slightly late apex, as drivers take it).
        var acc := 0.0
        var apex := r.x
        for i in range(r.x, r.y + 1):
            acc += absf(route.kappa[route._idx(i)]) * ds
            if acc >= absf(turn) * 0.55:
                apex = i
                break
        corners.append({"first": route._idx(r.x), "last": route._idx(r.y), "apex": route._idx(apex),
            "first_u": r.x, "last_u": r.y, "dir": r.z, "turn_deg": rad_to_deg(turn), "r_min": 1.0 / maxf(peak, 1e-4),
            "s_first": route.s_of(route._idx(r.x)), "s_apex": route.s_of(route._idx(apex)),
            "s_last": route.s_of(route._idx(r.y)), "drift": false, "beta": 0.0, "v": 0.0})

func _split_run(r: Vector3i, ds: float) -> Array[Vector3i]:
    var out: Array[Vector3i] = []
    var len := r.y - r.x + 1
    if float(len) * ds < 24.0:
        out.append(r)
        return out
    # Deepest interior minimum of |kappa| with turn >= 15 deg on both sides.
    var best_i := -1
    var best_ratio := 0.5
    for i in range(r.x + 6, r.y - 5):
        var kv := absf(route.kappa[route._idx(i)])
        if kv > absf(route.kappa[route._idx(i - 1)]) or kv > absf(route.kappa[route._idx(i + 1)]):
            continue
        var pl := 0.0
        var tl := 0.0
        for j in range(r.x, i):
            pl = maxf(pl, absf(route.kappa[route._idx(j)]))
            tl += absf(route.kappa[route._idx(j)]) * ds
        var pr := 0.0
        var tr := 0.0
        for j in range(i + 1, r.y + 1):
            pr = maxf(pr, absf(route.kappa[route._idx(j)]))
            tr += absf(route.kappa[route._idx(j)]) * ds
        if rad_to_deg(tl) < 15.0 or rad_to_deg(tr) < 15.0:
            continue
        var ratio := kv / maxf(minf(pl, pr), 1e-4)
        if ratio < best_ratio:
            best_ratio = ratio
            best_i = i
    if best_i < 0:
        out.append(r)
        return out
    out.append_array(_split_run(Vector3i(r.x, best_i, r.z), ds))
    out.append_array(_split_run(Vector3i(best_i + 1, r.y, r.z), ds))
    return out

## Target lateral position for drift profiles: wide on entry, inside clip at the apex, out on exit;
## consecutive corners blend (same side = stay, opposite = cross over = transition line).
func _target_line() -> void:
    var n := route.n
    target_n.resize(n)
    target_n.fill(0.0)
    if float(profile.get("line_pull", 0.0)) <= 0.0 or corners.is_empty():
        return
    var ds := route.step_m()
    var f_in := float(profile.get("clip_in", 0.9))
    var f_out := float(profile.get("zone_out", 0.75))
    var keys: Array[Vector2] = []   # (unwrapped index, target n)
    var nc := corners.size()
    for ci in nc:
        var c: Dictionary = corners[ci]
        var d := int(c.dir)
        var span := int(c.last_u) - int(c.first_u)
        var lead := int(ceil((8.0 + 0.35 * float(span) * ds) / ds))
        # Neighbouring corners bound the entry / exit zones: a key never lands inside another bend.
        var prev_last := -1000000
        var next_first := 1000000
        if ci > 0:
            prev_last = int(corners[ci - 1].last_u)
        elif route.closed and nc > 1:
            prev_last = int(corners[nc - 1].last_u) - n
        if ci + 1 < nc:
            next_first = int(corners[ci + 1].first_u)
        elif route.closed and nc > 1:
            next_first = int(corners[0].first_u) + n
        var ki := maxi(int(c.first_u) - lead, prev_last + 3)
        var ka := int(c.first_u) + int(round(float(span) * 0.55))
        var ko := mini(int(c.last_u) + lead, next_first - 3)
        if ki <= int(c.first_u) - 4:
            var out_entry: float = lo[route._idx(ki)] if d > 0 else hi[route._idx(ki)]
            keys.append(Vector2(ki, out_entry * f_out))
        var inside: float = hi[route._idx(ka)] if d > 0 else lo[route._idx(ka)]
        keys.append(Vector2(ka, inside * f_in))
        if ko >= int(c.last_u) + 4:
            var out_exit: float = lo[route._idx(ko)] if d > 0 else hi[route._idx(ko)]
            keys.append(Vector2(ko, out_exit * f_out))
    keys.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
    var m := keys.size()
    for k in n:
        # Find the key interval around k (unwrapped on a loop).
        var val := 0.0
        var found := false
        for q in m:
            var a: Vector2 = keys[q]
            var b: Vector2 = keys[(q + 1) % m]
            var ax := a.x
            var bx := b.x if q + 1 < m else b.x + (float(n) if route.closed else 1e9)
            for shift in ([0.0, float(n), -float(n)] if route.closed else [0.0]):
                var x: float = float(k) + shift
                if x >= ax and x <= bx and bx > ax:
                    var w := smoothstep(0.0, 1.0, (x - ax) / (bx - ax))
                    val = lerpf(a.y, b.y, w)
                    found = true
                    break
            if found:
                break
        if not found:
            val = keys[0].y if float(k) < keys[0].x else keys[m - 1].y
        target_n[k] = clampf(val, lo[k], hi[k])

## Drift angle reference: build-up before turn-in, hold, release or linked transition.
func _drift_reference() -> void:
    beta_ref.fill(0.0)
    zone.fill(ZONE_GRIP)
    var n := route.n
    var ds := route.step_m()
    for k in n:
        if route.flags[k] & NitroProRoute.FLAG_JUMP:
            zone[k] = ZONE_JUMP
    if not bool(profile.drift):
        return
    # Planned speed for timing: drift capability at the radius of the planned line in the corner.
    var min_turn := float(profile.get("drift_turn_deg", 20.0))
    for c in corners:
        var peak := 1e-4
        var jump := false
        for k in range(int(c.first_u), int(c.last_u) + 1):
            peak = maxf(peak, absf(line_kappa[route._idx(k)]))
            if route.flags[route._idx(k)] & NitroProRoute.FLAG_JUMP:
                jump = true
        c.r_line = 1.0 / peak
        # Angle: the car's natural steady angle plus the profile's extra commitment, more on
        # longer bends; bounded by the profile range.
        var base := minf(float(profile.beta_base), float(caps.beta_natural) + float(profile.get("beta_extra", 8.0)))
        var mag := base + 5.0 * clampf((absf(float(c.turn_deg)) - 70.0) / 90.0, -1.0, 1.0)
        c.beta = clampf(mag, 15.0, float(profile.beta_max))
        # The slide's lateral acceleration grows with the held angle: plan the speed at that angle.
        var v := sqrt(a_at(caps, float(c.beta)) * float(profile.a_lat_scale) * float(c.r_line))
        c.drift = not jump and absf(float(c.turn_deg)) >= min_turn and v * 3.6 >= float(profile.min_drift_kmh)
        c.jump = jump
        c.v = v
    # A short opposite flick between two drift corners is driven as a transition, not released.
    for ci in corners.size():
        var c: Dictionary = corners[ci]
        if bool(c.drift) or bool(c.jump) or absf(float(c.turn_deg)) < 10.0:
            continue
        var prev_ok := ci > 0 and bool(corners[ci - 1].drift)
        var next_ok := ci + 1 < corners.size() and bool(corners[ci + 1].drift)
        if route.closed and corners.size() > 2:
            prev_ok = bool(corners[ci - 1].drift)
            next_ok = bool(corners[(ci + 1) % corners.size()].drift)
        if prev_ok and next_ok and float(c.v) * 3.6 >= float(profile.min_drift_kmh):
            c.drift = true
            c.beta = maxf(float(c.beta) * 0.8, 14.0)
    for c in corners:
        if not bool(c.drift):
            c.beta = 0.0
    # Signed hold value per corner (model sign: drift_angle > 0 while turning left, dir < 0).
    var entry_s := float(profile.entry_s)
    var exit_s := float(profile.exit_s)
    var link_s := float(profile.link_s)
    for ci in corners.size():
        var c: Dictionary = corners[ci]
        if not c.drift:
            continue
        var sign := -float(c.dir)
        var v := float(c.v)
        var b_in := int(ceil(v * entry_s / ds))
        var b_out := int(ceil(v * exit_s / ds))
        var hold_from := int(c.first) - int(ceil(2.0 / ds))
        var hold_to := int(c.last)
        if route.closed and hold_to < int(c.first):
            hold_to += n
        # A slide keeps turning the car for most of a second after the driver unwinds, so the
        # hold ends before the bend does (never before the apex) and the release is done by the
        # time the road straightens.
        var apex := int(c.apex)
        if route.closed and apex < int(c.first):
            apex += n
        hold_to = maxi(apex, hold_to - int(ceil(v * float(profile.get("exit_lead_s", 0.6)) / ds)))
        # Build-up.
        for d in range(b_in, 0, -1):
            var k := route._idx(hold_from - d)
            var w := 1.0 - float(d) / float(b_in + 1)
            if zone[k] == ZONE_GRIP:
                beta_ref[k] = sign * float(c.beta) * w
                zone[k] = ZONE_DRIFT
        for k0 in range(hold_from, hold_to + 1):
            var k := route._idx(k0)
            beta_ref[k] = sign * float(c.beta)
            zone[k] = ZONE_DRIFT
        # Link to the next drift corner, or release.
        var nxt: Dictionary = {}
        if ci + 1 < corners.size():
            nxt = corners[ci + 1]
        elif route.closed and not corners.is_empty():
            nxt = corners[0]
        var linked := false
        if not nxt.is_empty() and bool(nxt.drift) and nxt != c:
            var gap_m := route.ds_between(route.s_of(int(c.last)), route.s_of(int(nxt.first))) if route.closed \
                else float(nxt.s_first) - float(c.s_last)
            if gap_m >= 0.0 and gap_m <= v * link_s + 4.0:
                linked = true
                var nsign := -float(nxt.dir)
                var steps := maxi(1, int(ceil((gap_m + 2.0) / ds)))
                for d in steps:
                    var k := route._idx(hold_to + 1 + d)
                    var w := float(d + 1) / float(steps + 1)
                    var target := lerpf(sign * float(c.beta), nsign * float(nxt.beta), smoothstep(0.0, 1.0, w))
                    beta_ref[k] = target
                    zone[k] = ZONE_TRANSITION if nsign != sign else ZONE_DRIFT
        if not linked:
            for d in b_out:
                var k := route._idx(hold_to + 1 + d)
                if zone[k] != ZONE_GRIP:
                    break
                var w := 1.0 - float(d + 1) / float(b_out + 1)
                beta_ref[k] = sign * float(c.beta) * w
                zone[k] = ZONE_RELEASE
    if not route.closed:
        # No drift before the start line run-up settles or past the finish line.
        for k in n:
            var s := route.s_of(k)
            if s < route.s_start + 6.0 or s > route.s_finish + 2.0:
                beta_ref[k] = 0.0
                zone[k] = ZONE_GRIP if zone[k] != ZONE_JUMP else ZONE_JUMP

func _speed_profile() -> void:
    var n := route.n
    var ds := route.step_m()
    var lat := float(caps.a_grip) * float(profile.a_lat_scale)
    var lat_d := float(caps.a_drift) * float(profile.a_lat_scale)
    var cap := minf(float(profile.v_cap_mps), float(caps.top) - 3.0)
    var v := PackedFloat32Array()
    v.resize(n)
    for k in n:
        var a := lat
        if zone[k] in [ZONE_DRIFT, ZONE_TRANSITION]:
            a = lat_d if absf(beta_ref[k]) < 12.0 else a_at(caps, beta_ref[k]) * float(profile.a_lat_scale)
        var kap := maxf(absf(line_kappa[k]), 1e-4)
        var lim := sqrt(a / kap)
        # Steering lock bound at speed (tan(lock)/wheelbase), with drift the slip adds rotation.
        v[k] = minf(cap, lim)
        if zone[k] == ZONE_JUMP:
            v[k] = minf(v[k], 19.0)
    # A corner is driven at the speed of its MEAN radius on the planned line (heading change over
    # path length): a line that straightens locally must not invite a faster entry.
    for c in corners:
        var path_len := 0.0
        for k0 in range(int(c.first_u), int(c.last_u)):
            path_len += line_point(k0).distance_to(line_point(k0 + 1))
        var r_mean := path_len / maxf(deg_to_rad(absf(float(c.turn_deg))), 0.05)
        var a := a_at(caps, float(c.beta)) * float(profile.a_lat_scale) if bool(c.drift) else lat
        var v_c := sqrt(a * r_mean)
        c.r_mean = r_mean
        c.v_corner = v_c
        for k0 in range(int(c.first_u), int(c.last_u) + 1):
            var k := route._idx(k0)
            v[k] = minf(v[k], v_c)
    var brake := float(caps.brake) * float(profile.a_brake_scale)
    var passes := 3 if route.closed else 1
    for _p in passes:
        for i in range(n - 1, -1, -1):
            var k := i
            var nk := route._idx(k + 1)
            if not route.closed and k == n - 1:
                continue
            v[k] = minf(v[k], sqrt(v[nk] * v[nk] + 2.0 * brake * ds))
        for i in n:
            var k := i
            var pk := route._idx(k - 1)
            if not route.closed and k == 0:
                v[k] = minf(v[k], 2.0)
                continue
            var acc := maxf(0.5, (float(caps.drive) * float(profile.a_drive_scale) - float(caps.rolling) - drag_at(caps, v[pk])) * 0.9)
            if zone[k] in [ZONE_DRIFT, ZONE_TRANSITION]:
                acc *= 0.6
            v[k] = minf(v[k], sqrt(v[pk] * v[pk] + 2.0 * acc * ds))
    v_ref = v

## Planned line point and tangent at a station.
func line_point(k: int) -> Vector2:
    var i := route._idx(k)
    return Vector2(route.cx[i] - route.ty[i] * line_n[i], route.cy[i] + route.tx[i] * line_n[i])

func clip_windows() -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    for c in corners:
        out.append({"apex_s": snappedf(float(c.s_apex), 0.1), "first_s": snappedf(float(c.s_first), 0.1),
            "last_s": snappedf(float(c.s_last), 0.1), "dir": "right" if int(c.dir) > 0 else "left",
            "turn_deg": snappedf(float(c.turn_deg), 0.1), "r_min_m": snappedf(float(c.r_min), 0.1),
            "drift": bool(c.drift), "beta_deg": snappedf(float(c.beta), 0.1),
            "inner_target_n": snappedf(line_n[int(c.apex)], 0.01)})
    return out

func summary() -> Dictionary:
    var drift_m := 0.0
    var ds := route.step_m()
    var vmax := 0.0
    var vmin := INF
    for k in route.n:
        if zone[k] in [ZONE_DRIFT, ZONE_TRANSITION, ZONE_RELEASE]:
            drift_m += ds
        vmax = maxf(vmax, v_ref[k])
        vmin = minf(vmin, v_ref[k])
    var driftable := 0
    for c in corners:
        if bool(c.drift):
            driftable += 1
    return {"profile": profile.id, "car": caps.variant, "corners": corners.size(), "drift_corners": driftable,
        "drift_zone_m": snappedf(drift_m, 0.1), "v_ref_kmh_min": snappedf(vmin * 3.6, 0.1),
        "v_ref_kmh_max": snappedf(vmax * 3.6, 0.1), "plan_ms": snappedf(plan_ms, 0.1)}
