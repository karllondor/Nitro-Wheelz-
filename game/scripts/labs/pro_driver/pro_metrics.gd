extends RefCounted
class_name NitroProMetrics
## NITRO PRO DRIVER LAB (#157): run metrics from real per-tick telemetry. Definitions and
## acceptance thresholds are fixed in docs/dev/pro_driver/METRICS.md (version below) BEFORE the
## matrix is measured; any change is versioned there with its reason.

const VERSION := "pd-metrics-1.0"
## Drifting = the game's own definition (NitroDriveModel.is_drifting): forward, |angle| >= 10, > 4 m/s.
const DRIFT_DEG := 10.0
const ACCEPT := {
    "SAFE": {"drift_fraction": 0.0, "median_angle": 0.0, "transitions": 0.0},
    "PRO": {"drift_fraction": 0.70, "median_angle": 22.0, "transitions": 0.75},
    "CONTENT": {"drift_fraction": 0.75, "median_angle": 26.0, "transitions": 0.75},
}

static func _pct(values: PackedFloat32Array, q: float) -> float:
    if values.is_empty():
        return 0.0
    var v := values.duplicate()
    v.sort()
    return v[clampi(int(floor(q * float(v.size() - 1) + 0.5)), 0, v.size() - 1)]

static func _r(x: float, d := 0.01) -> float:
    return snappedf(x, d)

static func summarize(s, reason: String) -> Dictionary:
    var race = s.race
    var route: NitroProRoute = s.route
    var plan: NitroProPlan = s.plan
    var ctrl: NitroProController = s.ctrl
    var n: int = s.tel_t.size()
    var dt := 1.0 / 120.0
    var out := {"metrics_version": VERSION, "reason": reason, "course": route.id, "course_kind": route.kind,
        "course_length_m": _r(route.length, 0.1), "car": s.variant, "profile": s.profile.id, "seed": s.seed_value,
        "strategy": s.strategy, "controller": NitroProController.VERSION, "profiles_version": s.profile.version,
        "ticks": n, "run_time_s": _r(s.run_clock, 0.001), "odometer_m": _r(s.odometer, 0.1)}
    # Completion and validity.
    var laps_done := 0
    var valid := false
    if route.kind == "cargo":
        var c: Dictionary = s.result.get("cargo", {})
        valid = reason == "finished" and bool(c.get("valid", false)) and int(c.get("missed", 1)) == 0
        out["cargo_missed_checkpoints"] = int(c.get("missed", -1))
        out["banked_score"] = int(c.get("score", 0))
        out["cargo_time_s"] = _r(float(c.get("time", 0.0)), 0.001)
        out["jump_failures"] = int(race.park.air.failures)
        laps_done = 1 if valid else 0
    else:
        laps_done = (race.lap_splits as Array).size()
        valid = reason == "finished" and bool(race.finished) and laps_done == int(race.laps_total)
        out["banked_score"] = int(race.lap_score)
        var lt: Array = []
        for l in race.lap_splits:
            lt.append(_r(float(l["time"]), 0.001))
        out["lap_times_s"] = lt
    out["laps_done"] = laps_done
    out["laps_total"] = s._laps_total
    out["completed"] = valid
    out["checkpoint_order_valid"] = valid
    # Safety.
    out["contacts"] = s.contacts.size()
    out["contact_events"] = s.contacts.slice(0, 20)
    out["impacts_reported"] = int(race.wall_collision_count) - int(s._impacts_at_start)
    out["recoveries"] = ctrl.recoveries.size()
    out["recovery_events"] = ctrl.recoveries.slice(0, 20)
    var spins := 0
    for r in ctrl.recoveries:
        if str(r.reason) == "spin_angle":
            spins += 1
    out["spins"] = spins
    out["reversals"] = s.reversals
    out["offtrack_m"] = _r(s.offtrack_m, 0.01)
    out["offtrack_s"] = _r(s.offtrack_s, 0.001)
    # Drift on the driftable (planned) segments.
    var zone_m := 0.0
    var drift_m := 0.0
    var angles := PackedFloat32Array()
    var speeds := PackedFloat32Array()
    var beta_err := 0.0
    var beta_cnt := 0
    var lat_err := 0.0
    var near_wall_m := 0.0
    var min_clear := INF
    var min_clear_drift := INF
    var steer_rate_sq := 0.0
    var gas_rate_sq := 0.0
    var steer_flips := 0
    var prev_u := Vector4.ZERO
    var prev_sign := 0.0
    for i in n:
        var v: float = s.tel_v[i]
        var b: float = s.tel_beta[i]
        var z: int = s.tel_zone[i]
        var step := v * dt
        speeds.append(v * 3.6)
        var cl: float = s.tel_clear[i]
        min_clear = minf(min_clear, cl)
        var k := route.index_of_s(s.tel_s[i])
        lat_err += pow(s.tel_n[i] - plan.line_n[k], 2.0)
        var drifting: bool = absf(b) >= DRIFT_DEG and v > 4.0
        if drifting:
            angles.append(absf(b))
        if z == NitroProPlan.ZONE_DRIFT or z == NitroProPlan.ZONE_TRANSITION:
            zone_m += step
            if drifting:
                drift_m += step
            beta_err += pow(b - s.tel_bref[i], 2.0)
            beta_cnt += 1
            min_clear_drift = minf(min_clear_drift, cl)
            if cl < 1.0:
                near_wall_m += step
        var u: Vector4 = s.tel_in[i]
        if i > 0:
            steer_rate_sq += pow((u.x - prev_u.x) / dt, 2.0)
            gas_rate_sq += pow((u.y - prev_u.y) / dt, 2.0)
            var sg := signf(u.x - prev_u.x)
            if sg != 0.0 and prev_sign != 0.0 and sg != prev_sign and absf(u.x - prev_u.x) > 0.002:
                steer_flips += 1
            if sg != 0.0:
                prev_sign = sg
        prev_u = u
    out["driftable_m"] = _r(zone_m, 0.1)
    out["drift_fraction"] = _r(drift_m / zone_m, 0.001) if zone_m > 1.0 else 0.0
    out["drift_time_share"] = _r(float(angles.size()) / maxf(float(n), 1.0), 0.001)
    out["angle_deg"] = {"p10": _r(_pct(angles, 0.1), 0.1), "p50": _r(_pct(angles, 0.5), 0.1),
        "p90": _r(_pct(angles, 0.9), 0.1), "max": _r(_pct(angles, 1.0), 0.1)}
    out["speed_kmh"] = {"p10": _r(_pct(speeds, 0.1), 0.1), "p50": _r(_pct(speeds, 0.5), 0.1),
        "p90": _r(_pct(speeds, 0.9), 0.1), "max": _r(_pct(speeds, 1.0), 0.1),
        "mean": _r(s.odometer / maxf(s.run_clock, 0.001) * 3.6, 0.1)}
    out["beta_tracking_rms_deg"] = _r(sqrt(beta_err / maxf(float(beta_cnt), 1.0)), 0.1)
    out["line_rms_m"] = _r(sqrt(lat_err / maxf(float(n), 1.0)), 0.01)
    out["min_clearance_m"] = _r(min_clear if min_clear < INF else -1.0, 0.001)
    out["min_clearance_drift_m"] = _r(min_clear_drift if min_clear_drift < INF else -1.0, 0.001)
    out["near_wall_drift_m"] = _r(near_wall_m, 0.1)
    out["steer_rate_rms"] = _r(sqrt(steer_rate_sq / maxf(float(n - 1), 1.0)), 0.01)
    out["gas_rate_rms"] = _r(sqrt(gas_rate_sq / maxf(float(n - 1), 1.0)), 0.01)
    out["steer_reversals_per_s"] = _r(float(steer_flips) / maxf(s.run_clock, 0.001), 0.01)
    out.merge(_corner_metrics(s), true)
    # CPU: controller cost separately from frame cost.
    var frames := PackedFloat32Array()
    for f in s.frame_us:
        frames.append(float(f) / 1000.0)
    out["cpu"] = {"controller_tick_us_mean": _r(float(ctrl.stats.tick_us_total) / maxf(float(ctrl.stats.ticks), 1.0), 0.1),
        "controller_tick_us_p95": _r(ctrl.tick_p95_us(), 0.1), "controller_tick_us_max": int(ctrl.stats.tick_us_max),
        "replans": int(ctrl.stats.replans), "replan_us_mean": _r(float(ctrl.stats.plan_us_total) / maxf(float(ctrl.stats.replans), 1.0), 0.1),
        "replan_us_max": int(ctrl.stats.plan_us_max), "rollouts": int(ctrl.stats.rollouts),
        "frame_ms_p50": _r(_pct(frames, 0.5), 0.001), "frame_ms_p95": _r(_pct(frames, 0.95), 0.001),
        "plan_build_ms": _r(plan.plan_ms, 0.1)}
    # Acceptance (showcase): clean, complete, valid, plus profile-specific drift quality.
    var acc: Dictionary = ACCEPT.get(s.profile.id, ACCEPT.PRO)
    var clean: bool = valid and s.contacts.is_empty() and int(out.impacts_reported) == 0 and ctrl.recoveries.is_empty() \
        and s.offtrack_m <= 0.0 and s.reversals == 0 and int(out.get("jump_failures", 0)) == 0
    var reasons: Array[String] = []
    if not valid:
        reasons.append("incomplete_or_invalid:" + reason)
    if not s.contacts.is_empty() or int(out.impacts_reported) > 0:
        reasons.append("contact")
    if not ctrl.recoveries.is_empty():
        reasons.append("recovery")
    if s.offtrack_m > 0.0:
        reasons.append("offtrack")
    if s.reversals > 0:
        reasons.append("reversal")
    if int(out.get("jump_failures", 0)) > 0:
        reasons.append("short_jump")
    var style_ok := true
    if float(acc.drift_fraction) > 0.0 and zone_m > 1.0:
        if float(out.drift_fraction) < float(acc.drift_fraction):
            style_ok = false
            reasons.append("drift_fraction<%.2f" % float(acc.drift_fraction))
        if float(out.angle_deg.p50) < float(acc.median_angle):
            style_ok = false
            reasons.append("median_angle<%.0f" % float(acc.median_angle))
        if int(out.transitions_planned) > 0 and float(out.transition_success) < float(acc.transitions):
            style_ok = false
            reasons.append("transitions<%.2f" % float(acc.transitions))
    out["clean"] = clean
    out["accepted"] = clean and style_ok
    out["reject_reasons"] = reasons
    out["human_visual_review"] = "REQUIRED"
    return out

## Per-corner clipping and transition timing from the telemetry.
static func _corner_metrics(s) -> Dictionary:
    var route: NitroProRoute = s.route
    var plan: NitroProPlan = s.plan
    var errs := PackedFloat32Array()
    var inner := PackedFloat32Array()
    for c in plan.corners:
        var apex_s := float(c.s_apex)
        var best := INF
        var at_n := 0.0
        for i in s.tel_s.size():
            var d := absf(route.ds_between(apex_s, s.tel_s[i]))
            if d <= 3.0:
                var e := absf(s.tel_n[i] - plan.line_n[int(c.apex)])
                if e < best:
                    best = e
                    at_n = s.tel_n[i]
        if best < INF:
            errs.append(best)
            var k := int(c.apex)
            var inner_wall: float = route.wr[k] if int(c.dir) > 0 else route.wl[k]
            inner.append(inner_wall - absf(at_n))
    # Transitions: planned sign changes of the reference; success = the car's angle changes side
    # and reaches half of the new reference within the zone + 1 s.
    var planned := 0
    var ok := 0
    var times := PackedFloat32Array()
    var i := 0
    var nt: int = s.tel_t.size()
    while i < nt:
        if s.tel_zone[i] == NitroProPlan.ZONE_TRANSITION:
            var j := i
            while j < nt and s.tel_zone[j] == NitroProPlan.ZONE_TRANSITION:
                j += 1
            var target: float = s.tel_bref[mini(j, nt - 1)]
            var start_sign := signf(s.tel_beta[i])
            if absf(target) > 8.0 and signf(target) != start_sign:
                planned += 1
                var limit := mini(nt, j + 120)
                for q in range(i, limit):
                    if signf(s.tel_beta[q]) == signf(target) and absf(s.tel_beta[q]) >= absf(target) * 0.5:
                        ok += 1
                        times.append(s.tel_t[q] - s.tel_t[i])
                        break
            i = j
        else:
            i += 1
    return {"clip_error_m_mean": _r(_mean(errs), 0.01), "clip_error_m_max": _r(_pct(errs, 1.0), 0.01),
        "apex_inner_gap_m_mean": _r(_mean(inner), 0.01), "corners": plan.corners.size(),
        "transitions_planned": planned, "transitions_ok": ok,
        "transition_success": _r(float(ok) / float(planned), 0.001) if planned > 0 else 1.0,
        "transition_time_s_p50": _r(_pct(times, 0.5), 0.001)}

static func _mean(v: PackedFloat32Array) -> float:
    if v.is_empty():
        return 0.0
    var a := 0.0
    for x in v:
        a += x
    return a / float(v.size())
