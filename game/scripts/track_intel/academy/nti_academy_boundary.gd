extends RefCounted
## #160 Phase C - Academy VIRTUAL boundary logic (REF LAB 1.4: used by nti_academy_session.gd as a LAB overlay).
## A breach never pushes the car: it only marks the practice run INVALID with where/why.
## Progress is tracked with a windowed, forward-biased projection so a figure-eight
## crossing (or two strands close together) can never make the station jump.
## Frame: world metres, x east, z south. Lateral d > 0 = right of travel.

var path: PackedVector2Array
var stations: PackedFloat32Array
var closed: bool = false
var half_width: float = 6.0
var virtual_wall_side: int = 0        # 0 none, +1 right edge is a virtual wall, -1 left
var clip_window_m := Vector2(0.25, 1.0)   # bumper-to-virtual-wall distance that counts as a clip
var search_back_m: float = 4.0
var search_ahead_m: float = 14.0
var idx: int = 0
var s: float = 0.0
var max_jump_m: float = 0.0
var valid: bool = true
var breach: Dictionary = {}
var best_clip_m: float = INF
var clip_samples: int = 0

func setup(p: PackedVector2Array, width_m: float, is_closed: bool = false, wall_side: int = 0) -> void:
    path = p; closed = is_closed; half_width = width_m * 0.5; virtual_wall_side = wall_side
    stations = PackedFloat32Array([0.0])
    for i in range(1, p.size()):
        stations.append(stations[i - 1] + p[i - 1].distance_to(p[i]))
    reset()

func length() -> float:
    return stations[stations.size() - 1] + (path[path.size() - 1].distance_to(path[0]) if closed else 0.0)

func reset(start_index: int = 0) -> void:
    idx = start_index; s = stations[idx]; max_jump_m = 0.0; valid = true; breach = {}; best_clip_m = INF; clip_samples = 0

func _seg(i: int) -> Array:
    var n: int = path.size()
    var j: int = (i + 1) % n if closed else mini(i + 1, n - 1)
    return [path[i], path[j]]

## Project q on the path near the last station only. Returns {index, s, d, point, tangent}.
func project(q: Vector2) -> Dictionary:
    var n: int = path.size()
    var best := {"dist": INF}
    var back: int = int(ceil(search_back_m / 0.5)) + 2
    var ahead: int = int(ceil(search_ahead_m / 0.5)) + 2
    for k in range(-back, ahead + 1):
        var i: int = idx + k
        if closed: i = posmod(i, n)
        elif i < 0 or i >= n - 1: continue
        var ab: Array = _seg(i)
        var a: Vector2 = ab[0]; var b: Vector2 = ab[1]
        var seg_len: float = a.distance_to(b)
        if seg_len < 1e-6: continue
        var t: float = clampf((q - a).dot(b - a) / (seg_len * seg_len), 0.0, 1.0)
        var p: Vector2 = a.lerp(b, t)
        var along: float = stations[i] + t * seg_len
        if absf(along - s) > search_ahead_m + search_back_m and not closed: continue
        var dist: float = q.distance_to(p)
        if dist < float(best.dist):
            var tan: Vector2 = (b - a) / seg_len
            var right := Vector2(-tan.y, tan.x)   # x east, z south: right of travel
            best = {"dist": dist, "index": i, "s": along, "d": (q - p).dot(right), "point": p, "tangent": tan}
    return best

## One tick with the car's oriented body. Returns the tick's status.
func update(t: float, pos: Vector2, heading: float, half_len: float, half_wid: float) -> Dictionary:
    var pr := project(pos)
    if not pr.has("index"):
        return {"valid": valid}
    var jump: float = absf(float(pr.s) - s)
    if closed: jump = minf(jump, length() - jump)
    max_jump_m = maxf(max_jump_m, jump)
    idx = int(pr.index); s = float(pr.s)
    var fwd := Vector2(sin(heading), -cos(heading)); var rgt := Vector2(cos(heading), sin(heading))
    var corners := {"front_left": fwd * half_len - rgt * half_wid, "front_right": fwd * half_len + rgt * half_wid,
        "rear_left": -fwd * half_len - rgt * half_wid, "rear_right": -fwd * half_len + rgt * half_wid,
        "front_bumper": fwd * half_len, "rear_bumper": -fwd * half_len}
    var tan: Vector2 = pr.tangent; var right := Vector2(-tan.y, tan.x)
    var worst := -INF; var worst_name := ""
    for name in corners:
        var c: Vector2 = pos + corners[name]
        var d: float = (c - Vector2(pr.point)).dot(right)
        var over: float = absf(d) - half_width
        if over > worst: worst = over; worst_name = name
        if virtual_wall_side != 0 and signf(d) == float(virtual_wall_side):
            var gap: float = half_width - absf(d)
            if gap >= 0.0: best_clip_m = minf(best_clip_m, gap)
            if gap >= clip_window_m.x and gap <= clip_window_m.y: clip_samples += 1
    if valid and worst > 0.0:
        valid = false
        breach = {"t_s": snappedf(t, 0.001), "station_m": snappedf(s, 0.01), "body_point": worst_name,
            "overshoot_m": snappedf(worst, 0.01), "side": "right" if float(pr.d) > 0.0 else "left",
            "where": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01)], "reason": "VIRTUAL BOUNDARY BREACH: practice run invalid (no collision applied)"}
    return {"valid": valid, "s": s, "d": float(pr.d), "worst_overshoot_m": worst}
