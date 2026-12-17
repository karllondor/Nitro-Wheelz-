extends RefCounted
## #161 Phase D (amendment 1d, owner point 4 "vehicle-specific speed planning") · the forward acceleration a car
## can keep WHILE HOLDING A DRIFT, identified from its own production drive model (NitroDriveModel +
## car_catalog.configure_model, stock, read-only; nothing in the physics changes).
##
## The #157 planner assumes 0.6 x the straight-line acceleration in every drift or transition station. That is
## close for KAIJU (27 m/s2 of drive) and far off for LADA (11.8 m/s2): LADA gains 0.8-2.5 m/s2 at a 25 deg
## drift and nothing at 35 deg, so a plan built on 0.6 x drive asks for speeds LADA cannot reach in a slide, and
## the #157 controller only starts a drift above 0.88 x the planned speed (tools/track_intel/driver/accel_check.gd).
##
## Identification: flick into a slide at v0, then hold the angle at the target with steering feedback and a
## constant gas; the best dv/dt over one held second (angle within 8 deg of the target the whole time) across a
## small gain/gas grid. Cells the simple hold cannot keep are filled from the next smaller angle, falling to
## zero over 12 deg. Deterministic, cached per car.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")

const VERSION := "nti-drift-accel-1"
const DT := 1.0 / 60.0
const V_KMH := [40.0, 55.0, 70.0]
const BETA := [25.0, 35.0, 45.0]
const FALLOFF_DEG := 12.0
const FLOOR := 0.3

static var _cache := {}

## {version, v_kmh, beta_deg, held[[bool]], accel[[float]]} (rows: speed, columns: angle).
static func identify(variant: String) -> Dictionary:
	if _cache.has(variant):
		return _cache[variant]
	var held := []
	var acc := []
	for v0k in V_KMH:
		var hrow := []
		var arow := []
		var prev_b := 0.0
		var prev_a := NAN
		for bt in BETA:
			var best := -INF
			for g in [1.0, 0.7]:
				for s0 in [0.15, 0.35, 0.55]:
					for ks in [0.4, 0.8, 1.4]:
						best = maxf(best, _hold(variant, float(v0k) / 3.6, float(bt), s0, ks, g))
			var ok := best > -INF
			var a: float = best
			if not ok:
				a = FLOOR if is_nan(prev_a) else prev_a * maxf(0.0, 1.0 - (float(bt) - prev_b) / FALLOFF_DEG)
			hrow.append(ok)
			arow.append(snappedf(a, 0.001))
			prev_b = float(bt)
			prev_a = a
		held.append(hrow)
		acc.append(arow)
	var out := {"version": VERSION, "variant": variant, "v_kmh": V_KMH, "beta_deg": BETA, "held": held, "accel": acc}
	_cache[variant] = out
	return out

## Forward acceleration (m/s2, at least FLOOR) holding |beta_deg| at speed v_mps, bilinear in the table,
## clamped at its edges (below 25 deg the 25 deg value: conservative).
static func accel(variant: String, beta_deg: float, v_mps: float) -> float:
	var t: Dictionary = identify(variant)
	var vk: float = clampf(v_mps * 3.6, V_KMH[0], V_KMH[V_KMH.size() - 1])
	var b: float = clampf(absf(beta_deg), BETA[0], BETA[BETA.size() - 1])
	var i := 0
	while i < V_KMH.size() - 2 and vk > V_KMH[i + 1]:
		i += 1
	var j := 0
	while j < BETA.size() - 2 and b > BETA[j + 1]:
		j += 1
	var fv: float = (vk - V_KMH[i]) / (V_KMH[i + 1] - V_KMH[i])
	var fb: float = (b - BETA[j]) / (BETA[j + 1] - BETA[j])
	var a: Array = t["accel"]
	var top: float = lerpf(float(a[i][j]), float(a[i][j + 1]), fb)
	var bot: float = lerpf(float(a[i + 1][j]), float(a[i + 1][j + 1]), fb)
	return maxf(FLOOR, lerpf(top, bot, fv))

static func _hold(variant: String, v0: float, bt: float, s0: float, ks: float, g: float) -> float:
	var m := NitroDriveModel.new()
	CARS.configure_model(m, variant)
	m.reset(Vector2.ZERO, 0.0)
	m.velocity = Vector2(0.0, -v0)
	for i in 12:
		m.step(DT, -0.9, 0.0, 0.0, 1.0)
	var run := 0
	var v_start := 0.0
	for i in 150:
		var e: float = bt - m.drift_angle
		var us: float = clampf(s0 + ks * e / 10.0, -1.0, 1.0)
		m.step(DT, -us, g, 0.0, 0.0)
		if absf(m.drift_angle) > 100.0 or m.signed_forward_speed_mps() < 1.0:
			return -INF
		if absf(m.drift_angle - bt) <= 8.0:
			if run == 0:
				v_start = m.speed_mps()
			run += 1
			if run >= 60:
				return (m.speed_mps() - v_start) / (float(run - 1) * DT)
		else:
			run = 0
	return -INF

## The largest drift angle (deg) this car can hold at v_mps without losing speed: where the identified in-drift
## acceleration (interpolated in speed, not floored) crosses zero. 25 when even 25 deg loses speed; NO_CAP when
## it never crosses inside the table (the car can carry its speed at every identified angle).
const NO_CAP := 90.0

static func sustain_beta(variant: String, v_mps: float) -> float:
	var t: Dictionary = identify(variant)
	var vk: float = clampf(v_mps * 3.6, V_KMH[0], V_KMH[V_KMH.size() - 1])
	var i := 0
	while i < V_KMH.size() - 2 and vk > V_KMH[i + 1]:
		i += 1
	var fv: float = (vk - V_KMH[i]) / (V_KMH[i + 1] - V_KMH[i])
	var a: Array = t["accel"]
	var prev := NAN
	for j in BETA.size():
		var aj: float = lerpf(float(a[i][j]), float(a[i + 1][j]), fv)
		if aj <= 0.0:
			if j == 0:
				return float(BETA[0])
			return float(BETA[j - 1]) + (float(BETA[j]) - float(BETA[j - 1])) * prev / (prev - aj)
		prev = aj
	return NO_CAP
