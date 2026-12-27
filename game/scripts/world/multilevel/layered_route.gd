extends RefCounted
## Optional v1 lab geometry. All positions are world metres, with +Y up.
## A segment ID belongs to its authored outgoing span. Never persist an array index.
const MAX_GRADE := 0.18
const MIN_HEADROOM := 4.5
const DECK_DEPTH := 0.8
const BORE_HEIGHT := 5.2
const ROOF_DEPTH := 0.8
const SHOULDER := 2.0
const CONTACT_HEIGHT := 2.5

var spans: Array[Dictionary] = []
var by_id := {}
var length_m := 0.0
var half_width := 0.0
var closed := true

## The adapter constructs a fresh route and publishes it only after validation.
func build(data: Dictionary) -> String:
    var nodes = data.get("segments")
    if data.get("version") != 1 or not nodes is Array or nodes.size() < 3:
        return "Unsupported or incomplete multilevel route"
    if typeof(data.get("closed")) != TYPE_BOOL or not _number(data.get("half_width")):
        return "Invalid route header"
    closed = data.closed
    half_width = float(data.half_width)
    if half_width < 3.0 or half_width > 20.0:
        return "Invalid road width"
    var positions: Array[Vector3] = []
    for node in nodes:
        if not node is Dictionary or not node.get("at") is Array or node.at.size() != 3:
            return "Expected a world XYZ knot"
        for v in node.at:
            if not _number(v):
                return "Invalid coordinate"
        positions.append(Vector3(node.at[0], node.at[1], node.at[2]))
    var count: int = nodes.size() if closed else nodes.size() - 1
    for i in count:
        var node: Dictionary = nodes[i]
        var id = node.get("id")
        var layer = node.get("layer")
        if not id is String or id.is_empty() or by_id.has(id) or not layer is String or layer.is_empty():
            return "Missing or duplicate segment identity at knot %d" % i
        var a := positions[i]
        var b := positions[(i + 1) % positions.size()]
        var planar := xz(b - a)
        if planar.length() < 1 or absf(b.y - a.y) > MAX_GRADE * planar.length():
            return "Degenerate span or excessive grade at " + id
        var kind = node.get("kind", "road")
        if kind not in ["road", "bridge", "tunnel"]:
            return "Unknown structure at " + id
        var side := Vector3(-planar.y, 0, planar.x).normalized()
        var span := {"id": id, "layer": layer, "kind": kind, "a": a, "b": b,
            "arc": length_m, "length": a.distance_to(b), "side": side, "index": i}
        spans.append(span)
        by_id[id] = span
        length_m += span.length
    var offsets: Array[Vector3] = []
    for i in positions.size():
        var incoming: Vector3 = spans[posmod(i - 1, count)].side
        var outgoing: Vector3 = spans[i % count].side
        if not closed and i == 0:
            incoming = outgoing
        if not closed and i == count:
            outgoing = incoming
        var miter := (incoming + outgoing).normalized()
        var dot := miter.dot(outgoing)
        if dot < 0.65:
            return "Turn too tight at knot %d" % i
        offsets.append(miter * half_width / dot)
    for s in spans:
        var start: Vector3 = offsets[s.index]
        var end: Vector3 = offsets[(s.index + 1) % offsets.size()]
        s.l0 = s.a - start
        s.r0 = s.a + start
        s.l1 = s.b - end
        s.r1 = s.b + end
        s.poly = PackedVector2Array([xz(s.l0), xz(s.r0), xz(s.r1), xz(s.l1)])
        for k in 4:
            var edge: Vector2 = s.poly[(k + 1) % 4] - s.poly[k]
            var next_edge: Vector2 = s.poly[(k + 2) % 4] - s.poly[(k + 1) % 4]
            if edge.cross(next_edge) >= -0.0001:
                return "Folded road at " + s.id
    return _validate_crossings()

static func _number(v: Variant) -> bool:
    return (v is float or v is int) and is_finite(float(v))

static func xz(p: Vector3) -> Vector2:
    return Vector2(p.x, p.z)

## Exact inverse of the two triangles emitted by the road builder. This also
## handles nonparallel miter lines at a bend, where centreline projection fails.
static func _coordinates(s: Dictionary, p: Vector2) -> Vector2:
    var u := xz(s.r0 - s.l0)
    var v := xz(s.l1 - s.l0)
    var d := p - xz(s.l0)
    var area := u.cross(v)
    var uv := Vector2(d.cross(v), u.cross(d)) / area
    if uv.x + uv.y <= 1.0:
        return uv
    u = xz(s.l1 - s.r1)
    v = xz(s.r0 - s.r1)
    d = p - xz(s.r1)
    return Vector2.ONE - Vector2(d.cross(v), u.cross(d)) / u.cross(v)

func _validate_crossings() -> String:
    for i in spans.size():
        for j in range(i + 2, spans.size()):
            if closed and i == 0 and j == spans.size() - 1:
                continue
            var a := spans[i]
            var b := spans[j]
            for overlap in Geometry2D.intersect_polygons(a.poly, b.poly):
                # Each road's height is affine on either side of its diagonal.
                # Include the diagonal breakpoints as well as polygon vertices.
                var probes := PackedVector2Array(overlap)
                var diagonals := [[xz(a.r0), xz(a.l1)], [xz(b.r0), xz(b.l1)]]
                for diagonal in diagonals:
                    for k in overlap.size():
                        var hit = Geometry2D.segment_intersects_segment(diagonal[0], diagonal[1],
                            overlap[k], overlap[(k + 1) % overlap.size()])
                        if hit != null:
                            probes.append(hit)
                var middle = Geometry2D.segment_intersects_segment(diagonals[0][0], diagonals[0][1],
                    diagonals[1][0], diagonals[1][1])
                if middle != null and Geometry2D.is_point_in_polygon(middle, overlap):
                    probes.append(middle)
                var ordering := 0
                for p in probes:
                    var gap := lerpf(a.a.y, a.b.y, _coordinates(a, p).y) - lerpf(b.a.y, b.b.y, _coordinates(b, p).y)
                    var lower: Dictionary = b if gap > 0 else a
                    var upper: Dictionary = a if gap > 0 else b
                    var minimum := BORE_HEIGHT + ROOF_DEPTH if lower.kind == "tunnel" else MIN_HEADROOM
                    if upper.kind == "bridge":
                        minimum += DECK_DEPTH
                    elif lower.kind != "tunnel":
                        return "Unstructured crossing between %s and %s" % [a.id, b.id]
                    if a.layer == b.layer or absf(gap) < minimum or (ordering != 0 and signf(gap) != ordering):
                        return "Unsafe overlap between %s and %s" % [a.id, b.id]
                    ordering = int(signf(gap))
    return ""

func arc_delta(before: float, after: float) -> float:
    var delta := after - before
    return wrapf(delta, -length_m * 0.5, length_m * 0.5) if closed else delta

## Task 07 surface frame. Positive lateral metres are on the driver's right
## along authored travel. Both paint and barriers use these same strip vertices.
func frame(id: String, t: float, lateral := 0.0) -> Dictionary:
    if not by_id.has(id) or not is_finite(t) or not is_finite(lateral):
        return {}
    var s: Dictionary = by_id[id]
    var u := (lateral / half_width + 1.0) * 0.5
    t = clampf(t, 0, 1)
    var p: Vector3
    var across: Vector3
    var along: Vector3
    if u + t <= 1:
        across = s.r0 - s.l0
        along = s.l1 - s.l0
        p = s.l0 + across * u + along * t
    else:
        across = s.r1 - s.l1
        along = s.r1 - s.r0
        p = s.r1 - across * (1.0 - u) - along * (1.0 - t)
    var arc: float = s.arc + t * s.length
    return {"segment_id": id, "layer_id": s.layer, "kind": s.kind, "t": t,
        "position": p, "tangent": along.normalized(), "normal": across.cross(along).normalized(),
        "right": across.normalized(), "arc_m": arc, "progress": arc / length_m,
        "lateral_m": lateral, "edge_m": half_width - absf(lateral), "on_road": absf(lateral) <= half_width}

## Cold acquisition is XYZ. A live car supplies its previous sample and its
## actual travel budget. Leaving that corridor yields no contact until respawn.
func resolve(world: Vector3, previous := {}, travel_m := 0.0) -> Dictionary:
    if not world.is_finite():
        return {}
    var candidates: Array = spans
    if not previous.is_empty():
        if not by_id.has(previous.get("segment_id")) or not _number(previous.get("t")) or not _number(previous.get("arc_m")):
            return {}
        if previous.t < 0 or previous.t > 1 or not is_finite(travel_m) or travel_m < 0:
            return {}
        # Walk both directions while the projected arc window can reach them.
        # This is independent of total route size in normal driving.
        var origin: Dictionary = by_id[previous.segment_id]
        candidates = [origin]
        for direction in [-1, 1]:
            var i: int = origin.index
            var distance: float = (previous.t if direction < 0 else 1.0 - previous.t) * origin.length
            while distance <= travel_m and candidates.size() < spans.size():
                i += direction
                if not closed and (i < 0 or i >= spans.size()):
                    break
                i = posmod(i, spans.size())
                var next := spans[i]
                if next in candidates:
                    break
                candidates.append(next)
                distance += next.length
    var best := {}
    var best_distance := INF
    for s in candidates:
        var uv := _coordinates(s, xz(world))
        if uv.y < -0.0001 or uv.y > 1.0001:
            continue
        var lateral := (uv.x * 2.0 - 1.0) * half_width
        var height := lerpf(s.a.y, s.b.y, uv.y)
        if absf(lateral) > half_width + SHOULDER or absf(height - world.y) > CONTACT_HEIGHT:
            continue
        var arc: float = s.arc + clampf(uv.y, 0, 1) * s.length
        if not previous.is_empty() and absf(arc_delta(previous.arc_m, arc)) > travel_m + 0.001:
            continue
        var distance := absf(height - world.y) + maxf(0, absf(lateral) - half_width)
        if distance < best_distance:
            best_distance = distance
            best = frame(s.id, uv.y, lateral)
    return best
