extends SceneTree
## NITRO TRACK INTELLIGENCE 1.0 · Phase B (#159): Event Intelligence, Event Validator and legacy parity.
##   godot --headless --path game --script res://tests/track_intel/nti_event_test.gd
## Env: NTI_WRITE_GOLDEN_B=1 rewrites golden_phase_b.json; NTI_EXPORT_B=<abs dir> writes report.json.
## Prints "PASS: ..." as the last line when every check passes.

const INTEL = preload("res://scripts/track_intel/event/nti_event_intel.gd")
const VALIDATOR = preload("res://scripts/track_intel/event/nti_event_validator.gd")
const PROFILES = preload("res://scripts/track_intel/event/nti_drift_profiles.gd")
const EOVERLAY = preload("res://scripts/track_intel/event/nti_event_overlay.gd")
const BRIDGE = preload("res://scripts/track_intel/nti_event_bridge.gd")
const A = preload("res://scripts/track_intel/nti_adapters.gd")
const GEOM = preload("res://scripts/track_intel/nti_geometry.gd")
const ZLAB = preload("res://scripts/track_intel/lab/nti_zones_lab.gd")
const LAYOUT = preload("res://scripts/events/event_layout.gd")
const JUDGE = preload("res://scripts/events/event_judge.gd")
const PAINT = preload("res://scripts/events/event_paint.gd")
const SCORER = preload("res://scripts/race/drift_scorer.gd")
const DRIFT = preload("res://scripts/world/drift_track.gd")
const GOLDEN_A := "res://tests/track_intel/golden_phase_a.json"
const GOLDEN_B := "res://tests/track_intel/golden_phase_b.json"
const EVENT_SOURCES := ["res://scripts/events/event_layout.gd", "res://scripts/events/event_judge.gd",
    "res://scripts/events/event_paint.gd", "res://scripts/events/event_probe.gd"]
## [golden key, Phase A lab key]. The first four are the Phase A golden event fixtures.
const FIXTURES := [["event_workshop_29", "workshop"], ["fuji_speedway_short", "fuji"], ["touge_t7_r7", "touge"],
    ["benchmark_sweepers", "sweepers"], ["tiles_5", "tiles"], ["driftwood_circuit", "driftwood"]]

class FakeModel:
    var position := Vector2.ZERO
    var velocity := Vector2.ZERO
    var drift_angle := 0.0
    var fwd := Vector2(0, -1)
    func forward() -> Vector2:
        return fwd
    func right() -> Vector2:
        return Vector2(-fwd.y, fwd.x)
    func speed_mps() -> float:
        return velocity.length()
    func is_drifting() -> bool:
        return true

class FakeScorer:
    const WALL_LOSS_SPEED = SCORER.WALL_LOSS_SPEED
    const SPIN_ANGLE = SCORER.SPIN_ANGLE
    var events: Array[String] = []
    func _event(text: String) -> void:
        events.append(text)

var failures := 0
var passes := 0
var report := {}
var golden_b := {}
var gold_a := {}
var authored := {}   # key -> authored geometry (practice build)

func check(ok: bool, msg: String) -> void:
    if ok:
        passes += 1
        print("  ok ", msg)
    else:
        failures += 1
        print("CHECK FAILED: ", msg)

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var t0 := Time.get_ticks_msec()
    var user_before := _user_files()
    gold_a = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN_A))
    golden_b = {"contract": INTEL.CONTRACT, "version": INTEL.VERSION, "validator": VALIDATOR.VERSION,
        "event_sources_sha256": {}, "cases": {}}
    _test_sources_and_judge_mirror()
    _test_reverse_data()
    await _test_analysis_matrix()
    await _test_race_path_and_paint()
    await _test_validator_mutations()
    await _test_judge_parity()
    await _test_overlay_readonly()
    _golden()
    check(_user_files() == user_before, "nothing written to user:// by Phase B analysis, overlay or validator (%d entries)" % user_before.size())
    report["seconds"] = snappedf((Time.get_ticks_msec() - t0) / 1000.0, 0.1)
    var exp := OS.get_environment("NTI_EXPORT_B")
    if exp != "":
        DirAccess.make_dir_recursive_absolute(exp)
        var f := FileAccess.open(exp.path_join("report.json"), FileAccess.WRITE)
        f.store_string(JSON.stringify(report, "  ", true))
        f.close()
    print("NTI Phase B: %d checks, %d failed, %.1f s" % [passes + failures, failures, report.seconds])
    if failures == 0:
        print("PASS: NTI Phase B event intelligence, validator and legacy parity (%d checks)" % passes)
    quit(0 if failures == 0 else 1)

# ------------------------------------------------------------------ 1. event sources + judge rule mirror

func _test_sources_and_judge_mirror() -> void:
    for p in EVENT_SOURCES:
        golden_b.event_sources_sha256[p.get_file()] = FileAccess.get_sha256(p)
    var judge := FileAccess.get_file_as_string("res://scripts/events/event_judge.gd")
    var probe := FileAccess.get_file_as_string("res://scripts/events/event_probe.gd")
    var layout := FileAccess.get_file_as_string("res://scripts/events/event_layout.gd")
    check(judge.contains('fraction >= (0.55 if track.event_mode=="pro" else 0.33)') and VALIDATOR.JUDGE.pro.fill == 0.55 and VALIDATOR.JUDGE.club.fill == 0.33,
        "judge mirror: fill Pro 55 % / Club 33 % (event_judge.gd)")
    check(judge.contains('absf(angle)<(14 if track.event_mode=="pro" else 10) or absf(angle)>83') and VALIDATOR.JUDGE.pro.min_angle_deg == 14.0
        and VALIDATOR.JUDGE.club.min_angle_deg == 10.0 and VALIDATOR.JUDGE_MAX_ANGLE_DEG == 83.0, "judge mirror: drift angle window 10/14..83 deg")
    check(judge.contains('var reach:=2.4 if track.event_mode=="club" else 1.4') and VALIDATOR.JUDGE.club.reach_m == 2.4 and VALIDATOR.JUDGE.pro.reach_m == 1.4,
        "judge mirror: accuracy reach 2.4 / 1.4 m")
    check(judge.contains("award+=20") and judge.contains("award+=12") and judge.contains('scorer._event("WALL KISS  +12")')
        and VALIDATOR.JUDGE_CLAIM_BONUS == 20 and VALIDATOR.JUDGE_WALL_KISS_BONUS == 12, "judge mirror: claim +20, player wall kiss +12")
    check(judge.contains('if track.event_mode=="pro" and s>=z.a and (impact>=scorer.WALL_LOSS_SPEED or absf(angle)>=scorer.SPIN_ANGLE):')
        and VALIDATOR.JUDGE.pro.fault_resets_zone and not VALIDATOR.JUDGE.club.fault_resets_zone, "judge mirror: Pro wall / spin fault resets the zone")
    check(layout.contains('if mode not in ["club","pro"] or track.centerline.size() < 3:'), "layout: Practice and unknown modes have no judged zones")
    check(layout.contains("start-previous_end<36") and INTEL.LINK_GAP_M == 36.0 and VALIDATOR.LINK_GAP_M == 36.0, "layout mirror: linked bend gap 36 m")
    check(probe.contains("track.halfwidths[ix]-0.12") and VALIDATOR.BODY_MARGIN_M == 0.12, "probe mirror: body kept 0.12 m inside the road")
    check(probe.contains("body.length*0.575-0.095") and probe.contains("body.width*0.575-0.048"), "probe mirror: body half extents")
    var b: Dictionary = VALIDATOR.body("e30")
    check(is_equal_approx(b.half_length_m, 4.325 * 0.575 - 0.095) and is_equal_approx(b.half_width_m, 1.645 * 0.575 - 0.048), "validator body = probe body (e30)")
    check(VALIDATOR.kerb_strip("circuit") == Vector2(DRIFT.KERB_INSET, DRIFT.KERB_INSET + DRIFT.KERB_WIDTH + 0.16) and VALIDATOR.kerb_strip("road").x < 0.0,
        "kerb strip from production kerb constants (road: none)")
    for k in ["OUTSIDE", "CLIP", "INIT", "FLICK"]:
        check(EOVERLAY.kind_colour(k) == PAINT.COLORS[k], "overlay %s colour = event paint colour" % k)

# ------------------------------------------------------------------ 2. reversed data

func _test_reverse_data() -> void:
    for f in FIXTURES:
        var d: Dictionary = ZLAB.data_for(f[1])
        var snap := JSON.stringify(d)
        var r := INTEL.reversed_data(d)
        var rr := INTEL.reversed_data(r)
        var cp: Array = d.control_points
        check(JSON.stringify(d) == snap, "%s: reversed_data leaves the input untouched" % f[0])
        check(rr.control_points == cp and rr.get("widths_m", []) == d.get("widths_m", []), "%s: reversing twice restores the knots and widths" % f[0])
        var el: Variant = d.get("elevation", null)
        if el is Dictionary and el.has("knot_heights"):
            check(rr.elevation.knot_heights == el.knot_heights and r.elevation.knot_heights != el.knot_heights, "%s: knot heights travel with their knots" % f[0])
        if bool(d.get("closed", false)):
            check(r.control_points[0] == cp[0] and r.control_points[1] == cp[cp.size() - 1], "%s: closed loop = Node Editor REVERSE (knot 0 stays the start)" % f[0])
        else:
            check(r.control_points[0] == cp[cp.size() - 1] and r.control_points[cp.size() - 1] == cp[0], "%s: open route driven from its other end" % f[0])

# ------------------------------------------------------------------ 3. analysis matrix

func _test_analysis_matrix() -> void:
    report["cases"] = {}
    report["reverse_rebuild"] = {}
    for f in FIXTURES:
        var key: String = f[0]
        var data: Dictionary = ZLAB.data_for(f[1])
        var snap := JSON.stringify(data)
        for dir in [1, -1]:
            for mode in INTEL.MODES:
                var r := INTEL.analyse(data, mode, dir, root)
                var t = r.track
                var tag := "%s %s %s" % [key, mode, "authored" if dir > 0 else "reversed"]
                var v: Dictionary = r.validation
                var zones: Array = r.layout.zones
                check(JSON.stringify(data) == snap, "%s: input data untouched" % tag)
                check(BRIDGE.layout_hash(LAYOUT.generate(t, mode)) == r.layout_hash, "%s: unchanged generator re-run on the same node = same layout" % tag)
                check(str(r.layout.get("mode", "")) == mode and int(r.layout.get("version", 0)) == 1, "%s: layout mode / version" % tag)
                if mode == "practice":
                    check(zones.is_empty(), "%s: Practice has no judged zones" % tag)
                else:
                    check(not zones.is_empty(), "%s: %d judged zones" % [tag, zones.size()])
                if dir > 0 and mode != "practice" and gold_a.event_layouts.has("%s/%s" % [key, mode]):
                    check(r.layout_hash == gold_a.event_layouts["%s/%s" % [key, mode]], "%s: layout = Phase A golden (unchanged #29 output)" % tag)
                check(v.structural == "PASS", "%s: structural %s (%s)" % [tag, v.structural, JSON.stringify(v.counts)])
                check(v.dynamic == "NOT RUN" and int(v.edits_made) == 0, "%s: dynamic NOT RUN, no edits" % tag)
                var no_corner := 0
                for it in v.issues:
                    if it.code == "NO_CORNER":
                        no_corner += 1
                check(no_corner == 0, "%s: every judged zone lies in a geometric corner window" % tag)
                check(INTEL.candidates_hash(INTEL.candidates(r.geometry)) == INTEL.candidates_hash(r.candidates), "%s: candidates deterministic" % tag)
                _check_candidates(r, tag)
                if dir > 0 and mode == "practice":
                    authored[key] = r.geometry
                if dir < 0 and mode != "practice":
                    _check_world_sides(key, r, tag)
                    _check_not_mirrored(key, data, mode, r, tag)
                if dir < 0 and mode == "practice":
                    _check_reverse_rebuild(key, r.geometry)
                golden_b.cases["%s/%s/%s" % [key, mode, "fwd" if dir > 0 else "rev"]] = {"layout": r.layout_hash, "zones": zones.size(),
                    "candidates": INTEL.candidates_hash(r.candidates), "validation": VALIDATOR.report_hash(v), "structural": v.structural}
                report.cases["%s/%s/%s" % [key, mode, "fwd" if dir > 0 else "rev"]] = {"zones": zones.size(), "candidates": r.candidates.size(),
                    "length_m": snappedf(r.geometry.length, 0.01), "structural": v.structural, "dynamic": v.dynamic, "counts": v.counts,
                    "profiles": _profile_summary(v), "production_event": r.production_event, "production_mode": r.production_mode,
                    "issues": _issue_rows(v)}
                t.queue_free()
                await process_frame

func _profile_summary(v: Dictionary) -> Dictionary:
    var out := {}
    for p in v.profiles:
        out[p] = v.profiles[p].structural
    return out

func _issue_rows(v: Dictionary) -> Array:
    var rows: Array = []
    for it in v.issues:
        if it.severity != "INFO" or it.code in ["UNUSED_CORNER", "ON_KERB", "GENERATOR_NOTE"]:
            rows.append("%s %s %s @%.1f m: %s" % [it.severity, it.code, it.zone_id, float(it.s_m), it.reason])
    return rows

func _check_candidates(r: Dictionary, tag: String) -> void:
    var g = r.geometry
    var ok := true
    var groups := {}
    for c in r.candidates:
        groups[str(c.group)] = true
        var outer := 1 if int(c.turn) > 0 else 5
        match str(c.kind):
            "OUTSIDE", "EXIT":
                ok = ok and int(c.zone_lo) == outer and int(c.zone_hi) == outer
            "CLIP":
                ok = ok and int(c.zone_lo) == 6 - outer and int(c.zone_hi) == 6 - outer
            "INIT", "FLICK":
                ok = ok and int(c.zone_lo) == 2 and int(c.zone_hi) == 4 and (str(c.kind) == "FLICK") == bool(c.linked)
        ok = ok and float(c.b) > float(c.a)
        if not g.closed:
            ok = ok and float(c.a) >= g.start_s - 0.01 and float(c.b) <= g.finish_s + 0.01
    check(ok and not groups.is_empty(), "%s: %d candidates in %d corner groups, bands and route correct" % [tag, r.candidates.size(), groups.size()])

## Reversed OUTSIDE / CLIP targets lie on the PHYSICALLY outer / inner edge, judged with the AUTHORED
## geometry (the outer edge of a bend does not depend on the travel direction).
func _check_world_sides(key: String, r: Dictionary, tag: String) -> void:
    var ga = authored.get(key)
    if ga == null:
        return
    var g = r.geometry
    var tested := 0
    var bad := 0
    for z in r.layout.zones:
        if not str(z.kind) in ["OUTSIDE", "CLIP"]:
            continue
        var f: Dictionary = g.frame_at((float(z.a) + float(z.b)) * 0.5)
        var p: Vector3 = f.position
        var rgt: Vector2 = f.right
        var target := Vector3(p.x + rgt.x * float(z.d), p.y, p.z + rgt.y * float(z.d))
        var pr: Dictionary = ga.project_global(target)
        if pr.is_empty():
            continue
        var ka: float = ga.frame_at(float(pr.s)).kappa
        if absf(ka) < VALIDATOR.STRAIGHT_KAPPA:
            continue
        tested += 1
        var outer_side := -signf(ka)
        var want: float = outer_side if str(z.kind) == "OUTSIDE" else -outer_side
        if signf(float(pr.offset)) != want:
            bad += 1
    check(tested > 0 and bad == 0, "%s: %d reversed OUTSIDE/CLIP targets on the physically correct edge (authored frame)" % [tag, tested])

## The reversed layout is regenerated on the reversed road, not a mirror of the authored rules.
func _check_not_mirrored(key: String, data: Dictionary, mode: String, r: Dictionary, tag: String) -> void:
    var holder := Node.new()
    root.add_child(holder)
    var fwd := INTEL.build_track(data, mode, holder)
    var L: float = r.geometry.length
    var mirrored: Array = []
    for z in fwd.event_layout.zones:
        mirrored.append([snappedf(L - float(z.b), 0.1), snappedf(L - float(z.a), 0.1), snappedf(-float(z.d), 0.01), -int(z.turn)])
    mirrored.reverse()
    var actual: Array = []
    for z in r.layout.zones:
        actual.append([snappedf(float(z.a), 0.1), snappedf(float(z.b), 0.1), snappedf(float(z.d), 0.01), int(z.turn)])
    check(mirrored != actual, "%s: reversed layout is regenerated (%d zones), not the mirrored authored layout (%d zones)" % [tag, actual.size(), mirrored.size()])
    # Stale authored rules on the reversed road are caught by the validator.
    var links := INTEL.link_layout(r.geometry, fwd.event_layout, r.candidates)
    var stale := VALIDATOR.validate(r.geometry, fwd.event_layout, mode, r.candidates, {"road_style": str(fwd.road_style), "links": links})
    if not report.has("stale_authored_on_reversed"):
        report["stale_authored_on_reversed"] = {}
    report.stale_authored_on_reversed[tag] = {"structural": stale.structural, "counts": stale.counts}
    check(stale.structural == "FAIL" or int(stale.counts.WARN) > 0,
        "%s: authored layout on the reversed road is flagged (%s, %d FAIL · %d WARN)" % [tag, stale.structural, int(stale.counts.FAIL), int(stale.counts.WARN)])
    holder.queue_free()

## The rebuilt reversed road vs the Phase A exact reverse view of the authored road.
func _check_reverse_rebuild(key: String, grev) -> void:
    var ga = authored.get(key)
    if ga == null:
        return
    var view = ga.reversed()
    var dmax := 0.0
    var wmax := 0.0
    var s := 0.0
    var L: float = minf(view.length, grev.length)
    while s < L:
        var fa: Dictionary = view.frame_at(s)
        var fb: Dictionary = grev.frame_at(s)
        dmax = maxf(dmax, (fa.position as Vector3).distance_to(fb.position))
        wmax = maxf(wmax, maxf(absf(float(fa.left_legal) - float(fb.left_legal)), absf(float(fa.right_legal) - float(fb.right_legal))))
        s += 2.0
    report.reverse_rebuild[key] = {"length_authored": snappedf(ga.length, 0.001), "length_rebuilt": snappedf(grev.length, 0.001),
        "max_position_dev_m": snappedf(dmax, 0.001), "max_legal_dev_m": snappedf(wmax, 0.001)}
    check(absf(view.length - grev.length) < 0.5 and dmax < 0.6 and wmax < 0.3,
        "%s: rebuilt reversed road = reverse of the authored road (length %.2f/%.2f m, position %.3f m, legal %.3f m)" % [key, view.length, grev.length, dmax, wmax])

# ------------------------------------------------------------------ 4. race path, paint, practice paint

func _paint_hash(t) -> String:
    var n: Node = t.get_node_or_null("Road paint")
    if n == null:
        return "none"
    var arrays: Array = (n as MeshInstance3D).mesh.surface_get_arrays(0)
    return (var_to_bytes(arrays[Mesh.ARRAY_VERTEX]) + var_to_bytes(arrays[Mesh.ARRAY_COLOR])).hex_encode().sha256_text()

func _paint_colours(t) -> Dictionary:
    var out := {}
    var n: Node = t.get_node_or_null("Road paint")
    if n == null:
        return out
    for c in (n as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
        out[(c as Color).to_html(false)] = true
    return out

func _test_race_path_and_paint() -> void:
    report["race_path"] = {}
    for id in ["event_workshop_29", "fuji_speedway_short"]:
        var t = DRIFT.new()
        t.track_data_path = "res://tracks/%s.json" % id
        t.defer_terrain = true
        t.with_environment = false
        root.add_child(t)
        var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(t.track_data_path))
        var prod := INTEL.production_event(data)
        check(bool(prod.event) and str(prod.mode) == str(t.event_mode), "%s: production event %s (race path)" % [id, prod.mode])
        var r := INTEL.analyse(data, str(prod.mode), 1, root)
        check(BRIDGE.layout_hash(t.event_layout) == r.layout_hash, "%s: race-path layout == LAB layout (%s)" % [id, r.layout_hash.substr(0, 12)])
        check(_paint_hash(t) == _paint_hash(r.track) and _paint_hash(t) != "none", "%s: event paint mesh identical (race path vs LAB)" % id)
        check(A.from_track(t).geometry_hash() == r.geometry.geometry_hash(), "%s: geometry identical (race path vs LAB)" % id)
        check(not bool(r.lab_what_if), "%s: saved mode, authored = not a what-if" % id)
        report.race_path[id] = {"mode": prod.mode, "layout": r.layout_hash, "paint": _paint_hash(t)}
        t.queue_free()
        r.track.queue_free()
    # Practice paint: no zone colours (ROAD keeps only its white centre dashes; circuits paint nothing).
    for key in ["workshop", "fuji"]:
        var r2 := INTEL.analyse(ZLAB.data_for(key), "practice", 1, root)
        var cols := _paint_colours(r2.track)
        var zone_colour := false
        for k in PAINT.COLORS:
            zone_colour = zone_colour or cols.has((PAINT.COLORS[k] as Color).to_html(false))
        check(not zone_colour, "%s Practice: no judged paint (%d colours)" % [key, cols.size()])
        r2.track.queue_free()
    await process_frame

# ------------------------------------------------------------------ 5. validator mutations

func _codes(v: Dictionary) -> Dictionary:
    var out := {}
    for it in v.issues:
        if not out.has(it.code):
            out[it.code] = []
        out[it.code].append(it)
    return out

func _has(v: Dictionary, code: String, severity: String, s_m := -1.0e9) -> bool:
    for it in v.issues:
        if it.code == code and it.severity == severity and (s_m < -1.0e8 or absf(float(it.s_m) - snappedf(s_m, 0.1)) < 0.11):
            return true
    return false

func _first(zones: Array, kind: String) -> Dictionary:
    for z in zones:
        if str(z.kind) == kind:
            return (z as Dictionary).duplicate(true)
    return {}

func _test_validator_mutations() -> void:
    var r := INTEL.analyse(ZLAB.data_for("workshop"), "club", 1, root)
    var g = r.geometry
    var base: Dictionary = r.layout.duplicate(true)
    var zones: Array = base.zones
    var opts := {"road_style": "road"}
    var before := JSON.stringify(base)
    var v0 := VALIDATOR.validate(g, base, "club", r.candidates, opts)
    check(JSON.stringify(base) == before and int(v0.edits_made) == 0, "validator never mutates the layout it checks")
    check(VALIDATOR.report_hash(v0) == VALIDATOR.report_hash(VALIDATOR.validate(g, base, "club", r.candidates, opts)), "validator report deterministic")
    var located := true
    for it in v0.issues:
        located = located and str(it.reason) != "" and (it.severity == "INFO" or str(it.suggestion) != "")
    check(located, "every issue has a reason; every FAIL / WARN a suggestion")
    var o := _first(zones, "OUTSIDE")
    var c := _first(zones, "CLIP")
    var turn := int(o.turn)
    var k_mid: int = g.index_of_s((float(o.a) + float(o.b)) * 0.5)
    var legal: float = g.left_legal[k_mid] if float(o.d) < 0.0 else g.right_legal[k_mid]
    var side := signf(float(o.d))
    var cases := []
    var m: Dictionary
    m = o.duplicate(); m.d = -float(o.d)
    cases.append(["SIDE", "FAIL", [m], "club", float(o.a), "OUTSIDE on the inner edge"])
    m = c.duplicate(); m.d = -float(c.d)
    cases.append(["SIDE", "FAIL", [m], "club", float(c.a), "CLIP on the outer edge"])
    m = o.duplicate(); m.kind = "INIT"; m.d = 1.0
    cases.append(["SIDE", "FAIL", [m], "club", float(o.a), "INIT off centre"])
    m = o.duplicate(); m.b = float(o.a) - 1.0
    cases.append(["INVERTED", "FAIL", [m], "club", float(o.a), "zone ends before it starts"])
    m = o.duplicate(); m.kind = "DONUT"
    cases.append(["KIND", "FAIL", [m], "club", float(o.a), "unknown kind"])
    m = o.duplicate(); m.a = g.start_s - 10.0
    cases.append(["OUT_OF_ROUTE", "FAIL", [m], "club", g.start_s - 10.0, "zone before the open-route start"])
    var m2 := o.duplicate(); m2.a = float(o.a) + 1.0; m2.b = float(o.b) + 1.0; m2.id = "dup"
    cases.append(["OVERLAP", "FAIL", [o, m2], "club", float(o.a) + 1.0, "zone hidden by the previous zone"])
    cases.append(["ORDER", "FAIL", [m2, o], "club", float(o.a), "zones out of order"])
    m = o.duplicate(); m.d = side * (legal + 0.5)
    cases.append(["BEYOND_HARD", "FAIL", [m], "club", float(o.a), "band past the barrier"])
    m = o.duplicate(); m.d = side * (legal - float(o.band) * 0.5 + 0.05)
    cases.append(["BEYOND_LEGAL", "WARN", [m], "club", float(o.a), "band 5 cm past the legal edge"])
    m = o.duplicate(); m.band = 0.06; m.d = side * (legal + 0.03)
    cases.append(["UNREACHABLE", "FAIL", [m], "club", float(o.a), "band entirely off the road"])
    m = o.duplicate(); m.turn = -turn; m.d = -float(o.d)
    cases.append(["TURN_MISMATCH", "FAIL", [m], "club", float(o.a), "zone expects the opposite bend"])
    var straight := _straight(g, 20.0)
    m = o.duplicate(); m.a = straight; m.b = straight + 15.0
    cases.append(["STRAIGHT", "WARN", [m], "club", straight, "OUTSIDE zone on a straight"])
    var cl := c.duplicate(); cl.turn = turn; cl.d = -float(o.d); cl.a = float(o.b) + 0.5; cl.b = float(o.b) + 4.5; cl.id = "clip_soon"
    cases.append(["SPACING", "WARN", [o, cl], "club", float(o.b) + 0.5, "edge-to-edge switch with 0.5 m gap"])
    var init := o.duplicate(); init.kind = "INIT"; init.d = 0.0; init.band = 8.0; init.b = float(o.a) + 3.0; init.a = float(o.a) - 2.0; init.id = "init"
    var opp := o.duplicate(); opp.turn = -turn; opp.d = -float(o.d); opp.a = float(o.a) + 4.0
    cases.append(["SEQUENCE", "WARN", [init, opp], "club", float(o.a) - 2.0, "INIT leading into the opposite bend"])
    for cs in cases:
        var lay := {"zones": cs[2], "warnings": [], "version": 1, "mode": cs[3]}
        var v := VALIDATOR.validate(g, lay, cs[3], [], opts)
        check(_has(v, cs[0], cs[1], cs[4]) and (cs[1] != "FAIL" or v.structural == "FAIL") and v.dynamic == "NOT RUN",
            "validator: %s → %s %s at %.1f m (structural %s)" % [cs[5], cs[1], cs[0], float(cs[4]), v.structural])
    var vp := VALIDATOR.validate(g, base, "practice", [], opts)
    check(_has(vp, "PRACTICE_ZONES", "FAIL"), "validator: judged zones in Practice → FAIL")
    var ve := VALIDATOR.validate(g, {"zones": [], "warnings": []}, "club", [], opts)
    check(_has(ve, "NO_ZONES", "WARN") and ve.structural == "PASS", "validator: Club without zones → WARN, structural PASS")
    # Geometry-side mutations on a copy (the analysed geometry is never touched).
    var g2 = g.reversed().reversed()
    check(g2.geometry_hash() == g.geometry_hash(), "reverse twice = identical geometry copy")
    for k in g2.n:
        g2.left_legal[k] = 0.8
        g2.right_legal[k] = 0.8
    var vn := VALIDATOR.validate(g2, {"zones": [o]}, "club", [], opts)
    check(_has(vn, "NARROW", "FAIL"), "validator: 1.6 m road narrower than the reference bodies → NARROW FAIL")
    var g3 = g.reversed().reversed()
    var kj: int = g3.index_of_s(float(o.a) + 1.0)
    g3.flags[kj] = g3.flags[kj] | GEOM.F_JUMP | GEOM.F_CROSSING
    var vj := VALIDATOR.validate(g3, {"zones": [o]}, "club", [], opts)
    check(_has(vj, "JUMP", "WARN") and _has(vj, "CROSSING", "INFO"), "validator: jump / crossing station inside a zone → WARN / INFO")
    check(g.geometry_hash() == r.geometry.geometry_hash(), "analysed geometry untouched by the mutation tests")
    report["validator_mutations"] = cases.size() + 5
    r.track.queue_free()
    # Kerbs (circuit): a band moved into the kerb strip is reported; production bands are clear of it.
    var rf := INTEL.analyse(ZLAB.data_for("fuji"), "club", 1, root)
    var of := _first(rf.layout.zones, "OUTSIDE")
    var kf: int = rf.geometry.index_of_s((float(of.a) + float(of.b)) * 0.5)
    var lf: float = rf.geometry.left_legal[kf] if float(of.d) < 0.0 else rf.geometry.right_legal[kf]
    var margin := INF
    for z in rf.layout.zones:
        if float(z.d) != 0.0:
            var kk: int = rf.geometry.index_of_s((float(z.a) + float(z.b)) * 0.5)
            var edge: float = rf.geometry.left_legal[kk] if float(z.d) < 0.0 else rf.geometry.right_legal[kk]
            margin = minf(margin, (edge - VALIDATOR.kerb_strip("circuit").y) - (absf(float(z.d)) + float(z.band) * 0.5))
    report["fuji_club_band_to_kerb_min_m"] = snappedf(margin, 0.001)
    check(margin > 0.0 and not _has(rf.validation, "ON_KERB", "INFO"), "fuji Club: every judged band ends %.2f m before the kerb strip" % margin)
    var mk := of.duplicate(); mk.band = 1.0; mk.d = signf(float(of.d)) * (lf - 1.0 - 0.5)
    var vk := VALIDATOR.validate(rf.geometry, {"zones": [mk]}, "club", [], {"road_style": "circuit"})
    check(_has(vk, "ON_KERB", "INFO") and vk.structural == "PASS", "validator: band on the kerb strip → INFO ON_KERB (owner decision)")
    var wk := 0
    for it in rf.validation.issues:
        if it.code == "WALL_KISS":
            wk += 1
    check(wk > 0 and rf.validation.structural == "PASS", "validator: %d legacy player WALL KISS notes, never part of the verdict" % wk)
    rf.track.queue_free()
    # Seam (closed loop): a zone across the start line.
    var rs := INTEL.analyse(ZLAB.data_for("sweepers"), "club", 1, root)
    var os := _first(rs.layout.zones, "OUTSIDE")
    var L: float = rs.geometry.length
    os.a = L - 4.0
    os.b = L + 6.0
    var vs := VALIDATOR.validate(rs.geometry, {"zones": [os]}, "club", [], {"road_style": "circuit"})
    check(_has(vs, "SEAM", "WARN", L - 4.0), "validator: zone across the start line → WARN SEAM at %.1f m" % (L - 4.0))
    rs.track.queue_free()
    await process_frame

func _straight(g, need_m: float) -> float:
    var run := 0.0
    for k in g.n:
        if absf(g.kappa[k]) < 1.0e-4 and (g.flags[k] & GEOM.F_IN_ROUTE) != 0:
            run += g.step
            if run >= need_m + 15.0:
                return g.s_of(k) - 15.0
        else:
            run = 0.0
    return 0.0

# ------------------------------------------------------------------ 6. judge parity (unchanged event_judge.gd)

## Drive one judged zone with the unchanged judge on the real track: the footprint held on the band
## centre with a legal drift angle, optional wall impact. Returns events + results.
func _drive(track, z: Dictionary, impact: float) -> Dictionary:
    var judge = JUDGE.new()
    var scorer := FakeScorer.new()
    var model := FakeModel.new()
    var L: float = track.length_metres
    var side := signf(float(z.d))
    var lateral := float(z.d) - side * float(track.body_half_width)
    var s := maxf(0.2, float(z.a) - 6.0)
    var total := 0.0
    while s <= float(z.b) + 2.0:
        var fr: Dictionary = track._road_at_arc(s)
        var n: Vector2 = fr.across
        var t := Vector2(n.y, -n.x)
        model.fwd = t
        model.position = Vector2(fr.centre) + n * lateral
        model.velocity = t * float(z.pace)
        model.drift_angle = -float(z.turn) * 30.0
        var info: Dictionary = track.sample_info(model.position)
        var contact := {"impact_speed": impact if s >= float(z.a) + 1.0 and s <= float(z.a) + 3.0 else 0.0}
        total += judge.tick(0.5 / float(z.pace), track, model, info, contact, 1, scorer)
        s += 0.5
    var res: Dictionary = {}
    for sr in judge.sector_results:
        if sr.id == z.id:
            res = sr
    return {"events": scorer.events, "technical": total, "result": res, "faulted": judge.faulted.has(z.id)}

func _test_judge_parity() -> void:
    report["judge"] = {}
    for dir in [1, -1]:
        for mode in ["club", "pro"]:
            var r := INTEL.analyse(ZLAB.data_for("workshop"), mode, dir, root)
            var t = r.track
            var z := _first(r.layout.zones, "OUTSIDE")
            var tag := "workshop %s %s" % [mode, "authored" if dir > 0 else "reversed"]
            var clean := _drive(t, z, 0.0)
            var kiss := _drive(t, z, 0.5)
            var hit := _drive(t, z, SCORER.WALL_LOSS_SPEED + 0.1)
            check(clean.events.has("OUTSIDE  +20") and not clean.events.has("WALL KISS  +12") and bool(clean.result.get("complete", false)),
                "%s: unchanged judge claims and completes the zone (%.0f tech)" % [tag, clean.technical])
            check(kiss.events.has("WALL KISS  +12") and kiss.technical > clean.technical, "%s: legacy player WALL KISS +12 still awarded" % tag)
            if mode == "pro":
                check(bool(hit.faulted) and not bool(hit.result.get("complete", true)), "%s: wall hit faults the Pro zone" % tag)
            else:
                check(not bool(hit.faulted), "%s: Club has no zone fault" % tag)
            report.judge[tag] = {"zone": z.id, "clean": snappedf(clean.technical, 0.01), "kiss": snappedf(kiss.technical, 0.01),
                "hit_faulted": hit.faulted, "events_clean": clean.events}
            t.queue_free()
            await process_frame

# ------------------------------------------------------------------ 7. overlay is read-only

func _test_overlay_readonly() -> void:
    var r := INTEL.analyse(ZLAB.data_for("workshop"), "pro", -1, root)
    var t = r.track
    var gh: String = r.geometry.geometry_hash()
    var ph := _paint_hash(t)
    var lh := BRIDGE.layout_hash(t.event_layout)
    var ov = EOVERLAY.new()
    root.add_child(ov)
    ov.setup(r, {"car": "blue"})
    for p in EOVERLAY.PARTS:
        check(ov.parts.has(p), "overlay part %s exists (toggle)" % p)
        ov.set_part_visible(p, false)
        check(not ov.is_part_visible(p), "overlay part %s hides" % p)
    var phys := 0
    for n in ov.find_children("*", "", true, false):
        if n is CollisionObject3D or n is CollisionShape3D:
            phys += 1
    check(phys == 0, "overlay has no collision / physics nodes")
    check(A.from_track(t).geometry_hash() == gh and _paint_hash(t) == ph and BRIDGE.layout_hash(t.event_layout) == lh,
        "track geometry, event layout and paint unchanged by the overlay")
    ov.queue_free()
    t.queue_free()
    await process_frame

# ------------------------------------------------------------------ golden

## user:// entries with size + mtime (recursive one level), to prove the run writes nothing.
func _user_files() -> Array:
    var out: Array = []
    var d := DirAccess.open("user://")
    if d == null:
        return out
    for f in d.get_files():
        out.append("%s:%d" % [f, FileAccess.get_modified_time("user://" + f)])
    for sub in d.get_directories():
        out.append("dir:" + sub)
    out.sort()
    return out

func _golden() -> void:
    if OS.get_environment("NTI_WRITE_GOLDEN_B") == "1":
        var f := FileAccess.open(GOLDEN_B, FileAccess.WRITE)
        f.store_string(JSON.stringify(golden_b, "  ", true))
        f.close()
        print("golden written: ", GOLDEN_B)
        return
    var gold: Variant = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN_B)) if FileAccess.file_exists(GOLDEN_B) else null
    check(gold is Dictionary, "golden_phase_b.json present")
    if not gold is Dictionary:
        return
    for k in golden_b.event_sources_sha256:
        check(gold.event_sources_sha256.get(k, "") == golden_b.event_sources_sha256[k], "event source unchanged: %s" % k)
    for k in golden_b.cases:
        # Same canonical form on both sides: JSON round trip (ints -> floats) with sorted keys.
        var now := JSON.stringify(JSON.parse_string(JSON.stringify(golden_b.cases[k])), "", true)
        check(JSON.stringify(gold.cases.get(k, {}), "", true) == now, "golden B %s" % k)
    check((gold.cases as Dictionary).size() == (golden_b.cases as Dictionary).size(), "golden B case count %d" % golden_b.cases.size())
