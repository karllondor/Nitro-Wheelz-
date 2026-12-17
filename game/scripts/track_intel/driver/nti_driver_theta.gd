extends RefCounted
## #161 Phase D, amendment 1 · the driver's GENERAL parameters (θ) per car and profile.
## The trained driver is not a replay: every run (practice or the LAB's AI DRIVER) builds its plan from
##   * the track's geometry and the official briefing zones (nti_ref_plan.gd zone line);
##   * the walls, the car's footprint and its identified drift capability (the #157 planner);
##   * these few numbers (no station, no track name, no per-corner value).
## The same θ drives any reference track.

const PLAN = preload("res://scripts/track_intel/driver/nti_ref_plan.gd")
const VERSION := "nti-driver-theta-2"      # 2: amendment 2 style dimensions (theta-1 files load, neutral style)

## name: [lo, hi, initial mutation step]
const DIMS := {
	"beta_deg": [18.0, 58.0, 3.0],          # drift angle held in Outer Zones (and the corner drift angle)
	"rear_gap_m": [0.05, 2.2, 0.15],        # aimed rear-corner clearance to the real wall in Outer Zones
	"clearance_m": [0.08, 1.2, 0.08],       # body-to-wall margin of the planned corridor
	"line_pull": [0.01, 0.2, 0.02],         # how hard the line follows the zone line
	"a_lat_scale": [0.6, 1.05, 0.06],       # corner speed: fraction of the identified drift capability
	"a_brake_scale": [0.5, 1.0, 0.05],      # entry braking
	"entry_s": [0.2, 1.0, 0.1],             # drift build-up time before a corner
	"trans_lead_m": [0.0, 20.0, 3.0],       # direction change this much earlier than the geometric switch
	"trans_len_m": [3.0, 20.0, 2.0],        # half-length of the angle crossover through zero
	"trans_speed": [0.75, 1.3, 0.04],       # speed factor through a direction change (amendment 2: upper bound 1.05 -> 1.3)
	"w_beta": [1.0, 6.0, 0.5],              # controller weight on the angle
	"w_clear": [40.0, 250.0, 20.0],         # controller weight on wall clearance
	"iz_inset_m": [0.3, 1.5, 0.15],         # inner-target aim (wheel this far from the point toward the centre)
	"horizon_s": [0.8, 2.4, 0.2],           # amendment 1c: how far ahead the controller simulates (s)
	"drift_acc_id": [0.0, 1.0, 0.15],       # amendment 1d: 0 = #157's in-drift drive assumption, 1 = the car's identified one
	# amendment 2 (V3 driving style, PHASE_D_PREREG_AMENDMENT_2.md): commitment numbers of the controller
	# (nti_style_controller.gd) and the #157 planner's linking; every default is the #157 value (neutral)
	"st_trans_gas": [0.35, 1.0, 0.08],      # throttle while swinging through a change of direction (#157 0.35)
	"st_init_gas": [0.0, 1.0, 0.12],        # throttle with the DRIFT pull at initiation (#157 0)
	"st_hold_gas": [0.7, 1.0, 0.04],        # base throttle of a held slide (#157 0.78)
	"st_gas_floor": [0.45, 0.9, 0.05],      # lowest throttle of a held slide (#157 0.56)
	"st_v_init": [0.6, 0.92, 0.03],         # drift starts above this share of the planned speed (#157 0.88)
	"st_v_hold": [0.55, 0.85, 0.03],        # a slide is held above this share, else the car straightens (#157 0.78)
	"st_brake": [0.2, 1.0, 0.1],            # scale of the in-slide speed brake (#157 1)
	"st_entry_lead_s": [0.0, 0.6, 0.06],    # initiation looks this much further ahead (s) (#157 0)
	"st_flick_s": [0.0, 0.5, 0.06],         # Scandinavian flick length before the initiation point (s), 0 = never
	"st_flick_amp": [0.2, 0.9, 0.08],       # the feint's steering
	"link_s": [0.8, 4.0, 0.3],              # #157 planner: drift corners closer than this (s) are linked (#157 PRO 1.1)
	"exit_lead_s": [0.1, 0.9, 0.08],        # #157 planner: the hold ends this long before the bend does (#157 0.6)
	"trans_hold_m": [0.0, 30.0, 3.0],       # plan: slide held this far on each side of a crossover (0 = none)
	"st_swing": [0.0, 1.0, 0.35],           # > 0.5: the search may pick a power or DRIFT-tap swing (0 = #157 swing only)
	"st_tap_deg": [4.0, 30.0, 3.0],         # DRIFT-tap swing: handbrake while the new-way angle is below -this
	"w_speed": [0.2, 1.2, 0.1],             # #157 controller weight on the planned speed (PRO 0.8; lower = keeps momentum)
}
## amendment 2: the dimensions the V3 style search adds (the rest are amendment 1's)
const STYLE_DIMS := ["st_trans_gas", "st_init_gas", "st_hold_gas", "st_gas_floor", "st_v_init", "st_v_hold", "st_brake",
	"st_entry_lead_s", "st_flick_s", "st_flick_amp", "link_s", "exit_lead_s", "trans_hold_m", "st_swing", "st_tap_deg", "w_speed"]
const STYLE_NEUTRAL := {"st_trans_gas": 0.35, "st_init_gas": 0.0, "st_hold_gas": 0.78, "st_gas_floor": 0.56, "st_v_init": 0.88,
	"st_v_hold": 0.78, "st_brake": 1.0, "st_entry_lead_s": 0.0, "st_flick_s": 0.0, "st_flick_amp": 0.5, "link_s": 1.1,
	"exit_lead_s": 0.6, "trans_hold_m": 0.0, "st_swing": 0.0, "st_tap_deg": 12.0, "w_speed": 0.8}

## Profile gates (PHASE_D_PREREG_AMENDMENT_1.md, section B).
const GATES := {
	"SAFE": {"angle": [20.0, 30.0], "max_angle": 40.0, "rear": [1.0, 2.0]},
	"PRO": {"angle": [32.0, 45.0], "max_angle": 55.0, "rear": [0.3, 0.6]},
	"CONTENT": {"angle": [40.0, 55.0], "max_angle": 65.0, "rear": [0.1, 0.3]},
}
const LABELS := {"SAFE": "SAFE DRIVER", "PRO": "PRO DRIFTER", "CONTENT": "CONTENT DRIVER"}

## Starting point. PRO = the REF-01 step-1 settings (angle 38, corridor 0.35, pull 0.05, #157 PRO numbers).
static func defaults(profile: String) -> Dictionary:
	var t := {"beta_deg": 38.0, "rear_gap_m": 0.45, "clearance_m": 0.35, "line_pull": 0.05, "a_lat_scale": 0.92,
		"a_brake_scale": 0.8, "entry_s": 0.45, "trans_lead_m": 0.0, "trans_len_m": 8.0, "trans_speed": 1.0,
		"w_beta": 2.5, "w_clear": 110.0, "iz_inset_m": 0.9, "horizon_s": 1.2, "drift_acc_id": 0.0}
	t.merge(STYLE_NEUTRAL)
	match profile:
		"SAFE":
			t["beta_deg"] = 25.0
			t["rear_gap_m"] = 1.5
			t["clearance_m"] = 0.6
		"CONTENT":
			t["beta_deg"] = 47.0
			t["rear_gap_m"] = 0.2
			t["clearance_m"] = 0.15
	return t

static func clamp_theta(t: Dictionary) -> Dictionary:
	var o := {}
	for k in DIMS:
		var d: Array = DIMS[k]
		o[k] = clampf(float(t.get(k, defaults("PRO")[k])), float(d[0]), float(d[1]))
	return o

## The #157 profile numbers this θ sets (the session applies them on top of the #157 PRO table).
static func overrides(t: Dictionary) -> Dictionary:
	var b := float(t["beta_deg"])
	var o := {"clearance_m": float(t["clearance_m"]), "line_pull": float(t["line_pull"]), "a_lat_scale": float(t["a_lat_scale"]),
		"a_brake_scale": float(t["a_brake_scale"]), "entry_s": float(t["entry_s"]), "w_beta": float(t["w_beta"]),
		"w_clear": float(t["w_clear"]), "horizon_s": float(t["horizon_s"]), "beta_base": b, "beta_max": b + 5.0, "beta_extra": 60.0, "beta_abort": maxf(68.0, b + 22.0)}
	o.merge(style_overrides(t))
	return o

## amendment 2: the style numbers (controller st_* keys and the #157 planner's link_s / exit_lead_s); neutral when
## a θ has none (a v2 checkpoint drives exactly as before).
static func style_overrides(t: Dictionary) -> Dictionary:
	var o := {}
	for k in STYLE_DIMS:
		o[k] = float(t.get(k, STYLE_NEUTRAL[k]))
	return o

## The plan for one run, computed from the track (geometry + briefing) and θ. dims: the judge's car_dims.
static func plan_for(t: Dictionary, layout, track, car: String, profile: String, dims: Dictionary) -> Dictionary:
	var plan: Dictionary = PLAN.blank(layout, track, car, "stock", profile, float(t["beta_deg"]), {})
	for k in ["rear_gap_m", "iz_inset_m", "trans_lead_m", "trans_len_m", "trans_speed"]:
		plan[k] = float(t[k])
	plan["trans_hold_m"] = float(t.get("trans_hold_m", 0.0))
	plan["drift_acc_id"] = float(t.get("drift_acc_id", 0.0))
	PLAN.apply_zone_line(plan, layout, dims)
	return plan

## Checkpoint file: {version, car, profile, theta, trained_on, verdict, metrics, ...}.
static func load_checkpoint(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary) or not (str(d.get("version", "")) in [VERSION, "nti-driver-theta-1"]):
		return {}
	d["theta"] = clamp_theta(d.get("theta", {}))
	return d

## ---------------------------------------------------------------- amendment 1a: the SKILL TABLE
## What the driver learns from its own contacts, as a function of the ROAD SHAPE, not of the place: 12 bins =
## 4 curvature classes (the tightest radius within +-10 m: > 150, 80-150, 45-80, < 45 m) x 3 classes of distance
## to the next / last change of drift direction (< 15, 15-40, > 40 m). Per bin a speed factor and an extra wall
## margin. A contact makes the driver slower and wider in the bins of the 25 m that led to it; the same shape
## anywhere (this track or another) gets the same treatment.
const SKILL_BINS := 12
const SKILL_LEAD_M := 25.0

static func skill_default() -> Dictionary:
	var sp := []
	var mg := []
	var bs := []
	for i in SKILL_BINS:
		sp.append(1.0)
		mg.append(0.0)
		bs.append(0.0)
	return {"speed": sp, "margin": mg, "bias": bs}

static func feature_bin(layout, s: float, transitions: Array) -> int:
	var kmax := 0.0
	var q := s - 10.0
	while q <= s + 10.0:
		kmax = maxf(kmax, absf(float(layout.curvature_at(q))))
		q += 2.0
	var r := 1.0 / maxf(kmax, 1e-4)
	var cb := 0 if r > 150.0 else (1 if r > 80.0 else (2 if r > 45.0 else 3))
	var dt := INF
	for t in transitions:
		dt = minf(dt, absf(s - float(t[0])))
	var tb := 0 if dt < 15.0 else (1 if dt < 40.0 else 2)
	return cb * 3 + tb

## Learn from one run: every contact episode (and near miss < 0.10 m) slows / widens the bins of its approach.
## events: [[s, kind]] with kind "contact" or "near". Returns the number of bins changed.
static func skill_learn(skill: Dictionary, layout, transitions: Array, events: Array) -> int:
	var hit := {}
	for e in events:
		var s_c: float = float(e[0])
		var q := s_c - SKILL_LEAD_M
		while q <= s_c:
			var b := feature_bin(layout, q, transitions)
			var w: float = 1.0 if str(e[1]) == "contact" else 0.4
			hit[b] = maxf(float(hit.get(b, 0.0)), w)
			q += 2.5
	for b in hit:
		var w: float = float(hit[b])
		skill["speed"][b] = maxf(0.6, float(skill["speed"][b]) * (1.0 - 0.03 * w))
		skill["margin"][b] = minf(0.6, float(skill["margin"][b]) + 0.05 * w)
	return hit.size()

## Amendment 1b: how far OUTSIDE its planned line the car runs in each road-shape bin while drifting (the
## controller's systematic error, which a driver learns as "this car runs wide here - aim inside"). rows:
## [s, d, angle, ..., line_n (10), beta_ref (11)]. bias[b] += 0.6 * mean outward error, clamped -1..3 m.
static func skill_learn_bias(skill: Dictionary, layout, transitions: Array, rows: Array, s0: float, s1: float) -> Array:
	if not skill.has("bias"):
		skill["bias"] = skill_default()["bias"]
	var acc := []
	var cnt := []
	for i in SKILL_BINS:
		acc.append(0.0)
		cnt.append(0)
	var i := 0
	while i < rows.size():
		var r: Array = rows[i]
		i += 6                                     # 20 Hz is plenty
		var s: float = float(r[0])
		var br: float = float(r[11]) if r.size() > 11 else 0.0
		if s < s0 or s > s1 or absf(br) < 8.0:
			continue
		var b := feature_bin(layout, s, transitions)
		acc[b] += signf(br) * (float(r[1]) - float(r[10]))
		cnt[b] += 1
	var mean := []
	for b in SKILL_BINS:
		var mv: float = acc[b] / float(cnt[b]) if cnt[b] >= 10 else 0.0
		mean.append(snappedf(mv, 0.01))
		if cnt[b] >= 10:
			skill["bias"][b] = clampf(float(skill["bias"][b]) + 0.6 * mv, -1.0, 3.0)
	return mean

## The plan for one run with a skill table (amendment 1a).
static func plan_with_skill(t: Dictionary, skill: Dictionary, layout, track, car: String, profile: String, dims: Dictionary) -> Dictionary:
	var plan := plan_for(t, layout, track, car, profile, dims)
	if not skill.is_empty():
		plan["skill_speed"] = (skill["speed"] as Array).duplicate()
		plan["skill_margin"] = (skill["margin"] as Array).duplicate()
		if skill.has("bias"):
			plan["skill_bias"] = (skill["bias"] as Array).duplicate()
	return plan
