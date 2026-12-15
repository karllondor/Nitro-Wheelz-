extends SceneTree
## #160 Phase C - vehicle capability calibration (isolated, read-only probes).
## Each probe builds a NEW drive model and configures it with the game's own
## NitroCarCatalog.configure_model() (the one place the game sets a car up), then
## steps it exactly like race.gd does on the flat Park pad: two model.step(dt/2)
## per 120 Hz tick, constant inputs per phase. Diagnostic start states (reset +
## initial speed) are used ONLY here; nothing in the game is changed.
## KAIJU #149: BEFORE = the game default (optional slide tunables 0), AFTER =
## the exact REF LAB 1.2 patch (nti_vehicle_setup.gd KAIJU_PATCH), never merged.
## Run: godot --headless --path game --script <abs>/tools/track_intel/academy/calibrate.gd -- <out_dir> [--quick]
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const CATALOG = preload("res://scripts/vehicles/car_catalog.gd")
const SETUP = preload("res://scripts/track_intel/reference/nti_vehicle_setup.gd")
const TICK := 1.0 / 120.0
const SPIN_DEG := 115.0   # production drift_scorer.gd SPIN_ANGLE
const VERSION := "academy-calibration-1"
const CARS := [
    {"id": "lada_red", "variant": "red", "patch": {}},
    {"id": "kitsune", "variant": "a86_kitsune", "patch": {}},
    {"id": "kaiju_before", "variant": "a86_kaiju", "patch": {}},
    {"id": "kaiju_after_149", "variant": "a86_kaiju", "patch": SETUP.KAIJU_PATCH},
]

func _initialize() -> void:
    _run.call_deferred()

func _model(car: Dictionary):
    var m = DRIVE.new()
    CATALOG.configure_model(m, str(car.variant))
    if not (car.patch as Dictionary).is_empty():
        m.apply_profile(car.patch)
    return m

func fingerprint(car: Dictionary, m) -> Dictionary:
    var t := {}
    for k in DRIVE.TUNABLE + DRIVE.OPTIONAL_SLIDE_TUNABLES:
        t[k] = snappedf(float(m.get(k)), 0.000001)
    t["drag_knee_mps"] = float(m.get("drag_knee_mps")); t["drag_high_scale"] = float(m.get("drag_high_scale"))
    var real := {}
    if m.real != null:
        real = inst_to_dict(m.real)
    var src := FileAccess.get_file_as_string("res://scripts/driving/drive_model.gd")
    var d := {"car": car.id, "variant": car.variant, "physics_mode": CATALOG.physics_mode(),
        "baseline_physics_forced": CATALOG.baseline_physics_forced(), "surface": "flat Park pad (no grade, no walls)",
        "tunables": t, "real_power": JSON.stringify(real), "drive_model_sha256": src.sha256_text(),
        "calibration_version": VERSION, "engine": Engine.get_version_info().string}
    d["hash"] = JSON.stringify(d, "", true).sha256_text()
    return d

## One probe: phases = [[seconds, steer, gas, brake, handbrake], ...]; returns trace rows at 30 Hz + full-rate arrays.
func probe(car: Dictionary, v0: float, phases: Array) -> Dictionary:
    var m = _model(car)
    m.reset(Vector2.ZERO, 0.0)
    m.velocity = m.forward() * v0
    var rows := []
    var t := 0.0; var k := 0
    var prev_dir: float = m.velocity.angle() if v0 > 0.1 else 0.0
    var spin := false
    var full := {"t": PackedFloat32Array(), "v": PackedFloat32Array(), "beta": PackedFloat32Array(), "wv": PackedFloat32Array(), "yaw": PackedFloat32Array()}
    for ph in phases:
        var n := int(round(float(ph[0]) / TICK))
        for i in range(n):
            m.step(TICK * 0.5, ph[1], ph[2], ph[3], ph[4])
            m.step(TICK * 0.5, ph[1], ph[2], ph[3], ph[4])
            t += TICK; k += 1
            var v: float = m.speed_mps()
            var dir: float = m.velocity.angle() if v > 0.3 else prev_dir
            var wv: float = wrapf(dir - prev_dir, -PI, PI) / TICK
            prev_dir = dir
            var beta: float = m.drift_angle   # degrees (drive_model.gd)
            if absf(beta) >= SPIN_DEG: spin = true
            full.t.append(t); full.v.append(v); full.beta.append(beta); full.wv.append(wv); full.yaw.append(m.yaw_rate)
            if k % 4 == 0:
                rows.append([snappedf(t, 0.001), snappedf(m.position.x, 0.001), snappedf(m.position.y, 0.001), snappedf(m.heading, 0.0001),
                    snappedf(v, 0.001), snappedf(beta, 0.01), snappedf(m.yaw_rate, 0.0001), snappedf(wv, 0.0001), ph[1], ph[2], ph[3], ph[4]])
    return {"rows": rows, "full": full, "spin": spin}

func _window(full: Dictionary, t0: float, t1: float) -> Dictionary:
    var vs := []; var bs := []; var ws := []
    for i in range(full.t.size()):
        if full.t[i] >= t0 and full.t[i] <= t1:
            vs.append(full.v[i]); bs.append(full.beta[i]); ws.append(full.wv[i])
    var mean := func(a: Array) -> float:
        var s := 0.0
        for x in a: s += x
        return s / maxf(1.0, a.size())
    var sd := func(a: Array, mu: float) -> float:
        var s := 0.0
        for x in a: s += (x - mu) * (x - mu)
        return sqrt(s / maxf(1.0, a.size()))
    var v: float = mean.call(vs); var b: float = mean.call(bs); var w: float = mean.call(ws)
    var r: float = v / absf(w) if absf(w) > 1e-4 else INF
    return {"v_mps": snappedf(v, 0.01), "beta_deg": snappedf(b, 0.1), "beta_sd_deg": snappedf(sd.call(bs, b), 0.1),
        "path_rate_rps": snappedf(w, 0.0001), "radius_m": snappedf(r, 0.1) if r < 1e6 else -1.0,
        "a_lat_mps2": snappedf(v * absf(w), 0.01), "v_sd": snappedf(sd.call(vs, v), 0.01)}

func _first_time(full: Dictionary, key: String, cond: Callable) -> float:
    for i in range(full.t.size()):
        if cond.call(full[key][i]): return snappedf(full.t[i], 0.001)
    return -1.0

func calibrate(car: Dictionary, quick: bool) -> Dictionary:
    var res := {"fingerprint": fingerprint(car, _model(car)), "launch": [], "braking": [], "skidpad": [], "drift": [], "transition": [], "recovery": []}
    var traces := {}
    for g in [1.0, 0.5]:
        var p := probe(car, 0.0, [[14.0, 0.0, g, 0.0, 0.0]])
        res.launch.append({"gas": g, "t_50kmh_s": _first_time(p.full, "v", func(v): return v >= 50.0 / 3.6),
            "t_100kmh_s": _first_time(p.full, "v", func(v): return v >= 100.0 / 3.6), "v_at_14s_mps": snappedf(p.full.v[p.full.v.size() - 1], 0.01)})
        traces["launch_g%.1f" % g] = p.rows
    for v0 in [20.0, 27.78]:
        var p2 := probe(car, v0, [[8.0, 0.0, 0.0, 1.0, 0.0]])
        var t_stop := _first_time(p2.full, "v", func(v): return v < 0.3)
        var dist := 0.0
        for row in p2.rows: dist = maxf(dist, -float(row[2]))
        res.braking.append({"v0_mps": v0, "t_stop_s": t_stop, "stop_distance_m": snappedf(dist, 0.1),
            "mean_decel_mps2": snappedf(v0 / t_stop, 0.01) if t_stop > 0 else -1.0})
        traces["brake_v%d" % int(v0)] = p2.rows
    var steers := [0.25, 0.5, 1.0] if quick else [0.25, 0.5, 0.75, 1.0]
    var gases := [0.3, 0.7, 1.0] if quick else [0.3, 0.5, 0.7, 1.0]
    for side in [-1.0, 1.0]:
        for s in steers:
            for g in gases:
                var p3 := probe(car, 12.0, [[20.0, s * side, g, 0.0, 0.0]])
                var w := _window(p3.full, 14.0, 20.0)
                w.merge({"side": "left" if side < 0 else "right", "steer": s, "gas": g, "spin": p3.spin,
                    "steady": (not p3.spin) and float(w.beta_sd_deg) < 3.0 and float(w.v_sd) < 0.4})
                res.skidpad.append(w)
                traces["skidpad_%s_s%.2f_g%.1f" % ["L" if side < 0 else "R", s, g]] = p3.rows
    # Drift: power-over entry (full lock + full gas 0.8 s, a 0.3 s handbrake pull), then hold.
    var holds := [0.0, -0.3] if quick else [0.3, 0.0, -0.3, -0.6]
    var dgas := [0.7, 1.0] if quick else [0.6, 0.8, 1.0]
    for side in [-1.0, 1.0]:
        for hold in holds:
            for g in dgas:
                var phases := [[0.3, side, 1.0, 0.0, 1.0], [0.5, side, 1.0, 0.0, 0.0], [12.0, side * hold, g, 0.0, 0.0]]
                var p4 := probe(car, 15.0, phases)
                var w2 := _window(p4.full, 6.8, 12.8)
                var sustained: bool = (not p4.spin) and absf(float(w2.beta_deg)) >= 14.0 and float(w2.beta_sd_deg) < 6.0
                w2.merge({"side": "left" if side < 0 else "right", "hold_steer": hold, "gas": g, "spin": p4.spin, "sustained": sustained,
                    "state": "SPIN" if p4.spin else ("DRIFT" if sustained else "GRIP/UNSTABLE")})
                res.drift.append(w2)
                traces["drift_%s_h%.1f_g%.1f" % ["L" if side < 0 else "R", hold, g]] = p4.rows
    # Transition (figure-eight flick) and recovery from the best sustained drift of each side.
    for side in [-1.0, 1.0]:
        var best = null
        for d in res.drift:
            if d.sustained and d.side == ("left" if side < 0 else "right"):
                if best == null or absf(float(d.beta_deg)) > absf(float(best.beta_deg)): best = d
        if best == null:
            res.transition.append({"from": "left" if side < 0 else "right", "status": "NO SUSTAINED DRIFT TO START FROM"})
            continue
        var base := [[0.3, side, 1.0, 0.0, 1.0], [0.5, side, 1.0, 0.0, 0.0], [6.0, side * float(best.hold_steer), float(best.gas), 0.0, 0.0]]
        var p5 := probe(car, 15.0, base + [[6.0, -side, float(best.gas), 0.0, 0.0], [6.0, -side * float(best.hold_steer), float(best.gas), 0.0, 0.0]])
        var t_flip := _first_time(p5.full, "t", func(x): return x > 6.8)
        var t_cross := -1.0; var t_settle := -1.0
        var b0 := 0.0   # the drift angle actually held at the flip (this run), not the 12 s map value
        for i in range(p5.full.t.size()):
            if p5.full.t[i] <= 6.8: b0 = p5.full.beta[i]
        for i in range(p5.full.t.size()):
            if p5.full.t[i] < 6.8: continue
            var b: float = p5.full.beta[i]
            if t_cross < 0 and signf(b) == -signf(b0) and absf(b) > 2.0: t_cross = p5.full.t[i]
            if t_cross > 0 and absf(b) >= 0.8 * absf(b0) and signf(b) == -signf(b0): t_settle = p5.full.t[i]; break
        res.transition.append({"from": "left" if side < 0 else "right", "map_beta_deg": best.beta_deg, "beta_at_flip_deg": snappedf(b0, 0.1), "spin": p5.spin,
            "t_beta_sign_change_s": snappedf(t_cross - t_flip, 0.001) if t_cross > 0 else -1.0,
            "t_to_80pct_mirrored_s": snappedf(t_settle - t_flip, 0.001) if t_settle > 0 else -1.0,
            "after": _window(p5.full, 15.0, 18.8)})
        traces["transition_from_%s" % ("L" if side < 0 else "R")] = p5.rows
        var p6 := probe(car, 15.0, base + [[6.0, 0.0, 0.0, 0.0, 0.0]])
        var t_rec := -1.0
        for i in range(p6.full.t.size()):
            if p6.full.t[i] > 6.8 and absf(p6.full.beta[i]) < 5.0: t_rec = p6.full.t[i] - 6.8; break
        res.recovery.append({"from": "left" if side < 0 else "right", "release_all_t_to_beta_below_5deg_s": snappedf(t_rec, 0.001), "spin": p6.spin})
        traces["recovery_from_%s" % ("L" if side < 0 else "R")] = p6.rows
    res["trace_columns"] = ["t", "x", "z", "heading", "v", "beta_deg", "yaw_rate", "path_rate", "steer", "gas", "brake", "handbrake"]
    res["traces_sha256"] = JSON.stringify(traces).sha256_text()
    return {"summary": res, "traces": traces}

func _run() -> void:
    var a := OS.get_cmdline_user_args()
    var out: String = a[0]
    var quick := "--quick" in a
    DirAccess.make_dir_recursive_absolute(out)
    var index := {"version": VERSION, "quick": quick, "cars": {}}
    for car in CARS:
        var t0 := Time.get_ticks_msec()
        var r1 := calibrate(car, quick)
        var r2 := calibrate(car, quick)   # repeatability: a second, independent run
        var same: bool = r1.summary.traces_sha256 == r2.summary.traces_sha256
        r1.summary["repeat_identical"] = same
        var f := FileAccess.open(out + "/%s_summary.json" % car.id, FileAccess.WRITE); f.store_string(JSON.stringify(r1.summary, " ")); f.close()
        var f2 := FileAccess.open(out + "/%s_traces.json" % car.id, FileAccess.WRITE); f2.store_string(JSON.stringify(r1.traces)); f2.close()
        index.cars[car.id] = {"fingerprint": r1.summary.fingerprint.hash, "traces_sha256": r1.summary.traces_sha256, "repeat_identical": same,
            "probes": r1.traces.size(), "ms": Time.get_ticks_msec() - t0}
        print("CAL ", car.id, " probes ", r1.traces.size(), " repeat_identical ", same, " fp ", str(r1.summary.fingerprint.hash).substr(0, 12), " ", Time.get_ticks_msec() - t0, " ms")
    var fi := FileAccess.open(out + "/index.json", FileAccess.WRITE); fi.store_string(JSON.stringify(index, " ")); fi.close()
    print("CAL DONE")
    quit()
