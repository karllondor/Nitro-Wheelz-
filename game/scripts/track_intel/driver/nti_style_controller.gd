extends NitroProController
## #161 Phase D, amendment 2 (V3 DRIVING STYLE) · the #157 Pro Driver policy with the commitment a drift
## competitor drives with, as GENERAL numbers of θ (no station, no track). It still only outputs the four real
## inputs (steer, gas, brake, handbrake) through the #157 session's InputMap path; the car is the unchanged
## production NitroDriveModel. Every number below defaults to the #157 value: with the defaults this policy IS the
## #157 policy (same operations in the same order; nti_ai_driver_test checks a v2 checkpoint's trace hash).
##
##   st_trans_gas     throttle while swinging through a linked change of direction (#157: 0.35, a lift)
##   st_init_gas      throttle held with the DRIFT (handbrake) pull at initiation (#157: 0, a closed throttle)
##   st_hold_gas      base throttle of the held slide (#157: 0.78) ...
##   st_gas_floor     ... and its lowest value (#157: 0.56)
##   st_v_init        a drift starts only above this share of the planned speed (#157: 0.88) ...
##   st_v_hold        ... and an established slide is held above this share (#157: 0.78); below it the car
##                    straightens on grip
##   st_brake         scale of the in-slide speed brake (#157: 1)
##   st_entry_lead_s  initiation looks this much further ahead (s) for the next drift corner, so the slide starts
##                    earlier where the plan and the walls allow (#157: 0)
##   st_flick_s       Scandinavian flick: for this long (s) before the initiation point the car is steered AWAY
##                    from the corner (st_flick_amp), then into it; 0 = never. Offered to the predictive search as
##                    one more candidate (prm[7]), so it is used only where the car's own model predicts it keeps
##                    the slide on the line and off the walls (adaptive), never forced.
##   st_flick_amp     the feint's steering (0..1)
##   st_swing         0 = the #157 swing only; 1 = the predictive search may also choose, per change of direction,
##                    a POWER swing (full throttle with the steering) or a DRIFT TAP swing (the handbrake held
##                    only while the car still points the old way: the model's flick yaw on the press, then the
##                    throttle of st_trans_gas). Candidate prm[8] = 0 / 1 / 2; the car's own model picks.
##   st_tap_deg       the DRIFT TAP swing holds the handbrake while the angle the new way is below -st_tap_deg

const LAB_PHYS = preload("res://scripts/track_intel/physics/nti_lab_physics.gd")
const STYLE_KEYS := {"st_trans_gas": 0.35, "st_init_gas": 0.0, "st_hold_gas": 0.78, "st_gas_floor": 0.56,
	"st_v_init": 0.88, "st_v_hold": 0.78, "st_brake": 1.0, "st_entry_lead_s": 0.0, "st_flick_s": 0.0, "st_flick_amp": 0.5,
	"st_swing": 0.0, "st_tap_deg": 12.0}

var st := {}
var flick_on := false
var swing_on := false
var flicks := 0                     # ticks driven with the feint (real car only; for the report)

func setup(r: NitroProRoute, p: NitroProPlan, variant: String, prof: Dictionary, seed_value: int, strat := "mpc",
		source: NitroDriveModel = null) -> void:
	super.setup(r, p, variant, prof, seed_value, strat, source)
	# REF LAB 1.9 PHYSICS LAB: when the race car runs a LAB yaw-ceiling variant (nti_lab_drive_model.gd), the
	# driver's predictor runs the same script and numbers (its mental model = the car). STOCK: nothing happens here.
	if source != null and LAB_PHYS.is_lab_model(source):
		LAB_PHYS._swap_to_lab(sim)
		sim.copy_lab_from(source, false)
		for k in NitroDriveModel.OPTIONAL_SLIDE_TUNABLES:
			sim.set(k, source.get(k))
		predictor_exact = source.real == null
		_lab_sim = true
	st = {}
	for k in STYLE_KEYS:
		st[k] = float(prof.get(k, STYLE_KEYS[k]))
	flick_on = float(st["st_flick_s"]) > 0.02
	swing_on = float(st["st_swing"]) > 0.5
	params = _nominal()

## #157's seven policy numbers + prm[7] flick (0/1) + prm[8] swing technique (0 #157, 1 power, 2 DRIFT tap)
func _nominal() -> PackedFloat32Array:
	var p9 := PackedFloat32Array(P_NOMINAL)
	p9.append(0.0)
	p9.append(0.0)
	return p9

## #157's candidate set (same order, so with the flick off the search picks exactly what #157 picks), plus the
## flick toggle when the flick is allowed.
func _candidates() -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	var base := params
	while base.size() < 9:
		base = base.duplicate()
		base.append(0.0)
	var nom := _nominal()
	out.append(base)
	if base != nom:
		out.append(nom)
	var steps := [[0, 1.2], [0, -1.2], [1, 0.08], [1, -0.08], [2, 6.0], [2, -6.0], [3, 0.15], [3, -0.15],
		[4, 0.12], [4, -0.12]]
	for stp in steps:
		var c := base.duplicate()
		var i: int = stp[0]
		c[i] = c[i] + float(stp[1])
		c[0] = clampf(c[0], -3.0, 3.0)
		c[1] = clampf(c[1], 0.75, 1.15)
		c[2] = clampf(c[2], -12.0, 12.0)
		c[3] = clampf(c[3], -0.35, 0.35)
		c[4] = clampf(c[4], -0.3, 0.2)
		out.append(c)
	var pw := base.duplicate()
	pw[5] = 1.0 - pw[5]
	out.append(pw)
	var rel := base.duplicate()
	rel[6] = 1.0 - rel[6]
	out.append(rel)
	out.append(PackedFloat32Array([0.0, 0.85, 0.0, 0.0, -0.1, base[5], 0.0, 0.0, 0.0]))
	if flick_on:
		var fl := base.duplicate()
		fl[7] = 1.0 - fl[7]
		out.append(fl)
	if swing_on:
		for tq in [0.0, 1.0, 2.0]:
			if tq != base[8]:
				var sw := base.duplicate()
				sw[8] = tq
				out.append(sw)
	return out

## REF LAB 1.9: the LAB model's gate state travels with the car's state into every prediction.
func _copy_state(model: NitroDriveModel) -> void:
	super._copy_state(model)
	if _lab_sim:
		sim.copy_lab_from(model, true)

var _lab_sim := false

func tick(model: NitroDriveModel, dt: float, clock: float) -> Vector4:
	_feinting = false
	var u := super.tick(model, dt, clock)
	if _feinting:
		flicks += 1
	return u

var _feinting := false

## The #157 policy (pro_controller.gd policy(), pd-controller-1.1) with the style numbers in place of its
## constants. Comments marked V3 are the only changes.
func policy(m: NitroDriveModel, j: int, prm: PackedFloat32Array) -> Vector4:
	var ds := route.step_m()
	var v := m.speed_mps()
	var vel := m.velocity
	var f := m.forward()
	var k_ref := route._idx(j + int(round(maxf(v, 3.0) * 0.25 / ds)))
	var zone := plan.zone[k_ref]
	var br := plan.beta_ref[k_ref]
	var vr := plan.v_ref[k_ref] * prm[1]
	var look := clampf(4.0 + 0.45 * v, 6.0, 28.0)
	var kt := j + int(round(look / ds))
	var ti := route._idx(kt)
	var target := plan.line_point(kt) + Vector2(-route.ty[ti], route.tx[ti]) * prm[0]
	var to := target - m.position
	var dir_v := vel / v if v > 3.0 else f
	var alpha := atan2(dir_v.x * to.y - dir_v.y * to.x, dir_v.dot(to))
	var kappa := 2.0 * sin(alpha) / maxf(to.length(), 1.0)
	var steer := 0.0
	var gas := 0.0
	var brake := 0.0
	var hand := 0.0
	var drift_zone := (zone == NitroProPlan.ZONE_DRIFT or zone == NitroProPlan.ZONE_TRANSITION) and absf(br) > 8.0
	var lead_s: float = st["st_entry_lead_s"]
	var k_v := k_ref                       # V3: the station whose planned speed gates the drift
	if not drift_zone and lead_s > 0.0 and absf(m.drift_angle) < 8.0:
		# V3 earlier initiation: the next drift corner, looked for lead_s further ahead while the car is straight
		var k_e := route._idx(j + int(round(maxf(v, 3.0) * (0.25 + lead_s) / ds)))
		var z_e := plan.zone[k_e]
		if (z_e == NitroProPlan.ZONE_DRIFT or z_e == NitroProPlan.ZONE_TRANSITION) and absf(plan.beta_ref[k_e]) > 8.0:
			drift_zone = true
			br = plan.beta_ref[k_e]
			k_v = k_e
	if drift_zone:
		var k_fl := route._idx(j + int(round(maxf(v, 3.0) * 0.6 / ds)))
		var br_fl := plan.beta_ref[k_fl]
		if absf(br_fl) > 8.0 and signf(br_fl) != signf(br):
			br = br_fl
	if prm[6] > 0.5:
		drift_zone = false
	var a := 0.0
	var dirn := 0.0
	if drift_zone:
		dirn = -signf(br)
		a = -m.drift_angle * dirn
	# V3: st_v_init / st_v_hold in place of 0.88 / 0.78
	var v_init := maxf(float(profile.min_drift_kmh) / 3.6, float(st["st_v_init"]) * plan.v_ref[k_v])
	var hold_ok := a > 8.0 and v > maxf(float(profile.min_drift_kmh) / 3.6, float(st["st_v_hold"]) * plan.v_ref[k_ref])
	if hold_ok and v > 3.0:
		var tj := route._idx(j)
		var cross := absf(dir_v.x * route.ty[tj] - dir_v.y * route.tx[tj])
		hold_ok = cross < 0.8 or dir_v.dot(Vector2(route.tx[tj], route.ty[tj])) > 0.6
	var feint := false
	if drift_zone and (v > v_init or hold_ok):
		var want := absf(br) + prm[2]
		if a < 0.4 * want and a > -8.0:
			steer = dirn * 0.9
			if prm[5] > 0.5:
				gas = 1.0
			else:
				hand = 1.0 if a < 0.25 * want else 0.0
				gas = float(st["st_init_gas"]) if hand > 0.0 else 0.85        # V3: throttle with the DRIFT pull
		elif a <= -8.0:
			steer = dirn * 1.0
			gas = float(st["st_trans_gas"])                                    # V3: swing throttle
			var tq: float = prm[8] if prm.size() > 8 else 0.0
			if tq > 1.5:
				hand = 1.0 if a < -float(st["st_tap_deg"]) else 0.0            # V3: DRIFT tap swing
			elif tq > 0.5:
				gas = 1.0                                                     # V3: power swing
		else:
			var a_lat := clampf(absf(m.yaw_rate) * v, 0.6 * float(caps.a_drift), 1.7 * float(caps.a_drift))
			var need := kappa * dirn
			var v_des := sqrt(a_lat / need) if need > 0.004 else v + 4.0
			v_des = clampf(v_des, 0.6 * vr, 1.25 * vr)
			var a_need := v * v * need
			var slope := maxf(float(caps.get("a_beta_c1", 0.1)), 0.08)
			var d_beta := clampf((a_need - a_lat) / slope, -14.0, 8.0) * 0.5
			var deficit := maxf(0.0, plan.v_ref[k_ref] - v) * 3.6
			if d_beta > 0.0 and v < 0.95 * plan.v_ref[k_ref]:
				d_beta = 0.0
			want = clampf(want + d_beta - minf(8.0, 0.5 * deficit), maxf(12.0, want - 16.0), want + 8.0)
			var e := (want - a) / 10.0
			steer = clampf(dirn * (0.45 + prm[3] + 0.35 * e), -1.0, 1.0)
			var floor_g: float = st["st_gas_floor"]                             # V3: hold throttle base / floor
			gas = clampf(float(st["st_hold_gas"]) + prm[4] + 0.2 * (v_des - v), floor_g, 1.0)
			if e < 0.0:
				gas = minf(gas, clampf(0.9 + 0.3 * e + prm[4], floor_g, 1.0))
			if v > v_des + 1.5:
				brake = clampf(0.12 * (v - v_des - 1.5), 0.0, 0.45) * float(st["st_brake"])   # V3: brake scale
			if e < -1.5:
				gas = 0.45
	else:
		var delta := atan(kappa * float(caps.wheelbase))
		steer = clampf(delta / _lock(v), -1.0, 1.0)
		var ev := vr - v
		if ev > -0.5:
			gas = clampf(0.35 + 0.3 * ev, 0.0, 1.0)
		elif ev < -1.2:
			brake = clampf(-0.25 * (ev + 1.2), 0.0, 1.0)
		var slip := absf(m.drift_angle)
		if slip > 12.0:
			var into := steer * -signf(m.drift_angle)
			if into > 0.3:
				steer = 0.3 * signf(steer)
			gas = lerpf(0.45, 0.05, clampf((v - 14.0) / 16.0, 0.0, 1.0))
			brake = 0.0
		elif slip > 4.0:
			gas = minf(gas, lerpf(0.55, 0.25, clampf((v - 14.0) / 16.0, 0.0, 1.0)))
		if absf(steer) > 0.5:
			gas = minf(gas, 0.75)
		if flick_on and prm.size() > 7 and prm[7] > 0.5 and prm[6] < 0.5 and slip < 8.0:
			# V3 Scandinavian flick: the drift corner starts within st_flick_s past the initiation look-ahead;
			# steer away from it (the feint), keep the revs up, then the initiation above steers into it
			var k_f := route._idx(j + int(round(maxf(v, 3.0) * (0.25 + lead_s + float(st["st_flick_s"])) / ds)))
			var z_f := plan.zone[k_f]
			var b_f := plan.beta_ref[k_f]
			if (z_f == NitroProPlan.ZONE_DRIFT or z_f == NitroProPlan.ZONE_TRANSITION) and absf(b_f) > 8.0 \
					and v > maxf(float(profile.min_drift_kmh) / 3.6, float(st["st_v_init"]) * plan.v_ref[k_f]):
				steer = signf(b_f) * float(st["st_flick_amp"])      # away: model angle > 0 = left drift = steer right
				gas = maxf(gas, 0.6)
				brake = 0.0
				feint = true
	if m == sim:
		return Vector4(steer, gas, brake, hand)
	_feinting = feint
	return Vector4(steer, gas, brake, hand)
