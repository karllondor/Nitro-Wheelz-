extends RefCounted
## #161 Phase D (REF LAB 1.6) · the PRO driver's PLAN on a reference track: the line it aims the car along
## and what it learned in practice. The base is the official reference line of the layout (the feasible
## vehicle-centre trajectory digitised from the briefing map, nti_reference_layout.gd ref_lateral_at); the
## plan adds a learned lateral offset per station (where the car must be to put the briefing's wheel /
## bumper on each target) and a speed scale. Official zones and targets are never moved - only where the
## driver aims its own car.
##
## Saved plans are JSON: {version, track_id, layout_sha256, car, setup, profile, beta_deg, gains, step_m,
## from_s, to_s, offsets[], alat_scale, practice:{runs, accepted_run, ...}}. A plan is only used on the track,
## layout and car it was learned on (hashes checked).

const VERSION := "nti-ref-plan-1"
const STEP_M := 0.75
const RUNOUT_M := 60.0
const LEAD_IN_M := 0.0
const DRIFT_LEAD_M := 8.0        # the drift section starts this far before the scoring start (initiation)
const DRIFT_TAIL_M := 8.0        # and ends this far past the finish (then grip run-out)

## Stations covered by a plan on this track: from the car's start to the finish + run-out (clamped to the route).
static func span(layout, track) -> Vector2:
    var from_s: float = 0.0
    var to_s: float = minf(float(layout.finish_s) + RUNOUT_M, float(track.length_metres) - 1.0)
    return Vector2(from_s, to_s)

## A new (unlearned) plan.
static func blank(layout, track, car: String, setup: String, profile: String, beta_deg: float, gains: Dictionary) -> Dictionary:
    var sp := span(layout, track)
    var n: int = int(floor((sp.y - sp.x) / STEP_M)) + 1
    var offs := PackedFloat32Array()
    offs.resize(n)
    offs.fill(0.0)
    var sc := PackedFloat32Array()
    sc.resize(n)
    sc.fill(1.0)
    return {"speed_scale": sc, "version": VERSION, "track_id": str(track.get("track_id")), "layout_sha256": layout_hash(track),
        "car": car, "setup": setup, "profile": profile, "beta_deg": beta_deg, "gains": gains.duplicate(),
        "step_m": STEP_M, "from_s": sp.x, "to_s": sp.y, "offsets": offs, "alat_scale": 1.0, "practice": {}}

## The ZONE LINE: where the car centre must be for the briefing's anchor to meet each official target, for
## this car's footprint (the judge's car_dims: half_length, half_width, half_wheelbase, half_track) at the plan's
## drift angle. It becomes the plan's starting offsets (practice then refines them):
##   * Outer Zone: the rear bumper as close to the zone edge as a 0.20 m body clearance allows (the rear corner
##     swings out by half_width * cos(angle)), never closer than the 0.45 m target;
##   * Inner Zone / Touch-and-go: the named wheel on the target point at half the drift angle (initiation).
## Inside a zone window the line is the zone's lateral; outside it ramps (smoothstep) back to the official line
## over RAMP_PER_M per metre of lateral change. Overlapping ramps are averaged.
const RAMP_PER_M := 4.0
const RAMP_MIN_M := 18.0
const IZ_HOLD_M := 2.0
const IZ_HOLD_BEFORE_M := 15.0     # reach an inner target's lateral this far before it (the edge is the hard part)
const IZ_RAMP_PER_M := 6.0
const IZ_AIM_INSET_M := 0.9        # aim the wheel this far from the target toward the road centre (quality ~0.84)
const CLEARANCE_M := 0.20

static func anchor_local(name: String, dims: Dictionary) -> Vector2:
    var hl: float = float(dims["half_length"])
    var hwb: float = float(dims["half_wheelbase"])
    var ht: float = float(dims["half_track"])
    match name:
        "rear":
            return Vector2(-hl, 0.0)
        "front":
            return Vector2(hl, 0.0)
        "wheel_fl":
            return Vector2(hwb, -ht)
        "wheel_fr":
            return Vector2(hwb, ht)
        "wheel_rl":
            return Vector2(-hwb, -ht)
        "wheel_rr":
            return Vector2(-hwb, ht)
    return Vector2.ZERO

static func zone_targets(plan: Dictionary, layout, dims: Dictionary) -> Array:
    var beta: float = deg_to_rad(float(plan["beta_deg"]))
    var out := []
    for z in layout.zones:
        var hw: float = layout.half_width_at(float(z["s"]))
        if str(z["kind"]) == "OZ":
            var g_rear: float = maxf(0.45, CLEARANCE_M - 0.05 + float(dims["half_width"]) * cos(beta))
            var lat_c: float = float(z["side"]) * (hw - g_rear - float(dims["half_length"]) * sin(beta))
            if plan.has("rear_gap_m"):
                # amendment 1 (option B): the outer REAR CORNER at rear_gap_m from the real wall. The wall's body
                # clearance is the edge distance + 0.05 (barrier 0.10 outside the edge, body skin 0.05); the corner
                # swings out by half_length * sin(angle) + half_width * cos(angle) from the car centre.
                var ext: float = float(dims["half_length"]) * sin(beta) + float(dims["half_width"]) * cos(beta)
                lat_c = float(z["side"]) * (hw + 0.05 - float(plan["rear_gap_m"]) - ext)
                g_rear = float(plan["rear_gap_m"])
            out.append({"id": z["id"], "a": float(z["s0"]), "b": float(z["s1"]), "lat": lat_c, "rear_gap_m": g_rear})
        else:
            var sigma: float = float(z["side"])                 # an inner target sits on the inside of the turn
            var b2: float = beta * 0.5
            var al: Vector2 = anchor_local(str(z["anchor_point"]), dims)
            var off: float = al.x * sigma * sin(b2) + al.y * cos(b2)
            var aim: float = float(z["lateral"]) - signf(float(z["lateral"])) * float(plan.get("iz_inset_m", IZ_AIM_INSET_M))
            out.append({"id": z["id"], "a": float(z["s"]) - IZ_HOLD_BEFORE_M, "b": float(z["s"]) + IZ_HOLD_M,
                "lat": aim - off, "ramp_per_m": IZ_RAMP_PER_M})
    return out

static func apply_zone_line(plan: Dictionary, layout, dims: Dictionary) -> void:
    var targets: Array = zone_targets(plan, layout, dims)
    var offs: PackedFloat32Array = plan["offsets"]
    for k in range(offs.size()):
        var s := station(plan, k)
        var ref: float = layout.ref_lateral_at(s)
        var wsum := 0.0
        var acc := 0.0
        for t in targets:
            var a: float = float(t["a"])
            var b: float = float(t["b"])
            var lat: float = float(t["lat"])
            var rpm: float = float(t.get("ramp_per_m", RAMP_PER_M))
            var w := 0.0
            if s >= a and s <= b:
                w = 1.0
            elif s < a:
                var ra: float = maxf(RAMP_MIN_M, rpm * absf(lat - layout.ref_lateral_at(a)))
                w = smoothstep(a - ra, a, s)
            else:
                var rb: float = maxf(RAMP_MIN_M, rpm * absf(lat - layout.ref_lateral_at(b)))
                w = 1.0 - smoothstep(b, b + rb, s)
            if w > 0.0:
                wsum += w
                acc += w * (lat - ref)
        offs[k] = acc / maxf(1.0, wsum)
    plan["offsets"] = offs
    plan["zone_line"] = targets

static func layout_hash(track) -> String:
    var p: String = str(track.track_data_path).get_basename() + ".layout.json"
    return FileAccess.get_sha256(p) if FileAccess.file_exists(p) else ""

static func station(plan: Dictionary, k: int) -> float:
    return float(plan["from_s"]) + float(k) * float(plan["step_m"])

## Lateral (+ right of travel) the plan aims the car centre at, station by station. Past the finish the
## reference line fades to the route centre (run-out).
static func lateral(plan: Dictionary, layout, k: int) -> float:
    var s := station(plan, k)
    var base: float = layout.ref_lateral_at(s)
    if s > float(layout.finish_s):
        base *= clampf(1.0 - (s - float(layout.finish_s)) / 30.0, 0.0, 1.0)
    var offs: PackedFloat32Array = plan["offsets"]
    var hw: float = layout.half_width_at(s)
    return clampf(base + (offs[k] if k < offs.size() else 0.0), -hw + 1.4, hw - 1.4)

static func points(plan: Dictionary, layout) -> PackedVector2Array:
    var out := PackedVector2Array()
    var n: int = (plan["offsets"] as PackedFloat32Array).size()
    for k in range(n):
        out.append(layout.point_at(station(plan, k), lateral(plan, layout, k)))
    return out

## What the driver node needs (nti_ref_driver.gd setup()).
static func drive_plan(plan: Dictionary, layout) -> Dictionary:
    var step: float = float(plan["step_m"])
    var from_s: float = float(plan["from_s"])
    var d0: float = float(plan.get("drift_from_s", float(layout.scoring_s) - DRIFT_LEAD_M))
    var d1: float = float(plan.get("drift_to_s", float(layout.finish_s) + DRIFT_TAIL_M))
    var dir: Dictionary = direction(plan, layout, d0, d1)
    return {"points": points(plan, layout), "profile": plan["profile"], "beta_deg": plan["beta_deg"],
        "gains": plan["gains"], "alat_scale": plan.get("alat_scale", 1.0), "speed_scale": plan["speed_scale"],
        "drift_k0": maxi(0, int(round((d0 - from_s) / step))), "drift_k1": maxi(0, int(round((d1 - from_s) / step))),
        "sigma": dir["sigma"], "oz": dir["oz"], "transitions": dir["transitions"]}

## The DRIFT DIRECTION per station, from the briefing (not from the line's curvature, which near an inner
## target can bend the other way): an Inner Zone / Touch-and-go is on the inside of the drift (direction =
## its side), an Outer Zone on the outside (direction = minus its side). Consecutive zones with the same
## direction are one held drift; between opposite ones the transition is where the route's own bend changes
## sign (fallback: halfway). Before the first zone the first zone's direction, after the last the last one's.
## oz = 1 inside an Outer Zone window (full angle there).
static func direction(plan: Dictionary, layout, d0: float, d1: float) -> Dictionary:
    var zs := []
    for z in layout.zones:
        var sig: float = float(z["side"]) if str(z["kind"]) != "OZ" else -float(z["side"])
        var a: float = float(z["s0"]) if str(z["kind"]) == "OZ" else float(z["s"])
        var b: float = float(z["s1"]) if str(z["kind"]) == "OZ" else float(z["s"])
        zs.append({"a": a, "b": b, "sig": sig, "oz": str(z["kind"]) == "OZ"})
    var trans := []        # [station, new direction]
    for i in range(1, zs.size()):
        if zs[i]["sig"] == zs[i - 1]["sig"]:
            continue
        var lo: float = zs[i - 1]["b"]
        var hi: float = zs[i]["a"]
        var t: float = 0.5 * (lo + hi)
        var q: float = lo
        while q <= hi:
            if layout.curvature_at(q) * float(zs[i]["sig"]) > 0.0:
                t = q
                break
            q += 0.5
        # amendment 1: a learned lead starts the change of direction earlier (never before the previous zone ends)
        t = maxf(lo, t - float(plan.get("trans_lead_m", 0.0)))
        trans.append([t, zs[i]["sig"]])
    var n: int = (plan["offsets"] as PackedFloat32Array).size()
    var sig := PackedFloat32Array()
    sig.resize(n)
    var oz := PackedByteArray()
    oz.resize(n)
    for k in range(n):
        var s := station(plan, k)
        if zs.is_empty() or s < d0 or s > d1:
            sig[k] = 0.0
        else:
            var v: float = zs[0]["sig"]
            for t in trans:
                if s >= float(t[0]):
                    v = float(t[1])
            sig[k] = v
        oz[k] = 0
        for z in zs:
            if bool(z["oz"]) and s >= float(z["a"]) and s <= float(z["b"]):
                oz[k] = 1
    return {"sigma": sig, "oz": oz, "transitions": trans}

static func to_json(plan: Dictionary) -> String:
    var d: Dictionary = plan.duplicate(true)
    var o := []
    for v in (plan["offsets"] as PackedFloat32Array):
        o.append(snappedf(v, 0.001))
    d["offsets"] = o
    var sc := []
    for v in (plan["speed_scale"] as PackedFloat32Array):
        sc.append(snappedf(v, 0.001))
    d["speed_scale"] = sc
    return JSON.stringify(d, " ", true)

static func from_json(text: String) -> Dictionary:
    var d: Variant = JSON.parse_string(text)
    if not (d is Dictionary) or str(d.get("version", "")) != VERSION:
        return {}
    var offs := PackedFloat32Array()
    for v in d.get("offsets", []):
        offs.append(float(v))
    d["offsets"] = offs
    var sc := PackedFloat32Array()
    for v in d.get("speed_scale", []):
        sc.append(float(v))
    if sc.size() != offs.size():
        sc.resize(offs.size())
        sc.fill(1.0)
    d["speed_scale"] = sc
    return d
