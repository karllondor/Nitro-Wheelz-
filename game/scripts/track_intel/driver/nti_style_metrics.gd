extends RefCounted
## #161 Phase D, amendment 2 (V3 DRIVING STYLE) · the style measures of one run, from its per-tick rows.
## A pure function of what the car did and of the inputs the race read (InputMap); it changes nothing and drives
## nothing. Owner QA V3 asked for: transition duration, peak / mean yaw rate, time below 10 deg between linked
## corners, entry / exit speed, throttle continuity, RPM drop in transitions, drift initiation distance before the
## corner, drift continuity; plus the anti-cheat measures (steering reversals, handbrake use, unplanned flips).
##
## Row columns (tools/track_intel/driver/ref_train.gd _measure, one row per 1/120 s tick):
##   0 s (judge station m), 1 d, 2 drift angle (deg, > 0 = left drift), 3 speed (m/s), 4 body clearance (m), 5 x,
##   6 y, 7 heading, 8 rear-right corner to wall, 9 rear-left corner to wall, 10 planned line, 11 planned angle,
##   12 planned speed, 13 steer (-1..1), 14 throttle, 15 brake, 16 handbrake, 17 yaw rate (deg/s),
##   18 engine rpm (engine_synth.gd fed with the real inputs: the HUD tachometer's numbers), 19 gear, 20 sim time (s),
##   21 the drive model's own yaw-rate ceiling at that speed and slide (deg/s; drive_model.gd _yaw_rate_limit)

const RPLAN = preload("res://scripts/track_intel/driver/nti_ref_plan.gd")
const VERSION := "nti-style-1"
const HZ := 120.0
const SLIDE_DEG := 15.0          # a slide (the continuity threshold of amendment 1)
const STRAIGHT_DEG := 10.0       # owner: "time spent below 10 degrees"
const TRANS_WIN_M := 60.0        # a transition is searched within this distance of the geometric switch
const PRE_RPM_S := 0.5           # the revs before a transition: the highest of this last half second
const EPISODE_S := 0.15          # a straightening episode: at least this long below STRAIGHT_DEG
const STEER_HYST := 0.3          # a steering reversal: from <= -0.3 to >= +0.3 or back
const LIFT_HI := 0.6
const LIFT_LO := 0.3

const C_S := 0
const C_BETA := 2
const C_V := 3
const C_STEER := 13
const C_GAS := 14
const C_BRAKE := 15
const C_HAND := 16
const C_YAW := 17
const C_RPM := 18
const C_T := 20
const C_YMAX := 21

## The geometric changes of drift direction of a layout (the briefing's zone sides, no learned lead): [[s, new dir]].
static func geometric_transitions(layout) -> Array:
	var p := {"trans_lead_m": 0.0, "offsets": PackedFloat32Array([0.0]), "from_s": 0.0, "step_m": 1.0}
	var out := []
	for t in RPLAN.direction(p, layout, float(layout.scoring_s), float(layout.finish_s))["transitions"]:
		if float(t[0]) >= float(layout.scoring_s) and float(t[0]) <= float(layout.finish_s):
			out.append([float(t[0]), float(t[1])])
	return out

static func compute(rows: Array, layout) -> Dictionary:
	if rows.is_empty() or (rows[0] as Array).size() <= C_T:
		return {"version": VERSION, "available": false}
	var s0: float = float(layout.scoring_s)
	var s1: float = float(layout.finish_s)
	var n := rows.size()
	# the drift section: first to last tick of the scoring section with a slide
	var i_a := -1
	var i_b := -1
	var nsc := 0
	var csc := 0
	for i in range(n):
		var r: Array = rows[i]
		var s: float = float(r[C_S])
		if s < s0 or s > s1:
			continue
		nsc += 1
		if absf(float(r[C_BETA])) >= SLIDE_DEG:
			csc += 1
			if i_a < 0:
				i_a = i
			i_b = i
	var out := {"version": VERSION, "available": true, "continuity_scoring": snappedf(float(csc) / maxf(1.0, nsc), 0.001)}
	if i_a < 0:
		out["drift_s"] = 0.0
		return out
	var cnt := 0
	var straight := 0
	var episodes := 0
	var run_len := 0
	var gas_sum := 0.0
	var on_thr := 0
	var coast := 0
	var braking := 0
	var lifts := 0
	var lift_armed := false
	var rpm_sum := 0.0
	var rpm_min := INF
	var yaw_sum := 0.0
	var yaw_peak := 0.0
	var pulls := 0
	var hand_ticks := 0
	var prev_hand := 0.0
	var steer_side := 0
	var reversals := 0
	var slide_ticks := 0
	var v_sum := 0.0
	for i in range(i_a, i_b + 1):
		var r: Array = rows[i]
		cnt += 1
		var b: float = absf(float(r[C_BETA]))
		if b < STRAIGHT_DEG:
			straight += 1
			run_len += 1
		else:
			if float(run_len) / HZ >= EPISODE_S:
				episodes += 1
			run_len = 0
		if b >= SLIDE_DEG:
			slide_ticks += 1
		var g: float = float(r[C_GAS])
		var br: float = float(r[C_BRAKE])
		gas_sum += g
		if g >= LIFT_HI:
			on_thr += 1
			lift_armed = true
		elif g < LIFT_LO and lift_armed:
			lifts += 1
			lift_armed = false
		if g < 0.2 and br < 0.05:
			coast += 1
		if br > 0.05:
			braking += 1
		rpm_sum += float(r[C_RPM])
		rpm_min = minf(rpm_min, float(r[C_RPM]))
		var y: float = absf(float(r[C_YAW]))
		yaw_sum += y
		yaw_peak = maxf(yaw_peak, y)
		var h: float = float(r[C_HAND])
		if h > 0.35 and prev_hand <= 0.35:
			pulls += 1
		if h > 0.1:
			hand_ticks += 1
		prev_hand = h
		var st: float = float(r[C_STEER])
		if st >= STEER_HYST:
			if steer_side < 0:
				reversals += 1
			steer_side = 1
		elif st <= -STEER_HYST:
			if steer_side > 0:
				reversals += 1
			steer_side = -1
		v_sum += float(r[C_V])
	if float(run_len) / HZ >= EPISODE_S:
		episodes += 1
	var dur: float = float(cnt) / HZ
	var minutes: float = maxf(dur / 60.0, 1e-3)
	out["drift_from_s"] = snappedf(float(rows[i_a][C_S]), 0.1)
	out["drift_to_s"] = snappedf(float(rows[i_b][C_S]), 0.1)
	out["drift_s"] = snappedf(dur, 0.01)
	out["continuity_drift"] = snappedf(float(slide_ticks) / maxf(1.0, cnt), 0.001)
	out["straight_s"] = snappedf(float(straight) / HZ, 0.01)
	out["straight_share"] = snappedf(float(straight) / maxf(1.0, cnt), 0.001)
	out["straight_episodes"] = episodes
	out["gas_mean"] = snappedf(gas_sum / maxf(1.0, cnt), 0.001)
	out["on_throttle_share"] = snappedf(float(on_thr) / maxf(1.0, cnt), 0.001)
	out["coast_share"] = snappedf(float(coast) / maxf(1.0, cnt), 0.001)
	out["brake_share"] = snappedf(float(braking) / maxf(1.0, cnt), 0.001)
	out["lifts"] = lifts
	out["lifts_per_min"] = snappedf(float(lifts) / minutes, 0.1)
	out["rpm_mean"] = snappedf(rpm_sum / maxf(1.0, cnt), 1.0)
	out["rpm_min"] = snappedf(rpm_min, 1.0)
	out["yaw_mean_dps"] = snappedf(yaw_sum / maxf(1.0, cnt), 0.1)
	out["yaw_peak_dps"] = snappedf(yaw_peak, 0.1)
	out["hand_pulls"] = pulls
	out["hand_s"] = snappedf(float(hand_ticks) / HZ, 0.01)
	out["steer_reversals"] = reversals
	out["steer_rev_per_min"] = snappedf(float(reversals) / minutes, 0.1)
	out["mean_kmh"] = snappedf(v_sum / maxf(1.0, cnt) * 3.6, 0.1)
	_transitions(rows, layout, out)
	_initiations(rows, layout, out)
	return out

## Linked changes of direction: from the last tick of the old slide (>= 15 deg) to the first tick of the new one.
static func _transitions(rows: Array, layout, out: Dictionary) -> void:
	var tr := geometric_transitions(layout)
	var s0: float = float(layout.scoring_s)
	var s1: float = float(layout.finish_s)
	var list := []
	var windows := []
	for k in range(tr.size()):
		var st: float = float(tr[k][0])
		var sig_new: float = float(tr[k][1])
		var lo := maxf(s0, st - TRANS_WIN_M)
		var hi := minf(s1, st + TRANS_WIN_M)
		if k > 0:
			lo = maxf(lo, 0.5 * (st + float(tr[k - 1][0])))
		if k + 1 < tr.size():
			hi = minf(hi, 0.5 * (st + float(tr[k + 1][0])))
		windows.append([lo, hi])
		var last_old := -1
		var found := -1
		for i in range(rows.size()):
			var r: Array = rows[i]
			var s: float = float(r[C_S])
			if s < lo:
				continue
			if s > hi:
				break
			var beta: float = float(r[C_BETA])
			var a_old: float = beta * sig_new       # model angle > 0 = left drift = briefing direction -1
			var a_new: float = -beta * sig_new
			if a_old >= SLIDE_DEG:
				last_old = i
			elif a_new >= SLIDE_DEG and last_old >= 0:
				found = i
				break
		var e := {"s": snappedf(st, 0.1), "dir": int(sig_new)}
		if found < 0:
			e["linked"] = false
			e["why"] = "no slide before" if last_old < 0 else "no slide after"
			list.append(e)
			continue
		var io := last_old
		var inn := found
		var ysum := 0.0
		var ypk := 0.0
		var below := 0
		var vmin := INF
		var rmin := INF
		var gsum := 0.0
		var cross := INF
		var upk := 0.0
		for i in range(io, inn + 1):
			var r: Array = rows[i]
			var y: float = absf(float(r[C_YAW]))
			ysum += y
			ypk = maxf(ypk, y)
			if r.size() > C_YMAX and float(r[C_YMAX]) > 1.0:
				upk = maxf(upk, y / float(r[C_YMAX]))
			if absf(float(r[C_BETA])) < STRAIGHT_DEG:
				below += 1
			vmin = minf(vmin, float(r[C_V]))
			rmin = minf(rmin, float(r[C_RPM]))
			gsum += float(r[C_GAS])
			if cross == INF and -float(r[C_BETA]) * sig_new >= 0.0:
				cross = float(r[C_S])
		var rpre := 0.0
		var pulls := 0
		var prev_h := 0.0
		for i in range(maxi(0, io - int(PRE_RPM_S * HZ)), inn + 1):
			var r: Array = rows[i]
			if i <= io:
				rpre = maxf(rpre, float(r[C_RPM]))
			var h: float = float(r[C_HAND])
			if h > 0.35 and prev_h <= 0.35:
				pulls += 1
			prev_h = h
		var m: int = inn - io + 1
		e["linked"] = true
		e["dur_s"] = snappedf(float(rows[inn][C_T]) - float(rows[io][C_T]), 0.01)
		e["dist_m"] = snappedf(float(rows[inn][C_S]) - float(rows[io][C_S]), 0.1)
		e["yaw_peak_dps"] = snappedf(ypk, 0.1)
		e["yaw_mean_dps"] = snappedf(ysum / m, 0.1)
		e["yaw_util_peak"] = snappedf(upk, 0.001)          # share of the car's own rotation ceiling used (0..1)
		e["below10_s"] = snappedf(float(below) / HZ, 0.01)
		e["v_in_kmh"] = snappedf(float(rows[io][C_V]) * 3.6, 0.1)
		e["v_out_kmh"] = snappedf(float(rows[inn][C_V]) * 3.6, 0.1)
		e["v_min_kmh"] = snappedf(vmin * 3.6, 0.1)
		e["rpm_before"] = snappedf(rpre, 1.0)
		e["rpm_min"] = snappedf(rmin, 1.0)
		e["rpm_drop"] = snappedf(maxf(0.0, rpre - rmin), 1.0)
		e["gas_mean"] = snappedf(gsum / m, 0.001)
		e["hand_pulls"] = pulls
		e["cross_vs_switch_m"] = snappedf(cross - st, 0.1) if cross < INF else null
		list.append(e)
	out["transitions"] = list
	var keys := ["dur_s", "yaw_peak_dps", "yaw_mean_dps", "below10_s", "rpm_drop", "gas_mean", "yaw_util_peak"]
	var linked := 0
	var sums := {}
	var maxs := {}
	for k in keys:
		sums[k] = 0.0
		maxs[k] = 0.0
	for e in list:
		if not bool(e["linked"]):
			continue
		linked += 1
		for k in keys:
			sums[k] += float(e[k])
			maxs[k] = maxf(float(maxs[k]), float(e[k]))
	out["trans_count"] = list.size()
	out["trans_linked"] = linked
	for k in keys:
		out["trans_%s_mean" % k] = snappedf(float(sums[k]) / maxf(1.0, linked), 0.001) if linked > 0 else null
	out["trans_dur_s_max"] = snappedf(float(maxs["dur_s"]), 0.01) if linked > 0 else null
	out["trans_rpm_drop_max"] = snappedf(float(maxs["rpm_drop"]), 1.0) if linked > 0 else null
	out["trans_below10_s_total"] = snappedf(float(sums["below10_s"]), 0.01)
	# a change of slide direction (>= 15 deg one way to >= 15 deg the other) outside every transition window
	var flips := 0
	var side := 0
	for r in rows:
		var s: float = float(r[C_S])
		if s < s0 or s > s1:
			continue
		var b: float = float(r[C_BETA])
		var now := 1 if b >= SLIDE_DEG else (-1 if b <= -SLIDE_DEG else 0)
		if now == 0:
			continue
		if side != 0 and now != side:
			var inside := false
			for w in windows:
				if s >= float(w[0]) and s <= float(w[1]):
					inside = true
			if not inside:
				flips += 1
		side = now
	out["unplanned_flips"] = flips

## Drift initiation per Outer Zone: where the slide that carries the car into the zone began (metres before the
## zone's entry; negative = it began inside the zone, late). carried = the slide was carried from an earlier corner.
## gap_straight_s: the longest stretch below 10 deg between the previous zone's end and this zone's slide; a zone
## after the first is RE-INITIATED when that stretch is REINIT_S or longer (the car straightened in between; a quick
## change of direction crosses 10 deg in well under that).
const REINIT_S := 0.5
static func _initiations(rows: Array, layout, out: Dictionary) -> void:
	var ozs := []
	for z in layout.zones:
		if str(z["kind"]) == "OZ":
			ozs.append(z)
	ozs.sort_custom(func(p, q): return float(p["s0"]) < float(q["s0"]))
	var list := []
	var prev_end := -INF
	var first_init = null
	var reinit := 0
	for z in ozs:
		var zs0: float = float(z["s0"])
		var zs1: float = float(z["s1"])
		var side: float = float(z["side"])          # model angle * side > 0 = sliding this zone's way
		var ie := -1
		for i in range(rows.size()):
			if float(rows[i][C_S]) >= zs0:
				ie = i
				break
		var e := {"id": z["id"]}
		if ie < 0:
			e["init_m"] = null
			list.append(e)
			continue
		if float(rows[ie][C_BETA]) * side >= SLIDE_DEG:
			var j := ie
			while j > 0 and float(rows[j - 1][C_BETA]) * side >= SLIDE_DEG:
				j -= 1
			e["init_m"] = snappedf(zs0 - float(rows[j][C_S]), 0.1)
			e["carried"] = float(rows[j][C_S]) < prev_end
			e["_j"] = j
		else:
			var j2 := ie
			while j2 < rows.size() and float(rows[j2][C_S]) <= zs1 and float(rows[j2][C_BETA]) * side < SLIDE_DEG:
				j2 += 1
			if j2 >= rows.size() or float(rows[j2][C_S]) > zs1:
				e["init_m"] = null
			else:
				e["init_m"] = snappedf(zs0 - float(rows[j2][C_S]), 0.1)
				e["_j"] = j2
			e["carried"] = false
		# the longest stretch below 10 deg from the previous zone's end to where this zone's slide began
		var gap := 0.0
		if prev_end > -INF and e.has("_j"):
			var run := 0
			var best := 0
			for i in range(rows.size()):
				var si: float = float(rows[i][C_S])
				if i > int(e["_j"]):
					break
				if si < prev_end:
					continue
				if absf(float(rows[i][C_BETA])) < STRAIGHT_DEG:
					run += 1
					best = maxi(best, run)
				else:
					run = 0
			gap = float(best) / HZ
		e["gap_straight_s"] = snappedf(gap, 0.01)
		e.erase("_j")
		if e["init_m"] != null:
			if first_init == null:
				first_init = e["init_m"]
			elif gap >= REINIT_S:
				reinit += 1
		elif first_init != null:
			reinit += 1                       # never slid this zone's way: counts as a lost drift
		list.append(e)
		prev_end = zs1
	out["oz_init"] = list
	out["first_init_m"] = first_init
	out["reinitiations"] = reinit

## ---------------------------------------------------------------- amendment 2: the personalities' style targets
## Pre-registered in docs/dev/track_intel/driver/PHASE_D_PREREG_AMENDMENT_2.md before any counted V3 run.
## [metric, "<=" or ">=", target, penalty weight per unit of miss]. The zero-collision gates (S1-S3) and the profile
## gates of amendment 1 (A1, A2, R, Z) are unchanged and come first; these only rank and judge the STYLE.
const TARGETS := {
	"SAFE": [["trans_dur_s_mean", "<=", 1.5, 20.0], ["trans_below10_s_mean", "<=", 0.9, 20.0], ["straight_s", "<=", 2.0, 5.0],
		["trans_rpm_drop_mean", "<=", 1500.0, 0.01], ["on_throttle_share", ">=", 0.5, 40.0], ["coast_share", "<=", 0.05, 100.0],
		["brake_share", "<=", 0.08, 100.0], ["first_init_m", ">=", 0.0, 0.5], ["reinitiations", "<=", 0.0, 10.0],
		["continuity_drift", ">=", 0.8, 40.0], ["angle_rate_rms", "<=", 20.0, 1.0], ["steer_rev_per_min", "<=", 10.0, 3.0]],
	"PRO": [["trans_dur_s_mean", "<=", 1.0, 20.0], ["trans_below10_s_mean", "<=", 0.55, 20.0], ["straight_s", "<=", 1.0, 5.0],
		["trans_rpm_drop_mean", "<=", 800.0, 0.01], ["on_throttle_share", ">=", 0.65, 40.0], ["coast_share", "<=", 0.03, 100.0],
		["brake_share", "<=", 0.05, 100.0], ["first_init_m", ">=", 5.0, 0.5], ["reinitiations", "<=", 0.0, 10.0],
		["continuity_drift", ">=", 0.9, 40.0], ["trans_yaw_util_peak_mean", ">=", 0.85, 40.0], ["steer_rev_per_min", "<=", 12.0, 3.0]],
	"CONTENT": [["trans_dur_s_mean", "<=", 0.9, 20.0], ["trans_below10_s_mean", "<=", 0.5, 20.0], ["straight_s", "<=", 0.8, 5.0],
		["trans_rpm_drop_mean", "<=", 600.0, 0.01], ["on_throttle_share", ">=", 0.7, 40.0], ["coast_share", "<=", 0.03, 100.0],
		["brake_share", "<=", 0.05, 100.0], ["first_init_m", ">=", 10.0, 0.5], ["reinitiations", "<=", 0.0, 10.0],
		["continuity_drift", ">=", 0.92, 40.0], ["trans_yaw_util_peak_mean", ">=", 0.9, 40.0], ["steer_rev_per_min", "<=", 12.0, 3.0]],
}
## How much the style weighs against amendment 1's quality terms in the search, per personality.
const STYLE_WEIGHT := {"SAFE": 0.6, "PRO": 1.0, "CONTENT": 1.2}
## Anti-cheat (every profile): not rewarded, penalised, and a style gate. A change of direction the car does not link
## (no slide before or after), a slide flip outside a transition, more DRIFT pulls than initiations + transitions,
## more than HAND_S_PER_PULL seconds of handbrake per allowed pull.
const W_UNLINKED := 20.0
const W_FLIP := 30.0
const W_PULL := 10.0
const W_HAND_S := 10.0
const HAND_S_PER_PULL := 0.35

## The style judgement of one run: {penalty (>= 0), gates {name: {pass, value}}, all (bool)}.
## angle_rate_rms: amendment 1's angle-rate RMS of the run (deg/s), for SAFE's smoothness.
static func evaluate(style: Dictionary, profile: String, angle_rate_rms: float) -> Dictionary:
	var gates := {}
	var pen := 0.0
	if not bool(style.get("available", false)) or not style.has("trans_count"):
		return {"penalty": 999.0, "gates": {"available": {"pass": false, "value": "no style data"}}, "all": false}
	for t in TARGETS[profile]:
		var key: String = t[0]
		var v = angle_rate_rms if key == "angle_rate_rms" else style.get(key)
		var target: float = float(t[2])
		var miss := 0.0
		if v == null:
			# no linked transition / no initiation measured: the worst case of the metric (a full miss of 2 units)
			miss = 2.0 if key != "trans_rpm_drop_mean" else 2000.0
		elif str(t[1]) == "<=":
			miss = maxf(0.0, float(v) - target)
		else:
			miss = maxf(0.0, target - float(v))
		pen += miss * float(t[3])
		gates[key] = {"pass": v != null and miss <= 0.0, "value": "%s %s %s (target)" % ["-" if v == null else str(v), t[1], str(target)]}
	var unlinked: int = int(style["trans_count"]) - int(style["trans_linked"])
	var allowed_pulls: int = 1 + int(style["trans_count"]) + int(style.get("reinitiations", 0))
	var extra_pulls: int = maxi(0, int(style["hand_pulls"]) - allowed_pulls)
	var extra_hand: float = maxf(0.0, float(style["hand_s"]) - HAND_S_PER_PULL * allowed_pulls)
	var flips: int = int(style.get("unplanned_flips", 0))
	pen += W_UNLINKED * unlinked + W_FLIP * flips + W_PULL * extra_pulls + W_HAND_S * extra_hand
	gates["linked_transitions"] = {"pass": unlinked == 0, "value": "%d of %d linked" % [int(style["trans_linked"]), int(style["trans_count"])]}
	gates["no_unplanned_flips"] = {"pass": flips == 0, "value": "%d flips" % flips}
	gates["handbrake_use"] = {"pass": extra_pulls == 0 and extra_hand <= 0.0,
		"value": "%d pulls (allowed %d), %.2f s (allowed %.2f)" % [int(style["hand_pulls"]), allowed_pulls, float(style["hand_s"]), HAND_S_PER_PULL * allowed_pulls]}
	var all := true
	for g in gates:
		all = all and bool(gates[g]["pass"])
	return {"penalty": snappedf(pen, 0.01), "gates": gates, "all": all}
