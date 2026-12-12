extends RefCounted
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · ordered event judge for the official reference layouts.
## DIAGNOSTIC ONLY: independent of the production scorer, event judge, progression and saves.
##
## Fed once per physics tick AFTER the race tick (post-state). Everything is ordered along the route:
## the car's station comes from the reference track's ordered progress, zones are evaluated in the
## official order and only within their own station window, gates (scoring start, finish) are
## crossings of an ordered station - never nearest XY - so shared asphalt (Warsaw OZ1 / OZ7, scoring
## start / finish) cannot be confused.
##
## Body points (race scale, from the selected car's catalogue size): bumper centres at +-body half
## length (the production collision footprint), wheel contact points at +-wheelbase/2 and
## +-(width/2 - 0.15 m). The car CENTRE is never used as a zone target: each zone names its anchor
## (rear bumper, a wheel, the front bumper) from the official briefing.

const SCORE = preload("res://scripts/track_intel/reference/nti_reference_score.gd")
const OZ_GOOD_M := 0.5        # anchor this close to the zone edge (or closer) = full quality
const OZ_ZERO_M := 3.0        # this far or further = zero
const CLIP_GOOD_M := 0.5
const CLIP_ZERO_M := 3.0
const CLIP_WINDOW_M := 12.0   # station window around an IZ / TG where the closest approach is taken

var layout                    # NtiReferenceLayout
var track                     # NtiReferenceTrack
var car_dims := {}            # {"half_length","half_width","half_wheelbase","half_track"}
var s := 0.0                  # car station (ordered)
var d := 0.0                  # car lateral (+ right)
var scoring_started := false
var finished := false
var scoring_t0 := -1.0
var zone_state: Array[Dictionary] = []
var events: Array[Dictionary] = []
var next_zone := 0
var samples: Array[Dictionary] = []    # one per metre of scoring distance (angle / inputs / colour)
var _last_sample_s := -INF
var init := {}
var _angle_hist: Array[Vector2] = []   # (t, |angle|) before the scoring line, for the rate to angle
var spin := false
var contacts := 0
var hard_contacts := 0
var _was_contact := false
var max_angle := 0.0

func setup(p_layout, p_track, car_info: Dictionary, race_scale: float) -> void:
    layout = p_layout
    track = p_track
    car_dims = {"half_length": float(track.body_half_length), "half_width": float(track.body_half_width),
        "half_wheelbase": float(car_info.get("wheelbase", 2.424)) * race_scale * 0.5,
        "half_track": (float(car_info.get("width", 1.9)) * 0.5 - 0.15) * race_scale}
    reset()

func reset() -> void:
    s = 0.0
    scoring_started = false
    finished = false
    scoring_t0 = -1.0
    events.clear()
    samples.clear()
    _last_sample_s = -INF
    init = {}
    _angle_hist.clear()
    spin = false
    contacts = 0
    hard_contacts = 0
    _was_contact = false
    max_angle = 0.0
    next_zone = 0
    zone_state.clear()
    for z in layout.zones:
        zone_state.append({"id": z["id"], "kind": z["kind"], "entered": false, "done": false,
            "quality_sum": 0.0, "quality_len": 0.0, "covered_m": 0.0, "min_edge_m": INF,
            "min_dist_m": INF, "score": 0.0, "last_s": -INF})

## Body point of the car in world 2D. name: rear, front, centre, wheel_fl/fr/rl/rr.
func body_point(pos: Vector2, heading: float, name: String) -> Vector2:
    var fwd := Vector2(sin(heading), -cos(heading))
    var rgt := Vector2(cos(heading), sin(heading))
    var hl: float = car_dims["half_length"]
    var hwb: float = car_dims["half_wheelbase"]
    var ht: float = car_dims["half_track"]
    match name:
        "rear":
            return pos - fwd * hl
        "front":
            return pos + fwd * hl
        "wheel_fl":
            return pos + fwd * hwb - rgt * ht
        "wheel_fr":
            return pos + fwd * hwb + rgt * ht
        "wheel_rl":
            return pos - fwd * hwb - rgt * ht
        "wheel_rr":
            return pos - fwd * hwb + rgt * ht
    return pos

func body_points(pos: Vector2, heading: float) -> Dictionary:
    var out := {}
    for n in ["front", "rear", "wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
        out[n] = body_point(pos, heading, n)
    return out

## Station and lateral of a point near the car (local frame around the car station).
func local_sd(p: Vector2) -> Vector2:
    var f: Dictionary = layout.frame_at(s)
    var ds: float = (p - Vector2(f["p"])).dot(Vector2(f["t"]))
    var f2: Dictionary = layout.frame_at(s + ds)
    return Vector2(s + ds, (p - Vector2(f2["p"])).dot(Vector2(f2["n"])))

## One post-tick update. tick = {t, pos, heading, speed, angle, gas, brake, hand, contact, impact,
## clearance}. Returns the events raised this tick.
func step(tick: Dictionary) -> Array[Dictionary]:
    var raised: Array[Dictionary] = []
    var pos: Vector2 = tick["pos"]
    var info: Dictionary = track.sample_info(pos)
    var prev_s := s
    s = float(info["progress"]) * float(track.length_metres)
    var f: Dictionary = layout.frame_at(s)
    d = (pos - Vector2(f["p"])).dot(Vector2(f["n"]))
    var angle: float = absf(float(tick["angle"]))
    var t: float = float(tick["t"])
    if finished:
        return raised
    if absf(float(tick["angle"])) >= SCORE.SPIN_ANGLE_DEG and float(tick["speed"]) > 3.0 and not spin:
        spin = true
        raised.append(_event(t, "SPIN", {"angle_deg": tick["angle"]}))
    var contact: bool = bool(tick.get("contact", false))
    if contact and not _was_contact:
        contacts += 1
        if float(tick.get("impact", 0.0)) > 2.0:
            hard_contacts += 1
        raised.append(_event(t, "CONTACT", {"impact_mps": tick.get("impact", 0.0), "clearance_m": tick.get("clearance", 0.0)}))
    _was_contact = contact
    # scoring start gate (ordered station crossing, forward)
    if not scoring_started:
        _angle_hist.append(Vector2(t, angle))
        if _angle_hist.size() > 600:
            _angle_hist.pop_front()
        if prev_s < layout.scoring_s and s >= layout.scoring_s:
            scoring_started = true
            scoring_t0 = t
            init = {"angle_deg": angle, "speed_mps": tick["speed"], "rise_s": _rise_time(t)}
            raised.append(_event(t, "GATE_SCORING_START", init))
    if scoring_started:
        max_angle = maxf(max_angle, angle)
        if s - _last_sample_s >= 1.0 and s <= layout.finish_s:
            _last_sample_s = s
            samples.append({"s": s, "t": t, "angle": angle, "gas": tick["gas"], "brake": tick["brake"],
                "hand": tick["hand"], "steer": tick.get("steer", 0.0), "speed": tick["speed"],
                "colour": layout.colour_at(s)})
        _zones(tick, pos, float(tick["heading"]), t, raised)
    if prev_s < layout.finish_s and s >= layout.finish_s:
        finished = true
        for i in range(zone_state.size()):
            _close_zone(i, t, raised)
        raised.append(_event(t, "GATE_FINISH", {"time_s": t - scoring_t0 if scoring_t0 >= 0.0 else -1.0}))
    events.append_array(raised)
    return raised

func _zones(tick: Dictionary, pos: Vector2, heading: float, t: float, raised: Array[Dictionary]) -> void:
    for i in range(zone_state.size()):
        var st: Dictionary = zone_state[i]
        if st["done"]:
            continue
        var z: Dictionary = layout.zones[i]
        var anchor: Vector2 = body_point(pos, heading, str(z["anchor_point"]))
        var sd: Vector2 = local_sd(anchor)
        var kind: String = z["kind"]
        if kind == "OZ":
            if sd.x >= float(z["s0"]) and sd.x <= float(z["s1"]):
                if not st["entered"]:
                    st["entered"] = true
                    raised.append(_event(t, "ZONE_ENTER", {"zone": z["id"]}))
                var edge: float = layout.half_width_at(sd.x) - sd.y * float(z["side"])
                st["min_edge_m"] = minf(float(st["min_edge_m"]), edge)
                var q: float = clampf(1.0 - (edge - OZ_GOOD_M) / (OZ_ZERO_M - OZ_GOOD_M), 0.0, 1.0)
                if st["last_s"] > -INF:
                    var ds: float = clampf(sd.x - float(st["last_s"]), 0.0, 3.0)
                    st["quality_sum"] = float(st["quality_sum"]) + q * ds
                    st["covered_m"] = float(st["covered_m"]) + ds
                st["last_s"] = sd.x
            elif sd.x > float(z["s1"]) + 2.0 or s > float(z["s1"]) + 8.0:
                _close_zone(i, t, raised)
        else:
            var target: Vector2 = z["world"]
            if absf(sd.x - float(z["s"])) <= CLIP_WINDOW_M:
                if not st["entered"]:
                    st["entered"] = true
                    raised.append(_event(t, "ZONE_ENTER", {"zone": z["id"]}))
                st["min_dist_m"] = minf(float(st["min_dist_m"]), anchor.distance_to(target))
            elif sd.x > float(z["s"]) + CLIP_WINDOW_M:
                _close_zone(i, t, raised)

func _close_zone(i: int, t: float, raised: Array[Dictionary]) -> void:
    var st: Dictionary = zone_state[i]
    if st["done"]:
        return
    st["done"] = true
    var z: Dictionary = layout.zones[i]
    if z["kind"] == "OZ":
        var length: float = maxf(float(z["length"]), 1.0)
        st["score"] = clampf(float(st["quality_sum"]) / length, 0.0, 1.0)
    else:
        var m: float = float(st["min_dist_m"])
        st["score"] = 0.0 if m == INF else clampf(1.0 - (m - CLIP_GOOD_M) / (CLIP_ZERO_M - CLIP_GOOD_M), 0.0, 1.0)
    raised.append(_event(t, "ZONE_RESULT", {"zone": z["id"], "entered": st["entered"], "quality": snappedf(float(st["score"]), 0.001),
        "min_edge_m": snappedf(float(st["min_edge_m"]), 0.01) if float(st["min_edge_m"]) < INF else null,
        "min_dist_m": snappedf(float(st["min_dist_m"]), 0.01) if float(st["min_dist_m"]) < INF else null,
        "covered_m": snappedf(float(st["covered_m"]), 0.01)}))

func _rise_time(t_now: float) -> float:
    # time the car took from 5 deg to its angle at the scoring line (rate to angle); -1 if unknown
    for k in range(_angle_hist.size() - 1, -1, -1):
        if _angle_hist[k].y < 5.0:
            return t_now - _angle_hist[k].x
    return -1.0

func _event(t: float, kind: String, data: Dictionary) -> Dictionary:
    var e := {"t": snappedf(t, 0.0001), "s": snappedf(s, 0.01), "event": kind}
    e.merge(data)
    return e

## Next target (the first open zone) and the anchor's error to it, for telemetry.
func target_info(pos: Vector2, heading: float) -> Dictionary:
    for i in range(zone_state.size()):
        if zone_state[i]["done"]:
            continue
        var z: Dictionary = layout.zones[i]
        var anchor: Vector2 = body_point(pos, heading, str(z["anchor_point"]))
        if z["kind"] == "OZ":
            var sd: Vector2 = local_sd(anchor)
            return {"zone": z["id"], "error_m": layout.half_width_at(sd.x) - sd.y * float(z["side"])}
        return {"zone": z["id"], "error_m": anchor.distance_to(Vector2(z["world"]))}
    return {"zone": "", "error_m": 0.0}

func report() -> Dictionary:
    return SCORE.compute(self)
