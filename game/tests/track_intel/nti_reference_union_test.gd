extends SceneTree
## NITRO REFERENCE DRIFT PACK 1.1 (#164): physical-union collision test of the rebuilt reference tracks.
##  EDGE      every wall footprint of the union lies outside the driving area (sd >= 0.08 m); the wall
##            band of the boundary is covered by a visible wall (uncovered band = invisible collision)
##  SWEEP     off-centre body poses (lateral -20..+20 m, i.e. onto the other pass beyond the own edge, headings 0/+-30/+-60/90 deg) at the owner's named
##            spots and every shared-asphalt station, for EACH visit of the spot: clear poses never hit,
##            poses through the boundary always hit; resolve_body agrees with the wall collision mesh
##  CONTROL   negative: the production walls of each visit kept across the shared asphalt (the 1.0
##            failure mode) report phantom hits at the same clear poses; positive:
##            a body pushed past the boundary is stopped by resolve_body and by the mesh
##  NOSES     (1.4) every sharp junction tip of Warsaw / Mondello is a rounded nose: radius from the
##            v14 spec, arc tangent to both edges; union_sdn, asphalt mesh, verge, kerb and wall mesh
##            (= wall collision) follow the arc; 14 m/s bodies driven at the nose never touch an
##            invisible wall. The 1.3 / 1.1 files (old runs) are still audited unchanged.
##  OTHERS    the five single-road tracks: no part of the route overlaps another (walls never overlap)
##  DRIVE     (--drives) the real LAB race scene, production physics, scripted LAB inputs following the
##            route at lateral offsets -6 / 0 / +6 m through the crossings: zero wall contacts, no
##            teleport; and a drive aimed beyond the edge that must register real contacts
##   godot --headless --fixed-fps 120 --path game --script res://tests/track_intel/nti_reference_union_test.gd
##         -- [--drives all|quick|none] [--out /abs/dir]
## Not a driver model and not training: the scripted inputs are a LAB test driver (grip only).

const REF_TRACK = preload("res://scripts/track_intel/reference/nti_reference_track.gd")
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const UNION := {
    "REF-05": {"name": "WARSAW 1.4", "path": "res://tracks/reference/v14/ref05_warsaw_v14.json",
        "spots": ["START", "SCORING START", "FINISH", "OZ1", "OZ7", "IZ2", "IZ3", "OZ6"], "fillets": 2},
    "REF-05/1.3": {"name": "WARSAW 1.3 (kept for old runs)", "path": "res://tracks/reference/v13/ref05_warsaw_v13.json",
        "spots": ["START", "SCORING START", "FINISH", "OZ1", "OZ7", "IZ2", "IZ3", "OZ6"]},
    "REF-05/1.1": {"name": "WARSAW 1.1 (kept for old runs)", "path": "res://tracks/reference/v11/ref05_warsaw_v11.json",
        "spots": ["START", "SCORING START", "FINISH", "OZ1", "OZ7", "IZ2", "OZ6"]},
    "REF-04": {"name": "MONDELLO 1.4", "path": "res://tracks/reference/v14/ref04_mondello_v14.json",
        "spots": ["FINISH", "OZ3"], "fillets": 1},
    "REF-04/1.1": {"name": "MONDELLO 1.1 (kept for old runs)", "path": "res://tracks/reference/v11/ref04_mondello_v11.json",
        "spots": ["FINISH", "OZ3"]},
}
const SINGLE := ["ref01_ferropolis", "ref02_jarama", "ref03_vallelunga", "ref06_ahvenisto", "ref07_bikernieki"]
const HEADINGS := [0.0, 30.0, -30.0, 60.0, -60.0, 90.0]
const CLEAR_MARGIN := 0.10      # every probe this far inside the barrier face: must not hit
const HIT_MARGIN := 0.20        # some probe this far through the barrier face: must hit

var checks := 0
var failed := 0
var report := {}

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
    var drives := _arg("--drives", "quick")
    var out_dir := _arg("--out", "")
    print("NTI reference 1.1 union test · drives=%s" % drives)
    for ref in UNION:
        await _union_static(ref)
    _single_tracks()
    for ref in ["REF-05", "REF-04"]:
        await _ref15(ref)
    if drives != "none":
        for ref in (["REF-05", "REF-04"] if drives == "all" else ["REF-05"]):
            for d in [-6.0, 0.0, 6.0]:
                await _drive(ref, d, false)
        await _drive("REF-04" if drives == "all" else "REF-05", 0.0, true)
    if out_dir != "":
        DirAccess.make_dir_recursive_absolute(out_dir)
        var f := FileAccess.open(out_dir.path_join("union_test_report.json"), FileAccess.WRITE)
        f.store_string(JSON.stringify(report, " "))
        f.close()
    print("NTI union checks: %d, failed %d" % [checks, failed])
    print("PASS: nti_reference_union_test" if failed == 0 else "FAIL: nti_reference_union_test")
    quit(0 if failed == 0 else 1)

# ------------------------------------------------------------------ helpers

func _build(path: String) -> Node3D:
    var tr = REF_TRACK.new()
    tr.track_data_path = path
    tr.with_props = false
    tr.with_environment = false
    tr.build()
    return tr

func _index_at(tr, s: float) -> int:
    var arc: PackedFloat32Array = tr.arc_lengths
    var lo := 0
    var hi := arc.size() - 1
    while hi - lo > 1:
        var mid := (lo + hi) / 2
        if arc[mid] <= s:
            lo = mid
        else:
            hi = mid
    return lo

func _tangent(tr, i: int) -> Vector2:
    var n: int = tr.centerline.size()
    return (tr.centerline[mini(i + 1, n - 1)] - tr.centerline[maxi(i - 1, 0)]).normalized()

## Every visit of the world point p: local minima of the centre-line distance within the road, >= 40 m
## of route apart.
func _visits(tr, p: Vector2) -> Array[int]:
    var out: Array[int] = []
    var n: int = tr.centerline.size()
    var best_i := -1
    var best_d := INF
    for i in range(n):
        var d: float = tr.centerline[i].distance_to(p)
        if d < float(tr.halfwidths[i]) + 2.0:
            if d < best_d:
                best_i = i
                best_d = d
        elif best_i >= 0:
            out.append(best_i)
            best_i = -1
            best_d = INF
    if best_i >= 0:
        out.append(best_i)
    # merge visits closer than 40 m of route (one pass that left and re-entered the radius)
    var merged: Array[int] = []
    for i in out:
        if merged.is_empty() or float(tr.arc_lengths[i]) - float(tr.arc_lengths[merged[-1]]) > 40.0:
            merged.append(i)
    return merged

func _spot_world(tr, name: String) -> Vector2:
    var L = tr.layout
    match name:
        "START":
            return L.point_at(L.start_s, 0.0)
        "SCORING START":
            return L.point_at(L.scoring_s, 0.0)
        "FINISH":
            return L.point_at(L.finish_s, 0.0)
    for z in L.zones:
        if str(z["id"]) == name:
            return z["world"]
    return Vector2.INF

func _probes(tr, c: Vector2, heading: float) -> Array[Vector2]:
    var fwd := Vector2(sin(heading), -cos(heading))
    var rgt := Vector2(cos(heading), sin(heading))
    var out: Array[Vector2] = []
    for o in tr.BODY_PROBES:
        out.append(c + fwd * (o.x * tr.body_half_length) + rgt * (o.y * tr.body_half_width))
    return out

var _box := BoxShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()

func _mesh_hit(space: PhysicsDirectSpaceState3D, tr, c: Vector2, heading: float) -> bool:
    _box.size = Vector3(tr.body_half_width * 2.0, 0.8, tr.body_half_length * 2.0)
    _query.shape = _box
    _query.collide_with_bodies = true
    _query.transform = Transform3D(Basis(Vector3.UP, -heading), Vector3(c.x, 0.6, c.y))
    return not space.intersect_shape(_query, 1).is_empty()

## One pose: (class, sdf hit, mesh hit, production per-route hit). class: "clear", "wall", "edge".
class Follower:
    var position := Vector2.ZERO

var _follower := Follower.new()

## Negative control: the production per-route wall query of THIS visit (ordered sampling on the visit,
## union and shared-asphalt handling off) - the route's own walls kept across the shared asphalt.
func _per_visit_hit(tr, c: Vector2, heading: float, idx: int) -> bool:
    tr.physical_union = false
    var sa: bool = tr.shared_asphalt
    tr.shared_asphalt = false
    _follower.position = c
    tr.follow = _follower
    tr._seq_hint = idx
    tr._seq_last = c
    var hit: bool = bool(tr.resolve_body(c, heading, Vector2(sin(heading), -cos(heading)) * 12.0)["hit"])
    tr.follow = null
    tr._seq_last = Vector2.INF
    tr.shared_asphalt = sa
    tr.physical_union = true
    return hit

func _pose(space, tr, c: Vector2, heading: float, idx: int) -> Dictionary:
    var worst := -INF
    for q in _probes(tr, c, heading):
        worst = maxf(worst, tr.union_sdn(q).z - (0.10 - tr.BODY_SKIN))
    var centre: float = tr.union_sdn(c).z
    var cls := "edge"
    if worst <= -CLEAR_MARGIN and centre <= -(tr.CAR_WALL_CLEARANCE + 0.10 + CLEAR_MARGIN):
        cls = "clear"
    elif worst >= HIT_MARGIN:
        cls = "wall"
    var sdf: bool = bool(tr.resolve_body(c, heading, Vector2(sin(heading), -cos(heading)) * 12.0)["hit"])
    var mesh: bool = _mesh_hit(space, tr, c, heading)
    var prod: bool = _per_visit_hit(tr, c, heading, idx)
    return {"cls": cls, "sdf": sdf, "mesh": mesh, "prod": prod, "worst": worst}

# ------------------------------------------------------------------ union static

func _union_static(ref: String) -> void:
    var spec: Dictionary = UNION[ref]
    var tr = _build(spec["path"])
    root.add_child(tr)
    await physics_frame
    await physics_frame
    var row := {"stats": tr.union_stats}
    check(tr.track_valid and tr.physical_union and tr.ref_version == "1.1", "%s %s v1.1 builds as one physical union (%s)" % [ref, spec["name"], tr.dna_report.get("dna", "?")])
    check(int(tr.union_stats.get("wall_pieces", 0)) > 100, "%s union walls built (%d pieces, %d triangles)" % [ref, tr.union_stats.get("wall_pieces", 0), tr.union_stats.get("wall_triangles", 0)])
    # EDGE: footprints outside R
    var min_sd := INF
    var bad := 0
    var footprints: Array[PackedVector2Array] = tr.wall_footprints
    for fp in footprints:
        for k in range(5):
            var t := float(k) / 4.0
            var p: Vector2 = fp[0].lerp(fp[1], t)
            var sd: float = tr.union_sdn(p).z
            min_sd = minf(min_sd, sd)
            if sd < 0.07:
                bad += 1
    check(bad == 0, "%s edge audit: no wall face inside the driving area (%d footprints, min face sd %.3f m, edge tie 0.02 m)" % [ref, footprints.size(), min_sd])
    row["edge_min_face_sd"] = min_sd
    # EDGE: wall band of the boundary covered by a wall (grid 0.5 m over the route bounding box)
    var bb := Rect2(tr.centerline[0], Vector2.ZERO)
    for p in tr.centerline:
        bb = bb.expand(p)
    bb = bb.grow(16.0)
    var hash := {}
    for k in range(footprints.size()):
        var fp: PackedVector2Array = footprints[k]
        var r := Rect2(fp[0], Vector2.ZERO)
        for v in fp:
            r = r.expand(v)
        for gx in range(floori(r.position.x / 4.0), floori(r.end.x / 4.0) + 1):
            for gy in range(floori(r.position.y / 4.0), floori(r.end.y / 4.0) + 1):
                var key := Vector2i(gx, gy)
                if not hash.has(key):
                    hash[key] = []
                hash[key].append(k)
    var band := 0
    var uncovered := 0
    var uncovered_pts: Array = []
    var y := bb.position.y
    while y < bb.end.y:
        var x := bb.position.x
        while x < bb.end.x:
            var q := Vector2(x, y)
            var sd: float = tr.union_sdn(q).z
            if sd >= 0.11 and sd <= 0.44:
                band += 1
                var covered := false
                for k in hash.get(Vector2i(floori(x / 4.0), floori(y / 4.0)), []):
                    if Geometry2D.is_point_in_polygon(q, footprints[k]):
                        covered = true
                        break
                if not covered:
                    uncovered += 1
                    if uncovered_pts.size() < 12:
                        uncovered_pts.append([snappedf(x, 0.1), snappedf(y, 0.1)])
            x += 0.5
        y += 0.5
    var area := uncovered * 0.25
    # corner joins leave at most a single 0.5 m grid sample of the band uncovered
    check(area <= 0.5, "%s wall band covered by visible walls: invisible-collision area %.2f m2 of %.0f m2 band" % [ref, area, band * 0.25])
    row["band_m2"] = band * 0.25
    row["invisible_collision_m2"] = area
    row["uncovered_sample"] = uncovered_pts
    # CENTRE (1.3, owner-reported Warsaw waist-junction invisible wall): the car-centre clearance is
    # measured to the real boundary of R. Negative control: the 1.1 measure (min over single passes)
    # stops the car centre at edges that another pass covers; positive: the 1.3 resolve_wall does not.
    var phantom := 0
    var still := 0
    var real_ok := 0
    var real_n := 0
    var cy := bb.position.y
    while cy < bb.end.y:
        var cx := bb.position.x
        while cx < bb.end.x:
            var q := Vector2(cx, cy)
            var u: float = tr.union_sdn(q).z
            if u < 0.0 and u > -(tr.CAR_WALL_CLEARANCE + 0.10):
                var t: float = tr.union_true_sdn(q, tr.CAR_WALL_CLEARANCE + 0.10).z
                var hit: bool = bool(tr.resolve_wall(q, Vector2.ZERO)["hit"])
                if t < -(tr.CAR_WALL_CLEARANCE + 0.10):
                    phantom += 1
                    if hit:
                        still += 1
                else:
                    real_n += 1
                    if hit:
                        real_ok += 1
            cx += 0.5
        cy += 0.5
    check(still == 0, "%s centre clearance to the real union boundary: %.2f m2 where the 1.1 single-pass measure stopped the car at a covered edge (invisible wall), %d still hit" % [ref, phantom * 0.25, still])
    check(real_ok == real_n and real_n > 1000, "%s centre clearance still stops the car at every real boundary (%d / %d)" % [ref, real_ok, real_n])
    if int(spec.get("fillets", 0)) == 0:
        check(int(tr.union_stats.get("tip_posts", 0)) >= 1, "%s sharp infield tips closed by tip posts (%d)" % [ref, tr.union_stats.get("tip_posts", 0)])
    else:
        await _fillets(ref, tr, int(spec["fillets"]), row)
    row["phantom_centre_m2_v11_measure"] = phantom * 0.25
    row["tip_posts"] = tr.union_stats.get("tip_posts", 0)
    # SWEEP: named spots, every visit, then every shared station
    var space: PhysicsDirectSpaceState3D = tr.get_world_3d().direct_space_state
    var stations: Array = []   # [label, index]
    for name in spec["spots"]:
        var p: Vector2 = _spot_world(tr, name)
        var vs := _visits(tr, p)
        check(p != Vector2.INF and vs.size() >= 1, "%s spot %s found (%d visits at s %s)" % [ref, name, vs.size(), str(vs.map(func(i): return snappedf(tr.arc_lengths[i], 0.1)))])
        for i in vs:
            stations.append([name, i])
    var shared_n := 0
    var i := 0
    while i < tr.centerline.size() - 1:
        var o: Vector2 = tr._u_other_sd(tr.centerline[i], float(tr.arc_lengths[i]))
        if minf(o.x, o.y) < 0.0:
            stations.append(["shared", i])
            shared_n += 1
            i += 12   # 6 m
        else:
            i += 2
    check(shared_n > 10, "%s shared-asphalt stations swept on every pass (%d)" % [ref, shared_n])
    var tally := {"clear": 0, "wall": 0, "edge": 0, "clear_hit": 0, "wall_miss": 0, "mesh_phantom": 0,
        "mesh_missing": 0, "prod_phantom": 0, "spot_prod_phantom": 0}
    var fails: Array = []
    for st in stations:
        var idx: int = st[1]
        var c0: Vector2 = tr.centerline[idx]
        var tg := _tangent(tr, idx)
        var nrm := Vector2(-tg.y, tg.x)
        var base := atan2(tg.x, -tg.y)
        for d in range(-20, 21):
            for h in HEADINGS:
                var c: Vector2 = c0 + nrm * float(d)
                var r := _pose(space, tr, c, base + deg_to_rad(h), idx)
                tally[r["cls"]] += 1
                if r["cls"] == "clear":
                    if r["sdf"]:
                        tally["clear_hit"] += 1
                        if fails.size() < 10:
                            fails.append([st[0], snappedf(tr.arc_lengths[idx], 0.1), d, h, "clear pose hit"])
                    if r["mesh"]:
                        tally["mesh_phantom"] += 1
                        if fails.size() < 10:
                            fails.append([st[0], snappedf(tr.arc_lengths[idx], 0.1), d, h, "mesh inside asphalt"])
                    if r["prod"]:
                        tally["prod_phantom"] += 1
                        if st[0] != "shared":
                            tally["spot_prod_phantom"] += 1
                elif r["cls"] == "wall":
                    if not r["sdf"]:
                        tally["wall_miss"] += 1
                        if fails.size() < 10:
                            fails.append([st[0], snappedf(tr.arc_lengths[idx], 0.1), d, h, "through the boundary, no hit"])
                    if not r["mesh"] and r["worst"] < 0.40:
                        tally["mesh_missing"] += 1
                        if fails.size() < 10:
                            fails.append([st[0], snappedf(tr.arc_lengths[idx], 0.1), d, h, "hit without a visible wall"])
        if stations.find(st) % 40 == 39:
            await process_frame
    row["sweep"] = tally
    row["sweep_failures"] = fails
    var poses: int = tally["clear"] + tally["wall"] + tally["edge"]
    print("  %s sweep %s" % [ref, JSON.stringify(tally)])
    check(tally["clear_hit"] == 0, "%s sweep: %d clear off-centre poses (both visits, 6 headings) never hit a wall" % [ref, tally["clear"]])
    check(tally["wall_miss"] == 0, "%s sweep: %d poses through the union boundary always hit" % [ref, tally["wall"]])
    check(tally["mesh_phantom"] == 0, "%s mesh vs resolve_body parity: no wall mesh inside the driving area (%d poses)" % [ref, poses])
    check(tally["mesh_missing"] == 0, "%s mesh vs resolve_body parity: every boundary hit has a visible wall there" % ref)
    check(tally["prod_phantom"] > 0, "%s negative control: per-visit production walls (the 1.0 failure) report %d phantom hits at the same clear poses (%d at the named spots)" % [ref, tally["prod_phantom"], tally["spot_prod_phantom"]])
    # POSITIVE control: car pushed 1.5 m past each named spot's outer edge on both sides
    var pos_ok := 0
    var pos_n := 0
    for st in stations:
        if st[0] == "shared":
            continue
        var idx: int = st[1]
        var tg := _tangent(tr, idx)
        var nrm := Vector2(-tg.y, tg.x)
        for side in [-1.0, 1.0]:
            # walk outward until the centre is past the union boundary by 0.3 m (the real outer edge)
            var c: Vector2 = tr.centerline[idx]
            var k := 0
            while tr.union_true_sdn(c, 3.0).z < -1.0 and k < 120:
                c += nrm * side * 0.5
                k += 1
            if k >= 120:
                # open asphalt for 60 m on this side (e.g. Warsaw 1.3 IZ3: the waist road runs on south)
                row["open_sides"] = int(row.get("open_sides", 0)) + 1
                continue
            var heading := atan2(tg.x, -tg.y)
            var r: Dictionary = tr.resolve_body(c, heading, nrm * side * 8.0)
            pos_n += 1
            var mh := _mesh_hit(space, tr, c, heading)
            if bool(r["hit"]) and mh and Vector2(r["position"]).distance_to(c) < 3.0:
                pos_ok += 1
            else:
                fails.append([st[0], snappedf(tr.arc_lengths[idx], 0.1), side, "positive control", r["hit"], mh, snappedf(Vector2(r["position"]).distance_to(c), 0.01), [snappedf(c.x, 0.1), snappedf(c.y, 0.1)]])
    check(pos_n > 0 and pos_ok == pos_n, "%s positive control: a body pushed into the outer wall is stopped by resolve_body and the mesh, no teleport (%d/%d)" % [ref, pos_ok, pos_n])
    report[ref] = row
    tr.queue_free()
    await process_frame

# ------------------------------------------------------------------ 1.5 stutter fix + zone rule

## REF LAB 1.5 (owner: "przycina klatka po klatce" on Warsaw / Mondello). The recorder's per-tick body
## clearance (wall_clearance_min, distance to the union boundary) against the 1.4 per-probe 48-ray search:
## the contact flag (clearance <= 0.03 m) never differs, values near the walls (< 1 m) agree within 3 cm
## (the 1.4 search overshoots far from walls: deep-cell steps skip boundaries), and it is at least 5x
## faster. Then the 1.5 outer-zone corner rule on the same track.
func _ref15(ref: String) -> void:
    var tr = _build(UNION[ref]["path"])
    var rng := RandomNumberGenerator.new()
    rng.seed = 15
    var n: int = tr.centerline.size()
    var flips := 0
    var near_n := 0
    var near_bad := 0
    var old_us := 0
    var new_us := 0
    for k in 600:
        var j: int = rng.randi_range(0, n - 2)
        var c: Vector2 = tr.centerline[j]
        var tan: Vector2 = (tr.centerline[j + 1] - c).normalized()
        var pos: Vector2 = c + Vector2(-tan.y, tan.x) * rng.randf_range(-1.1, 1.1) * float(tr.halfwidths[j])
        var h: float = rng.randf_range(-PI, PI)
        var pts := PackedVector2Array(_probes(tr, pos, h))
        var t0 := Time.get_ticks_usec()
        var old := INF
        for q in pts:
            old = minf(old, tr.wall_clearance(q, j))
        var t1 := Time.get_ticks_usec()
        var nw: float = tr.wall_clearance_min(pts, j)
        new_us += Time.get_ticks_usec() - t1
        old_us += t1 - t0
        if (old <= 0.03) != (nw <= 0.03):
            flips += 1
        if old < 1.0:
            near_n += 1
            if absf(old - nw) > 0.03:
                near_bad += 1
    check(flips == 0, "%s 1.5 recorder clearance: contact flag identical to the 1.4 search in 600 poses (%d flips)" % [ref, flips])
    check(near_n > 50 and near_bad == 0, "%s 1.5 recorder clearance within 3 cm of the 1.4 search near the walls (%d poses, %d off)" % [ref, near_n, near_bad])
    check(new_us * 5 < old_us, "%s 1.5 recorder clearance at least 5x faster (1.4 %.3f ms, 1.5 %.3f ms per tick)" % [ref, old_us / 600000.0, new_us / 600000.0])
    check(int(tr.union_stats.get("boundary_pieces", 0)) > 500, "%s union boundary pieces built with the track (%d pieces, %d ms)" % [ref,
        int(tr.union_stats.get("boundary_pieces", 0)), int(tr.union_stats.get("boundary_build_ms", -1))])
    var L = tr.layout
    var file := {}
    for z in L.zones:
        file[z["id"]] = [float(z["s0"]), float(z["s1"])]
    var ch: Array = L.apply_corner_spans()
    check(not ch.is_empty() and L.apply_corner_spans().is_empty(), "%s 1.5 corner rule extends %d outer zones, once (a second call changes nothing)" % [ref, ch.size()])
    var ok := true
    var prev_end := -INF
    for z in L.zones:
        var a: float = float(z["s0"]) if z["kind"] == "OZ" else float(z["s"])
        var b: float = float(z["s1"]) if z["kind"] == "OZ" else float(z["s"])
        if z["kind"] == "OZ" and (a > file[z["id"]][0] + 0.001 or b < file[z["id"]][1] - 0.001 or b - a > 12.0 + 70.0 + 0.01 or a > float(z["s"]) or b < float(z["s"])):
            ok = false
        if a < prev_end + 1.99:
            ok = false
        prev_end = b
    check(ok, "%s 1.5 outer zones: never shorter than the file, hold the zone point, at most 82 m, 2 m clear of neighbours" % ref)
    tr.queue_free()
    await process_frame

# ------------------------------------------------------------------ 1.4 junction noses

func _faces_2d(node: MeshInstance3D) -> PackedVector2Array:
    var out := PackedVector2Array()
    if node == null or node.mesh == null:
        return out
    for v in node.mesh.get_faces():
        var w: Vector3 = node.global_transform * v
        out.append(Vector2(w.x, w.z))
    return out

func _covered(tris: PackedVector2Array, q: Vector2) -> bool:
    for k in range(0, tris.size() - 2, 3):
        if Geometry2D.point_is_inside_triangle(q, tris[k], tris[k + 1], tris[k + 2]):
            return true
    return false

func _wall_mesh_at(space: PhysicsDirectSpaceState3D, q: Vector2, size: float) -> bool:
    _box.size = Vector3(size, 0.8, size)
    _query.shape = _box
    _query.collide_with_bodies = true
    _query.transform = Transform3D(Basis.IDENTITY, Vector3(q.x, 0.6, q.y))
    return not space.intersect_shape(_query, 1).is_empty()

func _grown_mesh_hit(space: PhysicsDirectSpaceState3D, tr, c: Vector2, heading: float, grow: float) -> bool:
    _box.size = Vector3(tr.body_half_width * 2.0 + grow * 2.0, 0.8, tr.body_half_length * 2.0 + grow * 2.0)
    _query.shape = _box
    _query.collide_with_bodies = true
    _query.transform = Transform3D(Basis(Vector3.UP, -heading), Vector3(c.x, 0.6, c.y))
    return not space.intersect_shape(_query, 1).is_empty()

## REF LAB 1.4 (#164 owner feedback): every sharp infield tip where two passes meet is a rounded nose,
## and the asphalt mesh, kerb mesh, wall mesh (= wall collision) and resolve_body all follow one arc.
## Dynamic: a body driven at 14 m/s at each nose from 36 starts x 3 headings never stops without a
## visible wall within 0.35 m (no invisible wall), and does hit the nose (it is real).
func _fillets(ref: String, tr, want: int, row: Dictionary) -> void:
    var space: PhysicsDirectSpaceState3D = tr.get_world_3d().direct_space_state
    check(tr.u_fillets.size() == want and int(tr.union_stats.get("tip_posts", 0)) == 0,
        "%s every sharp junction tip is a rounded nose (%d noses, %d tip posts left)" % [ref, tr.u_fillets.size(), tr.union_stats.get("tip_posts", 0)])
    var asphalt := _faces_2d(tr.find_child("Single continuous driving surface*", false, false) as MeshInstance3D)
    var verge := _faces_2d(tr.find_child("Compacted shoulder*", false, false) as MeshInstance3D)
    var kerbs := _faces_2d(tr.find_child("Blue white kerbs*", false, false) as MeshInstance3D)
    check(asphalt.size() > 0 and verge.size() > 0 and kerbs.size() > 0, "%s asphalt, verge and kerb meshes found for the nose audit" % ref)
    var rows: Array = []
    for f in tr.u_fillets:
        var c: Vector2 = f.c
        var r: float = f.r
        var spec_r: float = float(f.spec["radius_m"])
        var n := 0
        var coll_bad := 0
        var vis_bad := 0
        var kerb_bad := 0
        var wall_bad := 0
        var verge_bad := 0
        var arc: PackedVector2Array = f.arc
        for k in range(1, arc.size() - 1):
            var d: Vector2 = (arc[k] - c).normalized()
            n += 1
            var s0: float = tr.union_sdn(arc[k]).z
            var s_in: float = tr.union_sdn(c + d * (r + 0.3)).z
            var s_out: float = tr.union_sdn(c + d * (r - 0.3)).z
            # 0.3 m out on the asphalt side (near the tangent points the road edge is nearer than 0.3 m)
            if absf(s0) > 0.03 or s_in > -0.03 or s_out < 0.25:
                coll_bad += 1
            if not _covered(asphalt, c + d * (r + 0.3)) or _covered(asphalt, c + d * (r - 0.3)):
                vis_bad += 1
            if not _covered(kerbs, c + d * (r + tr.KERB_INSET + tr.KERB_WIDTH * 0.5)):
                kerb_bad += 1
            # a 0.7 m probe across the wall line touches the wall shell; a 0.2 m probe 0.3 m out on the asphalt does not
            if not _wall_mesh_at(space, c + d * (r - 0.10 - tr.WALL_THICKNESS * 0.5), 0.7) or _wall_mesh_at(space, c + d * (r + 0.3), 0.2):
                wall_bad += 1
            if r - tr.VERGE_WIDTH > 0.6 and not _covered(verge, c + d * (r - tr.VERGE_WIDTH + 0.3)):
                verge_bad += 1
        var tag := "%s nose at (%.1f, %.1f) R %.1f m" % [ref, f.tip.x, f.tip.y, r]
        check(absf(r - spec_r) < 0.001 and float(f.tangent_error_m) < 0.01, "%s: radius from the official-map spec (%.1f m), arc tangent to both road edges (error %.3f m)" % [tag, spec_r, f.tangent_error_m])
        check(n >= 8 and coll_bad == 0, "%s: collision boundary is the arc (%d arc samples, %d off)" % [tag, n, coll_bad])
        check(vis_bad == 0, "%s: asphalt mesh = collision (asphalt 0.3 m outside the arc, none 0.3 m inside; %d off)" % [tag, vis_bad])
        check(kerb_bad == 0, "%s: kerb follows the arc (%d gaps)" % [tag, kerb_bad])
        check(wall_bad == 0, "%s: visible wall (= wall collision mesh) on the arc, none on the asphalt (%d off)" % [tag, wall_bad])
        check(verge_bad == 0, "%s: verge rounded behind the nose (%d gaps)" % [tag, verge_bad])
        # dynamic: 36 starts on a ring 16 m out, 3 headings each, 14 m/s, resolve_body at 240 Hz
        var contacts := 0
        var invisible := 0
        var runs := 0
        var bad_pts: Array = []
        for a in range(36):
            var start: Vector2 = c + Vector2.from_angle(TAU * float(a) / 36.0) * (r + 16.0)
            if tr.union_sdn(start).z > -3.0:
                continue
            var to_c: Vector2 = (c - start).normalized()
            for dh in [-25.0, 0.0, 25.0]:
                var dir: Vector2 = to_c.rotated(deg_to_rad(dh))
                var heading: float = atan2(dir.x, -dir.y)
                var p: Vector2 = start
                var v: Vector2 = dir * 14.0
                runs += 1
                for step in range(480):
                    var nxt: Vector2 = p + v / 240.0
                    var res: Dictionary = tr.resolve_body(nxt, heading, v)
                    if bool(res["hit"]):
                        contacts += 1
                        if not _grown_mesh_hit(space, tr, nxt, heading, 0.35):
                            invisible += 1
                            if bad_pts.size() < 6:
                                bad_pts.append([snappedf(nxt.x, 0.01), snappedf(nxt.y, 0.01), snappedf(rad_to_deg(heading), 1)])
                        break
                    p = nxt
                    if p.distance_to(c) > r + 40.0:
                        break
            await process_frame
        check(runs >= 30 and contacts >= runs / 3 and invisible == 0,
            "%s: %d drives at 14 m/s at the nose, %d wall contacts, %d without a visible wall within 0.35 m %s" % [tag, runs, contacts, invisible, str(bad_pts)])
        rows.append({"tip": [snappedf(f.tip.x, 0.01), snappedf(f.tip.y, 0.01)], "centre": [snappedf(c.x, 0.01), snappedf(c.y, 0.01)], "radius_m": r,
            "angle_deg": snappedf(float(f.angle_deg), 0.1), "tangent_m": [snappedf(float(f.tangent_m), 0.01), snappedf(float(f.tangent_b_m), 0.01)],
            "arc_samples": n, "drives": runs, "contacts": contacts, "invisible_contacts": invisible})
    row["junction_noses"] = rows

# ------------------------------------------------------------------ single-road tracks

func _single_tracks() -> void:
    for name in SINGLE:
        var tr = _build("res://tracks/reference/v11/%s_v11.json" % name)
        var n: int = tr.centerline.size()
        var worst := INF
        var at := -1
        for i in range(0, n, 3):
            var s: float = tr.arc_lengths[i]
            for j in range(0, n - 1, 2):
                if absf(float(tr.arc_lengths[j]) - s) <= 45.0:
                    continue
                var gap: float = tr.centerline[i].distance_to(tr.centerline[j]) - float(tr.halfwidths[i]) - float(tr.halfwidths[j])
                if gap < worst:
                    worst = gap
                    at = i
        # two barriers back to back (0.10 + 0.40 m each) need >= 1.0 m between the road edges
        check(tr.track_valid and not tr.physical_union and worst >= 1.0, "%s: no route overlap, walls never cross (closest edges %.1f m at s %.0f m)" % [name, worst, float(tr.arc_lengths[maxi(at, 0)])])
        report[name] = {"closest_edges_m": snappedf(worst, 0.01), "dna": tr.dna_report.get("dna", "?")}
        tr.free()

# ------------------------------------------------------------------ real input traversals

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

## Pure pursuit on the route at a fixed lateral offset (LAB test inputs through Input actions).
func _autopilot(race, offset: float) -> void:
    var tr = race.track
    var m = race.model
    var i: int = int(tr.sample_info(m.position)["index"])
    var arc: PackedFloat32Array = tr.arc_lengths
    var v: float = m.speed_mps()
    var look := 6.0 + 0.5 * v
    var j := i
    while j < tr.centerline.size() - 1 and arc[j] - arc[i] < look:
        j += 1
    var tg := _tangent(tr, j)
    var target: Vector2 = tr.centerline[j] + Vector2(-tg.y, tg.x) * offset
    var fwd: Vector2 = Vector2(sin(m.heading), -cos(m.heading))
    var to: Vector2 = (target - m.position).normalized()
    var err: float = atan2(fwd.x * to.y - fwd.y * to.x, fwd.dot(to))
    _set_steer(clampf(err * 2.2, -1.0, 1.0))
    var k := i
    var turn := 0.0
    while k < tr.centerline.size() - 2 and arc[k] - arc[i] < 30.0:
        var a: Vector2 = (tr.centerline[k + 1] - tr.centerline[k]).normalized()
        var b: Vector2 = (tr.centerline[k + 2] - tr.centerline[k + 1]).normalized()
        turn += absf(atan2(a.x * b.y - a.y * b.x, a.dot(b)))
        k += 1
    var v_cap := clampf(15.0 - turn * 6.0, 6.5, 15.0)
    if v < v_cap:
        Input.action_press("throttle", 0.55)
        Input.action_release("brake")
    elif v > v_cap + 2.0:
        Input.action_release("throttle")
        Input.action_press("brake", 0.5)
    else:
        Input.action_release("throttle")
        Input.action_release("brake")

func _drive(ref: String, offset: float, into_wall: bool) -> void:
    ProjectSettings.set_setting("nitro/selected_track", UNION[ref]["path"])
    ProjectSettings.set_setting("nitro/car_variant", "red")
    ProjectSettings.set_setting("nitro/ref_lab/recorder", false)
    ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
    change_scene_to_file(RACE_SCENE)
    await scene_changed
    var race = current_scene
    var t0 := Time.get_ticks_msec()
    while not race.venue_ready and Time.get_ticks_msec() - t0 < 60000:
        await process_frame
    var session = race.get_node("NTI reference session")
    while not session.built:
        await process_frame
    var tr = race.track
    var sim0: int = Engine.get_physics_frames()
    var hits0: int = race.wall_collision_count
    var last: Vector2 = race.model.position
    var max_step := 0.0
    var finished := false
    var limit := 30.0 if into_wall else 200.0
    var worst_sd := -INF
    while Engine.get_physics_frames() - sim0 < int(limit * 120.0):
        await physics_frame
        if into_wall:
            # a real collision: once rolling, steer hard into the outer wall
            _autopilot(race, 0.0)
            if race.model.speed_mps() > 9.0 or Engine.get_physics_frames() - sim0 > 600:
                _set_steer(1.0)
                Input.action_press("throttle", 0.7)
        else:
            _autopilot(race, offset)
        var p: Vector2 = race.model.position
        max_step = maxf(max_step, p.distance_to(last))
        last = p
        worst_sd = maxf(worst_sd, tr.union_sdn(p).z)
        if race.finished:
            finished = true
            break
        if into_wall and race.wall_collision_count - hits0 >= 2:
            break
    _release_all()
    var hits: int = race.wall_collision_count - hits0
    var sim_s := float(Engine.get_physics_frames() - sim0) / 120.0
    var label := "%s offset %+.0f m" % [ref, offset] if not into_wall else "%s steered into the wall" % ref
    var row := {"ref": ref, "offset_m": offset, "into_wall": into_wall, "finished": finished, "sim_s": snappedf(sim_s, 0.01),
        "wall_contacts": hits, "max_step_m": snappedf(max_step, 0.001), "max_centre_sd_m": snappedf(worst_sd, 0.01)}
    print("  drive %s" % JSON.stringify(row))
    if into_wall:
        check(hits >= 1 and max_step < 0.6, "%s: real collision registered (%d contacts), no teleport (max step %.2f m)" % [label, hits, max_step])
    else:
        check(finished, "%s: real-input drive reaches the finish (%.1f s)" % [label, sim_s])
        check(hits == 0, "%s: zero unintended wall contacts through the shared asphalt (%d)" % [label, hits])
        check(max_step < 0.6, "%s: no teleport (max step %.3f m per tick)" % [label, max_step])
    report.get_or_add("drives", []).append(row)
    change_scene_to_file("res://scenes/labs/nti_ref_lab_hub.tscn")
    await scene_changed
    await process_frame
