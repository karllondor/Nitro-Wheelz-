extends RefCounted
## #160 Phase C - NITRO DRIVER ACADEMY drift controller (LAB, not wired into production).
##
## A driver, not a physics shortcut: every tick it reads what a driver can see (speed, drift angle, how
## fast the course turns, where the car is relative to the line) and answers with the four real inputs
## the player has - steer, gas, brake, handbrake - which go through the unchanged drive model. It never
## writes the model's state.
##
## Follows any path (polyline, x east / z south) in a held drift:
##   * course loop (steer): the VELOCITY direction, not the nose, follows the line. Commanded curvature =
##     path curvature a little ahead + lateral error + course error; steer tracks it with PI on the
##     measured path curvature (path_rate / v).
##   * angle loop (gas): more gas swings the rear out (power loss of rear grip) - PI-D on the drift angle
##     in the direction of the turn.
##   * entry: a short handbrake pull with full steer into the first turn (power-over), only when the
##     car is not drifting yet.
##   * transition (figure eight): where the line's curvature changes sign the angle target ramps through
##     zero, gas is lifted briefly so the weight swings, the steer integrator is mirrored.
##   * speed: a driver knows how hard the car can turn sideways (alat, m/s2, learned per car); the speed
##     the line allows ahead is sqrt(alat * R); above it the gas is capped and then the brake comes in.
##   * spin guard: past the angle limit the gas is cut and the steer goes with the slide.
## Profiles SAFE / PRO / CONTENT only change targets and margins, never physics. Gains (per car, found
## by the academy tuner like a driver learns a car) may also carry k_y / k_course / lookahead_s.
## Frame and signs (drive_model.gd): steer < 0 = left; a left turn has path_rate < 0 and drift_angle > 0
## (degrees). Curvature k is signed like steer: k < 0 = left.

const PROFILES := {
    "SAFE": {"beta_deg": 18.0, "beta_limit_deg": 45.0, "lookahead_s": 0.45, "k_y": 0.012, "k_course": 0.9, "lift_s": 0.30},
    "PRO": {"beta_deg": 28.0, "beta_limit_deg": 60.0, "lookahead_s": 0.35, "k_y": 0.015, "k_course": 1.0, "lift_s": 0.22},
    "CONTENT": {"beta_deg": 38.0, "beta_limit_deg": 72.0, "lookahead_s": 0.30, "k_y": 0.012, "k_course": 0.9, "lift_s": 0.18},
}
const DEFAULT_GAINS := {"kg": 0.030, "ig": 0.020, "dg": 0.004, "g_ff": 0.70, "ks": 6.0, "is": 4.0, "s_ff": 0.25,
    "alat": 6.5, "kv": 0.25, "kbrake": 0.25}

var profile: Dictionary = PROFILES["PRO"].duplicate()
var gains: Dictionary = DEFAULT_GAINS.duplicate()
var beta_target_deg: float = 28.0          # overrides the profile angle when set by the caller

# path
var path := PackedVector2Array()
var stations := PackedFloat32Array()
var curv := PackedFloat32Array()            # signed curvature per point (1/m), steer sign convention
var plan_sigma := PackedFloat32Array()      # drift direction planned at each point (-1 left, +1 right, 0 none)
var plan_share := PackedFloat32Array()      # share of the angle target planned at each point (0..1)
const LINK_M := 45.0                        # a straight shorter than this between two turns is driven sideways
var closed := false
var idx: int = 0
var s: float = 0.0

# state
var _ig_acc: float = 0.0
var _is_acc: float = 0.0
var _prev_beta: float = 0.0
var _prev_course: float = INF
var _sigma: float = 0.0
var _lift: float = 0.0
var _entry: float = 0.0
var _no_drift: float = 0.0
var _drifting := false
var last := {}

func set_profile(name: String) -> void:
    profile = (PROFILES.get(name, PROFILES["PRO"]) as Dictionary).duplicate()
    beta_target_deg = float(profile["beta_deg"])

## A polyline to drive (>= 3 points, about 0.5-1.5 m apart). Curvature from three-point circles, smoothed.
func set_path(p: PackedVector2Array, is_closed: bool) -> void:
    path = p
    closed = is_closed
    stations = PackedFloat32Array([0.0])
    for i in range(1, p.size()):
        stations.append(stations[i - 1] + p[i - 1].distance_to(p[i]))
    var n: int = p.size()
    var raw := PackedFloat32Array()
    raw.resize(n)
    for i in range(n):
        var a: Vector2 = p[posmod(i - 1, n)] if closed or i > 0 else p[0]
        var b: Vector2 = p[i]
        var c: Vector2 = p[posmod(i + 1, n)] if closed or i < n - 1 else p[n - 1]
        var ab: float = a.distance_to(b)
        var bc: float = b.distance_to(c)
        var ca: float = c.distance_to(a)
        var cross: float = (b - a).cross(c - b)
        raw[i] = 0.0 if ab * bc * ca < 1e-9 else 2.0 * cross / (ab * bc * ca)
    curv = PackedFloat32Array()
    curv.resize(n)
    for i in range(n):
        var acc := 0.0
        var cnt := 0
        for k in range(-2, 3):
            var j: int = i + k
            if closed:
                j = posmod(j, n)
            elif j < 0 or j >= n:
                continue
            acc += raw[j]
            cnt += 1
        curv[i] = acc / float(cnt)
    reset()

    _plan()

## In x east / z south a left turn (steer < 0) has cross((b-a),(c-b)) < 0: the curvature above already
## carries the steer sign.

## The drift plan: in a turn, angle in the turn's direction; on a straight shorter than LINK_M between two
## turns the slide is carried through - same direction for two same-hand turns, and for opposite turns
## (a figure-eight crossing) the swing to the new side is planned at the middle of the straight.
func _plan() -> void:
    var n: int = path.size()
    plan_sigma = PackedFloat32Array()
    plan_sigma.resize(n)
    plan_share = PackedFloat32Array()
    plan_share.resize(n)
    for i in range(n):
        plan_sigma[i] = signf(curv[i]) if absf(curv[i]) > 0.004 else 0.0
        plan_share[i] = clampf(absf(curv[i]) * 25.0, 0.0, 1.0)
    var i0: int = 0
    var guard: int = 0
    while guard < 2 * n:
        guard += 1
        # find a straight run (sigma 0) starting at i0
        if plan_sigma[i0 % n] != 0.0:
            i0 += 1
            if i0 >= (2 * n if closed else n):
                break
            continue
        var a: int = i0
        var b: int = a
        while plan_sigma[b % n] == 0.0 and b - a < n:
            b += 1
            if not closed and b >= n:
                break
        if not closed and (a == 0 or b >= n):
            i0 = b + 1
            if i0 >= n:
                break
            continue
        var before: float = plan_sigma[posmod(a - 1, n)]
        var after: float = plan_sigma[b % n]
        var length: float = 0.0
        for k in range(a, b):
            length += path[k % n].distance_to(path[(k + 1) % n])
        if length <= LINK_M and before != 0.0 and after != 0.0:
            var acc: float = 0.0
            for k in range(a, b):
                plan_share[k % n] = 1.0
                plan_sigma[k % n] = before if (after == before or acc < 0.5 * length) else after
                acc += path[k % n].distance_to(path[(k + 1) % n])
        i0 = b
        if i0 >= (2 * n if closed else n) or (closed and i0 >= n + a and a < n):
            break

func reset(start_index: int = 0) -> void:
    idx = start_index
    s = stations[idx] if stations.size() > 0 else 0.0
    _ig_acc = 0.0
    _is_acc = 0.0
    _prev_beta = 0.0
    _prev_course = INF
    _sigma = 0.0
    _lift = 0.0
    _entry = 0.0
    _no_drift = 0.0
    _drifting = false
    last = {}

func path_length() -> float:
    return stations[stations.size() - 1] + (path[path.size() - 1].distance_to(path[0]) if closed else 0.0)

func _project(q: Vector2) -> Dictionary:
    var n: int = path.size()
    var best := {"dist": INF}
    for k in range(-8, 30):
        var i: int = idx + k
        if closed:
            i = posmod(i, n)
        elif i < 0 or i >= n - 1:
            continue
        var j: int = (i + 1) % n
        var a: Vector2 = path[i]
        var b: Vector2 = path[j]
        var l2: float = a.distance_squared_to(b)
        if l2 < 1e-9:
            continue
        var t: float = clampf((q - a).dot(b - a) / l2, 0.0, 1.0)
        var p: Vector2 = a.lerp(b, t)
        var dd: float = q.distance_to(p)
        if dd < float(best["dist"]):
            var tg: Vector2 = (b - a).normalized()
            best = {"dist": dd, "i": i, "t": t, "p": p, "tan": tg, "lat": (q - p).dot(Vector2(-tg.y, tg.x))}
    return best

func _index_ahead(dist_ahead: float) -> int:
    var n: int = path.size()
    var i: int = idx
    var acc: float = 0.0
    while acc < dist_ahead:
        var j: int = i + 1
        if closed:
            j = posmod(j, n)
        elif j >= n:
            break
        acc += path[i].distance_to(path[j])
        i = j
    return i

func _curv_at(dist_ahead: float) -> float:
    var n: int = path.size()
    var i: int = idx
    var acc: float = 0.0
    while acc < dist_ahead:
        var j: int = i + 1
        if closed:
            j = posmod(j, n)
        elif j >= n:
            break
        acc += path[i].distance_to(path[j])
        i = j
    return curv[i]

## One driver decision. model: the NitroDriveModel being driven (read only). Returns
## {steer, gas, brake, handbrake} for this tick (same values for both half steps).
func update(model, dt: float) -> Dictionary:
    var q: Vector2 = model.position
    var pr: Dictionary = _project(q)
    if pr.has("i"):
        idx = int(pr["i"])
        s = stations[idx] + float(pr["t"]) * path[idx].distance_to(path[(idx + 1) % path.size()])
    var v: float = model.speed_mps()
    var course: float = model.velocity.angle() if v > 0.5 else model.heading - PI * 0.5
    var path_rate: float = 0.0
    if _prev_course != INF and dt > 0.0:
        path_rate = wrapf(course - _prev_course, -PI, PI) / dt
    _prev_course = course
    var k_meas: float = path_rate / maxf(v, 2.0)
    # where the line goes next (course, not nose)
    var look: float = maxf(2.0, v * float(gains.get("lookahead_s", profile["lookahead_s"])))
    var k_path: float = _curv_at(look)
    var tan: Vector2 = pr.get("tan", Vector2.RIGHT)
    var course_err: float = wrapf(tan.angle() - course, -PI, PI)        # > 0: line turns right of travel
    var lat: float = float(pr.get("lat", 0.0))                           # > 0: car is right of the line
    var k_cmd: float = k_path - float(gains.get("k_y", profile["k_y"])) * clampf(lat, -8.0, 8.0) \
        + float(gains.get("k_course", profile["k_course"])) * clampf(course_err, -0.6, 0.6) / maxf(look, 4.0)
    # direction of the slide from the plan a little ahead; a sign change is a transition
    var ia: int = _index_ahead(look)
    var sigma_new: float = _sigma
    if plan_sigma[ia] != 0.0:
        sigma_new = plan_sigma[ia]
    if _sigma == 0.0:
        _sigma = sigma_new if sigma_new != 0.0 else -1.0
    elif sigma_new != _sigma:
        _sigma = sigma_new
        _lift = float(profile["lift_s"])
        _is_acc = -_is_acc
        _ig_acc *= 0.5
    var beta: float = model.drift_angle
    var b: float = -_sigma * beta                                         # drift angle in the turn direction
    var b_rate: float = (b - (-_sigma * _prev_beta)) / maxf(dt, 1e-4)
    _prev_beta = beta
    # angle target: ramps with how hard the line turns (none on a straight)
    var turn_share: float = plan_share[ia]
    var b_target: float = beta_target_deg * turn_share
    # ---- gas: angle loop
    var e_b: float = b_target - b
    _ig_acc = clampf(_ig_acc + e_b * dt, -20.0, 20.0)
    var gas: float = float(gains["g_ff"]) + float(gains["kg"]) * e_b + float(gains["ig"]) * _ig_acc - float(gains["dg"]) * b_rate
    if _lift > 0.0:
        _lift -= dt
        gas = minf(gas, 0.15)
    # ---- speed: what the line ahead allows
    var r_ahead: float = 1.0 / maxf(absf(k_path), 1.0 / 400.0)
    var v_allow: float = sqrt(float(gains["alat"]) * r_ahead)
    var over: float = v - v_allow
    var brake: float = 0.0
    if over > 1.0:
        gas = minf(gas, maxf(0.0, 1.0 - float(gains["kv"]) * (over - 1.0)))
    if over > 3.0:
        brake = clampf(float(gains["kbrake"]) * (over - 3.0), 0.0, 1.0)
        gas = 0.0
    # ---- steer: course loop (PI on curvature, normalised by the commanded radius)
    var k_scale: float = maxf(absf(k_cmd), 1.0 / 60.0)
    var e_k: float = (k_cmd - k_meas) / k_scale
    _is_acc = clampf(_is_acc + e_k * dt, -1.5, 1.5)
    var steer: float = _sigma * float(gains["s_ff"]) * turn_share + float(gains["ks"]) * e_k * 0.1 + float(gains["is"]) * _is_acc * 0.1
    var handbrake: float = 0.0
    # ---- entry: not drifting yet but the line turns -> power-over with a short handbrake pull
    # a held drift is only re-entered when it is really lost (well under the target for a while)
    var lost: float = 0.25 if _drifting else 0.5
    if b < lost * b_target and b_target > 8.0 and v > 6.0 and over < 5.0:
        _no_drift += dt
    else:
        _no_drift = 0.0
        if b > 0.6 * b_target:
            _drifting = true
    if _no_drift > (0.6 if _drifting else 0.3) and _entry <= 0.0:
        _entry = float(gains.get("entry_s", 0.30))
        _drifting = false
    if _entry > 0.0:
        _entry -= dt
        handbrake = 1.0
        steer = _sigma
        gas = 1.0
        brake = 0.0
    # ---- spin guard
    var guard := false
    if b > float(profile["beta_limit_deg"]):
        guard = true
        gas = 0.0
        steer = -_sigma * 0.6
    last = {"s": s, "lat": lat, "course_err": course_err, "k_path": k_path, "k_cmd": k_cmd, "k_meas": k_meas,
        "beta": beta, "b": b, "b_target": b_target, "sigma": _sigma, "guard": guard, "entry": _entry > 0.0, "v_allow": v_allow}
    return {"steer": clampf(steer, -1.0, 1.0), "gas": clampf(gas, 0.0, 1.0), "brake": brake, "handbrake": handbrake}
