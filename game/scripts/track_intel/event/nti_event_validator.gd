extends RefCounted
class_name NitroEventValidator
## NITRO TRACK INTELLIGENCE 1.0 · Phase B (#159): EVENT VALIDATOR, stage 1 = STRUCTURAL ONLY.
## Checks an event layout (the unchanged event_layout.gd output) against the Phase A geometry of the
## SAME track in the SAME direction: geometry / route continuity, zone ordering, correct boundary
## side, turn vs geometry, overlap, spacing, sequence, band vs legal edge / kerb / hard face, static
## reachability with the reference car bodies, hazards and corner coverage.
##
## Every issue carries the station in metres (this direction), the station id, a reason and a
## suggestion. The validator NEVER edits a track, a layout, a threshold or a score: suggestions are
## text for the owner. Structural PASS is not dynamic feasibility: `dynamic` stays NOT RUN until
## the Phase C calibration and the Phase D/E closed-loop drive exist. A wall-kiss bonus is never
## part of an AI acceptance, even though the legacy player judge awards it.

const CONTRACT := "nitro-event-validator"
const VERSION := "1.0.0"
const GEOM = preload("res://scripts/track_intel/nti_geometry.gd")
const DRIFT = preload("res://scripts/world/drift_track.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const PROFILES = preload("res://scripts/track_intel/event/nti_drift_profiles.gd")

const FAIL := "FAIL"
const WARN := "WARN"
const INFO := "INFO"
const SEVERITY_ORDER := {"FAIL": 0, "WARN": 1, "INFO": 2}
const DYNAMIC_STATUS := "NOT RUN"
const DYNAMIC_REASON := "Structural PASS is not dynamic feasibility: no vehicle calibration (Phase C) and no closed-loop driver proof on the selected cars (Phase D/E) yet."

## READ-ONLY mirror of the current judge rules (event_judge.gd / event_probe.gd), for display and
## structural checks. nti_event_test.gd asserts each value against the source text.
const JUDGE := {
    "club": {"min_angle_deg": 10.0, "fill": 0.33, "reach_m": 2.4, "fault_resets_zone": false},
    "pro": {"min_angle_deg": 14.0, "fill": 0.55, "reach_m": 1.4, "fault_resets_zone": true},
}
const JUDGE_MAX_ANGLE_DEG := 83.0
const JUDGE_CLAIM_BONUS := 20
const JUDGE_WALL_KISS_BONUS := 12

## The two reference cars event_layout.gd probes every zone with.
const DEFAULT_CARS: Array[String] = ["e30", "blue"]
## event_probe.gd keeps the whole body 0.12 m inside the road edge.
const BODY_MARGIN_M := 0.12
## Structural heuristics (geometry only, documented in EVENT_INTEL.md; not physics):
const SPACING_LATERAL_PER_M := 0.5   # lateral target shift per metre of free road between zones
const TRANSITION_REACH_M := 40.0     # INIT / FLICK must lead into a zone of the same turn within this
const STRAIGHT_KAPPA := 1.0 / 300.0  # |mean curvature| below this = straight (Phase A corner threshold)
const LINK_GAP_M := 36.0             # event_layout.gd linked-bend gap

## Body half extents exactly as event_judge.gd / event_probe.gd / race.gd derive them.
static func body(car: String) -> Dictionary:
    var info: Dictionary = CARS.info(car)
    return {"car": car, "name": str(info.get("name", car)), "length_m": float(info.length), "width_m": float(info.width),
        "half_length_m": float(info.length) * 0.575 - 0.095, "half_width_m": float(info.width) * 0.575 - 0.048}

## Kerb strip (rumble strip) of a circuit, measured inward from the legal (asphalt) edge, from the
## production constants of NitroDriftTrack._build_kerbs(). Roads have no kerbs.
static func kerb_strip(road_style: String) -> Vector2:
    if road_style == "road":
        return Vector2(-1, -1)
    return Vector2(DRIFT.KERB_INSET, DRIFT.KERB_INSET + DRIFT.KERB_WIDTH + 0.16)

# ------------------------------------------------------------------ main entry

static func validate(g, layout: Dictionary, mode: String, cands: Array = [], opts := {}) -> Dictionary:
    var issues: Array[Dictionary] = []
    var zones: Array = layout.get("zones", [])
    var judged := mode in ["club", "pro"]
    var rules: Dictionary = JUDGE.get(mode, {})
    var road_style := str(opts.get("road_style", g.road_style if g != null else ""))
    var cars: Array = opts.get("cars", DEFAULT_CARS)
    var links: Dictionary = opts.get("links", {})
    var checks: Array[String] = []
    var stations := 0
    # ---- geometry / route continuity
    checks.append("geometry_route_continuity")
    if g == null or g.n < 4:
        _add(issues, FAIL, "GEOMETRY", {}, 0.0, 0.0, "", "No usable track geometry.", "Fix the road in the editor.")
        return _finish(issues, mode, checks, 0, zones.size(), {}, {})
    var gv: Dictionary = g.validate()
    for e in gv.get("errors", []):
        _add(issues, FAIL, "GEOMETRY", {}, 0.0, 0.0, g.station_id(0), "Geometry contract: %s." % e, "Fix the road in the editor before judging an event.")
    # ---- mode rules
    checks.append("mode_rules")
    if not judged:
        if not zones.is_empty():
            _add(issues, FAIL, "PRACTICE_ZONES", {}, 0.0, 0.0, "", "Practice has judged zones; the legacy rule is no mandatory scoring.", "Report to the event owner; Practice must stay unscored.")
        else:
            _add(issues, INFO, "PRACTICE", {}, 0.0, 0.0, "", "Practice: no mandatory zones (legacy rule). Geometric candidates are optional guidance, not scored.", "")
    elif zones.is_empty():
        _add(issues, WARN, "NO_ZONES", {}, 0.0, 0.0, "", "No judged zone: this event cannot award technical points.", "Add or tighten a bend (see generator warnings).")
    for w in layout.get("warnings", []):
        var s_w := float(str(w).get_slice(" ", 0).to_int())
        _add(issues, INFO, "GENERATOR_NOTE", {}, s_w, s_w, _sid(g, s_w), "event_layout.gd: %s." % w, "Owner decision; the validator does not change the layout.")
    # ---- per zone
    var L: float = g.length
    for i in zones.size():
        var z: Dictionary = zones[i]
        var a := float(z.a)
        var b := float(z.b)
        var d := float(z.d)
        var band := float(z.band)
        var turn := int(z.turn)
        var kind := str(z.kind)
        var side := signf(d)
        if not kind in ["INIT", "OUTSIDE", "CLIP", "FLICK"]:
            _add(issues, FAIL, "KIND", z, a, b, _sid(g, a), "Unknown zone kind %s." % kind, "Use INIT / OUTSIDE / CLIP / FLICK.")
            continue
        # ordering / extent
        if i == 0:
            checks.append("zone_ordering")
        if b <= a:
            _add(issues, FAIL, "INVERTED", z, a, b, _sid(g, a), "Zone ends before it starts (%.1f → %.1f m)." % [a, b], "Regenerate the layout.")
            continue
        if i > 0 and a < float(zones[i - 1].a) - 1.0e-6:
            _add(issues, FAIL, "ORDER", z, a, b, _sid(g, a), "Zone starts before the previous zone (%.1f < %.1f m); the judge visits zones in list order." % [a, float(zones[i - 1].a)], "Sort zones by arc distance.")
        if not g.closed and (a < g.start_s - 0.01 or b > g.finish_s + 0.01):
            _add(issues, FAIL, "OUT_OF_ROUTE", z, a, b, _sid(g, a), "Zone %.1f–%.1f m lies outside the open route (start %.1f m, finish %.1f m)." % [a, b, g.start_s, g.finish_s], "Move the zone between start and finish.")
        if g.closed and (a < 0.0 or b > L):
            _add(issues, WARN, "SEAM", z, a, b, _sid(g, a), "Zone %.1f–%.1f m crosses the start line of a %.0f m lap; the judge measures 0..%.0f m per lap, so the part past the line is judged on another lap or not at all." % [a, b, L, L], "Keep zones clear of the start line or move the start (Node Editor START).")
        # correct boundary side
        if i == 0:
            checks.append("boundary_side")
        if kind == "OUTSIDE" and d * turn >= 0.0:
            _add(issues, FAIL, "SIDE", z, a, b, _sid(g, a), "OUTSIDE target is not on the outer edge of a %s-hand bend (d %.2f m)." % [_hand(turn), d], "Outer edge = left of travel in a right-hand bend.")
        elif kind == "CLIP" and d * turn <= 0.0:
            _add(issues, FAIL, "SIDE", z, a, b, _sid(g, a), "CLIP target is not on the inner edge of a %s-hand bend (d %.2f m)." % [_hand(turn), d], "Inner edge = right of travel in a right-hand bend.")
        elif kind in ["INIT", "FLICK"] and absf(d) > 0.01:
            _add(issues, FAIL, "SIDE", z, a, b, _sid(g, a), "%s is a centre zone but has a lateral target (d %.2f m)." % [kind, d], "Centre the zone.")
        # turn vs geometry
        var km := _mean_kappa(g, a, b)
        if absf(km) < STRAIGHT_KAPPA:
            _add(issues, WARN if kind in ["OUTSIDE", "CLIP"] else INFO, "STRAIGHT", z, a, b, _sid(g, a),
                "Mean curvature %.4f 1/m (R %s) over %.1f–%.1f m: the zone is on a straight." % [km, _radius_text(km), a, b], "Confirm the corner still exists after editing.")
        elif signf(km) != float(turn):
            _add(issues, FAIL, "TURN_MISMATCH", z, a, b, _sid(g, a), "Zone expects a %s-hand bend but the road bends %s (mean R %s)." % [_hand(turn), _hand(int(signf(km))), _radius_text(km)], "Regenerate the layout for this direction.")
        # overlap / spacing / sequence with the previous zone
        if i > 0:
            var p: Dictionary = zones[i - 1]
            var pb := float(p.b)
            if a < pb - 1.0e-6:
                var eff := b - maxf(a, pb)
                var frac := eff / (b - a)
                var need := float(rules.get("fill", 0.33))
                _add(issues, FAIL if frac < need else WARN, "OVERLAP", z, a, b, _sid(g, a),
                    "Overlaps the previous zone by %.1f m; the judge scores this zone only after %.1f m, leaving %.0f %% (need %.0f %%)." % [pb - a, pb, frac * 100.0, need * 100.0],
                    "Separate the zones.")
            else:
                var gap := a - pb
                var shift := absf(d - float(p.d)) - (band + float(p.band)) * 0.5
                # The judge needs only `fill` of the next zone: the rest is room to arrive late.
                var room := gap + (1.0 - float(rules.get("fill", 0.33))) * (b - a)
                if shift > 0.0 and room < shift / SPACING_LATERAL_PER_M:
                    _add(issues, WARN, "SPACING", z, a, b, _sid(g, a),
                        "Heuristic: %.1f m lateral target change after %s with %.1f m of room (gap %.1f m + unjudged %.0f %% of this zone); limit %.1f m at %.1f m/m." % [shift, str(p.id), room, gap, (1.0 - float(rules.get("fill", 0.33))) * 100.0, shift / SPACING_LATERAL_PER_M, SPACING_LATERAL_PER_M],
                        "Lengthen the gap or align the targets; dynamic proof decides (NOT RUN).")
                if str(p.kind) == "OUTSIDE" and kind == "OUTSIDE" and int(p.turn) == -turn and gap < LINK_GAP_M:
                    _add(issues, WARN, "SEQUENCE", z, a, b, _sid(g, a), "Direction change from %s without a FLICK / INIT transition (gap %.1f m)." % [str(p.id), gap], "Add a transition or more room.")
        if i == 0:
            checks.append("overlap_spacing_sequence")
        if kind in ["INIT", "FLICK"]:
            var nxt: Dictionary = zones[i + 1] if i + 1 < zones.size() else {}
            if nxt.is_empty() or int(nxt.turn) != turn or float(nxt.a) - b > TRANSITION_REACH_M:
                _add(issues, WARN, "SEQUENCE", z, a, b, _sid(g, a), "%s does not lead into a %s-hand zone within %.0f m." % [kind, _hand(turn), TRANSITION_REACH_M], "Pair the transition with its corner.")
        # band vs legal edge / kerb / hard face, static reachability
        if i == 0:
            checks.append("band_vs_legal_kerb_hard")
            checks.append("static_reachability")
        stations += _lateral(issues, g, z, rules, road_style, cars)
        # hazards
        var haz := _flags_in(g, a, b)
        if haz & GEOM.F_JUMP:
            _add(issues, WARN, "JUMP", z, a, b, _sid(g, a), "Zone covers an airborne / jump station.", "Move the zone off the jump.")
        if haz & GEOM.F_CROSSING:
            _add(issues, INFO, "CROSSING", z, a, b, _sid(g, a), "Another strand of this route overlaps in plan here (layer).", "Check the judge projection on the right layer.")
        # wall kiss (legacy player bonus only)
        if kind == "OUTSIDE":
            var k_mid: int = g.index_of_s(_wrap(g, (a + b) * 0.5))
            var hard: float = g.left_hard[k_mid] if side < 0.0 else g.right_hard[k_mid]
            if hard >= 0.0:
                var outer := absf(d) + band * 0.5
                _add(issues, INFO, "WALL_KISS", z, a, b, _sid(g, a),
                    "Legacy player judge awards WALL KISS +%d here (hard face %.2f m beyond the band). Never part of an AI acceptance." % [JUDGE_WALL_KISS_BONUS, hard - outer], "")
    if judged:
        checks.append("hazards")
        checks.append("corner_coverage")
        _coverage(issues, g, zones, cands, links)
    elif not cands.is_empty():
        _add(issues, INFO, "GUIDANCE", {}, 0.0, 0.0, "", "%d geometric candidates in %d corner groups available as optional Practice guidance (not scored)." % [cands.size(), _groups(cands)], "")
    var prof := _profiles(g, zones, mode)
    checks.append("profile_envelopes")
    var car_rows := {}
    for car in cars:
        car_rows[car] = body(str(car))
    return _finish(issues, mode, checks, stations, zones.size(), prof, car_rows)

# ------------------------------------------------------------------ lateral checks per station

static func _lateral(issues: Array[Dictionary], g, z: Dictionary, rules: Dictionary, road_style: String, cars: Array) -> int:
    var a := float(z.a)
    var b := float(z.b)
    var d := float(z.d)
    var band := float(z.band)
    var lo := d - band * 0.5
    var hi := d + band * 0.5
    var side := signf(d)
    var kerb := kerb_strip(road_style)
    var count := 0
    var unreachable := 0
    var beyond_legal := 0.0
    var beyond_hard := 0.0
    var on_kerb := 0.0
    var first_bad := INF
    var narrow := {}
    var max_body_w := 0.0
    for car in cars:
        max_body_w = maxf(max_body_w, body(str(car)).half_width_m * 2.0)
    var s := a
    var step: float = maxf(g.step, 0.25)
    while s <= b + 1.0e-6:
        var k: int = g.index_of_s(_wrap(g, s))
        var l_legal: float = -g.left_legal[k]
        var r_legal: float = g.right_legal[k]
        count += 1
        beyond_legal = maxf(beyond_legal, maxf(l_legal - lo, hi - r_legal))
        var lh: float = g.left_hard[k]
        var rh: float = g.right_hard[k]
        if lh >= 0.0:
            beyond_hard = maxf(beyond_hard, -lh - lo)
        if rh >= 0.0:
            beyond_hard = maxf(beyond_hard, hi - rh)
        # The judged footprint point is the body's outermost corner on the zone side: it may lie
        # anywhere in the band while the whole body stays BODY_MARGIN inside the road.
        var reach := minf(hi, r_legal - BODY_MARGIN_M) - maxf(lo, l_legal + BODY_MARGIN_M)
        if reach <= 0.0:
            unreachable += 1
            first_bad = minf(first_bad, s)
        if kerb.x >= 0.0 and side != 0.0:
            var edge: float = r_legal if side > 0.0 else -l_legal
            var outer := absf(d) + band * 0.5
            on_kerb = maxf(on_kerb, outer - (edge - kerb.y))
        if g.legal_width(k) < max_body_w + 2.0 * BODY_MARGIN_M:
            narrow[k] = true
        s += step
    if beyond_hard > 0.0:
        _add(issues, FAIL, "BEYOND_HARD", z, a, b, _sid(g, a), "Band reaches %.2f m past the hard face (wall / barrier): that part can never be driven." % beyond_hard, "Narrow the band or move it inward.")
    elif beyond_legal > 0.0:
        _add(issues, WARN, "BEYOND_LEGAL", z, a, b, _sid(g, a), "Band reaches %.2f m past the legal edge; only the part on the road counts." % beyond_legal, "Move the band inside the legal width.")
    if on_kerb > 0.0:
        _add(issues, INFO, "ON_KERB", z, a, b, _sid(g, a), "Band overlaps the kerb strip by %.2f m (circuit kerb %.2f–%.2f m inside the edge)." % [on_kerb, kerb.x, kerb.y], "Owner decision: kerb use allowed or band moved inward.")
    if unreachable > 0:
        var frac := 1.0 - float(unreachable) / float(maxi(count, 1))
        var need := float(rules.get("fill", 0.33))
        _add(issues, FAIL if frac < need else WARN, "UNREACHABLE", z, first_bad, b, _sid(g, first_bad),
            "%d of %d stations: no part of the band is reachable with the body %.2f m inside the road; reachable share %.0f %% (judge needs %.0f %%)." % [unreachable, count, BODY_MARGIN_M, frac * 100.0, need * 100.0],
            "Widen the road or move the band inward.")
    if not narrow.is_empty():
        _add(issues, FAIL, "NARROW", z, a, b, _sid(g, a), "%d stations narrower than the widest reference body (%.2f m) plus margins." % [narrow.size(), max_body_w], "Widen the road.")
    return count

# ------------------------------------------------------------------ corners not used / zones without a corner

static func _coverage(issues: Array[Dictionary], g, zones: Array, cands: Array, links: Dictionary) -> void:
    var zone_group: Dictionary = links.get("zone_group", {})
    for z in zones:
        if str(zone_group.get(str(z.id), "")) == "":
            _add(issues, WARN, "NO_CORNER", z, float(z.a), float(z.b), _sid(g, float(z.a)), "Judged zone is not inside any geometric corner window of its turn.", "Check the bend still exists.")
    var groups: Dictionary = links.get("groups", {})
    for gid in links.get("unused_groups", []):
        var gr: Dictionary = groups.get(gid, {})
        var seam := false
        var radius := 0.0
        for c in cands:
            if str(c.group) == str(gid):
                seam = seam or bool(c.seam) or float(c.b) > g.length
                radius = float(c.radius_m)
        var why := "Geometric corner %s (%s, R %.0f m) has no judged zone in this mode." % [gid, _hand(int(gr.get("turn", 1))), radius]
        if seam:
            why += " It crosses the start line: event_layout.gd scans 0..%.0f m without wrapping, so it sees this corner in two parts." % g.length
        _add(issues, INFO, "UNUSED_CORNER", {}, float(gr.get("a", 0.0)), float(gr.get("b", 0.0)), _sid(g, float(gr.get("a", 0.0))), why, "Owner decision; never added automatically.")

# ------------------------------------------------------------------ profile envelopes (proposed)

static func _profiles(g, zones: Array, mode: String) -> Dictionary:
    var out := {}
    var rules: Dictionary = JUDGE.get(mode, {})
    for name_ in PROFILES.ORDER:
        var p: Dictionary = PROFILES.get_profile(name_)
        var lateral := 0
        var conflicts: Array[Dictionary] = []
        for z in zones:
            if not str(z.kind) in ["OUTSIDE", "CLIP"]:
                continue
            lateral += 1
            var k: int = g.index_of_s(_wrap(g, (float(z.a) + float(z.b)) * 0.5))
            var d := float(z.d)
            var edge: float = g.right_legal[k] if d > 0.0 else g.left_legal[k]
            var near := edge - (absf(d) + float(z.band) * 0.5)
            var far := edge - maxf(0.0, absf(d) - float(z.band) * 0.5)
            var cmin := float(p.clearance_m[0])
            var cmax := float(p.clearance_m[1])
            var u: float = g.u_of(k, d)
            var zone := GEOM.zone_for_u(u)
            if far < cmin or near > cmax:
                conflicts.append({"zone_id": str(z.id), "s_m": snappedf(float(z.a), 0.1), "band": "Z%d" % zone,
                    "required_clearance_m": [snappedf(maxf(near, 0.0), 0.01), snappedf(far, 0.01)]})
        var angle_ok := true
        if not rules.is_empty():
            angle_ok = float(p.angle_deg[1]) >= float(rules.min_angle_deg) and float(p.angle_deg[0]) <= JUDGE_MAX_ANGLE_DEG
        out[name_] = {"status": PROFILES.STATUS, "lateral_zones": lateral, "clearance_conflicts": conflicts.size(),
            "conflicts": conflicts, "angle_window_overlaps_judge": angle_ok,
            "structural": "N/A" if lateral == 0 else ("COMPATIBLE" if conflicts.is_empty() else "ENVELOPE CONFLICT %d/%d" % [conflicts.size(), lateral]),
            "meaning": "The judged band fixes the target; a profile adapts inside it and never moves it. A conflict means this proposed envelope cannot be met inside the band (structural, not driven).",
            "dynamic": DYNAMIC_STATUS}
    return out

# ------------------------------------------------------------------ helpers

static func _finish(issues: Array[Dictionary], mode: String, checks: Array[String], stations: int, zone_count: int,
        prof: Dictionary, car_rows: Dictionary) -> Dictionary:
    issues.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
        var sx := int(SEVERITY_ORDER[x.severity])
        var sy := int(SEVERITY_ORDER[y.severity])
        if sx != sy:
            return sx < sy
        if not is_equal_approx(float(x.s_m), float(y.s_m)):
            return float(x.s_m) < float(y.s_m)
        return str(x.code) + str(x.zone_id) < str(y.code) + str(y.zone_id))
    var counts := {FAIL: 0, WARN: 0, INFO: 0}
    for it in issues:
        counts[it.severity] += 1
    return {"contract": CONTRACT, "version": VERSION, "mode": mode, "structural": "FAIL" if int(counts[FAIL]) > 0 else "PASS",
        "dynamic": DYNAMIC_STATUS, "dynamic_reason": DYNAMIC_REASON, "counts": counts, "issues": issues,
        "zones": zone_count, "stations_checked": stations, "checks": checks, "profiles": prof, "cars": car_rows,
        "edits_made": 0}

static func _add(issues: Array[Dictionary], severity: String, code: String, z: Dictionary, s_m: float, s_to: float,
        station: String, reason: String, suggestion: String) -> void:
    issues.append({"severity": severity, "code": code, "zone_id": str(z.get("id", "")), "kind": str(z.get("kind", "")),
        "s_m": snappedf(s_m, 0.1), "s_to_m": snappedf(s_to, 0.1), "station_id": station, "reason": reason, "suggestion": suggestion})

static func _wrap(g, s: float) -> float:
    if g.closed:
        return fposmod(s, g.length)
    return clampf(s, 0.0, g.length)

static func _sid(g, s: float) -> String:
    if g == null or g.n == 0:
        return ""
    return g.station_id(g.index_of_s(_wrap(g, s)))

static func _mean_kappa(g, a: float, b: float) -> float:
    var sum := 0.0
    var n := 0
    var s := a
    while s <= b + 1.0e-6:
        sum += g.kappa[g.index_of_s(_wrap(g, s))]
        n += 1
        s += maxf(g.step, 0.25)
    return sum / float(maxi(n, 1))

static func _flags_in(g, a: float, b: float) -> int:
    var f := 0
    var s := a
    while s <= b + 1.0e-6:
        f |= g.flags[g.index_of_s(_wrap(g, s))]
        s += maxf(g.step, 0.25)
    return f

static func _hand(turn: int) -> String:
    return "right" if turn > 0 else "left"

static func _radius_text(km: float) -> String:
    return "∞" if absf(km) < 1.0e-6 else "%.0f m" % (1.0 / absf(km))

static func _groups(cands: Array) -> int:
    var seen := {}
    for c in cands:
        seen[str(c.group)] = true
    return seen.size()

## Canonical SHA-256 of a report (golden regression): verdicts, counts and every issue's identity.
static func report_hash(r: Dictionary) -> String:
    var rows: Array = []
    for it in r.get("issues", []):
        rows.append([it.severity, it.code, it.zone_id, it.s_m, it.s_to_m])
    var prof := {}
    for k in r.get("profiles", {}):
        prof[k] = r.profiles[k].structural
    return JSON.stringify({"s": r.get("structural", ""), "d": r.get("dynamic", ""), "c": r.get("counts", {}), "i": rows, "p": prof}, "", true, true).sha256_text()
