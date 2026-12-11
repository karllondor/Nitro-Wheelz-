extends RefCounted
class_name NitroEventIntel
## NITRO TRACK INTELLIGENCE 1.0 · Phase B (#159): EVENT INTELLIGENCE. A read-only R&D adapter that
## puts the EXISTING #29 event system (event_layout.gd / event_judge.gd / event_paint.gd /
## event_probe.gd) next to the Phase A track contract. It is NOT a competing zone generator:
##
##   * Judged zones (Club / Pro) are ALWAYS the unchanged event_layout.generate() output of a real
##     NitroDriftTrack built by the production code path (the node also builds the real event paint).
##   * Practice keeps the legacy rule: no judged zones and no mandatory scoring. The LAB may show
##     the geometric candidates as OPTIONAL guidance, labelled "not scored".
##   * Reversed direction = the road rebuilt the other way round (closed loop: the Node Editor's own
##     REVERSE, knot 0 stays the start line; open route: the chain driven from its other end) and the
##     unchanged generator run again on that real track. Authored rules are never mirrored.
##   * Geometric manoeuvre candidates (INIT / OUTSIDE / CLIP / FLICK / EXIT) come from the whole
##     track (Phase A corner runs, seam-aware) and stay separate from the five lateral bands Z1..Z5
##     and from the judged layout. They are candidates, not targets: nothing here is validated by
##     driving (dynamic validation: NOT RUN until Phase C/D/E).
##
## Nothing in this file writes a file, edits a track, moves a zone or changes a score.

const CONTRACT := "nitro-event-intel"
const VERSION := "1.0.0"
const LAYOUT = preload("res://scripts/events/event_layout.gd")
const TOOLS = preload("res://scripts/world/track_edit_tools.gd")
const DRIFT = preload("res://scripts/world/drift_track.gd")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const A = preload("res://scripts/track_intel/nti_adapters.gd")
const BRIDGE = preload("res://scripts/track_intel/nti_event_bridge.gd")
const GEOM = preload("res://scripts/track_intel/nti_geometry.gd")
const VALIDATOR = preload("res://scripts/track_intel/event/nti_event_validator.gd")

const MODES: Array[String] = ["practice", "club", "pro"]

## The judge rules shown by the LAB live in NitroEventValidator.JUDGE (read-only mirror, asserted
## against event_judge.gd by the Phase B test). Practice has no judged zones.
## event_layout.gd: a bend directly after an opposite bend within this gap is "linked" (FLICK).
const LINK_GAP_M := 36.0

## Geometric candidate windows (metres). Candidates only: never judged, never moved into a layout.
const PREPARE_M := 14.0
const EXIT_M := 12.0
const CLIP_HALF_MIN_M := 3.0
const CLIP_HALF_MAX_M := 10.0

# ------------------------------------------------------------------ the road, both directions

## Whether the production game itself runs a judged event on this data (Terrain Builder circuits,
## event_version 1), and with which saved mode. Any other track is a LAB what-if only.
static func production_event(data: Dictionary) -> Dictionary:
    var on := int(data.get("event_version", 0)) == 1
    return {"event": on, "mode": str(TT.world_of(data).get("event_mode", "practice")) if on else ""}

## The same road driven the other way round, as editor data. Closed loop: TOOLS.reverse_direction
## (the Node Editor REVERSE button: knot 0 stays the start line). Open route: the knot chain in the
## opposite order (start and finish swap ends); widths and knot heights travel with their knots.
static func reversed_data(data: Dictionary) -> Dictionary:
    var pts: Array = data.get("control_points", [])
    if bool(data.get("closed", false)):
        return TOOLS.reverse_direction(data)
    var order: Array = []
    for k in range(pts.size() - 1, -1, -1):
        order.append(k)
    return TOOLS._permute(data, order)

static func data_for_direction(data: Dictionary, direction: int) -> Dictionary:
    return data.duplicate(true) if direction > 0 else reversed_data(data)

## A real NitroDriftTrack built from `data` by the production steps (NitroDriftTrack.build() minus the
## file read), with `mode` as its event mode: _build_visuals() then runs the unchanged
## event_layout.generate() and event_paint.build() exactly as the race and the Builder do.
## opts: props (false), environment (false), terrain (false), name ("Track").
static func build_track(data: Dictionary, mode: String, parent: Node, opts := {}) -> Node3D:
    var t = DRIFT.new()
    t.name = str(opts.get("name", "Track"))
    t.defer_terrain = true
    t.with_environment = bool(opts.get("environment", false))
    t.with_props = bool(opts.get("props", false))
    var tdesc: Dictionary = TT.world_of(data)
    if not tdesc.is_empty():
        t.with_props = false
        t.with_environment = false
        t.apply_region_style(tdesc)
    if int(data.get("event_version", 0)) == 1:
        t.road_style = str(data.get("road_style", "circuit"))
    t.event_mode = mode
    t.rebuild_from_data(data)
    t.pending_terrain = tdesc
    parent.add_child(t)
    if bool(opts.get("terrain", false)) and not tdesc.is_empty():
        t.build_terrain(tdesc)
    return t

# ------------------------------------------------------------------ analysis of one (track, mode, direction)

## Everything Phase B knows about one track in one mode and direction. `data` is the AUTHORED data;
## direction -1 rebuilds the reversed road. The returned track node belongs to `parent` (caller frees
## it). opts: build_track options + "cars" / "profiles" for the validator.
static func analyse(data: Dictionary, mode: String, direction: int, parent: Node, opts := {}) -> Dictionary:
    var d := data_for_direction(data, direction)
    var t := build_track(d, mode, parent, opts)
    var g = A.from_track(t, A.data_kind(data))
    var layout: Dictionary = (t.event_layout as Dictionary).duplicate(true)
    var cands := candidates(g)
    var mapped: Array = BRIDGE.map_layout(g, layout)
    var links := link_layout(g, layout, cands)
    var prod := production_event(data)
    var report: Dictionary = VALIDATOR.validate(g, layout, mode, cands, {
        "cars": opts.get("cars", VALIDATOR.DEFAULT_CARS), "road_style": str(t.road_style),
        "links": links, "production_event": prod.event})
    return {"contract": CONTRACT, "version": VERSION, "track_id": str(data.get("id", g.track_id)),
        "title": g.title, "mode": mode, "mode_label": str(LAYOUT.MODES.get(mode, mode)), "direction": direction,
        "production_event": bool(prod.event), "production_mode": str(prod.mode),
        "lab_what_if": not bool(prod.event) or str(prod.mode) != mode or direction < 0,
        "track": t, "geometry": g, "layout": layout, "layout_hash": BRIDGE.layout_hash(layout),
        "mapped": mapped, "candidates": cands, "links": links, "validation": report}

# ------------------------------------------------------------------ geometric manoeuvre candidates

## Manoeuvre candidates from the whole track: one group per Phase A corner run (seam-aware), linked
## to the previous corner when the direction changes within LINK_GAP_M (the event_layout rule).
## Per group: INIT (entry, or FLICK when linked) on the centre bands, OUTSIDE (sustained, outer band),
## CLIP (inner band around the geometric apex), EXIT (release, outer band). Arc metres in THIS
## geometry's direction; b may exceed the lap length on a closed loop (crosses the start line).
static func candidates(g) -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    if g == null or g.n < 4:
        return out
    var corners: Array[Dictionary] = g.corner_runs()
    var L: float = g.length
    for i in corners.size():
        var c: Dictionary = corners[i]
        if bool(c.continuous_ring):
            continue
        var dir := int(c.dir)
        var s0 := float(c.s_from)
        var s1 := float(c.s_to)
        if s1 < s0:
            s1 += L
        var apex := float(c.apex_s)
        if apex < s0:
            apex += L
        var outer := 1 if dir > 0 else 5
        var inner := 5 if dir > 0 else 1
        var linked := false
        var gap := INF
        var prev: Dictionary = {}
        if i > 0:
            prev = corners[i - 1]
        elif g.closed and corners.size() > 1:
            prev = corners.back()
        if not prev.is_empty() and not bool(prev.continuous_ring):
            var pe := float(prev.s_to)
            gap = s0 - pe
            if gap < -L * 0.5:
                gap += L
            elif gap > L * 0.5 and g.closed:
                gap -= L
            linked = int(prev.dir) == -dir and gap >= -0.01 and gap < LINK_GAP_M
        var span := s1 - s0
        var half := clampf(span * 0.15, CLIP_HALF_MIN_M, CLIP_HALF_MAX_M)
        var common := {"group": str(c.id), "turn": dir, "radius_m": float(c.min_radius_m),
            "turn_deg": float(c.turn_deg), "linked": linked, "seam": bool(c.crosses_seam)}
        var entry_a := s0 - (minf(gap, PREPARE_M) if linked else PREPARE_M)
        _cand(out, g, common, "FLICK" if linked else "INIT", entry_a, s0 + span * 0.16, 2, 4)
        _cand(out, g, common, "OUTSIDE", s0 + span * 0.16, maxf(apex, s0 + span * 0.5), outer, outer)
        _cand(out, g, common, "CLIP", apex - half, apex + half, inner, inner)
        _cand(out, g, common, "EXIT", s1, s1 + EXIT_M, outer, outer)
    return out

static func _cand(out: Array[Dictionary], g, common: Dictionary, kind: String, a: float, b: float, zlo: int, zhi: int) -> void:
    if not g.closed:
        a = maxf(a, g.start_s)
        b = minf(b, g.finish_s)
    elif a < 0.0:
        a += g.length
        b += g.length
    if b - a < 1.0:
        return
    var c := common.duplicate()
    c["kind"] = kind
    c["id"] = "%s:%s" % [common.group, kind]
    c["a"] = snappedf(a, 0.01)
    c["b"] = snappedf(b, 0.01)
    c["zone_lo"] = zlo
    c["zone_hi"] = zhi
    out.append(c)

## Canonical SHA-256 of a candidate list (golden regression).
static func candidates_hash(cands: Array) -> String:
    var rows: Array = []
    for c in cands:
        rows.append([str(c.id), snappedf(float(c.a), 0.01), snappedf(float(c.b), 0.01), int(c.turn), int(c.zone_lo), int(c.zone_hi), bool(c.linked)])
    return JSON.stringify(rows, "", true, true).sha256_text()

# ------------------------------------------------------------------ judged layout <-> candidates

## Which geometric corner group each judged zone belongs to (largest arc overlap with the group's
## INIT..EXIT window and the same turn), plus the groups the event does not use. Read-only.
static func link_layout(g, layout: Dictionary, cands: Array) -> Dictionary:
    var groups := {}
    for c in cands:
        var gid := str(c.group)
        if not groups.has(gid):
            groups[gid] = {"a": float(c.a), "b": float(c.b), "turn": int(c.turn)}
        else:
            groups[gid].a = minf(float(groups[gid].a), float(c.a))
            groups[gid].b = maxf(float(groups[gid].b), float(c.b))
    var zone_group := {}
    var used := {}
    for z in layout.get("zones", []):
        var best := ""
        var best_ov := 0.0
        for gid in groups:
            var gr: Dictionary = groups[gid]
            if int(gr.turn) != int(z.turn):
                continue
            var ov := _overlap(float(z.a), float(z.b), float(gr.a), float(gr.b), g.length if g.closed else 0.0)
            if ov > best_ov + 1.0e-6:
                best_ov = ov
                best = gid
        zone_group[str(z.id)] = best
        if best != "":
            used[best] = true
    var unused: Array[String] = []
    for gid in groups:
        if not used.has(gid):
            unused.append(gid)
    return {"zone_group": zone_group, "unused_groups": unused, "groups": groups}

static func _overlap(a0: float, b0: float, a1: float, b1: float, lap: float) -> float:
    var best := maxf(0.0, minf(b0, b1) - maxf(a0, a1))
    if lap > 0.0:
        for sh in [-lap, lap]:
            best = maxf(best, maxf(0.0, minf(b0, b1 + sh) - maxf(a0, a1 + sh)))
    return best
