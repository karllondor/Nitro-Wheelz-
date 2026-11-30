extends SceneTree
## v0.1.63 task 03 — procedural environment quality (headless, deterministic seeds):
##  A. minimum tree separation: no two kept trees closer than NitroTreeSpacing.separation()
##     across chunk borders, deterministic per seed, independent of chunk build order;
##     measured against the same worlds with the separation switched off;
##  B. distant Japanese mountain: one closed indexed mesh (no seam / cracks), snow cap,
##     lightweight, deterministic;
##  C. retaining walls: no run shorter than WALL_MIN_RUN_M, every wall validated on the
##     FINAL terrain (exposed face, not mostly buried), trees / rocks clear of the walls,
##     ESSENTIAL mode keeps bridges and only tall walls;
##  D. "Ground outside track" covers every shipped track's road + horizon margin
##     (Driftwood Circuit, issue #49);
##  E. road paint: no white centre-dash triangle lies under a coloured zone triangle.
const CAT = preload("res://scripts/world/terrain/terrain_catalog.gd")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const WORLD = preload("res://scripts/world/terrain/terrain_world.gd")
const SCEN = preload("res://scripts/world/terrain/terrain_scenery.gd")
const SPACING = preload("res://scripts/world/terrain/tree_spacing.gd")
const TRACK = preload("res://scripts/world/drift_track.gd")
const PAINT = preload("res://scripts/events/event_paint.gd")

var report: PackedStringArray = []

func _initialize() -> void:
    call_deferred("_run")

func _fail(msg: String) -> void:
    print("FAIL: " + msg)
    quit(1)

func _world(a: String, seed_value: int, loop: Array, walls: String = "all") -> NitroTerrainWorld:
    var d: Dictionary = CAT.descriptor(a, seed_value, -1, "club")
    d["retaining_walls"] = walls
    var w := WORLD.new()
    w.with_lighting = false
    w.setup(d)
    w.field.bake()
    root.add_child(w)
    w.build()
    var grid: NitroTrackGrid = TT.new_grid()
    var gen: Dictionary = TT.generate_loop(grid, w.field, w.descriptor(), loop[0], loop[1]) if loop.size() > 1 \
        else TT.generate_loop(grid, w.field, w.descriptor(), loop[0])
    var comp: Dictionary = gen["eval"]["compiled"]
    w.set_road(comp["centerline"], comp["halfwidths"], comp["heights"], true)
    return w

static func _kept(w: NitroTerrainWorld) -> PackedVector3Array:
    var ids: Array = w.scenery.spacing_stats.keys()
    ids.sort()
    var out := PackedVector3Array()
    for id in ids:
        out.append_array(w.scenery.spacing_stats[id]["kept"])
    return out

## [conflicting pairs, pairs closer than 1.5 m] over a set of (x, z, r).
static func _conflicts(trees: PackedVector3Array) -> Array:
    var grid: Dictionary = {}
    var cell: float = 24.0
    for i in range(trees.size()):
        var key := Vector2i(int(floor(trees[i].x / cell)), int(floor(trees[i].y / cell)))
        if not grid.has(key):
            grid[key] = []
        grid[key].append(i)
    var bad: int = 0
    var dup: int = 0
    for i2 in range(trees.size()):
        var a: Vector3 = trees[i2]
        var cx: int = int(floor(a.x / cell))
        var cz: int = int(floor(a.y / cell))
        for dz in range(-1, 2):
            for dx in range(-1, 2):
                for j in grid.get(Vector2i(cx + dx, cz + dz), []):
                    if j <= i2:
                        continue
                    var b: Vector3 = trees[j]
                    var d: float = Vector2(a.x, a.y).distance_to(Vector2(b.x, b.y))
                    if d < SPACING.separation(a.z, b.z) - 0.001:
                        bad += 1
                    if d < 1.5:
                        dup += 1
    return [bad, dup]

## All tree candidates of the current plans (separation OFF = every candidate kept).
static func _candidates(w: NitroTerrainWorld) -> PackedVector3Array:
    var out := PackedVector3Array()
    var ids: Array = w.scenery._plans.keys()
    ids.sort()
    for id in ids:
        for c in w.scenery._plans[id]["trees"]:
            out.append(Vector3((c["p"] as Vector2).x, (c["p"] as Vector2).y, float(c["r"])))
    return out

static func _whole(pieces: Array[Vector2], a: float, b: float) -> bool:
    return pieces.size() == 1 and is_equal_approx(pieces[0].x, a) and is_equal_approx(pieces[0].y, b)

func _run() -> void:
    var t0: int = Time.get_ticks_msec()
    # ------------------------------------------------------------------ A. trees
    var total_cand: int = 0
    var total_removed: int = 0
    var total_tris: int = 0
    var touge_sig: int = 0
    var touge: NitroTerrainWorld = null
    for spec in [["jp_touge", 2, [5, 18]], ["jp_forest", 1, [7]], ["jp_sakura", 3, [7]], ["ie_hills", 1, [7]]]:
        var w: NitroTerrainWorld = _world(spec[0], spec[1], spec[2])
        # Separation ON (default): no conflicting pair anywhere, also across chunk borders.
        # After build() + set_road() only the changed chunks (+ neighbours whose border
        # candidates changed) were rebuilt: that must equal a full rebuild.
        var partial: int = hash(_kept(w))
        var partial_conf: Array = _conflicts(_kept(w))
        w.scenery.rebuild_all()
        var kept: PackedVector3Array = _kept(w)
        if partial != hash(kept) or partial_conf[0] != 0:
            _fail("%s s%d: trees after a road edit differ from a full rebuild (%d conflicting pairs)" % [spec[0], spec[1], partial_conf[0]])
            return
        var on: Array = _conflicts(kept)
        if on[0] != 0:
            _fail("%s s%d: %d tree pairs closer than their separation" % [spec[0], spec[1], on[0]])
            return
        var sm: Dictionary = w.scenery.spacing_summary()
        var trees_on: int = int(w.scenery.counts.get("trees_total", 0))
        # The same world with the separation OFF = the pre-v0.1.63 placement.
        var all_c: PackedVector3Array = _candidates(w)
        var off: Array = _conflicts(all_c)
        w.scenery.tree_spacing = false
        w.scenery.rebuild_all()
        var trees_off: int = int(w.scenery.counts.get("trees_total", 0))
        if trees_off - trees_on != int(sm["removed"]) or int(sm["removed"]) <= 0 or off[0] <= 0:
            _fail("%s s%d: separation must only remove trees (off %d, on %d, removed %d, conflicts off %d)"
                % [spec[0], spec[1], trees_off, trees_on, sm["removed"], off[0]])
            return
        w.scenery.tree_spacing = true
        w.scenery.rebuild_all()
        # Wind + MultiMesh preserved: CLASSIC trees are still MultiMeshes with the sway material.
        var mm_ok: bool = false
        for chunk in w.scenery.chunk_nodes.values():
            for child in (chunk as Node3D).get_children():
                if str(child.name).begins_with("Trees ") and child is MultiMeshInstance3D \
                        and (child as MultiMeshInstance3D).material_override == w.scenery._veg_mat:
                    mm_ok = true
        if not mm_ok or w.scenery._veg_mat.get_shader_parameter("sway") == null:
            _fail("%s: trees must stay MultiMesh instances with the wind material" % spec[0])
            return
        total_cand += int(sm["candidates"])
        total_removed += int(sm["removed"])
        total_tris += int(sm["tris_removed"])
        report.append("%s s%d: trees %d -> %d (-%d, %.1f %%), conflicting pairs %d -> 0, pairs < 1.5 m %d -> %d, triangles -%d"
            % [spec[0], spec[1], trees_off, trees_on, sm["removed"], 100.0 * float(sm["removed"]) / maxf(1.0, float(trees_off)),
            off[0], off[1], on[1], sm["tris_removed"]])
        if spec[0] == "jp_touge":
            touge = w
            touge_sig = hash(_kept(w))
            # Chunk order independence: rebuild one chunk alone (fresh plans) -> same trees.
            var pick: Vector2i = Vector2i(-1, -1)
            for id in w.scenery.spacing_stats.keys():
                if int(w.scenery.spacing_stats[id]["removed"]) > 0:
                    pick = id
                    break
            var before: PackedVector3Array = w.scenery.spacing_stats[pick]["kept"]
            w.scenery._plans.clear()
            w.scenery._build_chunk(pick)
            if w.scenery.spacing_stats[pick]["kept"] != before:
                _fail("Rebuilding chunk %s alone changed its trees" % [pick])
                return
            # Reverse build order -> identical result.
            w.scenery._rebuild_begin()
            var cc: Vector2i = w.chunk_counts()
            for cz in range(cc.y - 1, -1, -1):
                for cx in range(cc.x - 1, -1, -1):
                    w.scenery._build_chunk(Vector2i(cx, cz))
            if hash(_kept(w)) != touge_sig:
                _fail("Tree separation depends on the chunk build order")
                return
        else:
            w.queue_free()
    # Determinism: a fresh world with the same seed + road places the same trees.
    var again: NitroTerrainWorld = _world("jp_touge", 2, [5, 18])
    if hash(_kept(again)) != touge_sig:
        _fail("Tree separation is not deterministic for the same seed")
        return
    again.queue_free()
    report.append("trees total: %d candidates, %d removed (%.1f %%), %d triangles removed (crowns + blob shadows)"
        % [total_cand, total_removed, 100.0 * float(total_removed) / maxf(1.0, float(total_cand)), total_tris])
    # ------------------------------------------------------------------ B. mountain
    var m: ArrayMesh = SCEN.mountain_mesh(Vector2(-900.0, -2700.0), 1, Color(0.86, 0.84, 0.86))
    var arr: Array = m.surface_get_arrays(0)
    var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
    var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
    var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
    var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
    var edges: Dictionary = {}
    for t in range(0, idx.size(), 3):
        for k in range(3):
            var a: int = idx[t + k]
            var b: int = idx[t + (k + 1) % 3]
            var key := Vector2i(mini(a, b), maxi(a, b))
            edges[key] = int(edges.get(key, 0)) + 1
    var open_edges: int = 0
    for e in edges.keys():
        if int(edges[e]) != 2:
            # Only the foot ring (ring 0, buried below the horizon terrain) may be open.
            if not (e.x < SCEN.MOUNTAIN_SEG and e.y < SCEN.MOUNTAIN_SEG and int(edges[e]) == 1):
                open_edges += 1
    var uniq: Dictionary = {}
    for p in pos:
        uniq[Vector3i(roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0))] = true
    var snow_top: bool = col[col.size() - 1].v > 0.75 and col[(SCEN.MOUNTAIN_RINGS.size() - 1) * SCEN.MOUNTAIN_SEG].v > 0.8
    var outward: int = 0
    for i in range(SCEN.MOUNTAIN_SEG * 2, SCEN.MOUNTAIN_SEG * 10):
        var radial := Vector3(pos[i].x + 900.0, 0.0, pos[i].z + 2700.0).normalized()
        if nrm[i].dot(radial) > 0.2 and nrm[i].y > 0.2:
            outward += 1
    if open_edges != 0 or uniq.size() != pos.size() or idx.size() / 3 > 2000 or not snow_top \
            or outward != SCEN.MOUNTAIN_SEG * 8:
        _fail("Mountain mesh: %d open edges, %d / %d unique vertices, %d triangles, snow %s, %d outward normals"
            % [open_edges, uniq.size(), pos.size(), idx.size() / 3, snow_top, outward])
        return
    var m2: ArrayMesh = SCEN.mountain_mesh(Vector2(-900.0, -2700.0), 1, Color(0.86, 0.84, 0.86))
    if m2.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != pos:
        _fail("Mountain mesh is not deterministic")
        return
    var lm: Node = touge.scenery.landmark_node.get_node_or_null("Distant mountain")
    if lm == null:
        _fail("Touge world needs its distant mountain")
        return
    report.append("mountain: %d vertices, %d triangles, closed ring grid (0 seams), snow cap, smooth outward normals"
        % [pos.size(), idx.size() / 3])
    # ------------------------------------------------------------------ C. walls
    var wall_rep: PackedStringArray = []
    for spec2 in [["jp_touge", 2, [5, 18]], ["jp_forest", 1, [7]], ["jp_sakura", 3, [7]]]:
        var wa: NitroTerrainWorld = touge if spec2[0] == "jp_touge" else _world(spec2[0], spec2[1], spec2[2])
        var counts: Dictionary = wa.structure_counts()
        var runs: Dictionary = {}
        for wp in wa.wall_points:
            var q: Vector3 = wp["top"]
            var n2: Vector2 = wp["n"]
            var ry: float = float(wp["road_y"])
            var p2 := Vector2(q.x, q.z)
            if not runs.has(wp["run"]):
                runs[wp["run"]] = []
            runs[wp["run"]].append(q)
            if bool(wp.get("bridged", false)):
                continue
            if wp["kind"] == "cut":
                var behind: float = wa.height_at(p2.x + n2.x * 3.0, p2.y + n2.y * 3.0) - ry
                var front: float = wa.height_at(p2.x - n2.x * 2.5, p2.y - n2.y * 2.5) - ry
                if behind < WORLD.WALL_MIN_EXPOSED_M - 0.01 or front > WORLD.WALL_BURIED_SHARE * (q.y - ry) + 0.01:
                    _fail("%s: cut wall at %s not validated on the final terrain (behind %.2f, front %.2f, top %.2f)"
                        % [spec2[0], p2, behind, front, q.y - ry])
                    return
            else:
                var below: float = ry - wa.height_at(p2.x + n2.x * 3.0, p2.y + n2.y * 3.0)
                if below < WORLD.WALL_MIN_EXPOSED_M - 0.01 or (wp["bot"] as Vector3).y > wa.height_at(p2.x, p2.y) - 0.99:
                    _fail("%s: fill wall at %s not validated on the final terrain" % [spec2[0], p2])
                    return
        for r in runs.keys():
            var pts: Array = runs[r]
            var length: float = 0.0
            for k2 in range(1, pts.size()):
                length += (pts[k2 - 1] as Vector3).distance_to(pts[k2])
            if pts.size() < WORLD.WALL_MIN_POINTS or length < WORLD.WALL_MIN_RUN_M - 0.01:
                _fail("%s: isolated wall fragment (%d points, %.1f m)" % [spec2[0], pts.size(), length])
                return
        # Trees and rocks clear of the walls.
        for t2 in _kept(wa):
            if wa.wall_clearance(Vector2(t2.x, t2.y), t2.z + 3.0) < t2.z + SCEN.WALL_GAP_M - 0.01:
                _fail("%s: tree at (%.1f, %.1f) inside a retaining wall" % [spec2[0], t2.x, t2.y])
                return
        # ESSENTIAL mode: bridges unchanged, only tall walls, less wall.
        var we: NitroTerrainWorld = _world(spec2[0], spec2[1], spec2[2], "essential")
        var ce: Dictionary = we.structure_counts()
        if not is_equal_approx(float(ce["bridge_m"]), float(counts["bridge_m"])) or int(ce["pier"]) != int(counts["pier"]):
            _fail("%s: ESSENTIAL walls must keep every bridge (%s vs %s)" % [spec2[0], ce, counts])
            return
        var all_m: float = float(counts["cut_wall_m"]) + float(counts["fill_wall_m"])
        var ess_m: float = float(ce["cut_wall_m"]) + float(ce["fill_wall_m"])
        if ess_m > all_m + 0.01:
            _fail("%s: ESSENTIAL mode built more wall (%.1f > %.1f m)" % [spec2[0], ess_m, all_m])
            return
        for wp2 in we.wall_points:
            if bool(wp2.get("bridged", false)):
                continue
            var q2: Vector3 = wp2["top"]
            var e2: float = (q2.y - 0.35) - float(wp2["road_y"]) if wp2["kind"] == "cut" else float(wp2["road_y"]) - (we.height_at(q2.x + (wp2["n"] as Vector2).x * 3.0, q2.z + (wp2["n"] as Vector2).y * 3.0))
            var need: float = WORLD.WALL_ESSENTIAL_CUT_M if wp2["kind"] == "cut" else WORLD.WALL_ESSENTIAL_FILL_M
            if e2 < need - 0.01:
                _fail("%s: ESSENTIAL kept a %.2f m %s wall" % [spec2[0], e2, wp2["kind"]])
                return
        var wo: NitroTerrainWorld = _world(spec2[0],spec2[1],spec2[2],"off")
        var co := wo.structure_counts()
        if not wo.wall_points.is_empty() or not wo.wall_segments.is_empty() \
                or int(co["retaining_wall_triangles"]) != 0 or co["cut_wall_m"] != 0.0 or co["fill_wall_m"] != 0.0:
            _fail("%s: OFF left retaining wall geometry" % spec2[0])
            return
        if co["bridge_m"] != counts["bridge_m"] or co["pier"] != counts["pier"] or co["cliff_wall_m"] != counts["cliff_wall_m"]:
            _fail("%s: OFF changed bridge decks, piers or cliff protection" % spec2[0])
            return
        if wo.field.height == wa.field.height or wo.road["heights"] != wa.road["heights"]:
            _fail("%s: OFF must grade the terrain while preserving the road elevation profile" % spec2[0])
            return
        var highest := -INF
        for i in wo.road["samples"].size():
            var centre: Vector2 = wo.road["samples"][i]
            var across := wo.PROFILE._normal(wo.road["samples"],i,true)
            var road_h: float = wo.road["heights"][i]
            for fraction in [-0.9,0.0,0.9]:
                var p: Vector2 = centre+across*float(wo.road["halfwidths"][i])*fraction
                highest = maxf(highest,wo.height_at(p.x,p.y)-road_h)
        if highest >= 0.05:
            _fail("%s: OFF terrace rises %.2f m above the road datum" % [spec2[0],highest])
            return
        report.append("%s retaining triangles ALL/ESSENTIAL/OFF %d/%d/%d, road clearance >= %.2f m; vegetation: %d/%d/%d trees"
            % [spec2[0],counts["retaining_wall_triangles"],ce["retaining_wall_triangles"],co["retaining_wall_triangles"],
                0.05-highest,wa.scenery.counts["trees_total"],we.scenery.counts["trees_total"],wo.scenery.counts["trees_total"]])
        wo.queue_free()
        wall_rep.append("%s s%d: cut %.0f m + fill %.0f m in %d runs (dropped %d short runs, %d low, %d buried, %d one-sample gaps closed); ESSENTIAL %.0f m, bridges %.0f m / %d piers kept"
            % [spec2[0], spec2[1], counts["cut_wall_m"], counts["fill_wall_m"], counts["wall_runs"], counts["wall_runs_dropped"],
            counts["wall_points_low"], counts["wall_points_buried"], counts["wall_gaps_closed"], ess_m, counts["bridge_m"], counts["pier"]])
        we.queue_free()
        if wa != touge:
            wa.queue_free()
    report.append("walls: " + "; ".join(wall_rep))
    touge.queue_free()
    # ------------------------------------------------------------------ D. ground
    var ground_rep: PackedStringArray = []
    for path in ["res://tracks/driftwood_circuit.json", "res://tracks/testandori_raceway.json",
            "res://tracks/fuji_speedway_short.json", "res://tracks/shin_kawa_full_circuit.json", "res://tracks/shin_kawa_v2.json"]:
        var track: NitroDriftTrack = TRACK.new()
        track.track_data_path = path
        root.add_child(track)
        await process_frame
        var g := track.get_node_or_null("Ground outside track") as MeshInstance3D
        if g == null and not track.with_environment:
            ground_rep.append("%s: generated terrain world (no flat ground plane)" % path.get_file().get_basename())
            track.queue_free()
            continue
        if g == null:
            _fail(path + ": no ground plane")
            return
        var size: Vector2 = (g.mesh as PlaneMesh).size
        var rect := Rect2(Vector2(g.position.x, g.position.z) - size * 0.5, size)
        var lo := Vector2(INF, INF)
        var hi := Vector2(-INF, -INF)
        for p3 in track.left_edge + track.right_edge:
            lo = lo.min(p3)
            hi = hi.max(p3)
        var need_rect := Rect2(lo, hi - lo).grow(TRACK.GROUND_HORIZON_M - 0.5)
        if not rect.encloses(need_rect) or not rect.encloses(Rect2(-449.0, -449.0, 898.0, 898.0)):
            _fail("%s: ground %s does not cover the road + horizon %s" % [path, rect, need_rect])
            return
        for tp in track.tree_positions:
            if not rect.has_point(tp):
                _fail("%s: a tree stands beyond the ground" % path)
                return
        ground_rep.append("%s %.0f x %.0f m (road z %.0f..%.0f)" % [path.get_file().get_basename(), size.x, size.y, lo.y, hi.y])
        track.queue_free()
    report.append("ground: " + ", ".join(ground_rep))
    # ------------------------------------------------------------------ E. road paint
    var pieces: Array[Vector2] = PAINT.clip_dash(10.0, 14.0, 0.0, 0.24, [[11.0, 12.0, 0.0, 16.0, Color.RED]])
    if pieces.size() != 2 or not is_equal_approx(pieces[0].y, 10.9) or not is_equal_approx(pieces[1].x, 12.1):
        _fail("clip_dash must cut the dash around a zone that covers it: %s" % [pieces])
        return
    if not _whole(PAINT.clip_dash(10.0, 14.0, 0.0, 0.24, [[11.0, 12.0, 4.0, 2.0, Color.RED]]), 10.0, 14.0):
        _fail("clip_dash must keep a dash that no zone covers laterally")
        return
    var et: NitroDriftTrack = TRACK.new()
    et.track_data_path = "res://tracks/event_workshop_29.json"
    root.add_child(et)
    await process_frame
    var paint := et.get_node_or_null("Road paint") as MeshInstance3D
    if paint == null or et.road_style != "road" or et.event_layout.zones.is_empty():
        _fail("event_workshop_29 must build a road-style event with zones and paint")
        return
    var pa: Array = paint.mesh.surface_get_arrays(0)
    var pv: PackedVector3Array = pa[Mesh.ARRAY_VERTEX]
    var pc: PackedColorArray = pa[Mesh.ARRAY_COLOR]
    var zone_tris: Dictionary = {}
    var white: Array = []
    for t3 in range(0, pv.size(), 3):
        var tri: Array = [Vector2(pv[t3].x, pv[t3].z), Vector2(pv[t3 + 1].x, pv[t3 + 1].z), Vector2(pv[t3 + 2].x, pv[t3 + 2].z)]
        if pc[t3].is_equal_approx(Color.WHITE):
            white.append(tri)
        else:
            var c0: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
            var key2 := Vector2i(int(floor(c0.x / 8.0)), int(floor(c0.y / 8.0)))
            if not zone_tris.has(key2):
                zone_tris[key2] = []
            zone_tris[key2].append(tri)
    var overlaps: int = 0
    for wt in white:
        var c1: Vector2 = (wt[0] + wt[1] + wt[2]) / 3.0
        var probes: Array = [c1, c1.lerp(wt[0], 0.9), c1.lerp(wt[1], 0.9), c1.lerp(wt[2], 0.9)]
        var cx2: int = int(floor(c1.x / 8.0))
        var cz2: int = int(floor(c1.y / 8.0))
        var hit: bool = false
        for dz2 in range(-1, 2):
            for dx2 in range(-1, 2):
                for zt in zone_tris.get(Vector2i(cx2 + dx2, cz2 + dz2), []):
                    for pr in probes:
                        if Geometry2D.point_is_inside_triangle(pr, zt[0], zt[1], zt[2]):
                            hit = true
        if hit:
            overlaps += 1
    # How many legacy dashes the zones covered (what the old paint drew under the zones).
    var legacy: int = 0
    var s: float = 0.0
    var zone_strips: Array = []
    for z in et.event_layout.zones:
        zone_strips.append([z.a + 0.12, z.b - 0.12, z.d, z.band, Color.RED])
    while s < et.length_metres:
        if not _whole(PAINT.clip_dash(s, minf(s + PAINT.DASH_M, et.length_metres), 0.0, PAINT.DASH_WIDTH_M, zone_strips), s, minf(s + PAINT.DASH_M, et.length_metres)):
            legacy += 1
        s += PAINT.DASH_PERIOD_M
    if overlaps != 0 or white.is_empty():
        _fail("Road paint: %d white dash triangles under zone paint (%d white triangles)" % [overlaps, white.size()])
        return
    report.append("paint: event_workshop_29 %d zones, %d centre dashes clipped / shortened, 0 white triangles under zone paint (%d white, %d zone cells)"
        % [et.event_layout.zones.size(), legacy, white.size(), zone_tris.size()])
    et.queue_free()
    print("REPORT " + "\nREPORT ".join(report))
    print("PASS: environment polish - tree separation (no conflicting pair across chunks, deterministic, order independent), seamless snow-capped mountain, validated retaining walls (no fragments, ESSENTIAL mode keeps bridges), ground covers every shipped track, no centre dash under zone paint (%.1f s)" % [float(Time.get_ticks_msec() - t0) / 1000.0])
    quit(0)
