extends SceneTree
## #160 Phase C - checks for nti_academy_boundary.gd with the REAL Park figure-eights and the real drive model.
## Run: godot --headless --path game --script <abs>/tools/track_intel/academy/boundary_test.gd
const LAYOUT = preload("res://scripts/park/park_layout.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const CATALOG = preload("res://scripts/vehicles/car_catalog.gd")
var BOUNDARY: GDScript
var checks := 0
var fails := 0

func _initialize() -> void:
    BOUNDARY = load((get_script() as Script).resource_path.get_base_dir() + "/nti_academy_boundary.gd")
    _run.call_deferred()

func ok(cond: bool, what: String) -> void:
    checks += 1
    if not cond: fails += 1
    print(("  ok " if cond else "  FAIL ") + what)

func _naive_s(path: PackedVector2Array, st: PackedFloat32Array, q: Vector2) -> float:
    var best := INF; var bs := 0.0
    for i in range(path.size() - 1):
        var p := Geometry2D.get_closest_point_to_segment(q, path[i], path[i + 1])
        if p.distance_to(q) < best: best = p.distance_to(q); bs = st[i] + path[i].distance_to(p)
    return bs

func _run() -> void:
    # 1) Branch identity through the real figure-eight crossings (both painted eights + the 7 m route).
    for e in [["eight_large", LAYOUT.eight_path(LAYOUT.EIGHT_LARGE_CENTRE, LAYOUT.EIGHT_LARGE_RADIUS, LAYOUT.EIGHT_SPREAD, 0.5), 7.0],
              ["eight_small", LAYOUT.eight_path(LAYOUT.EIGHT_SMALL_CENTRE, LAYOUT.EIGHT_SMALL_RADIUS, LAYOUT.EIGHT_SPREAD, 0.5), 7.0],
              ["route", LAYOUT.route_path(0.5), LAYOUT.ROUTE_WIDTH]]:
        var b = BOUNDARY.new(); b.setup(e[1], e[2], true)
        var naive_jump := 0.0; var prev_naive := 0.0
        var n: int = e[1].size()
        for lap in range(2):
            for i in range(n):
                var q: Vector2 = e[1][i] + Vector2(0.6, -0.4)   # a little off the line
                b.update(float(lap * n + i) * 0.05, q, 0.0, 0.1, 0.1)
                var ns := _naive_s(e[1], b.stations, q)
                if i > 0: naive_jump = maxf(naive_jump, absf(ns - prev_naive))
                prev_naive = ns
        ok(b.max_jump_m < 1.5, "%s: station never jumps at the crossing (max step %.2f m; naive nearest-point would jump %.1f m)" % [e[0], b.max_jump_m, naive_jump])
        ok(b.valid, "%s: driving the painted line stays valid" % e[0])
    # 2) Real drive model through the proposed hairpin (R28, ROAD 12 m) with a simple pure-pursuit at 12 m/s.
    var hp := PackedVector2Array()
    for k in range(61): hp.append(Vector2(0, -k * 0.5))
    for k in range(1, 177):
        var a := PI * float(k) / 176.0
        hp.append(Vector2(-28.0 + 28.0 * cos(a), -30.0 - 28.0 * sin(a)))
    for k in range(1, 61): hp.append(Vector2(-56.0, -30.0 + k * 0.5))
    for case in [["on line", 0.0, true, 12.0], ["2 m right (inside corridor)", 2.0, true, 12.0], ["7 m right (outside)", 7.0, false, 12.0], ["on line, entered too fast (24 m/s)", 0.0, false, 24.0]]:
        var m = DRIVE.new(); CATALOG.configure_model(m, "red")
        m.reset(Vector2(float(case[1]), 0.0), 0.0); m.velocity = m.forward() * float(case[3])
        var b2 = BOUNDARY.new(); b2.setup(hp, 12.0, false, 1)
        var t := 0.0
        for tick in range(120 * 14):
            var pr: Dictionary = b2.project(m.position)
            var tg: Vector2 = pr.get("tangent", Vector2.UP)
            var target: Vector2 = hp[mini(int(pr.get("index", 0)) + 16, hp.size() - 1)] + Vector2(-tg.y, tg.x) * float(case[1])
            var to: Vector2 = (target - m.position).normalized()
            var err: float = wrapf(atan2(to.x, -to.y) - m.heading, -PI, PI)
            var steer: float = clampf(err * 2.2, -1.0, 1.0)
            var gas: float = 0.35 if m.speed_mps() < float(case[3]) else 0.0
            m.step(1.0 / 240.0, steer, gas, 0.0, 0.0); m.step(1.0 / 240.0, steer, gas, 0.0, 0.0)
            t += 1.0 / 120.0
            b2.update(t, m.position, m.heading, 2.08, 0.955)   # LADA RED 4.166 x 1.91 m
            if b2.s > b2.length() - 2.0: break
        var expect_valid: bool = case[2]
        ok(b2.valid == expect_valid, "hairpin %s: run %s%s" % [case[0], "VALID" if b2.valid else "INVALID", "" if b2.valid else " " + JSON.stringify(b2.breach)])
        if b2.valid: ok(b2.s > b2.length() - 3.0, "hairpin %s: reached the exit (s %.1f / %.1f m)" % [case[0], b2.s, b2.length()])
        print("    clip: nearest bumper/corner to the right virtual wall %.2f m, %d ticks inside the 0.25-1.0 m window" % [b2.best_clip_m, b2.clip_samples])
    print("ACADEMY boundary checks %d, failed %d" % [checks, fails])
    print("PASS: academy_boundary" if fails == 0 else "FAIL: academy_boundary")
    quit()
