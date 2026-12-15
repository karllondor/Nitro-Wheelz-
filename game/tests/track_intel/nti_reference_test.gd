extends SceneTree
## NITRO REFERENCE DRIFT PACK 1.0 / 1.1 (#164): reference pack test (R1 + R2, 1.1 circuit rebuild).
## 1.1: every static check runs on the 1.1 tracks (what the LAB drives) AND on the unchanged 1.0 tracks (old
## runs keep their identity / replay); geometry hashes against golden_reference_v11.json (no silent refresh);
## Phase B FAILs must be exactly the triaged list per set (no blanket bypass); an old 1.0 run stays readable.
##  STATIC  race copy diff · seven tracks compile + layout validator · official zone order · Phase B
##          validator on the official zones · ordered sampling across shared asphalt (Warsaw, Mondello)
##          · no phantom barrier on shared asphalt · ordered gates with a synthetic centre-line drive ·
##          score formula · run store (write-once, classification, ZIP export, hashes)
##  DRIVE   (--drives) the real LAB race scene, production physics, scripted LAB test inputs (labelled as
##          such, never Owner driving): recorder on, every track, representative cars; checks the saved
##          run: files, hashes, tick alignment inputs<->telemetry, inputs<->NWR replay, events, scores.
##   godot --headless --fixed-fps 120 --path game --script res://tests/track_intel/nti_reference_test.gd
##         -- [--drives all|quick|none] [--out /abs/dir]
## Writes only to the isolated user:// profile of the run (and --out when given).

const LAB_DRIVER_NOTE := "LAB scripted test driver (pure pursuit on the official reference line, grip only): not Owner driving, not training data"
const REF_TRACK = preload("res://scripts/track_intel/reference/nti_reference_track.gd")
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const RUNS = preload("res://scripts/track_intel/reference/nti_run_store.gd")
const SCORE = preload("res://scripts/track_intel/reference/nti_reference_score.gd")
const JUDGE = preload("res://scripts/track_intel/reference/nti_reference_judge.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const STORE = preload("res://scripts/replay/replay_store.gd")
const TAKE = preload("res://scripts/replay/replay_take.gd")
const GEOM_ADAPTERS = preload("res://scripts/track_intel/nti_adapters.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"

## The official order of every layout (issue #164 / master specification).
const OFFICIAL_ORDER := {
    "REF-01": ["IZ1", "OZ2", "OZ3", "OZ4", "OZ5", "OZ6", "OZ7", "OZ8"],
    "REF-02": ["TG1", "IZ2", "OZ3", "OZ4", "IZ5", "OZ6", "OZ7", "IZ8", "OZ9"],
    "REF-03": ["OZ1", "IZ2", "OZ3", "OZ4", "IZ5", "OZ6", "OZ7", "OZ8", "OZ9"],
    "REF-04": ["OZ1", "IZ2", "OZ3", "OZ4", "OZ5", "OZ6", "OZ7"],
    "REF-05": ["OZ1", "IZ2", "IZ3", "OZ4", "OZ5", "OZ6", "OZ7"],
    "REF-06": ["OZ1", "IZ2", "OZ3", "IZ4", "OZ5", "OZ6", "IZ7", "OZ8"],
    "REF-07": ["OZ1", "OZ2", "IZ3", "OZ4", "OZ5", "OZ6"],
}
## Representative cars per track for the scripted drives (KITSUNE / E30, LADA, KAIJU first, as asked).
const DRIVE_PLAN := [
    ["REF-03", "a86_kitsune"], ["REF-02", "red"], ["REF-04", "a86_kaiju"], ["REF-06", "e30"],
    ["REF-07", "a86_kitsune"], ["REF-01", "red"], ["REF-05", "a86_kaiju"],
]

## Phase B FAILs triaged per set (#164 1.1): the 1.1 rebuild clears all five 1.0 items; Warsaw IZ3 is a new
## official-placement item (zone kept where the map puts it: the smooth road there bends gently left).
## 1.3 (#164 Owner QA 2026-12-15): Warsaw's road is moved onto the official wall at IZ3 (v13 file), where the
## 1.1 road ran with half its width behind the wall; the accepted 1.1 files stay byte-identical (old runs).
## 1.4 (#164 owner feedback 2026-12-15): Warsaw and Mondello junction tips rounded (v14 files: junction_fillets);
## centreline, zones and validator inputs unchanged, so the same triage holds. 1.3 and 1.1 files kept (old runs).
const PHASE_B_KNOWN := {
    "1.0": {"REF-01": ["TURN_MISMATCH IZ1"], "REF-02": ["TURN_MISMATCH OZ6"], "REF-04": ["BEYOND_HARD OZ3", "TURN_MISMATCH OZ1"], "REF-06": ["TURN_MISMATCH OZ5"]},
    "1.1": {"REF-05": ["TURN_MISMATCH IZ3"]},
    "1.3": {},
    "1.4": {},
}
const GOLDEN := "res://tests/track_intel/golden_reference_v11.json"

var checks := 0
var failed := 0
var out_dir := ""
var report := {"static": {}, "drives": []}

func check(ok: bool, msg: String) -> void:
    checks += 1
    if ok:
        print("  ok " + msg)
    else:
        failed += 1
        print("CHECK FAILED: " + msg)

func _arg(n: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(n)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    out_dir = _arg("--out", "")
    if out_dir != "":
        DirAccess.make_dir_recursive_absolute(out_dir)
    var drives := _arg("--drives", "quick")
    print("NTI reference pack test · drives=%s" % drives)
    _race_copy()
    var tracks := _tracks("1.4")
    var tracks_v13 := _tracks("1.3")
    var tracks_v11 := _tracks("1.1")
    var tracks_v1 := _tracks("1.0")
    _ordered_sampling(tracks)
    _ordered_sampling(tracks_v1)
    _phantom_barrier(tracks_v1)
    _synthetic_gates(tracks)
    _synthetic_gates(tracks_v1)
    _old_run_identity()
    _score_formula()
    _run_store()
    await _hub()
    if drives != "none":
        var plan: Array = DRIVE_PLAN if drives == "all" else [DRIVE_PLAN[2], DRIVE_PLAN[6]]
        for p in plan:
            await _drive(str(p[0]), str(p[1]), 240.0)
        await _cars_smoke()
    for t in tracks.values():
        t.free()
    for t in tracks_v1.values():
        t.free()
    for t in tracks_v11.values():
        t.free()
    for t in tracks_v13.values():
        t.free()
    if out_dir != "":
        DirAccess.make_dir_recursive_absolute(out_dir)
        var f := FileAccess.open(out_dir.path_join("reference_test_report.json"), FileAccess.WRITE)
        f.store_string(JSON.stringify(report, " "))
        f.close()
    print("NTI reference checks: %d, failed %d" % [checks, failed])
    if failed == 0:
        print("PASS: nti_reference_test")
    else:
        print("FAIL: nti_reference_test")
    quit(0 if failed == 0 else 1)

# ------------------------------------------------------------------ static

func _body_of(path: String) -> PackedStringArray:
    var lines := FileAccess.get_file_as_string(path).split("\n")
    var s := lines.find("func _ready() -> void:")
    var out := PackedStringArray()
    if s < 0:
        return out
    out.append(lines[s])
    for i in range(s + 1, lines.size()):
        var l: String = lines[i]
        if l != "" and not l.begins_with(" ") and not l.begins_with("\t"):
            break
        out.append(l)
    while out.size() > 0 and out[out.size() - 1].strip_edges() == "":
        out.remove_at(out.size() - 1)
    return out

func _race_copy() -> void:
    var prod := _body_of("res://scripts/race/race.gd")
    var lab := _body_of("res://scripts/track_intel/reference/nti_ref_race.gd")
    var diff: Array = []
    for i in range(maxi(prod.size(), lab.size())):
        var a: String = prod[i] if i < prod.size() else "<none>"
        var b: String = lab[i] if i < lab.size() else "<none>"
        if a != b:
            diff.append([i, a, b])
    check(prod.size() > 100 and prod.size() == lab.size(), "LAB race _ready is a full copy of race.gd _ready (%d lines)" % lab.size())
    check(diff.size() == 1 and str(diff[0][1]).contains("else TRACK).new()") and str(diff[0][2]).contains("else REF_TRACK).new()"),
        "exactly one line differs: the track class (%s)" % str(diff))
    report["static"]["race_copy_diff"] = diff

func _tracks(version: String) -> Dictionary:
    var out := {}
    var rows := {}
    var golden: Dictionary = {}
    var gv: Variant = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN)) if FileAccess.file_exists(GOLDEN) else null
    if gv is Dictionary:
        golden = gv.get(version, {})
    var tag := "[%s]" % version
    for t in HUB.TRACKS:
        # 1.4 = what the hub drives; 1.3 / 1.1 = the accepted files of those releases (kept for old runs);
        # 1.0 = the 1.0 files
        var path: String = t["path"] if version == "1.4" else (str(t.get("v13", t.get("v11", t["path"]))) if version == "1.3" \
            else (str(t.get("v11", t["path"])) if version == "1.1" else t["v1"]))
        if version == "1.1" and not path.contains("/v11/"):
            path = t["path"]
        var tr = REF_TRACK.new()
        tr.track_data_path = path
        tr.with_props = false
        tr.with_environment = false
        tr.build()
        out[t["ref"]] = tr
        check(tr.track_valid and tr.layout != null, "%s %s %s compiles (DNA %s, %.0f m)" % [tag, t["ref"], t["name"], tr.dna_report.get("dna", "?"), tr.length_metres])
        if not tr.track_valid:
            continue
        var checks_: Array[Dictionary] = tr.layout.validate()
        for c in checks_:
            check(bool(c["pass"]), "%s %s layout: %s (%s)" % [tag, t["ref"], c["check"], c["detail"]])
        var ids: Array = []
        for z in tr.layout.zones:
            ids.append(z["id"])
        check(ids == OFFICIAL_ORDER[t["ref"]], "%s %s official order %s" % [tag, t["ref"], " > ".join(PackedStringArray(ids))])
        var strictly := true
        for i in range(1, tr.layout.zones.size()):
            if float(tr.layout.zones[i]["s"]) <= float(tr.layout.zones[i - 1]["s"]):
                strictly = false
        check(strictly, "%s %s zones strictly increasing along the route" % [tag, t["ref"]])
        check(tr.layout.scoring_s > tr.layout.start_s and tr.layout.finish_s > tr.layout.scoring_s, "%s %s start < scoring start < finish" % [tag, t["ref"]])
        check(absf(tr.layout.finish_s - tr.layout.finish_map_s) < 1.0, "%s %s in-game finish line (judge + race) on the official finish mark (%.2f m)" % [tag, t["ref"], tr.layout.finish_s - tr.layout.finish_map_s])
        var anchors_ok := true
        for z in tr.layout.zones:
            if str(z["anchor_point"]) in ["", "centre", "center"]:
                anchors_ok = false
        check(anchors_ok, "%s %s every zone is judged on a body / wheel point, never the car centre" % [tag, t["ref"]])
        if version != "1.0":
            var wmin := INF
            var wmax := -INF
            for h in tr.halfwidths:
                wmin = minf(wmin, h)
                wmax = maxf(wmax, h)
            check(tr.road_style == "circuit" and tr.event_mode == "" and absf(wmin - 12.0) < 0.01 and absf(wmax - 12.0) < 0.01,
                "%s %s Nitro circuit: constant 24 m (width %.2f..%.2f m), kerbs, production event judging off" % [tag, t["ref"], wmin * 2.0, wmax * 2.0])
            check(tr.ref_version == "1.1" and tr.physical_union == (t["ref"] in ["REF-04", "REF-05"]),
                "%s %s shared asphalt as one physical union only where the route shares asphalt (%s)" % [tag, t["ref"], tr.physical_union])
            var raw11: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
            var nr: Dictionary = raw11.get("nti_reference", {}) if raw11 is Dictionary else {}
            check(str(nr.get("v1_track", "")) == t["v1"] and FileAccess.get_sha256(t["v1"]) == str(nr.get("v1_track_sha256", "")) \
                and FileAccess.get_sha256(t["v1"].get_basename() + ".layout.json") == str(nr.get("v1_layout_sha256", "")),
                "%s %s the 1.0 track and layout it was rebuilt from are unchanged (sha256 match)" % [tag, t["ref"]])
            if path.contains("/v14/"):
                var src: String = str(t.get("v13", t.get("v11", "")))
                var key: String = "v13" if src.contains("/v13/") else "v11"
                check(str(nr.get("revision", "")) == "1.4" and str(nr.get(key + "_track", "")) == src and FileAccess.get_sha256(src) == str(nr.get(key + "_track_sha256", "")) \
                    and FileAccess.get_sha256(src.get_basename() + ".layout.json") == str(nr.get(key + "_layout_sha256", "")) \
                    and (nr.get("junction_fillets", []) as Array).size() >= 1 and tr.u_fillets.size() == (nr.get("junction_fillets", []) as Array).size(),
                    "%s %s 1.4 file: %d rounded junction noses; the %s track and layout it was made from are unchanged beside it (sha256 match)" % [tag, t["ref"], tr.u_fillets.size(), key])
            if path.contains("/v13/"):
                var v11: String = str(t.get("v11", ""))
                check(str(nr.get("revision", "")) == "1.3" and str(nr.get("v11_track", "")) == v11 and FileAccess.get_sha256(v11) == str(nr.get("v11_track_sha256", "")) \
                    and FileAccess.get_sha256(v11.get_basename() + ".layout.json") == str(nr.get("v11_layout_sha256", "")),
                    "%s %s 1.3 file; the accepted 1.1 track and layout are unchanged beside it (sha256 match)" % [tag, t["ref"]])
        else:
            check(tr.road_style == "road" and tr.event_mode == "", "%s %s 1.0 track unchanged: road style, production event judging off" % [tag, t["ref"]])
        var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".layout.json"))
        check(raw is Dictionary and str(raw["scale"]["status"]).begins_with("APPROXIMATE"), "%s %s scale marked APPROXIMATE (%s)" % [tag, t["ref"], raw["scale"]["uncertainty"]])
        var g = GEOM_ADAPTERS.from_track(tr)
        var pb: Dictionary = tr.layout.validate_phase_b(g)
        var codes: Array = []
        for it in pb["issues"]:
            if it["severity"] == "FAIL":
                codes.append(str(it["code"]) + " " + str(it["zone_id"]))
        codes.sort()
        var known: Array = (PHASE_B_KNOWN[version] as Dictionary).get(t["ref"], [])
        check(codes == known, "%s %s Phase B validator: FAILs exactly the triaged list %s (got %s)" % [tag, t["ref"], str(known), str(codes)])
        var gh: String = g.geometry_hash()
        var want: String = str(golden.get(t["ref"], ""))
        check(want != "" and gh == want, "%s %s geometry hash matches the golden (%s…%s)" % [tag, t["ref"], gh.substr(0, 12), "" if gh == want else " golden " + want.substr(0, 12)])
        rows[t["ref"]] = {"name": t["name"], "path": path, "length_m": snappedf(tr.length_metres, 0.1), "dna": tr.dna_report, "layout_checks": checks_,
            "phase_b": {"structural": pb["structural"], "counts": pb["counts"], "fails": codes, "geometry_hash": gh},
            "walls_built": tr.walls_built, "walls_skipped": tr.walls_skipped, "zones": tr.layout.zones.size(),
            "union": tr.union_stats if tr.physical_union else {}}
    report["static"]["tracks_" + version] = rows
    return out

## A 1.0 run recorded before the update stays listed, verifiable and exportable, and still names the 1.0
## track whose file is unchanged (run identity is never rewritten).
func _old_run_identity() -> void:
    var v1: String = HUB.TRACKS[6]["v1"]
    var id := RUNS.new_run_id("ref05_warsaw", "a86_kaiju")
    var files := {"track.json": FileAccess.get_file_as_bytes(v1), "reference_layout.json": FileAccess.get_file_as_bytes(v1.get_basename() + ".layout.json"),
        "inputs.csv.gz": "tick\n1\n".to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP),
        "telemetry.csv.gz": "tick\n1\n".to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP),
        "events.json": "{}".to_utf8_buffer(), "report.json": "{}".to_utf8_buffer()}
    var manifest := {"schema": "nitro-ref-lab-run/1", "completion": {"status": "FINISHED"},
        "track": {"ref_id": "REF-05", "path": v1, "sha256": FileAccess.get_sha256(v1), "layout_sha256": FileAccess.get_sha256(v1.get_basename() + ".layout.json")}}
    var w := RUNS.write_run(id, manifest, files)
    check(bool(w.get("ok", false)), "1.0-style run written (%s)" % id)
    var listed := false
    for r in RUNS.list_runs():
        if r["run_id"] == id:
            listed = true
    var m: Dictionary = RUNS.manifest(id)
    check(listed and RUNS.verify_run(id)["ok"], "old run listed and its files match their hashes after the 1.1 update")
    check(str(m["track"]["path"]) == v1 and str(m["track"]["sha256"]) == FileAccess.get_sha256(v1), "old run still names the unchanged 1.0 track (identity not rewritten)")
    var z := RUNS.export_zip([id])
    check(bool(z.get("ok", false)), "old run exports as ZIP (%d bytes)" % int(z.get("bytes", 0)))
    RUNS.delete_run(id)

## A follower that walks the centre line start -> finish: ordered sampling must never jump to the other
## strand of a shared-asphalt crossing; the production global query does (that is the point).
class Follower:
    var position := Vector2.ZERO

func _ordered_sampling(tracks: Dictionary) -> void:
    for ref in ["REF-05", "REF-04", "REF-03"]:
        var tr = tracks.get(ref)
        if tr == null or not tr.track_valid:
            continue
        var f := Follower.new()
        tr.follow = f
        tr.reset_sequence()
        var back := 0
        var off := 0
        var global_jumps := 0
        var last := -1
        for i in range(tr.start_index, tr.finish_index + 1):
            # a car is rarely on the centre line: alternate +-55 % of the half width
            var c: Vector2 = tr.centerline[i]
            var tg: Vector2 = (tr.centerline[mini(i + 1, tr.centerline.size() - 1)] - tr.centerline[maxi(i - 1, 0)]).normalized()
            f.position = c + Vector2(-tg.y, tg.x) * float(tr.halfwidths[i]) * (0.55 if i % 2 == 0 else -0.55)
            var info: Dictionary = tr.sample_info(f.position)
            var gi: int = int(tr.sample_info_global(f.position)["index"])
            if absi(gi - i) > 20:
                global_jumps += 1
            if int(info["index"]) < last - 1:
                back += 1
            if absi(int(info["index"]) - i) > 2:
                off += 1
            last = int(info["index"])
        tr.follow = null
        check(back == 0 and off == 0, "%s ordered sampling follows the route start -> finish (backward %d, off %d)" % [ref, back, off])
        if ref != "REF-03":
            check(global_jumps > 0, "%s shared asphalt exists: the global nearest query jumps strands at %d samples (ordered does not)" % [ref, global_jumps])
        report["static"]["ordered_" + ref] = {"global_jumps": global_jumps, "backward": back, "off": off}

func _phantom_barrier(tracks: Dictionary) -> void:
    for ref in ["REF-05", "REF-04"]:
        var tr = tracks.get(ref)
        if tr == null:
            continue
        check(int(tr.walls_skipped) > 0, "%s walls inside shared asphalt are not built (%d skipped of %d)" % [ref, tr.walls_skipped, int(tr.walls_built) + int(tr.walls_skipped)])
        var f := Follower.new()
        tr.follow = f
        tr.reset_sequence()
        var hits := 0
        var n := 0
        for i in range(tr.start_index, tr.finish_index + 1, 2):
            f.position = tr.centerline[i]
            var tan: Vector2 = (tr.centerline[mini(i + 1, tr.centerline.size() - 1)] - tr.centerline[i]).normalized()
            var r: Dictionary = tr.resolve_wall(f.position, tan * 15.0)
            n += 1
            if bool(r.get("hit", false)):
                hits += 1
        tr.follow = null
        check(hits == 0, "%s no phantom barrier: driving the centre line start -> finish never hits a wall (%d samples)" % [ref, n])

## Synthetic car on the centre line (heading along the route): gates fire once and in order, zones are
## visited only in the official order (Warsaw OZ1 / OZ7 share an area).
func _synthetic_gates(tracks: Dictionary) -> void:
    for ref in tracks:
        var tr = tracks[ref]
        if not tr.track_valid:
            continue
        var f := Follower.new()
        tr.follow = f
        tr.reset_sequence()
        var j = JUDGE.new()
        j.setup(tr.layout, tr, CARS.info("e30"), 1.15)
        var t := 0.0
        for i in range(tr.start_index, tr.centerline.size() - 1):
            var p: Vector2 = tr.centerline[i]
            var d: Vector2 = tr.centerline[i + 1] - p
            f.position = p
            t += 0.05
            j.step({"t": t, "pos": p, "heading": atan2(d.x, -d.y), "speed": 12.0, "angle": 30.0, "gas": 0.8, "brake": 0.0,
                "hand": 0.0, "steer": 0.0, "contact": false, "impact": 0.0, "clearance": 5.0})
        tr.follow = null
        var gate_s := 0
        var gate_f := 0
        var order: Array = []
        for e in j.events:
            if e["event"] == "GATE_SCORING_START":
                gate_s += 1
            elif e["event"] == "GATE_FINISH":
                gate_f += 1
            elif e["event"] == "ZONE_RESULT":
                order.append(e["zone"])
        check(gate_s == 1 and gate_f == 1 and j.finished, "%s synthetic drive: scoring start and finish fire exactly once" % ref)
        check(order == OFFICIAL_ORDER[ref], "%s zone results in official order (%s)" % [ref, " > ".join(PackedStringArray(order))])
        var rep: Dictionary = j.report()
        check(rep["status"] == "COMPLETE" and float(rep["total"]) >= 0.0 and float(rep["total"]) <= 100.0, "%s reference score computed on a centre-line pass: %.1f (%s)" % [ref, float(rep["total"]), rep["status"]])

func _score_formula() -> void:
    var tr = REF_TRACK.new()
    tr.track_data_path = HUB.TRACKS[0]["path"]
    tr.with_props = false
    tr.with_environment = false
    tr.build()
    var j = JUDGE.new()
    j.setup(tr.layout, tr, CARS.info("red"), 1.15)
    var r: Dictionary = SCORE.compute(j)
    check(r["status"] == "NOT_STARTED" and float(r["total"]) == 0.0, "score is 0 / NOT_STARTED before the scoring line")
    check(int(r["line"]["max"]) == 60 and int(r["angle"]["max"]) == 20 and int(r["style"]["max"]) == 20, "split LINE 60 / ANGLE 20 / STYLE 20")
    check(int(r["style"]["initiation"]["max"]) == 5 and int(r["style"]["fluidity"]["max"]) == 10 and int(r["style"]["commitment"]["max"]) == 5, "STYLE = initiation 5 + fluidity 10 + commitment 5")
    var wsum := 0.0
    for z in r["line"]["zones"]:
        wsum += float(z["weight"])
    check(absf(wsum - 60.0) < 0.05, "zone weights sum to 60 (%.3f)" % wsum)
    check(str(r["version"]).ends_with("experimental") and r.has("not_modelled") and str(r["disclaimer"]).contains("not certification"), "versioned, experimental, unknowns listed, not certification")
    # the production scorer is untouched by the LAB: the LAB never imports it for writing
    var src := FileAccess.get_file_as_string("res://scripts/track_intel/reference/nti_reference_score.gd")
    check(not src.contains("preload(\"res://scripts/race/drift_scorer.gd\")") and not src.contains("lap_score =") and not src.contains("scorer.total ="), "reference score is independent of the production scorer (no import, no write)")
    tr.free()

func _run_store() -> void:
    var id := RUNS.new_run_id("ref05_warsaw", "a86_kaiju")
    var files := {"track.json": "{}".to_utf8_buffer(), "reference_layout.json": "{}".to_utf8_buffer(),
        "inputs.csv.gz": "tick\n1\n".to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP),
        "telemetry.csv.gz": "tick\n1\n".to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP),
        "events.json": "{}".to_utf8_buffer(), "report.json": "{}".to_utf8_buffer()}
    var w := RUNS.write_run(id, {"schema": "test", "completion": {"status": "TEST"}, "track": {"ref_id": "REF-05"}}, files)
    check(bool(w.get("ok", false)), "run store writes a run (%s)" % id)
    var again := RUNS.write_run(id, {"schema": "test"}, files)
    check(not bool(again.get("ok", true)) and str(again.get("error", "")).contains("nothing was overwritten"), "an existing run is never overwritten")
    check(RUNS.new_run_id("ref05_warsaw", "a86_kaiju") != id, "new run ids never reuse an existing folder")
    check(RUNS.verify_run(id)["ok"], "manifest hashes verify")
    check(RUNS.set_owner(id, "DIFFICULT", "test note") and RUNS.owner(id)["classification"] == "DIFFICULT", "owner classification + note stored apart from the manifest")
    check(not RUNS.set_owner(id, "BEST", ""), "only GOOD / RETRY / DIFFICULT / UNCLASSIFIED")
    var z := RUNS.export_zip([id])
    check(bool(z.get("ok", false)), "EXPORT RUN builds a ZIP (%d bytes)" % int(z.get("bytes", 0)))
    var zr := ZIPReader.new()
    var opened := zr.open(z.get("path", ""))
    var names := zr.get_files() if opened == OK else PackedStringArray()
    check(opened == OK and names.has(id + "/manifest.json") and names.has(id + "/owner.json") and names.has("index.csv") and names.has("EXPORT.json"), "ZIP holds the run folder, index.csv and EXPORT.json")
    if opened == OK:
        var gz := zr.read_file(id + "/inputs.csv.gz")
        check(gz.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8().begins_with("tick"), "gzip CSV readable from the ZIP")
        zr.close()
    check(RUNS.delete_run(id) and not DirAccess.dir_exists_absolute(RUNS.run_path(id)), "delete removes the run folder")

func _hub() -> void:
    var hub: Node = load("res://scenes/labs/nti_ref_lab_hub.tscn").instantiate()
    root.add_child(hub)
    await process_frame
    check(hub.page == "menu" and hub.content.get_node_or_null("PackButton") != null and hub.content.get_node_or_null("RunsButton") != null, "hub menu: REFERENCE PACK, RUNS & EXPORT")
    hub.show_pack()
    await process_frame
    var tr_row: Node = hub.content.get_node_or_null("TrackRow")
    var car_row: Node = hub.content.get_node_or_null("CarRow")
    check(tr_row != null and tr_row.get_child_count() == 7, "hub offers all seven tracks")
    var all11 := true
    for t in HUB.TRACKS:
        var pth := str(t["path"])
        if not (pth.begins_with("res://tracks/reference/v11/") or (pth.begins_with("res://tracks/reference/v14/") and t.has("v11"))):
            all11 = false
    check(all11, "hub DRIVE uses the 1.1 circuits (Warsaw and Mondello: their 1.4 files, the 1.1 / 1.3 files kept); the 1.0 tracks stay only for old runs")
    check(not bool(hub.cfg["debug"]), "DEBUG is off when the LAB starts")
    check(car_row != null and car_row.get_child_count() == CARS.ORDER.size(), "hub offers every existing car (%d)" % CARS.ORDER.size())
    hub.show_validator(6)
    await process_frame
    check(hub.page == "validator", "validator page opens")
    hub.show_runs()
    await process_frame
    check(hub.page == "runs", "runs page opens")
    check(hub.back() == "menu", "BACK on a page returns to the menu")
    hub.queue_free()
    await process_frame

# ------------------------------------------------------------------ scripted LAB test drives

func _set_steer(v: float) -> void:
    if v >= 0.0:
        Input.action_release("steer_left")
        if v > 0.001:
            Input.action_press("steer_right", clampf(v, 0.0, 1.0))
        else:
            Input.action_release("steer_right")
    else:
        Input.action_release("steer_right")
        Input.action_press("steer_left", clampf(-v, 0.0, 1.0))

func _release_all() -> void:
    for a in ["steer_left", "steer_right", "throttle", "brake", "handbrake"]:
        Input.action_release(a)

## Pure pursuit on the route centre line with a speed cap from the curvature ahead: a LAB test driver,
## not a drift AI and not training. Inputs go through Input actions exactly like a controller.
func _autopilot(race) -> void:
    var tr = race.track
    var m = race.model
    var info: Dictionary = tr.sample_info(m.position)
    var i: int = int(info["index"])
    var arc: PackedFloat32Array = tr.arc_lengths
    var v: float = m.speed_mps()
    var look := 5.0 + 0.5 * v
    var j := i
    while j < tr.centerline.size() - 1 and arc[j] - arc[i] < look:
        j += 1
    var target: Vector2 = tr.centerline[j]
    var fwd: Vector2 = Vector2(sin(m.heading), -cos(m.heading))
    var to: Vector2 = (target - m.position).normalized()
    var err: float = atan2(fwd.x * to.y - fwd.y * to.x, fwd.dot(to))
    _set_steer(clampf(err * 2.2, -1.0, 1.0))
    # speed from the sharpest turn in the next 30 m
    var k := i
    var turn := 0.0
    while k < tr.centerline.size() - 2 and arc[k] - arc[i] < 30.0:
        var a: Vector2 = (tr.centerline[k + 1] - tr.centerline[k]).normalized()
        var b: Vector2 = (tr.centerline[k + 2] - tr.centerline[k + 1]).normalized()
        turn += absf(atan2(a.x * b.y - a.y * b.x, a.dot(b)))
        k += 1
    var v_cap := clampf(16.0 - turn * 6.0, 7.0, 16.0)
    if v < v_cap:
        Input.action_press("throttle", 0.55)
        Input.action_release("brake")
    elif v > v_cap + 2.0:
        Input.action_release("throttle")
        Input.action_press("brake", 0.5)
    else:
        Input.action_release("throttle")
        Input.action_release("brake")

func _path_of(ref: String) -> String:
    for t in HUB.TRACKS:
        if t["ref"] == ref:
            return t["path"]
    return ""

func _drive(ref: String, car: String, max_s: float) -> void:
    ProjectSettings.set_setting("nitro/selected_track", _path_of(ref))
    ProjectSettings.set_setting("nitro/car_variant", car)
    ProjectSettings.set_setting("nitro/ref_lab/recorder", true)
    ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
    var before := RUNS.list_runs().size()
    change_scene_to_file(RACE_SCENE)
    await scene_changed
    var race = current_scene
    var t0 := Time.get_ticks_msec()
    while not race.venue_ready and Time.get_ticks_msec() - t0 < 60000:
        await process_frame
    var session = race.get_node("NTI reference session")
    while not session.built:
        await process_frame
    var rec = session.recorder
    var sim0: int = Engine.get_physics_frames()
    var finished := false
    while Engine.get_physics_frames() - sim0 < int(max_s * 120.0):
        await physics_frame
        _autopilot(race)
        if race.finished:
            finished = true
            break
    _release_all()
    await process_frame
    await process_frame
    if not finished:
        # leave the race like the MENU button: the recorder closes the run as ABORT
        change_scene_to_file("res://scenes/labs/nti_ref_lab_hub.tscn")
        await scene_changed
        await process_frame
    var runs := RUNS.list_runs()
    var row := {"ref": ref, "car": car, "finished": finished, "sim_s": snappedf(float(Engine.get_physics_frames() - sim0) / 120.0, 0.01),
        "classic": int(race.lap_score) if is_instance_valid(race) else -1}
    check(runs.size() == before + 1, "%s %s: one run saved (%s)" % [ref, car, "FINISHED" if finished else "ABORT"])
    if runs.size() == before + 1:
        var id: String = runs[0]["run_id"]
        row["run_id"] = id
        check(RUNS.set_owner(id, "UNCLASSIFIED", LAB_DRIVER_NOTE), "%s scripted run labelled in owner.json (not Owner driving)" % ref)
        var m: Dictionary = RUNS.manifest(id)
        row["end"] = m["completion"]["status"]
        row["reference"] = m["scores"]["reference_score"]
        row["reference_status"] = m["completion"]["reference_status"]
        check(RUNS.verify_run(id)["ok"], "%s run files match their manifest hashes" % ref)
        check(m["track"]["ref_id"] == ref and m["car"]["variant"] == car and m["track"]["sha256"].length() == 64 and m["track"]["layout_sha256"].length() == 64,
            "%s manifest names track, layout and car with hashes" % ref)
        check(str(m["physics_config_sha256"]).length() == 64 and m["build"].has("commit") and m.has("initial_state"), "%s manifest: physics config hash, build, initial state" % ref)
        var dir := RUNS.run_path(id)
        var inp := _csv(dir.path_join("inputs.csv.gz"))
        var tel := _csv(dir.path_join("telemetry.csv.gz"))
        row["rows"] = [inp.size(), tel.size()]
        check(inp.size() > 600 and inp.size() == tel.size(), "%s inputs and telemetry rows: %d / %d" % [ref, inp.size(), tel.size()])
        var aligned := inp.size() == tel.size()
        var steps_ok := true
        for r in range(mini(inp.size(), tel.size())):
            if inp[r][0] != tel[r][0] or inp[r][1] != tel[r][1]:
                aligned = false
                break
            if r > 0 and int(inp[r][1]) != int(inp[r - 1][1]) + 1:
                steps_ok = false
        check(aligned and steps_ok, "%s tick alignment: inputs.tick == telemetry.tick, run_tick contiguous" % ref)
        var dts := true
        for r in inp:
            if absf(float(r[2]) - 1.0 / 120.0) > 1.0e-6:
                dts = false
                break
        check(dts, "%s every input row is one 120 Hz tick (dt 1/120 s)" % ref)
        var nwr := FileAccess.get_file_as_bytes(dir.path_join("run.nwr"))
        check(nwr.size() > 1000 and nwr.slice(0, 4).get_string_from_ascii() == "NWRP", "%s genuine NWR replay saved (%d bytes)" % [ref, nwr.size()])
        var cmp := _inputs_vs_nwr(nwr, inp)
        row["nwr_match"] = cmp
        check(float(cmp.get("rate", 0.0)) >= 0.99, "%s inputs match the NWR replay frames (gas/brake/handbrake): %s" % [ref, JSON.stringify(cmp)])
        var ev: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("events.json")))
        var kinds := {}
        for e in (ev["events"] if ev is Dictionary else []):
            kinds[e["event"]] = int(kinds.get(e["event"], 0)) + 1
        row["events"] = kinds
        if finished:
            check(int(kinds.get("GATE_SCORING_START", 0)) == 1 and int(kinds.get("GATE_FINISH", 0)) == 1, "%s scoring start and finish gates once each in a real drive" % ref)
            var order: Array = []
            for e in ev["events"]:
                if e["event"] == "ZONE_RESULT":
                    order.append(e["zone"])
            check(order == OFFICIAL_ORDER[ref], "%s real drive: zone results in official order" % ref)
        var rep: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("report.json")))
        check(rep is Dictionary and rep.has("nitro_classic") and rep.has("reference_score"), "%s report has NITRO CLASSIC and the reference score side by side" % ref)
        if out_dir != "" and finished and not report.has("sample_run"):
            var z := RUNS.export_zip([id], "sample_export_%s.zip" % ref.to_lower())
            if bool(z.get("ok", false)):
                DirAccess.copy_absolute(z["path"], out_dir.path_join(z["name"]))
                report["sample_run"] = {"zip": z["name"], "bytes": z["bytes"], "sha256": z["sha256"], "run_id": id}
    report["drives"].append(row)
    print("DRIVE %s" % JSON.stringify(row))
    if is_instance_valid(current_scene) and current_scene.scene_file_path == RACE_SCENE:
        change_scene_to_file("res://scenes/labs/nti_ref_lab_hub.tscn")
        await scene_changed
        await process_frame

func _csv(path: String) -> Array:
    var raw := FileAccess.get_file_as_bytes(path)
    var text := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
    var rows: Array = []
    var lines := text.split("\n", false)
    for i in range(1, lines.size()):
        rows.append(lines[i].split(","))
    return rows

## Every NWR frame (30 Hz, stamped with the run clock after the tick) must carry the same gas / brake /
## handbrake as the input row of that tick (run clock before the tick + dt).
func _inputs_vs_nwr(nwr: PackedByteArray, inp: Array) -> Dictionary:
    var tmp := STORE.DIR.path_join("take-990001.nwr")
    DirAccess.make_dir_recursive_absolute(STORE.DIR)
    var fa := FileAccess.open(tmp, FileAccess.WRITE)
    fa.store_buffer(nwr)
    fa.close()
    var take = STORE.read("take-990001.nwr")
    DirAccess.remove_absolute(tmp)
    if take == null:
        return {"rate": 0.0, "error": STORE.last_error}
    var by_t := {}
    for r in inp:
        if int(r[4]) == 1:
            by_t[snappedf(float(r[3]) + float(r[2]), 0.0001)] = r
    var n := 0
    var ok := 0
    var missing := 0
    for f in take.count():
        var t: float = take.frames[f * TAKE.WIDTH + TAKE.T]
        var key := snappedf(t, 0.0001)
        if not by_t.has(key):
            missing += 1
            continue
        n += 1
        var r: PackedStringArray = by_t[key]
        if absf(float(r[6]) - take.frames[f * TAKE.WIDTH + TAKE.GAS]) < 1.0e-4 and absf(float(r[7]) - take.frames[f * TAKE.WIDTH + TAKE.BRAKE]) < 1.0e-4 \
                and absf(float(r[8]) - take.frames[f * TAKE.WIDTH + TAKE.HANDBRAKE]) < 1.0e-4:
            ok += 1
    return {"frames": take.count(), "compared": n, "matched": ok, "unmatched_time": missing, "rate": float(ok) / maxf(1.0, float(n)) if n > take.count() * 0.9 else 0.0}

## Every existing car loads, drives and records on one reference track (short runs, ABORT).
func _cars_smoke() -> void:
    for car in CARS.ORDER:
        ProjectSettings.set_setting("nitro/selected_track", _path_of("REF-05"))
        ProjectSettings.set_setting("nitro/car_variant", car)
        var before := RUNS.list_runs().size()
        change_scene_to_file(RACE_SCENE)
        await scene_changed
        var race = current_scene
        var t0 := Time.get_ticks_msec()
        while not race.venue_ready and Time.get_ticks_msec() - t0 < 60000:
            await process_frame
        var session = race.get_node("NTI reference session")
        while not session.built:
            await process_frame
        var sim0: int = Engine.get_physics_frames()
        while Engine.get_physics_frames() - sim0 < 600:
            await physics_frame
            _autopilot(race)
        _release_all()
        var moved: float = race.model.position.distance_to(race.track.start_position())
        change_scene_to_file("res://scenes/labs/nti_ref_lab_hub.tscn")
        await scene_changed
        await process_frame
        var runs := RUNS.list_runs()
        var ok: bool = runs.size() == before + 1 and runs[0]["car"] == car and runs[0]["status"] == "ABORT"
        check(ok and moved > 5.0, "car %s drives REF-05 and the recorder keeps the partial run as ABORT (moved %.1f m)" % [car, moved])
