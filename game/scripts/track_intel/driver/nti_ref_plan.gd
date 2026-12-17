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
const DRIFT_LEAD_M := 22.0       # the drift section starts this far before the scoring start (initiation)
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
    return {"points": points(plan, layout), "profile": plan["profile"], "beta_deg": plan["beta_deg"],
        "gains": plan["gains"], "alat_scale": plan.get("alat_scale", 1.0), "speed_scale": plan["speed_scale"],
        "drift_k0": maxi(0, int(round((d0 - from_s) / step))), "drift_k1": maxi(0, int(round((d1 - from_s) / step)))}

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
