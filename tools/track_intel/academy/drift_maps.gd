extends SceneTree
## #160 Phase C - closed-loop drift maps and figure-eight transitions (isolated, read-only probes).
## The academy drift controller (game/scripts/track_intel/academy/nti_drift_controller.gd) drives a NEW
## drive model per run with real inputs only, stepped exactly like race.gd on the flat Park pad (two
## model.step(dt/2) per 120 Hz tick). Car setups are made the game's way: NitroCarCatalog.configure_model,
## then - for the REF LAB options - the same arithmetic as nti_vehicle_setup.gd apply() (KAIJU #149 patch,
## stance grip factors, steering-kit lock) applied here by hand, because that code only runs on a
## reference track. Nothing in the game is changed.
##  1. gains: per car a seeded random search + refinement on two held circles and the Park's large eight
##     (stock setup), refined again for every other setup - the controller is tuned like a driver
##     learns a car, the car is never tuned for the controller;
##  2. map: held-drift targets angle 10..50 deg x radius 8..48 m, both directions -> achieved speed,
##     angle, radius, errors, spin;
##  3. eights: the Park's own figure-eight lines (large R19, small R9), 3 laps -> per transition time with
##     |angle| < 5 deg, angle swing, speed kept, lateral error, spin;
##  4. every run twice: identical trace hash (repeatability).
## Run: godot --headless --path game --script <abs>/tools/track_intel/academy/drift_maps.gd -- <out_dir> [--quick] [--cars a,b] [--setups x,y]
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const CATALOG = preload("res://scripts/vehicles/car_catalog.gd")
const SETUP = preload("res://scripts/track_intel/reference/nti_vehicle_setup.gd")
const STANCE = preload("res://scripts/track_intel/reference/nti_ref_stance.gd")
const CTRL = preload("res://scripts/track_intel/academy/nti_drift_controller.gd")
const LAYOUT = preload("res://scripts/park/park_layout.gd")
const TICK := 1.0 / 120.0
const SPIN_DEG := 115.0
const VERSION := "academy-drift-maps-1"

const CARS := [
    {"id": "lada_red", "variant": "red", "patch": {}},
    {"id": "kitsune", "variant": "a86_kitsune", "patch": {}},
    {"id": "kaiju_before", "variant": "a86_kaiju", "patch": SETUP.KAIJU_ZERO},
    {"id": "kaiju_after_149", "variant": "a86_kaiju", "patch": SETUP.KAIJU_PATCH},
]
## Steering kits and tyre fitments the REF LAB offers (stance values are clamped by nti_ref_stance.sanitize).
const SETUPS := [
    {"id": "stock", "stance": {}},
    {"id": "odessa_cnc", "stance": {"steering_kit": "odessa_cnc"}},
    {"id": "wisefab", "stance": {"steering_kit": "wisefab_angle"}},
    {"id": "tyre_grip", "stance": {"camber_front": -3.0, "camber_rear": -3.0, "spacer_mm_front": 20, "spacer_mm_rear": 20}},
    {"id": "tyre_loose_rear", "stance": {"camber_front": -3.0, "camber_rear": -7.0, "spacer_mm_front": 20, "spacer_mm_rear": 0}},
    {"id": "wisefab_tyre_grip", "stance": {"steering_kit": "wisefab_angle", "camber_front": -3.0, "camber_rear": -3.0, "spacer_mm_front": 20, "spacer_mm_rear": 20}},
]

func _initialize() -> void:
    _run.call_deferred()

func _arg(n: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(n)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

## The car exactly as the REF LAB would set it up (nti_vehicle_setup.gd apply(), by hand).
func make_model(car: Dictionary, setup: Dictionary):
    var m = DRIVE.new()
    CATALOG.configure_model(m, str(car.variant))
    if not (car.patch as Dictionary).is_empty():
        m.apply_profile(car.patch)
    var data: Dictionary = CATALOG.ref_stance_model(str(car.variant))
    var st: Dictionary = STANCE.sanitize(setup.stance, data)
    var front: float = STANCE.grip_factor("front", st, data)
    var rear: float = STANCE.grip_factor("rear", st, data)
    m.front_grip *= front
    m.rear_grip *= rear
    m.rear_slide_grip *= rear
    var add: Dictionary = STANCE.kit_lock_add(str(st["steering_kit"]))
    m.steer_lock_rest_deg += float(add["rest"])
    m.steer_lock_mid_deg += float(add["mid"])
    m.steer_lock_high_deg += float(add["high"])
    return {"model": m, "stance": st, "grip_front": snappedf(front, 0.0001), "grip_rear": snappedf(rear, 0.0001), "lock_add": add}

func fingerprint(made: Dictionary, car: Dictionary, setup: Dictionary) -> Dictionary:
    var m = made.model
    var t := {}
    for k in DRIVE.TUNABLE + DRIVE.OPTIONAL_SLIDE_TUNABLES:
        t[k] = snappedf(float(m.get(k)), 0.000001)
    var d := {"car": car.id, "variant": car.variant, "setup": setup.id, "stance": made.stance, "grip_front": made.grip_front,
        "grip_rear": made.grip_rear, "physics_mode": CATALOG.physics_mode(), "tunables": t,
        "drive_model_sha256": FileAccess.get_file_as_string("res://scripts/driving/drive_model.gd").sha256_text(),
        "controller_sha256": FileAccess.get_file_as_string("res://scripts/track_intel/academy/nti_drift_controller.gd").sha256_text(),
        "version": VERSION, "engine": Engine.get_version_info().string}
    d["hash"] = JSON.stringify(d, "", true).sha256_text()
    return d

func circle(radius: float, side: float) -> PackedVector2Array:
    # starts at the origin heading north; side -1 = left (centre west), +1 = right (centre east)
    var c := Vector2(radius * side, 0.0)
    var n: int = maxi(48, int(ceil(TAU * radius / 0.75)))
    var pts := PackedVector2Array()
    var a0: float = (Vector2.ZERO - c).angle()
    for k in range(n):
        pts.append(c + Vector2.from_angle(a0 + side * TAU * float(k) / float(n)) * radius)
    return pts

## One closed-loop run. Returns the per-tick arrays and a 30 Hz trace.
func drive(car: Dictionary, setup: Dictionary, gains: Dictionary, path: PackedVector2Array, start_heading: float,
        v0: float, seconds: float, beta_deg: float, profile := "PRO") -> Dictionary:
    var made: Dictionary = make_model(car, setup)
    var m = made.model
    var c = CTRL.new()
    c.set_profile(profile)
    c.gains = gains.duplicate()
    c.beta_target_deg = beta_deg
    c.set_path(path, true)
    m.reset(path[0], start_heading)
    m.velocity = m.forward() * v0
    var full := {"t": PackedFloat32Array(), "v": PackedFloat32Array(), "beta": PackedFloat32Array(), "k": PackedFloat32Array(),
        "lat": PackedFloat32Array(), "sigma": PackedFloat32Array(), "s": PackedFloat32Array(), "x": PackedFloat32Array(), "z": PackedFloat32Array()}
    var rows := []
    var spin := false
    var t := 0.0
    var prev_dir: float = m.velocity.angle()
    var n := int(round(seconds / TICK))
    for i in range(n):
        var u: Dictionary = c.update(m, TICK)
        m.step(TICK * 0.5, u.steer, u.gas, u.brake, u.handbrake)
        m.step(TICK * 0.5, u.steer, u.gas, u.brake, u.handbrake)
        t += TICK
        var v: float = m.speed_mps()
        var dir: float = m.velocity.angle() if v > 0.3 else prev_dir
        var k: float = wrapf(dir - prev_dir, -PI, PI) / TICK / maxf(v, 0.5)
        prev_dir = dir
        if absf(m.drift_angle) >= SPIN_DEG:
            spin = true
        full.t.append(t); full.v.append(v); full.beta.append(m.drift_angle); full.k.append(k)
        full.lat.append(float(c.last.get("lat", 0.0))); full.sigma.append(float(c.last.get("sigma", 0.0))); full.s.append(c.s)
        full.x.append(m.position.x); full.z.append(m.position.y)
        if i % 4 == 0:
            rows.append([snappedf(t, 0.001), snappedf(m.position.x, 0.01), snappedf(m.position.y, 0.01), snappedf(v, 0.01),
                snappedf(m.drift_angle, 0.1), snappedf(float(c.last.get("lat", 0.0)), 0.01), snappedf(u.steer, 0.001), snappedf(u.gas, 0.001), u.handbrake])
    return {"full": full, "rows": rows, "spin": spin, "hash": JSON.stringify(rows).sha256_text(), "fingerprint": fingerprint(made, car, setup)}

func _stats(full: Dictionary, t0: float, t1: float, sigma: float) -> Dictionary:
    var vs := []; var bs := []; var ks := []; var ls := []
    for i in range(full.t.size()):
        if full.t[i] >= t0 and full.t[i] <= t1:
            vs.append(full.v[i]); bs.append(-sigma * full.beta[i]); ks.append(sigma * full.k[i]); ls.append(full.lat[i])
    var mean := func(a: Array) -> float:
        var s := 0.0
        for x in a: s += x
        return s / maxf(1.0, a.size())
    var sd := func(a: Array, mu: float) -> float:
        var s := 0.0
        for x in a: s += (x - mu) * (x - mu)
        return sqrt(s / maxf(1.0, a.size()))
    var rms := func(a: Array) -> float:
        var s := 0.0
        for x in a: s += x * x
        return sqrt(s / maxf(1.0, a.size()))
    var v: float = mean.call(vs); var b: float = mean.call(bs); var k: float = mean.call(ks)
    return {"v_mps": snappedf(v, 0.01), "beta_deg": snappedf(b, 0.1), "beta_sd_deg": snappedf(sd.call(bs, b), 0.1),
        "radius_m": snappedf(1.0 / k, 0.1) if k > 1e-4 else -1.0, "lat_rms_m": snappedf(rms.call(ls), 0.01), "v_sd": snappedf(sd.call(vs, v), 0.01)}

func held_circle(car: Dictionary, setup: Dictionary, gains: Dictionary, radius: float, beta: float, side: float) -> Dictionary:
    var v0: float = clampf(sqrt(6.0 * radius), 8.0, 18.0)
    var r: Dictionary = drive(car, setup, gains, circle(radius, side), 0.0, v0, 16.0, beta)
    var st := _stats(r.full, 10.0, 16.0, side)
    var ok: bool = (not r.spin) and absf(float(st.beta_deg) - beta) <= 4.0 and float(st.radius_m) > 0.0 \
        and absf(float(st.radius_m) - radius) <= 0.15 * radius and float(st.beta_sd_deg) <= 3.0 and float(st.lat_rms_m) <= 1.5
    st.merge({"target_beta_deg": beta, "target_radius_m": radius, "side": "left" if side < 0 else "right", "spin": r.spin, "held": ok,
        "hash": r.hash})
    return {"stats": st, "run": r}

func _score(st: Dictionary) -> float:
    if bool(st.spin):
        return 1e6
    return absf(float(st.beta_deg) - float(st.target_beta_deg)) + 2.0 * float(st.beta_sd_deg) \
        + 25.0 * absf(float(st.radius_m) - float(st.target_radius_m)) / float(st.target_radius_m) * (1.0 if float(st.radius_m) > 0 else 10.0) \
        + 3.0 * float(st.lat_rms_m)

const SPACE := {"kg": [0.01, 0.06], "ig": [0.0, 0.05], "dg": [0.0, 0.01], "g_ff": [0.4, 1.0], "ks": [2.0, 10.0], "is": [0.0, 8.0],
    "s_ff": [0.0, 0.5], "alat": [4.0, 10.0], "kv": [0.1, 0.5], "kbrake": [0.1, 0.4], "k_y": [0.005, 0.03], "k_course": [0.0, 1.2],
    "lookahead_s": [0.2, 0.6], "entry_s": [0.15, 0.45]}

func _sample(rng: RandomNumberGenerator, around: Dictionary, spread: float) -> Dictionary:
    var g := {}
    for k in SPACE:
        var lo: float = SPACE[k][0]
        var hi: float = SPACE[k][1]
        if around.is_empty():
            g[k] = snappedf(rng.randf_range(lo, hi), 0.0001)
        else:
            g[k] = snappedf(clampf(float(around[k]) + rng.randf_range(-1.0, 1.0) * spread * (hi - lo), lo, hi), 0.0001)
    return g

## Tuning set: two held circles (left R12 / 20 deg, right R24 / 30 deg) and the Park's large eight (PRO).
func _tune_score(car: Dictionary, setup: Dictionary, g: Dictionary) -> float:
    var sc: float = _score(held_circle(car, setup, g, 12.0, 20.0, -1.0).stats) + _score(held_circle(car, setup, g, 24.0, 30.0, 1.0).stats)
    var ev: Dictionary = eight(car, setup, g, LAYOUT.EIGHT_LARGE_CENTRE, LAYOUT.EIGHT_LARGE_RADIUS, 28.0, "PRO", 26.0)
    if ev.spin:
        return sc + 1e6
    var nd := 0.0
    for tr in ev.transitions:
        nd += float(tr.not_drifting_s) + maxf(0.0, 14.0 - float(tr.new_side_angle_deg)) * 0.1 + maxf(0.0, float(tr.max_lateral_m) - 1.5)
    return sc + nd * 4.0 + float(ev.stats.lat_rms_m) * 6.0 + (0.0 if (ev.transitions as Array).size() >= 2 else 50.0)

## Random search then local refinement (seeded: the same car gives the same gains every run).
func tune(car: Dictionary, setup: Dictionary, quick: bool, start: Dictionary = {}) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(str(car.id) + "/" + str(setup.id))
    var best := {"score": INF, "gains": CTRL.DEFAULT_GAINS.duplicate()}
    var tried := 0
    var cands: Array = []
    if not start.is_empty():
        cands.append(start)
    var n_global: int = 0 if not start.is_empty() else (24 if quick else 70)
    for i in range(n_global):
        cands.append(_sample(rng, {}, 0.0))
    for g in cands:
        var sc := _tune_score(car, setup, g)
        tried += 1
        if sc < float(best.score):
            best = {"score": sc, "gains": g}
    var spread := 0.25
    for round_ in range(2 if quick else 3):
        for i in range(8 if quick else 14):
            var g2 := _sample(rng, best.gains, spread)
            var sc2 := _tune_score(car, setup, g2)
            tried += 1
            if sc2 < float(best.score):
                best = {"score": sc2, "gains": g2}
        spread *= 0.5
    best["grid_size"] = tried
    return best

## Transitions on a Park figure-eight: where the line's turn direction flips, how long the car is not
## drifting (|angle| < 5 deg), the swing reached on the new side within 2 s, speed kept, lateral error.
func eight(car: Dictionary, setup: Dictionary, gains: Dictionary, centre: Vector2, radius: float, beta: float, profile: String, max_s := 90.0) -> Dictionary:
    var path: PackedVector2Array = LAYOUT.eight_path(centre, radius, LAYOUT.EIGHT_SPREAD, 0.75)
    var h0: float = atan2(path[1].x - path[0].x, -(path[1].y - path[0].y))
    var lap: float = 0.0
    for i in range(path.size()):
        lap += path[i].distance_to(path[(i + 1) % path.size()])
    var v0: float = clampf(sqrt(6.0 * radius), 8.0, 16.0)
    var seconds: float = clampf(3.0 * lap / maxf(v0, 6.0) + 4.0, 20.0, max_s)
    var r: Dictionary = drive(car, setup, gains, path, h0, v0, seconds, beta, profile)
    var f: Dictionary = r.full
    var trans := []
    for i in range(1, f.t.size()):
        if f.sigma[i] != f.sigma[i - 1] and f.sigma[i - 1] != 0.0 and f.t[i] > 3.0:
            var sig: float = f.sigma[i]
            var t0: float = f.t[i]
            var no_drift := 0.0
            var swing := 0.0
            var vmin: float = f.v[i]
            var latmax := 0.0
            for j in range(i, f.t.size()):
                if f.t[j] > t0 + 2.0:
                    break
                if absf(f.beta[j]) < 5.0:
                    no_drift += TICK
                swing = maxf(swing, -sig * f.beta[j])
                vmin = minf(vmin, f.v[j])
                latmax = maxf(latmax, absf(f.lat[j]))
            trans.append({"t_s": snappedf(t0, 0.01), "to": "left" if sig < 0 else "right", "not_drifting_s": snappedf(no_drift, 0.01),
                "new_side_angle_deg": snappedf(swing, 0.1), "speed_kept": snappedf(vmin / maxf(f.v[i], 0.1), 0.01),
                "max_lateral_m": snappedf(latmax, 0.01)})
    var smooth := 0
    for tr in trans:
        if float(tr.not_drifting_s) <= 0.8 and float(tr.new_side_angle_deg) >= 0.5 * beta and float(tr.speed_kept) >= 0.6 and float(tr.max_lateral_m) <= 3.0:
            smooth += 1
    var lat_all := 0.0
    for i in range(f.t.size()):
        if f.t[i] > 3.0:
            lat_all = maxf(lat_all, absf(f.lat[i]))
    return {"eight": "R%d" % int(radius), "profile": profile, "beta_target_deg": beta, "seconds": snappedf(seconds, 0.1), "lap_m": snappedf(lap, 0.1),
        "spin": r.spin, "transitions": trans, "smooth_transitions": smooth, "max_lateral_after_entry_m": snappedf(lat_all, 0.01),
        "stats": _stats(f, 3.0, seconds, 0.0), "hash": r.hash, "rows": r.rows}

func _run() -> void:
    var a := OS.get_cmdline_user_args()
    var out: String = a[0]
    var quick := "--quick" in a
    var only_cars: Array = _arg("--cars", "").split(",", false)
    var only_setups: Array = _arg("--setups", "").split(",", false)
    DirAccess.make_dir_recursive_absolute(out)
    var index := {"version": VERSION, "quick": quick, "runs": {}}
    var betas := [15.0, 30.0, 45.0] if quick else [10.0, 20.0, 30.0, 40.0, 50.0]
    var radii := [10.0, 20.0, 40.0] if quick else [8.0, 12.0, 16.0, 24.0, 32.0, 48.0]
    var base_gains := {}   # per car: the stock tuning seeds the refinement of every other setup
    for car in CARS:
        if not only_cars.is_empty() and not only_cars.has(car.id):
            continue
        for setup in SETUPS:
            if not only_setups.is_empty() and not only_setups.has(setup.id):
                continue
            var t0 := Time.get_ticks_msec()
            var tuned: Dictionary = tune(car, setup, quick, base_gains.get(car.id, {}))
            if not base_gains.has(car.id):
                base_gains[car.id] = tuned.gains
            var g: Dictionary = tuned.gains
            var map := []
            var traces := {}
            var held := 0
            for side in [-1.0, 1.0]:
                for rr in radii:
                    for bb in betas:
                        var hc: Dictionary = held_circle(car, setup, g, rr, bb, side)
                        map.append(hc.stats)
                        if bool(hc.stats.held):
                            held += 1
            var eights := []
            for prof in ["SAFE", "PRO", "CONTENT"]:
                var pr: Dictionary = CTRL.PROFILES[prof]
                for e in [[LAYOUT.EIGHT_LARGE_CENTRE, LAYOUT.EIGHT_LARGE_RADIUS], [LAYOUT.EIGHT_SMALL_CENTRE, LAYOUT.EIGHT_SMALL_RADIUS]]:
                    var ev: Dictionary = eight(car, setup, g, e[0], e[1], float(pr.beta_deg), prof)
                    traces["eight_%s_%s" % [ev.eight, prof]] = ev.rows
                    ev.erase("rows")
                    eights.append(ev)
            # repeatability: the first map run and the PRO large eight again, independently
            var rep_ok: bool = held_circle(car, setup, g, radii[0], betas[0], -1.0).stats.hash == map[0].hash
            var e2: Dictionary = eight(car, setup, g, LAYOUT.EIGHT_LARGE_CENTRE, LAYOUT.EIGHT_LARGE_RADIUS, float(CTRL.PROFILES["PRO"].beta_deg), "PRO")
            for ev in eights:
                if ev.eight == "R19" and ev.profile == "PRO":
                    rep_ok = rep_ok and ev.hash == e2.hash
            var key: String = "%s__%s" % [car.id, setup.id]
            var fp: Dictionary = make_model(car, setup)
            var summary := {"car": car.id, "setup": setup.id, "fingerprint": fingerprint(fp, car, setup), "gains": g, "tune_score": snappedf(float(tuned.score), 0.01),
                "tune_grid": tuned.grid_size, "map": map, "held_targets": held, "targets": map.size(), "eights": eights, "repeat_identical": rep_ok}
            var f := FileAccess.open(out.path_join(key + ".json"), FileAccess.WRITE)
            f.store_string(JSON.stringify(summary, " "))
            f.close()
            var f2 := FileAccess.open(out.path_join(key + "_eight_traces.json"), FileAccess.WRITE)
            f2.store_string(JSON.stringify(traces))
            f2.close()
            var smooth := 0
            var ntr := 0
            var spins := 0
            for ev in eights:
                smooth += int(ev.smooth_transitions)
                ntr += (ev.transitions as Array).size()
                if ev.spin:
                    spins += 1
            index.runs[key] = {"held": held, "targets": map.size(), "eight_smooth": smooth, "eight_transitions": ntr, "eight_spins": spins,
                "repeat_identical": rep_ok, "fingerprint": str(summary.fingerprint.hash), "ms": Time.get_ticks_msec() - t0}
            print("MAP %s held %d/%d eights smooth %d/%d spins %d repeat %s %d ms" % [key, held, map.size(), smooth, ntr, spins, rep_ok, Time.get_ticks_msec() - t0])
    var fi := FileAccess.open(out.path_join("index.json"), FileAccess.WRITE)
    fi.store_string(JSON.stringify(index, " "))
    fi.close()
    print("MAPS DONE")
    quit()
