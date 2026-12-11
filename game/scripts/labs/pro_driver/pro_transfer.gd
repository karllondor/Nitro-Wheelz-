extends RefCounted
class_name NitroProTransfer
## NITRO PRO DRIVER LAB (#157): the unmeasured drive from the Park's normal start (race start
## placement, LAYOUT.START_POS) to the Cargo Crossover start box, stopping there facing G1 so the
## real START CARGO RUN control can arm. Real inputs only. The path is found by A* over a grid
## occupied by the Park's OWN collision function (site.resolve_contact) and the training cones;
## nothing is moved and nothing is teleported. This phase is logged but not part of the run metrics.

const SITE = preload("res://scripts/park/park_site.gd")
const LAYOUT = preload("res://scripts/park/park_layout.gd")
const CELL := 1.0
const CRUISE_MPS := 11.0
## Stop point inside CARGO_START_BOX, on the G1 line's approach, facing east.
const STOP_AT := Vector2(167.6, 46.84)
const APPROACH := Vector2(150.0, 46.84)

var race: Node
var path := PackedVector2Array()
var along := PackedFloat32Array()
var total := 0.0
var hint := 0
var clock := 0.0
var failed := ""
var half_length := 2.4
var half_width := 1.0
var _steer := 0.0
var _stopped_for := 0.0
var grid_ms := 0.0

func setup(race_node: Node, _variant: String, _seed: int) -> void:
    race = race_node
    half_length = float(race.track.body_half_length)
    half_width = float(race.track.body_half_width)
    var t0 := Time.get_ticks_usec()
    var start: Vector2 = race.model.position
    var found := _astar(start, APPROACH)
    grid_ms = float(Time.get_ticks_usec() - t0) / 1000.0
    if found.is_empty():
        failed = "no_path"
        found = PackedVector2Array([start, APPROACH])
    found.append(STOP_AT)
    path = _densify(found)
    along.resize(path.size())
    along[0] = 0.0
    for i in range(1, path.size()):
        along[i] = along[i - 1] + path[i].distance_to(path[i - 1])
    total = along[along.size() - 1]

func _astar(a: Vector2, b: Vector2) -> PackedVector2Array:
    var site = race.track.site
    var r := sqrt(half_length * half_length + half_width * half_width) + 0.6
    var lo := Vector2(minf(a.x, b.x) - 40.0, minf(a.y, b.y) - 40.0)
    var hi := Vector2(maxf(a.x, b.x) + 40.0, maxf(a.y, b.y) + 40.0)
    var w := int(ceil((hi.x - lo.x) / CELL))
    var h := int(ceil((hi.y - lo.y) / CELL))
    var blocked := PackedByteArray()
    blocked.resize(w * h)
    var cones: Array = LAYOUT.cones()
    for y in h:
        for x in w:
            var p := lo + Vector2(x + 0.5, y + 0.5) * CELL
            var bad: bool = site.resolve_contact(p, 0.0, r, r) != Vector2.ZERO
            if not bad:
                for c in cones:
                    if p.distance_to(c.pos) < r + 1.2:
                        bad = true
                        break
            blocked[y * w + x] = 1 if bad else 0
    var astar := AStarGrid2D.new()
    astar.region = Rect2i(0, 0, w, h)
    astar.cell_size = Vector2(CELL, CELL)
    astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
    astar.update()
    for y in h:
        for x in w:
            if blocked[y * w + x] == 1:
                astar.set_point_solid(Vector2i(x, y), true)
    var ia := Vector2i(int((a.x - lo.x) / CELL), int((a.y - lo.y) / CELL))
    var ib := Vector2i(int((b.x - lo.x) / CELL), int((b.y - lo.y) / CELL))
    astar.set_point_solid(ia, false)
    astar.set_point_solid(ib, false)
    var cells: Array[Vector2i] = astar.get_id_path(ia, ib)
    if cells.is_empty():
        return PackedVector2Array()
    var raw := PackedVector2Array()
    for c in cells:
        raw.append(lo + (Vector2(c) + Vector2(0.5, 0.5)) * CELL)
    raw[0] = a
    raw[raw.size() - 1] = b
    # String pulling: keep only the points needed for line-of-sight over free cells.
    var out := PackedVector2Array([raw[0]])
    var i := 0
    while i < raw.size() - 1:
        var j := raw.size() - 1
        while j > i + 1 and not _clear_line(raw[i], raw[j], blocked, lo, w, h):
            j -= 1
        out.append(raw[j])
        i = j
    return out

func _clear_line(a: Vector2, b: Vector2, blocked: PackedByteArray, lo: Vector2, w: int, h: int) -> bool:
    var steps := int(ceil(a.distance_to(b) / (CELL * 0.5)))
    for k in steps + 1:
        var p := a.lerp(b, float(k) / float(maxi(steps, 1)))
        var x := int((p.x - lo.x) / CELL)
        var y := int((p.y - lo.y) / CELL)
        if x < 0 or y < 0 or x >= w or y >= h or blocked[y * w + x] == 1:
            return false
    return true

## Rounded corners (quadratic blends) sampled every 0.5 m.
static func _densify(pts: PackedVector2Array) -> PackedVector2Array:
    var out := PackedVector2Array([pts[0]])
    for i in range(1, pts.size()):
        var a: Vector2 = pts[i - 1]
        var b: Vector2 = pts[i]
        var n := maxi(1, int(ceil(a.distance_to(b) / 0.5)))
        for k in range(1, n + 1):
            out.append(a.lerp(b, float(k) / float(n)))
    # Chaikin smoothing keeps the end points.
    for _pass in 3:
        var sm := PackedVector2Array([out[0]])
        for i in range(1, out.size() - 1):
            sm.append(out[i - 1] * 0.25 + out[i] * 0.5 + out[i + 1] * 0.25)
        sm.append(out[out.size() - 1])
        out = sm
    return out

func _locate(p: Vector2) -> int:
    var best := INF
    var bi := hint
    for k in range(maxi(0, hint - 10), mini(path.size(), hint + 40)):
        var d := path[k].distance_squared_to(p)
        if d < best:
            best = d
            bi = k
    hint = bi
    return bi

func tick(model: NitroDriveModel, dt: float) -> Vector4:
    clock += dt
    var k := _locate(model.position)
    var left := total - along[k]
    var v := model.signed_forward_speed_mps()
    var look := clampf(4.0 + 0.5 * maxf(v, 0.0), 4.0, 12.0)
    var j := k
    while j < path.size() - 1 and along[j] - along[k] < look:
        j += 1
    var target := path[j]
    if left < 4.0:
        target = STOP_AT + Vector2(8.0, 0.0)   # keep the nose on the G1 heading while stopping
    var to := target - model.position
    var f := model.forward()
    var alpha := atan2(f.x * to.y - f.y * to.x, f.dot(to))
    var steer_t := clampf(alpha / deg_to_rad(28.0), -1.0, 1.0)
    _steer = move_toward(_steer, steer_t, 3.0 * dt)
    # Turn radius limited cruise; brake to stop at STOP_AT (BRAKE released below 0.45 m/s so it
    # never selects reverse: the car coasts to the stop on rolling drag).
    var v_t := minf(CRUISE_MPS, sqrt(2.0 * 2.2 * maxf(left - 0.4, 0.0)))
    v_t = minf(v_t, 4.0 + 7.0 * (1.0 - absf(steer_t)))
    var gas := 0.0
    var brake := 0.0
    if v < v_t - 0.3:
        gas = clampf(0.35 + 0.25 * (v_t - v), 0.0, 0.8)
    elif v > v_t + 0.4 and v > 0.45:
        brake = clampf(0.3 * (v - v_t), 0.1, 0.9)
    if left < 0.6 and v > 0.45:
        brake = 0.6
        gas = 0.0
    return Vector4(_steer, gas, brake, 0.0)

func arrived(model: NitroDriveModel) -> bool:
    var inside := SITE.CARGO_START_BOX.has_point(model.position)
    if inside and model.speed_kmh() < 1.4:
        _stopped_for += 1.0 / 120.0
    else:
        _stopped_for = 0.0
    return _stopped_for > 0.15

func summary() -> Dictionary:
    return {"path_m": snappedf(total, 0.1), "points": path.size(), "grid_ms": snappedf(grid_ms, 0.1),
        "time_s": snappedf(clock, 0.01), "failed": failed}
