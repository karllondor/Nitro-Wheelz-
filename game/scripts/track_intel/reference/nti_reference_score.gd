extends RefCounted
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · EXPERIMENTAL "NITRO PRO SCORE" / Reference Score 100.
## A versioned, transparent PROXY of the 2026 judging split (LINE 60 · ANGLE 20 · STYLE 20 =
## initiation 5 + fluidity 10 + commitment 5). It is NOT the judges' score, not a certification and
## not used by the game: production NITRO CLASSIC scoring, progression and saves are untouched.
## Every component below is a stated formula over recorded data; what the proxy cannot see is listed
## in NOT_MODELLED and reported with every score.

const VERSION := "nrs-0.1-experimental"
const SPIN_ANGLE_DEG := 115.0                 # production drift_scorer.gd SPIN_ANGLE
const ANGLE_LOW_DEG := 10.0                   # angle quality 0 at or below
const ANGLE_FULL_DEG := 45.0                  # angle quality 1 at or above
const INIT_FULL_DEG := 35.0                   # sideways at the scoring line
const RISE_GOOD_S := 0.3
const RISE_ZERO_S := 1.5
const STEER_RATE_ZERO := 6.0                  # mean |d steer / dt| (1/s) that scores zero smoothness
const HARD_CONTACT_PENALTY := 2.0             # points per wall contact above 2 m/s
const NOT_MODELLED := [
    "judges' discretion and sector subdivision of long zones",
    "exact zone box dimensions (OZ lengths without a readable box use 12 m, flagged per zone)",
    "initiation cones / 'early' initiation reference",
    "smoke, 'make it look dangerous', proximity in millimetres",
    "corrections ('bobbles') other than steering-rate smoothness",
    "three wheels off, opposite drift, hood/door rules",
    "areas where the judges do not require high angle (not drawn on the maps)"]

static func compute(j) -> Dictionary:
    var zones: Array = []
    var n: int = j.zone_state.size()
    var line_pts := 0.0
    for i in range(n):
        var st: Dictionary = j.zone_state[i]
        var z: Dictionary = j.layout.zones[i]
        var w: float = 60.0 / maxf(1.0, float(n))
        var q: float = float(st["score"]) if st["done"] else 0.0
        line_pts += w * q
        zones.append({"zone": z["id"], "kind": z["kind"], "anchor": z["anchor_point"], "weight": snappedf(w, 0.001),
            "quality": snappedf(q, 0.001), "points": snappedf(w * q, 0.01), "entered": st["entered"],
            "length_estimated": z.get("length_estimated", false)})
    var smp: Array = j.samples
    var angle_q := 0.0
    var colour_ok := 0.0
    var colour_n := 0.0
    var gas_green := 0.0
    var green_n := 0.0
    var steer_rate := 0.0
    var steer_n := 0.0
    var low_angle_m := 0.0
    var v_min := INF
    var v_sum := 0.0
    for k in range(smp.size()):
        var a: Dictionary = smp[k]
        angle_q += clampf((float(a["angle"]) - ANGLE_LOW_DEG) / (ANGLE_FULL_DEG - ANGLE_LOW_DEG), 0.0, 1.0)
        if float(a["angle"]) < 5.0:
            low_angle_m += 1.0
        var c: String = a["colour"]
        if c != "UNKNOWN":
            colour_n += 1.0
            var ok := true
            if c == "GREEN":
                ok = float(a["gas"]) >= 0.6 and float(a["brake"]) < 0.1 and float(a["hand"]) < 0.1
                gas_green += float(a["gas"])
                green_n += 1.0
            elif c == "ORANGE":
                ok = float(a["brake"]) < 0.3 and float(a["hand"]) < 0.3
            if ok:
                colour_ok += 1.0
        v_min = minf(v_min, float(a["speed"]))
        v_sum += float(a["speed"])
        if k > 0:
            var dt: float = float(a["t"]) - float(smp[k - 1]["t"])
            if dt > 0.0001:
                steer_rate += absf(float(a["steer"]) - float(smp[k - 1]["steer"])) / dt
                steer_n += 1.0
    var m: float = maxf(1.0, float(smp.size()))
    var angle_pts: float = 20.0 * angle_q / m if not smp.is_empty() else 0.0
    var init_angle: float = clampf(float(j.init.get("angle_deg", 0.0)) / INIT_FULL_DEG, 0.0, 1.0)
    var rise: float = float(j.init.get("rise_s", -1.0))
    var rise_q: float = 0.0 if rise < 0.0 else clampf(1.0 - (rise - RISE_GOOD_S) / (RISE_ZERO_S - RISE_GOOD_S), 0.0, 1.0)
    var initiation: float = 5.0 * (0.6 * init_angle + 0.4 * rise_q) if j.scoring_started else 0.0
    var smooth_q: float = clampf(1.0 - (steer_rate / maxf(1.0, steer_n)) / STEER_RATE_ZERO, 0.0, 1.0) if steer_n > 0.0 else 0.0
    var map_q: float = colour_ok / colour_n if colour_n > 0.0 else 0.0
    var fluidity: float = 5.0 * smooth_q + 5.0 * map_q
    var throttle_q: float = clampf((gas_green / green_n) / 0.8, 0.0, 1.0) if green_n > 0.0 else 0.0
    var pace_q: float = clampf(v_min / maxf(0.1, v_sum / m) / 0.6, 0.0, 1.0) if not smp.is_empty() else 0.0
    var commitment: float = 2.5 * throttle_q + 2.5 * pace_q
    var style: float = initiation + fluidity + commitment
    var penalty: float = HARD_CONTACT_PENALTY * float(j.hard_contacts)
    var raw_total: float = line_pts + angle_pts + style
    var status := "COMPLETE"
    if not j.scoring_started:
        status = "NOT_STARTED"
    elif j.spin:
        status = "INCOMPLETE_SPIN"
    elif not j.finished:
        status = "NOT_FINISHED"
    var total: float = clampf(raw_total - penalty, 0.0, 100.0) if status == "COMPLETE" else 0.0
    return {"version": VERSION, "experimental": true, "status": status,
        "total": snappedf(total, 0.1), "total_before_status": snappedf(clampf(raw_total - penalty, 0.0, 100.0), 0.1),
        "line": {"points": snappedf(line_pts, 0.01), "max": 60, "zones": zones,
            "formula": "equal weight per official zone; OZ quality = mean over the zone length of clamp(1-(edge_gap-0.5)/2.5); IZ/TG quality = clamp(1-(closest anchor distance-0.5)/2.5); the anchor is the briefing's wheel/bumper, never the car centre"},
        "angle": {"points": snappedf(angle_pts, 0.01), "max": 20, "samples_per_m": 1,
            "formula": "20 x mean over the scoring distance of clamp((|angle|-10)/(45-10))", "max_angle_deg": snappedf(j.max_angle, 0.1),
            "metres_below_5deg": low_angle_m},
        "style": {"points": snappedf(style, 0.01), "max": 20,
            "initiation": {"points": snappedf(initiation, 0.01), "max": 5, "angle_at_scoring_line_deg": snappedf(float(j.init.get("angle_deg", 0.0)), 0.1), "rise_s": snappedf(rise, 0.01),
                "formula": "5 x (0.6 clamp(angle/35) + 0.4 clamp(1-(rise-0.3)/1.2))"},
            "fluidity": {"points": snappedf(fluidity, 0.01), "max": 10, "steering_smoothness": snappedf(smooth_q, 0.001), "accel_decel_adherence": snappedf(map_q, 0.001),
                "formula": "5 x clamp(1 - mean|dsteer/dt|/6) + 5 x share of coloured metres obeying the map (GREEN: gas>=0.6, no brake/handbrake; ORANGE: brake & handbrake < 0.3; RED: free)"},
            "commitment": {"points": snappedf(commitment, 0.01), "max": 5, "throttle_in_green": snappedf(throttle_q, 0.001), "pace_kept": snappedf(pace_q, 0.001),
                "formula": "2.5 x clamp(mean gas in GREEN / 0.8) + 2.5 x clamp((min speed / mean speed) / 0.6)"}},
        "penalties": {"hard_contacts": j.hard_contacts, "contacts": j.contacts, "points": -penalty,
            "formula": "-2 per wall contact above 2 m/s"},
        "spin": j.spin, "scoring_started": j.scoring_started, "finished": j.finished,
        "not_modelled": NOT_MODELLED,
        "disclaimer": "Experimental diagnostic proxy of the published judging split; not the judges' score, not certification, not used by the game."}
