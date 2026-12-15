extends RefCounted
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · reference layout bound to a compiled reference route.
## Source file: res://tracks/reference/<track>.layout.json (written by
## tools/track_intel/reference/digitise_reference.py from the official 2026 technical map).
##
## Every item is matched to the route IN ORDER (start, scoring start, zones in the official order,
## finish): each projection searches only a window around the digitiser's station and after the
## previous item, so items on shared asphalt (Warsaw OZ1 / OZ7, scoring start / finish) stay distinct
## ordered visits. Lateral d is measured along n = (-t.y, t.x), i.e. + = RIGHT of travel (the side of
## the production right_edge).

const SCHEMA := "nitro.reference_layout/1"
var raw: Dictionary = {}
var track = null
var ok: bool = false
var errors: PackedStringArray = PackedStringArray()
var ref_id: String = ""
var start_s: float = 0.0
var scoring_s: float = 0.0
var finish_s: float = 0.0
var finish_map_s: float = 0.0    # the digitised official finish position (finish_s = in-game line)
var zones: Array[Dictionary] = []
var ref_s := PackedFloat32Array()      # station of every reference-line point on the route
var ref_d := PackedFloat32Array()      # its lateral offset (+ = right of travel)
var ref_world := PackedVector2Array()
var colour_runs: Array[Dictionary] = []   # {"from_s","to_s","colour"} on route stations

static func read(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return d if d is Dictionary else {}

func bind(layout_raw: Dictionary, route) -> bool:
    raw = layout_raw
    track = route
    errors.clear()
    zones.clear()
    if str(raw.get("schema", "")) != SCHEMA:
        errors.append("layout schema missing or unknown")
        ok = false
        return false
    ref_id = str(raw.get("ref_id", ""))
    var marks: Dictionary = raw.get("marks", {})
    var prev: float = -INF
    start_s = _ordered_station(marks.get("start", {}), prev)
    prev = start_s
    scoring_s = _ordered_station(marks.get("scoring_start", {}), prev)
    prev = scoring_s
    for z in raw.get("zones", []):
        var s: float = _ordered_station(z, prev - 2.0)
        prev = s
        var hw: float = half_width_at(s)
        var lat: float = clampf(float(z.get("lateral_m", 0.0)), -hw, hw)
        var length: float = float(z.get("length_m", 0.0))
        var side: int = 1 if lat >= 0.0 else -1
        zones.append({"id": str(z["id"]), "kind": str(z.get("kind", str(z["id"]).substr(0, 2))),
            "order": int(z.get("order", zones.size() + 1)), "s": s,
            "s0": s - length * 0.5, "s1": s + length * 0.5, "length": length,
            "lateral": lat, "side": side, "hw": hw, "radius": float(z.get("radius_m", 0.0)),
            "anchor": str(z.get("anchor", "")), "anchor_point": str(z.get("anchor_point", "rear")),
            "length_estimated": bool(z.get("length_estimated", false)),
            "instruction": str(z.get("instruction", "")), "world": point_at(s, lat)})
    finish_map_s = _ordered_station(marks.get("finish", {}), prev)
    finish_s = finish_map_s
    # The judge's finish gate is the in-game finish line the race itself uses (production finish sample,
    # route_mode finish_progress), so the run, the replay and the judge end on the same crossing. The
    # digitised map position is kept as finish_map_s (they differ by less than one road sample).
    if track != null and "finish_index" in track and int(track.finish_index) > 0 and int(track.finish_index) < track.arc_lengths.size():
        finish_s = float(track.arc_lengths[int(track.finish_index)])
    _bind_reference_line()
    if zones.size() != (raw.get("zone_order", []) as Array).size():
        errors.append("zone order list and zones differ")
    for i in range(1, zones.size()):
        if float(zones[i]["s"]) < float(zones[i - 1]["s"]):
            errors.append("zones out of order: %s before %s" % [zones[i]["id"], zones[i - 1]["id"]])
    if not (start_s < scoring_s and scoring_s < finish_s):
        errors.append("start / scoring start / finish out of order")
    ok = errors.is_empty()
    return ok

## REF LAB 1.5 zone rule (owner 2026-12-15: "żony na zakręcie to powinny być na całej długości zakrętu a
## nie na początku, bo tam to dopiero wpadasz w drift"). The official maps give each OUTER ZONE a point;
## its 12 m length was a digitiser estimate (length_estimated). In the LAB race an estimated OUTER ZONE now
## runs through the corner it sits on, to the corner exit: the corner is where the road turns away from the
## zone's side (radius under 120 m to start, over 160 m to end), found from the zone point up to 25 m ahead
## (10 m behind); the zone starts at most 10 m earlier than the file's start and ends at the corner exit, at
## most 60 m past the file's end; never shorter than the file's span, never within 2 m of the neighbouring
## zones, inside scoring start .. finish. Files are unchanged:
## tests and tools that bind a layout get the file's spans; the race applies this rule before judging and
## the run manifest records it with every zone's span. Returns [{id, s0, s1, from, to}] of the changes.
const CORNER_ON_PER_M := 1.0 / 120.0
const CORNER_OFF_PER_M := 1.0 / 160.0
const CORNER_SEARCH_M := 25.0
const CORNER_BEHIND_M := 10.0
const CORNER_AHEAD_M := 60.0
var zone_rule := "file"
func apply_corner_spans() -> Array:
    var changes: Array = []
    if zone_rule == "corner" or zones.is_empty():
        return changes
    zone_rule = "corner"
    for i in range(zones.size()):
        var z: Dictionary = zones[i]
        if z["kind"] != "OZ" or not bool(z["length_estimated"]):
            continue
        var turn: float = -float(z["side"])          # an outer zone sits outside a turn the other way
        var sc: float = float(z["s"])
        var start := INF
        for k in range(0, int(CORNER_SEARCH_M) + 1):
            for q in [sc + float(k), sc - float(k)]:
                if start == INF and (q >= sc or sc - q <= CORNER_BEHIND_M) and curvature_at(q) * turn >= CORNER_ON_PER_M:
                    start = q
            if start != INF:
                break
        if start == INF:
            continue                         # no corner at this zone (a straight-line zone keeps its span)
        var a: float = start
        while a > float(z["s0"]) - CORNER_BEHIND_M and curvature_at(a - 1.0) * turn >= CORNER_OFF_PER_M:
            a -= 1.0
        var b: float = start
        while b < float(z["s1"]) + CORNER_AHEAD_M and curvature_at(b + 1.0) * turn >= CORNER_OFF_PER_M:
            b += 1.0
        var lo: float = minf(float(z["s0"]), maxf(a, float(z["s0"]) - CORNER_BEHIND_M))
        var hi: float = maxf(float(z["s1"]), minf(b, float(z["s1"]) + CORNER_AHEAD_M))
        if i > 0:
            var p: Dictionary = zones[i - 1]
            lo = maxf(lo, (float(p["s1"]) if p["kind"] == "OZ" else float(p["s"])) + 2.0)
        if i + 1 < zones.size():
            var nx: Dictionary = zones[i + 1]
            hi = minf(hi, (float(nx["s0"]) if nx["kind"] == "OZ" else float(nx["s"])) - 2.0)
        lo = maxf(lo, scoring_s)
        hi = minf(hi, finish_s)
        lo = minf(lo, float(z["s0"]))       # never shorter than the file's span
        hi = maxf(hi, float(z["s1"]))
        if lo < float(z["s0"]) - 0.01 or hi > float(z["s1"]) + 0.01:
            changes.append({"id": z["id"], "s0": snappedf(float(z["s0"]), 0.01), "s1": snappedf(float(z["s1"]), 0.01),
                "from": snappedf(lo, 0.01), "to": snappedf(hi, 0.01)})
            z["s0"] = lo
            z["s1"] = hi
            z["length"] = hi - lo
            z["length_source"] = "1.5 corner span"
    return changes

## Signed curvature (1/m, + = turning right) of the route at station s, over a 10 m chord window.
func curvature_at(s: float) -> float:
    var lo: float = clampf(s - 5.0, 0.0, track.length_metres)
    var hi: float = clampf(s + 5.0, 0.0, track.length_metres)
    if hi - lo < 1.0:
        return 0.0
    var t0: Vector2 = frame_at(lo)["t"]
    var t1: Vector2 = frame_at(hi)["t"]
    return atan2(t0.x * t1.y - t0.y * t1.x, t0.dot(t1)) / (hi - lo)

## Ordered projection of an item that carries position_m + station_m (digitiser estimate).
func _ordered_station(item: Dictionary, after: float) -> float:
    var pos_raw: Array = item.get("position_m", [0, 0])
    var pos := Vector2(float(pos_raw[0]), float(pos_raw[1]))
    var guess: float = float(item.get("station_m", 0.0))
    var win: float = 40.0 + 0.04 * guess
    return project_window(pos, maxf(after, guess - win), guess + win)

func project_window(pos: Vector2, s_lo: float, s_hi: float) -> float:
    var c: Array[Vector2] = track.centerline
    var arc: PackedFloat32Array = track.arc_lengths
    var best_sq: float = INF
    var best_s: float = clampf(s_lo, 0.0, track.length_metres)
    for i in range(c.size() - 1):
        if arc[i + 1] < s_lo or arc[i] > s_hi:
            continue
        var a: Vector2 = c[i]
        var d: Vector2 = c[i + 1] - a
        var t: float = clampf((pos - a).dot(d) / maxf(d.length_squared(), 0.000001), 0.0, 1.0)
        var dsq: float = pos.distance_squared_to(a + d * t)
        if dsq < best_sq:
            best_sq = dsq
            best_s = arc[i] + (arc[i + 1] - arc[i]) * t
    return best_s

func _index_at(s: float) -> int:
    var arc: PackedFloat32Array = track.arc_lengths
    var i: int = arc.bsearch(s) - 1
    return clampi(i, 0, arc.size() - 2)

## Route frame at station s: {"p": centre, "t": tangent, "n": +right normal, "hw": half width}.
func frame_at(s: float) -> Dictionary:
    var i: int = _index_at(s)
    var arc: PackedFloat32Array = track.arc_lengths
    var c: Array[Vector2] = track.centerline
    var seg: float = maxf(arc[i + 1] - arc[i], 0.000001)
    var t: float = clampf((s - arc[i]) / seg, 0.0, 1.0)
    var tan: Vector2 = (c[i + 1] - c[i]).normalized()
    return {"p": c[i].lerp(c[i + 1], t), "t": tan, "n": Vector2(-tan.y, tan.x),
        "hw": lerpf(track.halfwidths[i], track.halfwidths[i + 1], t), "index": i}

func half_width_at(s: float) -> float:
    return float(frame_at(s)["hw"])

func point_at(s: float, lateral: float) -> Vector2:
    var f: Dictionary = frame_at(s)
    return Vector2(f["p"]) + Vector2(f["n"]) * lateral

func _bind_reference_line() -> void:
    ref_s.clear()
    ref_d.clear()
    ref_world.clear()
    colour_runs.clear()
    var line: Dictionary = raw.get("reference_line", {})
    var pts: Array = line.get("points_m", [])
    var prev: float = maxf(0.0, start_s - 30.0)
    var own_arc := PackedFloat32Array()
    var acc: float = 0.0
    for k in range(pts.size()):
        var p := Vector2(float(pts[k][0]), float(pts[k][1]))
        if k > 0:
            acc += p.distance_to(ref_world[k - 1])
        own_arc.append(acc)
        # ordered: the next point lies a little ahead of the previous match
        var s: float = project_window(p, prev - 3.0, prev + 25.0)
        prev = s
        var f: Dictionary = frame_at(s)
        ref_s.append(s)
        ref_d.append((p - Vector2(f["p"])).dot(Vector2(f["n"])))
        ref_world.append(p)
    for run in line.get("accel_decel", []):
        colour_runs.append({"colour": str(run["colour"]),
            "from_s": _ref_station_at(own_arc, float(run["from_m"])),
            "to_s": _ref_station_at(own_arc, float(run["to_m"]))})

func _ref_station_at(own_arc: PackedFloat32Array, m: float) -> float:
    if own_arc.is_empty():
        return 0.0
    var i: int = clampi(own_arc.bsearch(m), 0, own_arc.size() - 1)
    return ref_s[i]

## Reference-line lateral offset at route station s (linear between neighbouring points).
func ref_lateral_at(s: float) -> float:
    if ref_s.is_empty():
        return 0.0
    var i: int = ref_s.bsearch(s)
    if i <= 0:
        return ref_d[0]
    if i >= ref_s.size():
        return ref_d[ref_s.size() - 1]
    var span: float = maxf(ref_s[i] - ref_s[i - 1], 0.0001)
    return lerpf(ref_d[i - 1], ref_d[i], clampf((s - ref_s[i - 1]) / span, 0.0, 1.0))

func colour_at(s: float) -> String:
    for run in colour_runs:
        if s >= float(run["from_s"]) and s <= float(run["to_s"]):
            return str(run["colour"])
    return "UNKNOWN"

func zone_by_id(id: String) -> Dictionary:
    for z in zones:
        if z["id"] == id:
            return z
    return {}

## Validator report (R1): every check named, PASS/FAIL with the value.
func validate() -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    out.append({"check": "layout bound in order", "pass": ok, "detail": ", ".join(errors) if not ok else "start %.1f < scoring %.1f < finish %.1f m" % [start_s, scoring_s, finish_s]})
    out.append({"check": "official zone order", "pass": zones.size() > 0 and _ids() == raw.get("zone_order", []), "detail": " > ".join(_ids())})
    var inside := true
    for z in zones:
        if absf(float(z["lateral"])) > float(z["hw"]) + 0.01 or float(z["s"]) < scoring_s - 5.0 or float(z["s"]) > finish_s + 5.0:
            inside = false
    out.append({"check": "zones on the road and inside scoring start..finish (±5 m)", "pass": inside, "detail": "%d zones" % zones.size()})
    var line_in := 0
    for k in range(ref_s.size()):
        if absf(ref_d[k]) <= half_width_at(ref_s[k]) + 0.5:
            line_in += 1
    var frac: float = float(line_in) / maxf(1.0, float(ref_s.size()))
    out.append({"check": "reference line inside the road (±0.5 m)", "pass": frac >= 0.95, "detail": "%.1f %% of %d points" % [frac * 100.0, ref_s.size()]})
    var mono := true
    for k in range(1, ref_s.size()):
        if ref_s[k] + 3.0 < ref_s[k - 1]:
            mono = false
    out.append({"check": "reference line ordered along the route", "pass": mono, "detail": "%d points" % ref_s.size()})
    out.append({"check": "accel/decel colours read", "pass": not colour_runs.is_empty(), "detail": _colour_summary()})
    return out

func _ids() -> Array:
    var a: Array = []
    for z in zones:
        a.append(z["id"])
    return a

func _colour_summary() -> String:
    var m := {}
    for r in colour_runs:
        m[r["colour"]] = float(m.get(r["colour"], 0.0)) + float(r["to_s"]) - float(r["from_s"])
    var parts: PackedStringArray = []
    for k in m:
        parts.append("%s %.0f m" % [k, m[k]])
    return ", ".join(parts)

## The official zones as a Phase B event layout (event_layout.gd shape), so the EXISTING NTI Event
## Validator checks them against the Phase A five-zone geometry of the same route. The bend each zone
## expects is derived from the OFFICIAL side alone (Outer Zone on the left = right-hand bend, Inner
## Zone on the right = right-hand bend), so the validator's TURN_MISMATCH / SIDE / STRAIGHT checks are
## an independent cross-check of the digitised side against the road's own curvature.
## Touch & Go targets are judged as inner targets (CLIP) for structure only.
func phase_b_layout() -> Dictionary:
    var out: Array[Dictionary] = []
    for z in zones:
        var kind := "OUTSIDE" if str(z.kind) == "OZ" else "CLIP"
        var side := int(z.side)
        var turn: int = -side if kind == "OUTSIDE" else side
        var band: float = 2.0 if kind == "OUTSIDE" else maxf(1.0, float(z.radius) * 2.0)
        var d: float = float(z.lateral)
        # keep the band on the road (the validator checks the band against the legal edge)
        var lim: float = maxf(0.0, float(z.hw) - band * 0.5 - 0.3)
        d = clampf(d, -lim, lim)
        # an Inner Zone / Touch & Go is a point target: judged over the same +-3 m window event_layout.gd
        # gives a short CLIP; an Outer Zone keeps its (official or estimated) box length
        var a: float = float(z.s0) if kind == "OUTSIDE" else float(z.s) - 3.0
        var b: float = float(z.s1) if kind == "OUTSIDE" else float(z.s) + 3.0
        out.append({"id": str(z.id), "kind": kind, "a": a, "b": b, "d": d, "band": band, "turn": turn,
            "official_kind": str(z.kind), "official_order": int(z.order)})
    return {"zones": out, "warnings": [], "source": "official reference layout %s (ordered)" % ref_id}

## Run the Phase B Event Validator (pro rules) on the official zones. g = Phase A geometry.
func validate_phase_b(g, cars: Array = []) -> Dictionary:
    var v = load("res://scripts/track_intel/event/nti_event_validator.gd")
    var intel = load("res://scripts/track_intel/event/nti_event_intel.gd")
    var lay := phase_b_layout()
    var cands: Array = intel.candidates(g)
    var opts := {"links": intel.link_layout(g, lay, cands)}
    if not cars.is_empty():
        opts["cars"] = cars
    var r: Dictionary = v.validate(g, lay, "pro", cands, opts)
    r["adapter"] = "official zones -> Phase B layout: OZ = OUTSIDE (box length, estimated 12 m where unreadable), IZ / TG = CLIP +-3 m; expected bend from the OFFICIAL side; band 2 m (OZ) / 2 x radius (IZ, TG)"
    return r
