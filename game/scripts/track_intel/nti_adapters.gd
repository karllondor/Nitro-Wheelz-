extends RefCounted
class_name NitroTrackAdapters
## NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): deterministic, READ-ONLY adapters from the game's
## own compiled geometry to the common contract (nti_geometry.gd). No adapter compiles, smooths or
## edits a track: each one samples what the game already built.
##
##   from_track(NitroDriftTrack)  race / builder track node: built-ins, Node Editor, Tile Builder,
##                                Terrain Builder (Track DNA samples + edges + heights + start/finish)
##   from_data(saved Dictionary)  the same, through Track DNA compile without building meshes
##                                (CompiledView replicates NitroDriftTrack._apply_compiled/_layout_ends;
##                                parity is tested against a real NitroDriftTrack node)
##   from_park_exercise(id)       Drift Park painted exercises from park_layout.gd (virtual corridor)
##   from_cargo()                 Cargo Crossover V6 (park_site.gd), read-only, upper/ground layers
##   from_layered(multilevel)     multilevel lab routes (layered_route.gd), layer / span identity
##
## Resampling and curvature reuse NitroProRoute (#157): same 1 m uniform stations, the same tangent,
## right normal and signed-curvature definitions as the existing Pro Driver LAB.

const GEOM = preload("res://scripts/track_intel/nti_geometry.gd")
const PRO_ROUTE = preload("res://scripts/labs/pro_driver/pro_route.gd")
const DNA = preload("res://scripts/world/track_dna.gd")
const DRIFT = preload("res://scripts/world/drift_track.gd")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const LAYOUT = preload("res://scripts/park/park_layout.gd")
const SITE = preload("res://scripts/park/park_site.gd")
const LAYERED = preload("res://scripts/world/multilevel/layered_route.gd")

## Barrier face offset outside the Track DNA edge (drift_track.gd _build_barriers / _probe_penetration).
const BARRIER_FACE_OFFSET_M := 0.10
## Car-centre clearance the race keeps from that face (drift_track.gd resolve_wall), for reference.
const CAR_CENTRE_CLEARANCE_M := DRIFT.CAR_WALL_CLEARANCE + 0.10
## Exact bounds search window (compiled DNA samples either side) and the largest correction
## accepted over the pro_route estimate before the estimate is kept (guards parallel strands).
const EXACT_SPAN := 8
const EXACT_MAX_DEV_M := 0.75

# ================================================================== compiled view (no meshes)

## The fields of NitroDriftTrack that the samplers read, filled from DNA.compile() exactly as
## NitroDriftTrack._apply_compiled() + _layout_ends() + build() do, without building any mesh.
class CompiledView:
    extends RefCounted
    var ok := false
    var errors := PackedStringArray()
    var track_id := ""
    var display_name := ""
    var closed_loop := true
    var centerline: Array[Vector2] = []
    var left_edge: Array[Vector2] = []
    var right_edge: Array[Vector2] = []
    var halfwidths := PackedFloat32Array()
    var arc_lengths := PackedFloat32Array()
    var length_metres := 0.0
    var heights := PackedFloat32Array()
    var start_index := 0
    var finish_index := -1
    var finish_progress := 1.0
    var road_style := "circuit"

    func _init(data: Dictionary) -> void:
        var compiled: Dictionary = DNA.compile(data)
        ok = bool(compiled.get("ok", false))
        errors = compiled.get("errors", PackedStringArray())
        if not ok:
            return
        centerline = compiled["centerline"]
        left_edge = compiled["left_edge"]
        right_edge = compiled["right_edge"]
        halfwidths = compiled["halfwidths"]
        arc_lengths = compiled["arc_lengths"]
        length_metres = float(compiled["length_metres"])
        track_id = str(compiled["track_id"])
        display_name = str(compiled["track_name"])
        closed_loop = bool(compiled.get("closed", true))
        heights = compiled.get("heights", PackedFloat32Array())
        if heights.size() != centerline.size():
            heights = PackedFloat32Array()
        # NitroDriftTrack.build(): the road style of a judged terrain circuit comes from its data.
        if not TT.world_of(data).is_empty() and int(data.get("event_version", 0)) == 1:
            road_style = str(data.get("road_style", "circuit"))
        _layout_ends()

    ## Same rule as NitroDriftTrack._layout_ends().
    func _layout_ends() -> void:
        start_index = 0
        finish_index = -1
        finish_progress = 1.0
        if closed_loop or centerline.size() < 4:
            return
        var n: int = centerline.size()
        for i in range(n):
            if arc_lengths[i] >= DRIFT.OPEN_START_M:
                start_index = i
                break
        finish_index = n - 1
        for i2 in range(n - 1, 0, -1):
            if length_metres - arc_lengths[i2] >= DRIFT.OPEN_FINISH_M:
                finish_index = i2
                break
        finish_progress = arc_lengths[finish_index] / maxf(length_metres, 1.0)

# ================================================================== source keys (cache)

## SHA-256 of the canonical geometry-relevant part of a saved track (sorted keys). Names, themes,
## world dressing and event mode are excluded: they do not move the road. Cache key only.
static func source_key(data: Dictionary, direction := 1) -> String:
    var keep := {}
    for key in ["schema_version", "closed", "topology", "control_points", "widths_m", "width_m", "elevation",
            "road_style", "start_index", "event_version"]:
        if data.has(key):
            keep[key] = data[key]
    # A terrain world switches the road style of a judged terrain circuit (NitroDriftTrack.build()).
    keep["terrain_world"] = not TT.world_of(data).is_empty()
    keep["direction"] = direction
    keep["contract"] = GEOM.VERSION
    return JSON.stringify(keep, "", true, true).sha256_text()

static func _const_key(parts: Array) -> String:
    parts.append(GEOM.VERSION)
    return JSON.stringify(parts, "", true, true).sha256_text()

# ================================================================== Track DNA tracks

## Any NitroDriftTrack-compatible object (the race/builder node or a CompiledView).
static func from_track(track, kind := "") -> NitroTrackGeometry:
    if track == null or (track.has_method("is_park") and track.is_park()):
        push_error("NitroTrackAdapters.from_track: the Drift Park pad has no route; use from_park_exercise / from_cargo")
        return null
    var r = PRO_ROUTE.from_track(track)
    var g: NitroTrackGeometry = GEOM.new()
    g.track_id = str(track.track_id)
    g.title = str(track.display_name)
    g.source_kind = kind if kind != "" else "track"
    g.adapter = "drift_track/pro_route"
    g.road_style = str(track.road_style)
    g.closed = bool(track.closed_loop)
    g.step = r.step_m()
    g.length = r.length
    g.alloc(r.n)
    g.surface_names = PackedStringArray(["road_asphalt" if g.road_style == "road" else "circuit_asphalt"])
    g.segment_kind = "knot"
    var knots: int = maxi(1, int(ceil(float(track.centerline.size()) / float(DNA.SUBDIVISIONS))))
    for i in knots:
        g.segment_names.append("K%d" % i)
    var arcs: PackedFloat32Array = track.arc_lengths
    var centre: Array[Vector2] = track.centerline
    var left: Array[Vector2] = track.left_edge
    var right: Array[Vector2] = track.right_edge
    # Barrier faces exactly as NitroDriftTrack._build_barriers() places the wall mesh/collider.
    var left_face: Array[Vector2] = []
    var right_face: Array[Vector2] = []
    for i in centre.size():
        var across: Vector2 = (right[i] - left[i]).normalized()
        left_face.append(left[i] - across * BARRIER_FACE_OFFSET_M)
        right_face.append(right[i] + across * BARRIER_FACE_OFFSET_M)
    var hw_min := INF
    var hw_max := 0.0
    var exact_dev := 0.0
    var fallbacks := 0
    for k in r.n:
        g.x[k] = r.cx[k]
        g.z[k] = r.cy[k]
        g.y[k] = r.hz[k]
        g.tx[k] = r.tx[k]
        g.tz[k] = r.ty[k]
        g.kappa[k] = r.kappa[k]
        var src := clampi(arcs.bsearch(r.s_of(k), true) - 1, 0, centre.size() - 1)
        g.segment[k] = mini(src / DNA.SUBDIVISIONS, knots - 1)
        # Exact distances: the station normal intersected with the compiled edge and barrier-face
        # polylines (pro_route's dot projection of interpolated edges is a chord approximation
        # that drifts by centimetres on tight variable-width corners). Fallback: pro_route.
        var c := Vector2(r.cx[k], r.cy[k])
        var nr := Vector2(-r.ty[k], r.tx[k])
        var right_is_right: bool = (right[src] - centre[src]).dot(nr) >= (left[src] - centre[src]).dot(nr)
        var r_edge: Array[Vector2] = right if right_is_right else left
        var l_edge: Array[Vector2] = left if right_is_right else right
        var r_face: Array[Vector2] = right_face if right_is_right else left_face
        var l_face: Array[Vector2] = left_face if right_is_right else right_face
        var vals := PackedFloat32Array([r.pl[k], r.pr[k], r.wl[k] + BARRIER_FACE_OFFSET_M, r.wr[k] + BARRIER_FACE_OFFSET_M])
        var polys := [l_edge, r_edge, l_face, r_face]
        for q in 4:
            var d: float = _ray_polyline(c, nr * (-1.0 if q % 2 == 0 else 1.0), polys[q], src, EXACT_SPAN, g.closed)
            if d < INF and absf(d - vals[q]) < EXACT_MAX_DEV_M:
                exact_dev = maxf(exact_dev, absf(d - vals[q]))
                vals[q] = d
            else:
                fallbacks += 1
        g.left_legal[k] = vals[0]
        g.right_legal[k] = vals[1]
        # Solid barrier face 0.10 m outside the drawn edge on both sides of every Track DNA road.
        g.left_hard[k] = vals[2]
        g.right_hard[k] = vals[3]
        g.left_type[k] = GEOM.B_HARD
        g.right_type[k] = GEOM.B_HARD
        hw_min = minf(hw_min, vals[0] + vals[1])
        hw_max = maxf(hw_max, vals[0] + vals[1])
    g.nominal_width_m = snappedf(2.0 * _median(track.halfwidths), 0.01)
    _fill_grade(g)
    if g.closed:
        g.start_s = 0.0
        g.finish_s = g.length
    else:
        g.start_s = r.s_start
        g.finish_s = r.s_finish
        # Open routes end in barrier caps across the road 0.10 m beyond the first / last sample.
        g.end_caps = {"start_s": -BARRIER_FACE_OFFSET_M, "finish_s": g.length + BARRIER_FACE_OFFSET_M, "type": "hard"}
    for k in g.n:
        var s := g.s_of(k)
        if g.closed or (s >= g.start_s - 1.0e-4 and s <= g.finish_s + 1.0e-4):
            g.flags[k] |= GEOM.F_IN_ROUTE
    g.gates = PackedFloat32Array([g.start_s, g.finish_s]) if not g.closed else PackedFloat32Array([0.0])
    if track.heights.is_empty():
        g.notes.append("flat legacy track: no elevation data (y = 0)")
    if hw_max - hw_min > 0.01:
        g.notes.append("variable legal width %.2f-%.2f m (from the compiled halfwidths)" % [hw_min, hw_max])
    g.notes.append("legal edge = Track DNA asphalt edge; hard face = edge + %.2f m (wall mesh/collider)" % BARRIER_FACE_OFFSET_M)
    g.notes.append("bounds: exact normal/polyline intersection (max %.3f m from the pro_route estimate, %d fallbacks)" % [exact_dev, fallbacks])
    g.stats["bounds_exact_max_dev_m"] = snappedf(exact_dev, 0.0001)
    g.stats["bounds_fallbacks"] = fallbacks
    g.route = r
    g.mark_derived_flags()
    return g

## Nearest t > 0 where c + dir * t crosses the polyline segments [centre - span, centre + span].
static func _ray_polyline(c: Vector2, dir: Vector2, poly: Array[Vector2], centre: int, span: int, closed: bool) -> float:
    var m := poly.size()
    var segs := m if closed else m - 1
    var best := INF
    for o in range(-span, span + 1):
        var i := centre + o
        if closed:
            i = posmod(i, m)
        elif i < 0 or i >= segs:
            continue
        var a: Vector2 = poly[i]
        var e: Vector2 = poly[(i + 1) % m] - a
        var den := dir.cross(e)
        if absf(den) < 1.0e-9:
            continue
        var w := a - c
        var t := w.cross(e) / den
        var u := w.cross(dir) / den
        if t > 0.0 and u >= -1.0e-6 and u <= 1.0 + 1.0e-6:
            best = minf(best, t)
    return best

## Saved/built-in track data through Track DNA compile (no meshes, no terrain bake).
static func from_data(data: Dictionary, kind := "") -> NitroTrackGeometry:
    var view := CompiledView.new(data)
    if not view.ok:
        push_error("NitroTrackAdapters.from_data: Track DNA rejected %s: %s" % [str(data.get("id", "?")), str(view.errors)])
        return null
    var g := from_track(view, kind if kind != "" else data_kind(data))
    g.source_key = source_key(data)
    g.nominal_width_m = float(data.get("width_m", g.nominal_width_m))
    return g

static func from_file(path: String, kind := "") -> NitroTrackGeometry:
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
    if not (raw is Dictionary):
        push_error("NitroTrackAdapters.from_file: unreadable track " + path)
        return null
    var kind2 := kind
    if kind2 == "" and path.begins_with("res://tracks/"):
        kind2 = "builtin/" + data_kind(raw)
    return from_data(raw, kind2)

## terrain | tiles | nodes (same rule as NitroTrackEditTools.kind_of, without loading the editor tools).
static func data_kind(data: Dictionary) -> String:
    if not TT.world_of(data).is_empty():
        return "terrain"
    var b: Variant = data.get("builder", null)
    if b is Dictionary and not (b.get("tiles", []) as Array).is_empty():
        return "tiles"
    return "nodes"

# ================================================================== generic polyline sampler

## Uniformly resample a dense polyline with heights through NitroProRoute's own _alloc /
## _finish_geometry (same tangent / curvature definitions). Returns the route and per-station
## source parameter (index of the dense point before each station, for part/segment identity).
static func _route_from_polyline(points: PackedVector2Array, heights: PackedFloat32Array, closed: bool) -> Array:
    var r = PRO_ROUTE.new()
    r.closed = closed
    var m := points.size()
    var arcs := PackedFloat64Array()
    arcs.resize(m + (1 if closed else 0))
    arcs[0] = 0.0
    for i in range(1, arcs.size()):
        arcs[i] = arcs[i - 1] + points[i % m].distance_to(points[i - 1])
    var total: float = arcs[arcs.size() - 1]
    r.length = total
    r.n = maxi(8, int(floor(total / PRO_ROUTE.DS)) + (0 if closed else 1))
    var step := total / float(r.n if closed else r.n - 1)
    r._alloc()
    var src := PackedInt32Array()
    src.resize(r.n)
    var j := 0
    for k in r.n:
        var s := float(k) * step
        while j < arcs.size() - 2 and arcs[j + 1] < s:
            j += 1
        var t := clampf((s - arcs[j]) / maxf(arcs[j + 1] - arcs[j], 0.0001), 0.0, 1.0)
        var a := j % m
        var b := (j + 1) % m
        var c: Vector2 = points[a].lerp(points[b], t)
        r.cx[k] = c.x
        r.cy[k] = c.y
        r.hz[k] = lerpf(heights[a], heights[b], t) if heights.size() == m else 0.0
        src[k] = a
    r._finish_geometry(step)
    return [r, src]

static func _copy_route(g: NitroTrackGeometry, r) -> void:
    g.step = r.step_m()
    g.length = r.length
    g.alloc(r.n)
    for k in r.n:
        g.x[k] = r.cx[k]
        g.z[k] = r.cy[k]
        g.y[k] = r.hz[k]
        g.tx[k] = r.tx[k]
        g.tz[k] = r.ty[k]
        g.kappa[k] = r.kappa[k]

static func _fill_grade(g: NitroTrackGeometry) -> void:
    for k in g.n:
        var a := g.idx(k - 1)
        var b := g.idx(k + 1)
        var run := float(b - a) * g.step if (g.closed or (k > 0 and k < g.n - 1)) else g.step
        if g.closed:
            run = 2.0 * g.step
        g.grade[k] = (g.y[b] - g.y[a]) / maxf(run, 1.0e-4)

static func _median(v: PackedFloat32Array) -> float:
    if v.is_empty():
        return 0.0
    var c := v.duplicate()
    c.sort()
    return c[c.size() / 2]

# ================================================================== Drift Park exercises

## Painted exercises of the existing Park (park_layout.gd), unchanged: route (flattened eight with
## its 7 m cone corridor), eight_large (R19), eight_small (R9), donut_left / donut_right (R10).
## The boundary is VIRTUAL (painted, no wall): a breach is an invalid practice run, never a collision.
## The route has a real cone corridor (ROUTE_WIDTH). The eights and donuts have only a painted line;
## their corridor here is a declared analysis parameter (default: the same 7 m training corridor),
## recorded in notes, never painted or placed.
static func from_park_exercise(id: String, corridor_m := -1.0) -> NitroTrackGeometry:
    var e: Dictionary = LAYOUT.exercise(id)
    if e.is_empty():
        push_error("NitroTrackAdapters.from_park_exercise: unknown exercise " + id)
        return null
    var kind := str(e.kind)
    var pts := PackedVector2Array()
    var parts := PackedStringArray()
    var part_of := PackedInt32Array()
    var corridor := corridor_m if corridor_m > 0.0 else LAYOUT.ROUTE_WIDTH
    var corridor_source := "cone corridor (park_layout.ROUTE_WIDTH)" if kind == "route" and corridor_m <= 0.0 \
        else "analysis parameter %.1f m (exercise has a painted line only)" % corridor
    if kind == "donut":
        var centre: Vector2 = e.centre
        var radius: float = e.radius
        var turn := int(e.turn)
        var count := int(ceil(TAU * radius / 0.25))
        for k in count:
            # turn +1 = counter-clockwise seen from above (x east, z south) = LEFT turn.
            var a := -TAU * float(k) / float(count) * float(turn)
            pts.append(centre + Vector2(cos(a), sin(a)) * radius)
            part_of.append(0)
        parts = PackedStringArray(["ring"])
    else:
        var spread: float = LAYOUT.ROUTE_SPREAD if kind == "route" else LAYOUT.EIGHT_SPREAD
        pts = LAYOUT.eight_path(Vector2(e.centre), float(e.radius), spread, 0.25)
        var lobes: Array = e.lobes
        parts = PackedStringArray(["lobe_w", "cross_1", "lobe_e", "cross_2"])
        # Part identity from the construction order of eight_path: west lobe, straight through the
        # crossing, east lobe, straight back through the crossing.
        var state := 0
        for p in pts:
            var on_w := absf(p.distance_to(Vector2(lobes[0])) - float(e.radius)) < 0.02
            var on_e := absf(p.distance_to(Vector2(lobes[1])) - float(e.radius)) < 0.02
            if state == 0 and not on_w:
                state = 1
            elif state == 1 and on_e:
                state = 2
            elif state == 2 and not on_e:
                state = 3
            part_of.append(state)
    var built := _route_from_polyline(pts, PackedFloat32Array(), true)
    var r = built[0]
    var src: PackedInt32Array = built[1]
    var g: NitroTrackGeometry = GEOM.new()
    g.track_id = "nitro_wheelz_park/" + id
    g.title = "Drift Park · " + id
    g.source_kind = "park_exercise"
    g.adapter = "park_layout/pro_route"
    g.road_style = "park"
    g.nominal_width_m = corridor
    g.closed = true
    _copy_route(g, r)
    g.surface_names = PackedStringArray(["park_pad"])
    g.layer_names = parts
    g.segment_names = parts
    g.segment_kind = "part"
    for k in g.n:
        g.left_legal[k] = corridor * 0.5
        g.right_legal[k] = corridor * 0.5
        g.left_hard[k] = GEOM.NO_LIMIT
        g.right_hard[k] = GEOM.NO_LIMIT
        g.left_type[k] = GEOM.B_VIRTUAL
        g.right_type[k] = GEOM.B_VIRTUAL
        g.layer[k] = part_of[src[k]]
        g.segment[k] = part_of[src[k]]
        g.flags[k] |= GEOM.F_IN_ROUTE
    _fill_grade(g)
    g.start_s = 0.0
    g.finish_s = g.length
    g.gates = PackedFloat32Array([0.0])
    g.source_key = _const_key(["park_exercise", id, corridor, e.centre, e.radius, LAYOUT.EIGHT_SPREAD, LAYOUT.ROUTE_SPREAD])
    g.notes.append("virtual corridor: " + corridor_source)
    g.notes.append("flat pad: y = 0 datum (pad asphalt drawn at +0.05 m), no hard boundary on the open pad")
    var outside := 0
    for k in g.n:
        for side in [-1.0, 1.0]:
            var q: Vector2 = g.planar(k) + g.right(k) * side * corridor * 0.5
            if LAYOUT.pad_distance(q) > 0.0:
                outside += 1
    if outside > 0:
        g.notes.append("%d corridor edge points lie outside the paved pad" % outside)
    g.mark_derived_flags()
    return g

# ================================================================== Cargo Crossover V6 (read-only)

## The QA70 Cargo Crossover through NitroProRoute.from_cargo (unchanged). Layer identity is taken
## from the strand, not from a planar lookup: a deck height only applies to stations running ALONG
## a cargo ramp (the upper strand); the lower strand that passes under the tunnel roof stays on the
## ground. (NitroProRoute.from_cargo applies cargo_deck_height by plan position alone, which also
## lifts the lower strand under the roof; that LAB file is left untouched and the difference is
## reported in docs/dev/track_intel/AUDIT.md.)
static func from_cargo() -> NitroTrackGeometry:
    var r = PRO_ROUTE.from_cargo()
    var g: NitroTrackGeometry = GEOM.new()
    g.track_id = r.id
    g.title = r.title
    g.source_kind = "cargo"
    g.adapter = "park_site/pro_route"
    g.road_style = "cargo"
    g.nominal_width_m = SITE.CARGO_ROAD_WIDTH
    g.closed = false
    _copy_route(g, r)
    g.layer_names = PackedStringArray(["ground", "upper"])
    g.surface_names = PackedStringArray(["cargo_paint", "cargo_deck", "cargo_gap"])
    for k in g.n:
        var c := g.planar(k)
        var t := g.tangent(k)
        var on_ramp := -1
        for i in SITE.CARGO_RAMPS.size():
            var ramp: Dictionary = SITE.CARGO_RAMPS[i]
            if absf(t.dot(Vector2(ramp.dir))) < 0.9:
                continue
            var rel: Vector2 = c - Vector2(ramp.start)
            var progress: float = rel.dot(Vector2(ramp.dir))
            if progress < -0.01 or progress > float(ramp.run) + 0.01:
                continue
            if absf(rel.dot(Vector2(-ramp.dir.y, ramp.dir.x))) > float(ramp.width) * 0.5:
                continue
            on_ramp = i
        var aligned_gap := SITE.CARGO_GAP.has_point(c) and absf(t.x) > 0.9
        var deck := SITE.ramp_height(SITE.CARGO_RAMPS[on_ramp], (c - Vector2(SITE.CARGO_RAMPS[on_ramp].start)).dot(Vector2(SITE.CARGO_RAMPS[on_ramp].dir))) if on_ramp >= 0 else 0.0
        g.y[k] = deck
        g.left_legal[k] = r.pl[k]
        g.right_legal[k] = r.pr[k]
        g.left_hard[k] = r.wl[k]
        g.right_hard[k] = r.wr[k]
        var railed: bool = r.wl[k] < r.pl[k]
        g.left_type[k] = GEOM.B_HARD if railed else GEOM.B_SOFT
        g.right_type[k] = GEOM.B_HARD if railed else GEOM.B_SOFT
        var upper := on_ramp >= 0 or aligned_gap
        g.layer[k] = 1 if upper and (deck > 0.05 or aligned_gap) else 0
        g.surface[k] = 2 if aligned_gap else (1 if deck > 0.05 else 0)
        if deck > 0.05 or aligned_gap:
            g.flags[k] |= GEOM.F_DECK
        if (r.flags[k] & PRO_ROUTE.FLAG_JUMP) and absf(t.x) > 0.9:
            g.flags[k] |= GEOM.F_JUMP
    _fill_grade(g)
    g.start_s = r.s_start
    g.finish_s = r.s_finish
    g.gates = r.gates.duplicate()
    for k in g.n:
        var s := g.s_of(k)
        if s >= g.start_s - 1.0e-4 and s <= g.finish_s + 1.0e-4:
            g.flags[k] |= GEOM.F_IN_ROUTE
    g.source_key = _const_key(["cargo", SITE.LAN_LAYOUT_REVISION, SITE.CARGO_ROUTE_IN, SITE.CARGO_ROUTE_OUT, SITE.CARGO_RAMPS])
    g.notes.append("read-only view of the QA70 Cargo Crossover V6; paint 7 m (soft), containers 0.75 m off the paint, rails at the paint on raised road")
    g.notes.append("layer by strand: deck heights only along the ramps; the lower strand under the roof stays at ground level")
    g.route = r
    g.mark_derived_flags()
    return g

# ================================================================== multilevel lab routes

## A multilevel route (layered_route.gd v1, e.g. the Crossover Pass lab) with span and layer identity.
## Legal edge = the painted road half width (frame on_road); barrier spans (bridges, abutments,
## ramps) have a hard face at the edge (crossover_world.gd), elsewhere the edge is soft.
static func from_layered(multilevel: Dictionary, title := "multilevel") -> NitroTrackGeometry:
    var route = LAYERED.new()
    var err: String = route.build(multilevel)
    if not err.is_empty():
        push_error("NitroTrackAdapters.from_layered: " + err)
        return null
    var pts := PackedVector2Array()
    var hs := PackedFloat32Array()
    var span_of := PackedInt32Array()
    for si in route.spans.size():
        var sp: Dictionary = route.spans[si]
        var count := maxi(1, int(ceil(float(sp.length) / 0.25)))
        for j in count:
            var p: Vector3 = Vector3(sp.a).lerp(Vector3(sp.b), float(j) / float(count))
            pts.append(Vector2(p.x, p.z))
            hs.append(p.y)
            span_of.append(si)
    if not route.closed:
        var last: Vector3 = route.spans[-1].b
        pts.append(Vector2(last.x, last.z))
        hs.append(last.y)
        span_of.append(route.spans.size() - 1)
    var built := _route_from_polyline(pts, hs, route.closed)
    var r = built[0]
    var src: PackedInt32Array = built[1]
    var g: NitroTrackGeometry = GEOM.new()
    g.track_id = "multilevel/" + title
    g.title = title
    g.source_kind = "layered"
    g.adapter = "layered_route/pro_route"
    g.road_style = "layered"
    g.nominal_width_m = 2.0 * float(route.half_width)
    g.closed = route.closed
    _copy_route(g, r)
    var layers := PackedStringArray()
    var kinds := PackedStringArray()
    for sp in route.spans:
        g.segment_names.append(str(sp.id))
        if not layers.has(str(sp.layer)):
            layers.append(str(sp.layer))
        if not kinds.has(str(sp.kind)):
            kinds.append(str(sp.kind))
    g.layer_names = layers
    g.surface_names = kinds
    g.segment_kind = "span"
    var barrier_ids := ["west-abutment", "east-abutment", "east-descent", "west-rise"]
    for k in g.n:
        var sp: Dictionary = route.spans[span_of[src[k]]]
        var barrier := str(sp.kind) == "bridge" or str(sp.id) in barrier_ids
        g.left_legal[k] = route.half_width
        g.right_legal[k] = route.half_width
        g.left_hard[k] = route.half_width if barrier else GEOM.NO_LIMIT
        g.right_hard[k] = route.half_width if barrier else GEOM.NO_LIMIT
        g.left_type[k] = GEOM.B_HARD if barrier else GEOM.B_SOFT
        g.right_type[k] = GEOM.B_HARD if barrier else GEOM.B_SOFT
        g.layer[k] = layers.find(str(sp.layer))
        g.segment[k] = span_of[src[k]]
        g.surface[k] = kinds.find(str(sp.kind))
        g.flags[k] |= GEOM.F_IN_ROUTE
        if str(sp.kind) == "bridge":
            g.flags[k] |= GEOM.F_DECK
    _fill_grade(g)
    g.start_s = 0.0
    g.finish_s = g.length
    g.gates = PackedFloat32Array([0.0])
    g.source_key = _const_key(["layered", multilevel])
    g.notes.append("tunnel bore walls are not sampled as hard faces in v1.0 (soft edge, NO_LIMIT hard)")
    g.mark_derived_flags()
    return g
