extends "drift_maps.gd"
## #160 Phase C stage 2 - the drift controller drives the five Academy exercises (layout v2) with REAL inputs
## (steer / gas / brake / handbrake through drive_model.step, nothing else touched) and is judged by the same
## VIRTUAL boundary the LAB overlay uses (nti_academy_boundary.gd). VIRTUAL WALL CLIP: closest approach of the
## car body to the virtual wall, target 0.25-1.0 m, never over it (no contact).
##
## Run: godot --headless --path game --script <abs>/tools/track_intel/academy/academy_drive.gd -- \
##        --maps <dir with drift_maps outputs> --out <dir> [--cars a,b] [--setups stock,wisefab] [--profiles SAFE,PRO,CONTENT]
## Deterministic (fixed tick, no randomness): the output hash repeats.

const BOUNDARY = preload("res://scripts/track_intel/academy/nti_academy_boundary.gd")
const ACADEMY_LAYOUT := "res://scripts/track_intel/academy/academy_layout.json"
const LEAD_M := 35.0
const RUNOUT_M := 25.0
const HALF_LEN := 2.05      # car body half length / width used by the boundary (KAIJU / A86 class at race scale)
const HALF_WID := 0.88

func _initialize() -> void:
    _go.call_deferred()

func _gains_for(dir: String, car_id: String, setup_id: String) -> Dictionary:
    var p := dir.path_join("%s__%s.json" % [car_id, setup_id])
    var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
    return (d.gains as Dictionary) if d is Dictionary and d.has("gains") else CTRL.DEFAULT_GAINS.duplicate()

func _envelope(dir: String, car_id: String, setup_id: String) -> float:
    var p := dir.path_join("%s__%s.json" % [car_id, setup_id])
    var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
    var best := 0.0
    if d is Dictionary:
        for r in d.get("map", []):
            if not bool(r.spin) and float(r.beta_sd_deg) <= 3.0:
                best = maxf(best, absf(float(r.beta_deg)))
    return best

## lead-in straight + exercise centreline + run-out straight, 0.5 m step
func _drive_path(c: PackedVector2Array) -> PackedVector2Array:
    var out := PackedVector2Array()
    var t0: Vector2 = (c[1] - c[0]).normalized()
    var n_lead := int(LEAD_M / 0.5)
    for k in range(n_lead, 0, -1):
        out.append(c[0] - t0 * 0.5 * k)
    out.append_array(c)
    var t1: Vector2 = (c[c.size() - 1] - c[c.size() - 2]).normalized()
    for k in range(1, int(RUNOUT_M / 0.5) + 1):
        out.append(c[c.size() - 1] + t1 * 0.5 * k)
    return out

## The driver's chosen line: the centreline shifted `offset` metres to the right of travel (ramped in over the
## lead-in), i.e. where it aims to put the car. The judged corridor never moves.
func _line(c: PackedVector2Array, offset: float) -> PackedVector2Array:
    var p := _drive_path(c)
    if absf(offset) < 1e-6:
        return p
    var out := PackedVector2Array()
    var n_lead := int(LEAD_M / 0.5)
    for i in p.size():
        var a: Vector2 = p[maxi(i - 1, 0)]
        var b: Vector2 = p[mini(i + 1, p.size() - 1)]
        var t := (b - a).normalized()
        var w: float = clampf(float(i) / float(n_lead), 0.0, 1.0)
        out.append(p[i] + Vector2(-t.y, t.x) * offset * w * w * (3.0 - 2.0 * w))
    return out

## VIRTUAL WALL CLIP: practice runs like a driver learning the line - after each run the line is moved by the
## measured error between the closest approach and the middle of the window (0.6 m), at most 5 runs. Every run
## is judged; a breach (over the virtual wall) is an INVALID run and is reported, never hidden.
func run_clip(car: Dictionary, setup: Dictionary, gains: Dictionary, e: Dictionary, profile: String, beta: float) -> Dictionary:
    var side: float = float(e.virtual_wall_side)
    var offset := 0.0
    var tries := []
    var r := {}
    for k in range(5):
        r = run_exercise(car, setup, gains, e, profile, beta, offset)
        tries.append({"line_offset_m": snappedf(offset, 0.01), "valid": r.valid, "best_clip_m": r.get("best_clip_m", -1.0),
            "clip_samples": r.get("clip_samples", 0), "breach": r.breach})
        if r.valid and bool(r.get("clip_in_window", false)) and float(r.best_clip_m) <= 1.0:
            break
        var gap: float = float(r.get("best_clip_m", -1.0))
        if not r.valid and not r.breach.is_empty():
            offset -= side * (float(r.breach.get("overshoot_m", 0.3)) + 0.6)
        elif gap >= 0.0:
            offset += side * (gap - 0.6)
    r["practice_runs"] = tries
    return r

func run_exercise(car: Dictionary, setup: Dictionary, gains: Dictionary, e: Dictionary, profile: String, beta: float, offset := 0.0) -> Dictionary:
    var c := PackedVector2Array()
    for p in e.centreline:
        c.append(Vector2(float(p[0]), float(p[1])))
    var path := _line(c, offset)
    var made: Dictionary = make_model(car, setup)
    var m = made.model
    var ctl = CTRL.new()
    ctl.set_profile(profile)
    ctl.gains = gains.duplicate()
    ctl.beta_target_deg = beta
    ctl.set_path(path, false)
    var b = BOUNDARY.new()
    b.setup(c, float(e.width_m), false, int(e.virtual_wall_side))
    var cw: Array = e.get("clip_window_m", [])
    if cw.size() == 2:
        b.clip_window_m = Vector2(float(cw[0]), float(cw[1]))
    var h0 := deg_to_rad(float(e.start_heading_deg))
    m.reset(path[0], h0)
    m.velocity = m.forward() * 9.0
    var t := 0.0
    var started := false
    var finished := false
    var spin := false
    var run_t := 0.0
    var a_sum := 0.0
    var a_max := 0.0
    var v_sum := 0.0
    var n := 0
    var rows := []
    var max_over := -INF
    var i := 0
    while t < 60.0 and not finished:
        var u: Dictionary = ctl.update(m, TICK)
        m.step(TICK * 0.5, u.steer, u.gas, u.brake, u.handbrake)
        m.step(TICK * 0.5, u.steer, u.gas, u.brake, u.handbrake)
        t += TICK
        if absf(m.drift_angle) >= SPIN_DEG:
            spin = true
            break
        var pr: Dictionary = b.project(m.position)
        if not started:
            if float(pr.get("dist", INF)) <= b.half_width and float(pr.get("s", 1e9)) >= 0.8 and float(pr.get("s", 1e9)) <= 7.0:
                started = true
                b.reset(int(pr.index))
        if started:
            run_t += TICK
            var st: Dictionary = b.update(run_t, m.position, m.heading, HALF_LEN, HALF_WID)
            max_over = maxf(max_over, float(st.get("worst_overshoot_m", -INF)))
            a_sum += absf(m.drift_angle)
            a_max = maxf(a_max, absf(m.drift_angle))
            v_sum += m.speed_mps()
            n += 1
            if float(st.get("s", 0.0)) >= b.length() - 0.6:
                finished = true
        if i % 6 == 0:
            rows.append([snappedf(t, 0.01), snappedf(m.position.x, 0.01), snappedf(m.position.y, 0.01), snappedf(m.drift_angle, 0.1), snappedf(m.speed_mps(), 0.01)])
        i += 1
    var r := {"exercise": e.id, "car": car.id, "setup": setup.id, "profile": profile, "beta_target_deg": snappedf(beta, 0.1),
        "finished": finished, "spin": spin, "valid": finished and b.valid and not spin, "breach": b.breach,
        "time_s": snappedf(run_t, 0.01), "mean_angle_deg": snappedf(a_sum / maxf(1.0, n), 0.1), "max_angle_deg": snappedf(a_max, 0.1),
        "mean_speed_kmh": snappedf(v_sum / maxf(1.0, n) * 3.6, 0.1), "max_overshoot_m": snappedf(max_over, 0.01),
        "hash": JSON.stringify(rows).sha256_text(), "trace": rows}
    if int(e.virtual_wall_side) != 0:
        r["best_clip_m"] = snappedf(b.best_clip_m, 0.01) if b.best_clip_m < INF else -1.0
        r["clip_samples"] = b.clip_samples
        r["clip_in_window"] = b.clip_samples > 0 and b.valid and b.best_clip_m >= 0.25 and b.best_clip_m <= 1.0
        r["line_offset_m"] = snappedf(offset, 0.01)
    return r

func _go() -> void:
    var maps := _arg("--maps")
    var out := _arg("--out", "user://academy_drive")
    DirAccess.make_dir_recursive_absolute(out)
    var layout = JSON.parse_string(FileAccess.get_file_as_string(ACADEMY_LAYOUT))
    var car_ids := _arg("--cars", "lada_red,kitsune,kaiju_before,kaiju_after_149").split(",")
    var setup_ids := _arg("--setups", "stock,wisefab").split(",")
    var profiles := _arg("--profiles", "SAFE,PRO,CONTENT").split(",")
    var all := []
    var summary := {}
    for car in CARS:
        if not car.id in car_ids: continue
        for setup in SETUPS:
            if not setup.id in setup_ids: continue
            var gains := _gains_for(maps, car.id, setup.id)
            var env := _envelope(maps, car.id, setup.id)
            for prof in profiles:
                # the profile angle, capped at what this car + setup was measured to hold steadily (no cheating:
                # the target never exceeds the car's own map)
                var beta: float = minf(float(CTRL.PROFILES[prof].beta_deg), maxf(env, 8.0))
                for e in layout.exercises:
                    var r: Dictionary = run_clip(car, setup, gains, e, prof, beta) if int(e.virtual_wall_side) != 0 else run_exercise(car, setup, gains, e, prof, beta)
                    all.append(r)
                    var key := "%s__%s__%s" % [car.id, setup.id, prof]
                    if not summary.has(key): summary[key] = {"valid": 0, "runs": 0, "spins": 0}
                    summary[key].runs += 1
                    summary[key].valid += int(r.valid)
                    summary[key].spins += int(r.spin)
                    print("RUN %s %s %s %-18s %s t=%.1fs angle mean %.1f max %.1f %.0f km/h over %.2f%s" % [car.id, setup.id, prof, e.id,
                        "VALID" if r.valid else ("SPIN" if r.spin else ("INVALID" if r.finished else "DNF")), r.time_s, r.mean_angle_deg,
                        r.max_angle_deg, r.mean_speed_kmh, r.max_overshoot_m, (" clip %.2f m after %d practice run(s)" % [r.best_clip_m, r.practice_runs.size()]) if r.has("best_clip_m") else ""])
    # determinism: the first run repeated
    var again := run_exercise(CARS[0] if "lada_red" in car_ids else CARS[3], SETUPS[0], _gains_for(maps, all[0].car, "stock"), layout.exercises[0], all[0].profile, all[0].beta_target_deg) if not all.is_empty() else {}
    var repeat: bool = not all.is_empty() and again.get("hash", "") == all[0].hash
    var f := FileAccess.open(out.path_join("academy_drive.json"), FileAccess.WRITE)
    var slim := []
    for r in all:
        var s: Dictionary = r.duplicate()
        s.erase("trace")
        slim.append(s)
    f.store_string(JSON.stringify({"version": "academy-drive-1", "layout": "academy_layout.json (v2)", "repeat_identical": repeat,
        "summary": summary, "runs": slim}, " ", true))
    f.close()
    var tf := FileAccess.open(out.path_join("academy_drive_traces.json"), FileAccess.WRITE)
    tf.store_string(JSON.stringify(all))
    tf.close()
    for k in summary:
        print("SUMMARY %s valid %d/%d spins %d" % [k, summary[k].valid, summary[k].runs, summary[k].spins])
    print("REPEAT ", repeat)
    print("ACADEMY DRIVE DONE")
    quit(0)
