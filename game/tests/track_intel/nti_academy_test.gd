extends SceneTree
## REF LAB 1.4 / #160 Phase C - DRIVER ACADEMY checks.
##   1. layout: 5 exercises, every corridor >= 10 m from the Park's donuts / eights / route / logo / start / access
##      mouths and from every other exercise, >= 6 m from the pad edge line (recomputed here from park_layout.gd,
##      independent of the Python planner)
##   2. the real LAB scene (nti_ref_academy.tscn) on the real Drift Park in free drive: the overlay builds, holds no
##      collision object, the Park's own exercises are still there, TO START uses the Park recovery pattern
##   3. judging with the real car state: centre run VALID, edge run INVALID (breach reported, car never pushed),
##      virtual-wall clip window measured
##   4. the hub: DRIVER ACADEMY button, one entry per exercise, heading REF LAB 1.5 (1.4 until the 1.5 update)
## Run: godot --headless --path game --script res://tests/track_intel/nti_academy_test.gd

const LAYOUT = preload("res://scripts/park/park_layout.gd")
const ACADEMY = preload("res://scripts/track_intel/academy/nti_academy_session.gd")
const SCENE := "res://scenes/labs/nti_ref_academy.tscn"
const HUB_SCENE := "res://scenes/labs/nti_ref_lab_hub.tscn"
const RUNOFF := 10.0
const PAD_EDGE := 6.0
const EDGE_LINE_INSET := 2.2

var checks := 0
var failed := 0

func check(ok: bool, msg: String) -> void:
    checks += 1
    if ok:
        print("  ok ", msg)
    else:
        failed += 1
        print("CHECK FAILED: ", msg)

func _initialize() -> void:
    _run.call_deferred()

static func _pts(e: Dictionary) -> PackedVector2Array:
    var out := PackedVector2Array()
    for p in e.centreline:
        out.append(Vector2(float(p[0]), float(p[1])))
    return out

static func _dist_to_path(q: Vector2, path: PackedVector2Array, closed: bool) -> float:
    var best := INF
    var n := path.size()
    for i in range(n if closed else n - 1):
        var p := Geometry2D.get_closest_point_to_segment(q, path[i], path[(i + 1) % n])
        best = minf(best, q.distance_to(p))
    return best

static func _logo_dist(q: Vector2) -> float:
    var half := Vector2(LAYOUT.LOGO_WIDTH, LAYOUT.LOGO_WIDTH * LAYOUT.LOGO_ASPECT) * 0.5
    var d := (q - LAYOUT.LOGO_CENTRE).abs() - half
    return Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() + minf(maxf(d.x, d.y), 0.0)

func _layout_checks(d: Dictionary) -> void:
    var ex: Array = d.get("exercises", [])
    check(ex.size() == 5, "5 exercises placed (got %d)" % ex.size())
    var ids := []
    for e in ex:
        ids.append(e.id)
    for want in ["sweeper_r56_track", "s_r28_road", "tighten_r40_r16", "hairpin_r28_road", "clip_r20_wall"]:
        check(want in ids, "exercise %s placed" % want)
    var features := [
        ["donut left (cones R+3.5)", func(q): return q.distance_to(LAYOUT.DONUT_LEFT) - (LAYOUT.DONUT_RADIUS + 3.7)],
        ["donut right (cones R+3.5)", func(q): return q.distance_to(LAYOUT.DONUT_RIGHT) - (LAYOUT.DONUT_RADIUS + 3.7)],
        ["eight large", func(q): return _dist_to_path(q, LAYOUT.eight_path(LAYOUT.EIGHT_LARGE_CENTRE, LAYOUT.EIGHT_LARGE_RADIUS, LAYOUT.EIGHT_SPREAD, 1.0), true) - 0.6],
        ["eight small", func(q): return _dist_to_path(q, LAYOUT.eight_path(LAYOUT.EIGHT_SMALL_CENTRE, LAYOUT.EIGHT_SMALL_RADIUS, LAYOUT.EIGHT_SPREAD, 1.0), true) - 0.6],
        ["route 7 m corridor", func(q): return _dist_to_path(q, LAYOUT.route_path(1.0), true) - (LAYOUT.ROUTE_WIDTH * 0.5 + 0.2)],
        ["logo", func(q): return _logo_dist(q)],
        ["player start", func(q): return q.distance_to(LAYOUT.START_POS) - 5.0],
        ["parking access", func(q): return q.distance_to(Vector2(-170, -17)) - 18.0],
        ["service access", func(q): return q.distance_to(Vector2(170, -31)) - 18.0],
        ["cargo access", func(q): return q.distance_to(Vector2(170, 52.5)) - 18.0]]
    var shapes := {}
    for e in ex:
        shapes[e.id] = _pts(e)
    for e in ex:
        var c: PackedVector2Array = shapes[e.id]
        var hw: float = float(e.width_m) * 0.5
        var worst := INF
        var worst_name := ""
        for f in features:
            var m := INF
            for k in range(0, c.size(), 2):
                m = minf(m, float(f[1].call(c[k])) - hw)
            if m < worst:
                worst = m
                worst_name = f[0]
        check(worst >= RUNOFF - 0.3, "%s: %.1f m to the nearest Park feature (%s) >= %.0f m" % [e.id, worst, worst_name, RUNOFF])
        var edge := INF
        for q in c:
            edge = minf(edge, -LAYOUT.pad_distance(q) - EDGE_LINE_INSET - hw)
        check(edge >= PAD_EDGE - 0.3, "%s: %.1f m to the pad edge line >= %.0f m (round-end estimate, conservative)" % [e.id, edge, PAD_EDGE])
        for e2 in ex:
            if e2.id <= e.id:
                continue
            var c2: PackedVector2Array = shapes[e2.id]
            var m2 := INF
            for k in range(0, c.size(), 2):
                m2 = minf(m2, _dist_to_path(c[k], c2, false))
            m2 -= hw + float(e2.width_m) * 0.5
            check(m2 >= RUNOFF - 0.3, "%s <-> %s: %.1f m apart >= %.0f m (own space)" % [e.id, e2.id, m2, RUNOFF])
        check(float(e.min_radius_m) >= 16.0, "%s: min radius %.0f m" % [e.id, float(e.min_radius_m)])
    var sweeper: Array = ex.filter(func(e): return e.id == "sweeper_r56_track")
    check(not sweeper.is_empty() and is_equal_approx(float(sweeper[0].min_radius_m), 56.0), "R56 sweeper kept at R56 with the approved margins")
    var clip: Array = ex.filter(func(e): return e.id == "clip_r20_wall")
    check(not clip.is_empty() and int(clip[0].virtual_wall_side) != 0 and (clip[0].clip_window_m as Array) == [0.25, 1.0],
        "clip exercise: virtual wall on one edge, window 0.25-1.0 m")
    for n in d.get("not_placed", []):
        print("  note NOT PLACED: ", n.label, " (", n.status, ")")

func _count_collision(n: Node) -> int:
    var k := 1 if n is CollisionObject3D or n is CollisionShape3D else 0
    for c in n.get_children():
        k += _count_collision(c)
    return k

func _scene_checks() -> void:
    ProjectSettings.set_setting("nitro/selected_track", LAYOUT.TRACK_PATH)
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting(ACADEMY.SETTING_EXERCISE, "hairpin_r28_road")
    change_scene_to_file(SCENE)
    await scene_changed
    var race = current_scene
    var t0 := Time.get_ticks_msec()
    var session = race.get_node("NTI driver academy")
    while not session.built and Time.get_ticks_msec() - t0 < 90000:
        await process_frame
    check(session.built, "academy overlay built on the Drift Park")
    if not session.built:
        return
    check(race.track is NitroParkTrack, "the track is the real Drift Park")
    check(str(session.exercise().id) == "hairpin_r28_road", "the exercise chosen in the hub is the active one")
    var ov: Node = session.overlay
    check(ov != null and ov.get_child_count() >= 4, "overlay has corridor, edges, start/finish and label (%d parts)" % (ov.get_child_count() if ov else 0))
    check(_count_collision(ov) == 0, "overlay holds no collision object or shape (LAB overlay only)")
    var m = race.model
    var e: Dictionary = session.exercise()
    check(m.position.distance_to(Vector2(e.start[0], e.start[1])) < 0.01 and m.speed_mps() < 0.01, "TO START: the car stands on the start line")
    session.set_physics_process(false)    # the checks below feed the judge tick by tick
    var physics_before := _count_collision(race) - _count_collision(ov)
    for i in session.exercises.size():
        session.select(i)
        var ex: Dictionary = session.exercise()
        var c := _pts(ex)
        var hw: float = float(ex.width_m) * 0.5
        # centre run (kinematic: positions from the centreline, the real judge)
        _feed(session, m, c, 0.0)
        check(session.state == "DONE" and str(session.last_result.verdict) == "VALID", "%s: centre run VALID (%s)" % [ex.id, session.status_text()])
        # edge run: starts on the centre, then 1 m over the left edge from 20 m on -> INVALID with the breach recorded, car untouched by the judge
        session.to_start()
        _feed(session, m, c, -(hw + 1.0), 40)
        check(session.state == "DONE" and str(session.last_result.verdict) == "INVALID" and not (session.last_result.breach as Dictionary).is_empty(),
            "%s: run over the edge INVALID (breach at %s)" % [ex.id, str(session.last_result.get("breach", {}).get("station_m", "-"))])
        if int(ex.virtual_wall_side) != 0:
            session.to_start()
            var side: float = float(ex.virtual_wall_side)
            # body half width 0.9 + 0.6 m gap: the car's outer edge 0.6 m from the virtual wall
            var hwid: float = float(race.track.body_half_width) if race.track.get("body_half_width") else 0.9
            _feed(session, m, c, side * (hw - 0.6 - hwid))
            check(str(session.last_result.verdict) == "VALID" and int(session.last_result.clip_samples) > 0 and absf(float(session.last_result.best_clip_m) - 0.6) < 0.15,
                "%s: clip 0.6 m from the virtual wall counted (best %.2f m, %d samples), VALID" % [ex.id, float(session.last_result.get("best_clip_m", -1)), int(session.last_result.get("clip_samples", 0))])
    check(_count_collision(race) - _count_collision(ov) == physics_before, "no collision object added by any exercise")
    session.select(0)
    check(m.position.distance_to(Vector2(session.exercise().start[0], session.exercise().start[1])) < 0.01, "◀ / ▶ moves the car to the new exercise's start")
    check(str(ProjectSettings.get_setting(ACADEMY.SETTING_EXERCISE, "")) == str(session.exercise().id), "active exercise remembered for this session only (ProjectSettings, not saved)")
    # the Park's own painted exercises are untouched
    check(LAYOUT.exercises().size() >= 4, "Park exercises (donuts, eights, route) still defined: %d" % LAYOUT.exercises().size())

## Drive the judge along the centreline shifted by `offset` m (right of travel positive) at 15 m/s.
func _feed(session, m, c: PackedVector2Array, offset: float, from_i := 0) -> void:
    for i in range(c.size()):
        var a: Vector2 = c[maxi(i - 1, 0)]
        var b: Vector2 = c[mini(i + 1, c.size() - 1)]
        var t := (b - a).normalized()
        var n := Vector2(-t.y, t.x)
        m.position = c[i] + n * (offset if i >= from_i else 0.0)
        m.heading = atan2(t.x, -t.y)
        m.velocity = t * 15.0
        m.drift_angle = 0.0
        session.tick(0.5 / 15.0)
    m.velocity = Vector2.ZERO

func _hub_checks() -> void:
    change_scene_to_file(HUB_SCENE)
    await scene_changed
    await process_frame
    await process_frame
    var hub = current_scene
    # the REF LAB hub's heading, whatever 1.x release this is (1.6 still read "REF LAB 1.5"; 1.7 names itself)
    var heading_ok := false
    var heading_re := RegEx.create_from_string("REF LAB 1\\.\\d+")
    for l in hub.find_children("*", "Label", true, false):
        if heading_re.search((l as Label).text) != null:
            heading_ok = true
    check(heading_ok, "hub heading REF LAB 1.x")
    check(hub.find_child("AcademyButton", true, false) != null, "hub: DRIVER ACADEMY button")
    hub.show_academy()
    await process_frame
    var n := 0
    for e in ACADEMY.load_layout().exercises:
        if hub.find_child("Academy " + str(e.id), true, false) != null:
            n += 1
    check(n == 5, "DRIVER ACADEMY page lists the 5 exercises (%d)" % n)
    hub.back()

func _run() -> void:
    var d := ACADEMY.load_layout()
    _layout_checks(d)
    await _scene_checks()
    await _hub_checks()
    print("NTI checks: %d, failed: %d" % [checks, failed])
    print("PASS: nti_academy_test" if failed == 0 else "FAIL: nti_academy_test")
    quit(0 if failed == 0 else 1)
