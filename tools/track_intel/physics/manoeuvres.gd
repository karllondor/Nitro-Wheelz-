extends SceneTree
## PHYSICS EXPERIMENT 1.0 (#164 / #161 / #157) · controlled manoeuvres on the pure production drive model, per variant.
## The Phase C academy drift controller (nti_drift_controller.gd, a driver: speed, angle, path in; steer / gas / brake /
## handbrake out) drives with the car's STOCK gains from docs/dev/track_intel/academy/phase_c/drift_maps.json (no new
## tuning for any variant: "no new training"). Stepped like race.gd (2 x dt/2 per 120 Hz tick). No walls (flat pad).
##   eights    the Drift Park figure-eights (R19 large, R9 small) x SAFE / PRO / CONTENT
##   sbends    linked S-bends at radius 12 / 20 / 32 / 48 m (the speed follows the radius), beta target 35 deg:
##             the +35 -> -35 change of direction at different speeds
##   circle    constant radius 24 m held drift (angle steadiness, lateral error)
##   hairpin   180 deg at R 9 m between two straights
##   recovery  a held 30 deg drift on R 20 m released onto a straight: time to |angle| < 5 deg, overshoot, oscillation
##   map       held circles R 8-48 m x beta 10-50 deg, both sides: the speed x angle x radius capability map
##   stepsteer at 40-140 km/h: DRIFT pull + full lock + throttle for 1.2 s -> peak yaw rate vs the production ceiling
## Variants: the PHYSICS LAB ids, plus "NOCAP" (DIAGNOSTIC ONLY: ceiling x100 = the tyre-force-limited yaw, never a
## LAB variant) to show how much rotation the ceiling removes.
##   godot --headless --path game --script res://../tools/track_intel/physics/manoeuvres.gd -- --car a86_kaiju --variants A,B,C,D --out <dir>
const PHYS = preload("res://scripts/track_intel/physics/nti_lab_physics.gd")
const LAB_MODEL = preload("res://scripts/track_intel/physics/nti_lab_drive_model.gd")
const CATALOG = preload("res://scripts/vehicles/car_catalog.gd")
const CTRL = preload("res://scripts/track_intel/academy/nti_drift_controller.gd")
const LAYOUT = preload("res://scripts/park/park_layout.gd")
const TICK := 1.0 / 120.0
const SPIN_DEG := 115.0
const GAIN_KEYS := {"red": "lada_red__stock", "a86_kitsune": "kitsune__stock", "a86_kaiju": "kaiju_before__stock"}

var car := "a86_kaiju"
var gains := {}

func _arg(n: String, fallback := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(n)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
	_go.call_deferred()

func make(variant: String):
	var m = NitroDriveModel.new()
	CATALOG.configure_model(m, car)
	if variant == "NOCAP":
		PHYS.apply(m, "C")
		m.yaw_ceiling_scale = 100.0
		m.lab_variant = "NOCAP"
	else:
		PHYS.apply(m, variant)
	return m

func _ceiling_stock(m) -> float:
	var sf: float = clampf((1.0 - float(m.rear_traction)) / maxf(1e-3, 1.0 - float(m.rear_slide_grip)), 0.0, 1.0)
	return m.stock_ceiling(m.speed_mps(), sf) if m.has_method("stock_ceiling") else m._yaw_rate_limit(m.speed_mps(), sf)

## Drive a path with the academy controller. Returns per-tick arrays.
func drive(variant: String, path: PackedVector2Array, closed: bool, h0: float, v0: float, seconds: float, beta: float, profile := "PRO") -> Dictionary:
	var m = make(variant)
	var c = CTRL.new()
	c.set_profile(profile)
	c.gains = gains.duplicate()
	c.beta_target_deg = beta
	c.set_path(path, closed)
	m.reset(path[0], h0)
	m.velocity = m.forward() * v0
	var f := {"t": [], "v": [], "beta": [], "yaw": [], "ceil": [], "lat": [], "sigma": [], "steer": [], "gas": [], "brake": [], "hand": [], "x": [], "y": [], "s": []}
	var spin := false
	var n := int(round(seconds / TICK))
	var t := 0.0
	for i in n:
		var u: Dictionary = c.update(m, TICK)
		m.step(TICK * 0.5, u.steer, u.gas, u.brake, u.handbrake)
		m.step(TICK * 0.5, u.steer, u.gas, u.brake, u.handbrake)
		t += TICK
		f.t.append(t); f.v.append(m.speed_mps()); f.beta.append(m.drift_angle); f.yaw.append(rad_to_deg(m.yaw_rate))
		f.ceil.append(rad_to_deg(_ceiling_stock(m))); f.lat.append(float(c.last.get("lat", 0.0))); f.sigma.append(float(c.last.get("sigma", 0.0)))
		f.steer.append(u.steer); f.gas.append(u.gas); f.brake.append(u.brake); f.hand.append(u.handbrake); f.x.append(m.position.x); f.y.append(m.position.y)
		f.s.append(c.s)
		if absf(m.drift_angle) >= SPIN_DEG:
			spin = true
			break
		if not closed and c.s >= c.path_length() - 2.0:
			break
	f["spin"] = spin
	f["episodes"] = int(m.get("episodes")) if m.get("episodes") != null else 0
	f["boosted"] = int(m.get("boosted_ticks")) if m.get("boosted_ticks") != null else 0
	return f

## Every change of drift direction in a run: |angle| >= 15 deg on both sides within 1.5 s of the zero crossing.
func transitions(f: Dictionary, thr := 30.0) -> Array:
	var out := []
	var b: Array = f.beta
	var last_i := -1000
	for i in range(1, b.size()):
		if signf(b[i]) == signf(b[i - 1]) or b[i - 1] == 0.0 or i - last_i < 120:
			continue
		var lo: int = maxi(0, i - 180)
		var hi: int = mini(b.size() - 1, i + 180)
		var old_max := 0.0
		var new_max := 0.0
		var t_old := -1
		var t_new := -1
		for j in range(i - 1, lo - 1, -1):
			if signf(b[j]) == signf(b[i - 1]):
				old_max = maxf(old_max, absf(b[j]))
				if t_old < 0 and absf(b[j]) >= thr:
					t_old = j
		for j in range(i, hi + 1):
			if signf(b[j]) == signf(b[i]):
				new_max = maxf(new_max, absf(b[j]))
				if t_new < 0 and absf(b[j]) >= thr:
					t_new = j
		if old_max < 15.0 or new_max < 15.0:
			continue
		last_i = i
		var below := 0
		var a := i
		while a > lo and absf(b[a]) < 10.0:
			a -= 1
		var z := i
		while z < hi and absf(b[z]) < 10.0:
			z += 1
		below = z - a
		var yaw_pk := 0.0
		var util := 0.0
		var util_n := 0
		var acc_pk := 0.0
		var vmin: float = f.v[i]
		for j in range(maxi(lo, i - 60), mini(hi, i + 60)):
			yaw_pk = maxf(yaw_pk, absf(f.yaw[j]))
			if absf(f.yaw[j]) >= 0.98 * float(f.ceil[j]):
				util += 1
			if absf(f.yaw[j]) > float(f.ceil[j]) * 1.002:
				util_n += 1
			if j > 0:
				acc_pk = maxf(acc_pk, absf(f.yaw[j] - f.yaw[j - 1]) / TICK)
			vmin = minf(vmin, f.v[j])
		out.append({"t": snappedf(f.t[i], 0.01), "v_kmh": snappedf(f.v[i] * 3.6, 0.1), "v_min_kmh": snappedf(vmin * 3.6, 0.1),
			"old_max_deg": snappedf(old_max, 0.1), "new_max_deg": snappedf(new_max, 0.1),
			"swing_s": snappedf((t_new - t_old) * TICK, 0.01) if t_old >= 0 and t_new >= 0 else null,
			"below10_s": snappedf(below * TICK, 0.01), "yaw_peak_dps": snappedf(yaw_pk, 0.1), "yaw_acc_peak_dps2": snappedf(acc_pk, 1.0),
			"at_ceiling_share": snappedf(util / 120.0, 0.01), "above_stock_ceiling_s": snappedf(util_n * TICK, 0.01)})
	return out

func _mean(a: Array, key: String) -> Variant:
	var s := 0.0
	var n := 0
	for x in a:
		if x.get(key) != null:
			s += float(x[key])
			n += 1
	return snappedf(s / n, 0.01) if n > 0 else null

func _summ(f: Dictionary, tr: Array, t0 := 3.0) -> Dictionary:
	var lat := 0.0
	var bsd := []
	for i in f.t.size():
		if f.t[i] >= t0:
			lat = maxf(lat, absf(f.lat[i]))
	return {"spin": f.spin, "transitions": tr.size(), "swing_s": _mean(tr, "swing_s"), "below10_s": _mean(tr, "below10_s"),
		"yaw_peak_dps": _mean(tr, "yaw_peak_dps"), "yaw_acc_peak_dps2": _mean(tr, "yaw_acc_peak_dps2"), "v_kmh": _mean(tr, "v_kmh"),
		"v_min_kmh": _mean(tr, "v_min_kmh"), "above_stock_ceiling_s": _mean(tr, "above_stock_ceiling_s"), "at_ceiling_share": _mean(tr, "at_ceiling_share"),
		"max_lateral_m": snappedf(lat, 0.01), "gate_episodes": f.episodes, "boosted_substeps": f.boosted, "sim_s": snappedf(f.t[-1] if not f.t.is_empty() else 0.0, 0.01)}

func circle(radius: float, side: float, turns := 1.0) -> PackedVector2Array:
	var c := Vector2(radius * side, 0.0)
	var n: int = maxi(48, int(ceil(TAU * radius * turns / 0.75)))
	var pts := PackedVector2Array()
	var a0: float = (Vector2.ZERO - c).angle()
	for k in range(n):
		pts.append(c + Vector2.from_angle(a0 + side * TAU * turns * float(k) / float(n)) * radius)
	return pts

## Open polyline: [["straight", L], ["arc", R, deg, side], ...] starting at the origin heading north (-y).
func build(parts: Array) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2.ZERO])
	var p := Vector2.ZERO
	var h := 0.0      # heading: 0 = north (-y), + clockwise
	for seg in parts:
		if seg[0] == "straight":
			var n: int = maxi(1, int(ceil(float(seg[1]) / 0.75)))
			for k in n:
				p += Vector2(sin(h), -cos(h)) * (float(seg[1]) / n)
				pts.append(p)
		else:
			var r: float = float(seg[1])
			var ang: float = deg_to_rad(float(seg[2])) * float(seg[3])
			var n2: int = maxi(8, int(ceil(absf(ang) * r / 0.75)))
			for k in n2:
				var dh: float = ang / n2
				var chord := 2.0 * r * sin(absf(dh) * 0.5)
				h += dh * 0.5
				p += Vector2(sin(h), -cos(h)) * chord
				h += dh * 0.5
				pts.append(p)
	return pts

func _go() -> void:
	car = _arg("--car", "a86_kaiju")
	var out := _arg("--out", "")
	DirAccess.make_dir_recursive_absolute(out)
	var only := _arg("--only", "eights,sbends,circle,hairpin,recovery,map,stepsteer").split(",")
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../docs/dev/track_intel/academy/phase_c/drift_maps.json")))
	gains = (d["configs"][GAIN_KEYS[car]]["gains"] as Dictionary).duplicate()
	var res := {"car": car, "gains_from": GAIN_KEYS[car], "version": "nti-physics-manoeuvres-1", "variants": {}}
	for v in _arg("--variants", "A,B,C,D").split(","):
		var r := {}
		var t0 := Time.get_ticks_msec()
		if "eights" in only:
			r["eights"] = {}
			for prof in ["SAFE", "PRO", "CONTENT"]:
				for e in [[LAYOUT.EIGHT_LARGE_CENTRE, LAYOUT.EIGHT_LARGE_RADIUS], [LAYOUT.EIGHT_SMALL_CENTRE, LAYOUT.EIGHT_SMALL_RADIUS]]:
					var path: PackedVector2Array = LAYOUT.eight_path(e[0], e[1], LAYOUT.EIGHT_SPREAD, 0.75)
					var h0: float = atan2(path[1].x - path[0].x, -(path[1].y - path[0].y))
					var v0: float = clampf(sqrt(6.0 * float(e[1])), 8.0, 16.0)
					var f: Dictionary = drive(v, path, true, h0, v0, 40.0, float(CTRL.PROFILES[prof].beta_deg), prof)
					r["eights"]["R%d_%s" % [int(e[1]), prof]] = _summ(f, transitions(f, float(CTRL.PROFILES[prof].beta_deg) * 0.8))
		if "sbends" in only:
			r["sbends"] = {}
			for rad in [12.0, 20.0, 32.0, 48.0]:
				var parts := [["straight", 40.0]]
				var side := 1.0
				for k in 7:
					parts.append(["arc", rad, 110.0, side])
					side = -side
				parts.append(["straight", 60.0])
				var f2: Dictionary = drive(v, build(parts), false, 0.0, clampf(sqrt(5.0 * rad), 8.0, 22.0), 60.0, 35.0, "CONTENT")
				r["sbends"]["R%d" % int(rad)] = _summ(f2, transitions(f2, 28.0))
		if "circle" in only:
			var f3: Dictionary = drive(v, circle(24.0, 1.0, 1.0), true, 0.0, 12.0, 20.0, 30.0, "PRO")
			var bs := []
			for i in f3.t.size():
				if f3.t[i] >= 8.0:
					bs.append(-float(f3.beta[i]))
			var mu := 0.0
			for x in bs: mu += x
			mu /= maxf(1.0, bs.size())
			var sd := 0.0
			for x in bs: sd += (x - mu) * (x - mu)
			sd = sqrt(sd / maxf(1.0, bs.size()))
			var lat := 0.0
			for i in f3.t.size():
				if f3.t[i] >= 8.0:
					lat = maxf(lat, absf(f3.lat[i]))
			r["circle"] = {"spin": f3.spin, "beta_mean_deg": snappedf(mu, 0.1), "beta_sd_deg": snappedf(sd, 0.1), "max_lateral_m": snappedf(lat, 0.01),
				"v_kmh": snappedf(f3.v[-1] * 3.6, 0.1), "gate_episodes": f3.episodes}
		if "hairpin" in only:
			var f4: Dictionary = drive(v, build([["straight", 70.0], ["arc", 9.0, 180.0, 1.0], ["straight", 80.0]]), false, 0.0, 16.0, 30.0, 30.0, "PRO")
			var vmin := 999.0
			var lat2 := 0.0
			var bmax := 0.0
			for i in f4.t.size():
				vmin = minf(vmin, f4.v[i])
				lat2 = maxf(lat2, absf(f4.lat[i]))
				bmax = maxf(bmax, absf(f4.beta[i]))
			r["hairpin"] = {"spin": f4.spin, "completed": not f4.spin and f4.s[-1] > 140.0, "time_s": snappedf(f4.t[-1], 0.01), "v_min_kmh": snappedf(vmin * 3.6, 0.1),
				"max_lateral_m": snappedf(lat2, 0.01), "max_angle_deg": snappedf(bmax, 0.1), "gate_episodes": f4.episodes}
		if "recovery" in only:
			var f5: Dictionary = drive(v, build([["straight", 30.0], ["arc", 20.0, 300.0, 1.0], ["straight", 200.0]]), false, 0.0, 12.0, 30.0, 30.0, "PRO")
			# the straight starts where the controller's path distance passes the arc end
			var s_end: float = 30.0 + deg_to_rad(300.0) * 20.0
			var i0 := -1
			for i in f5.t.size():
				if f5.s[i] >= s_end:
					i0 = i
					break
			var rec := {"spin": f5.spin}
			if i0 > 0:
				var b0: float = f5.beta[i0]
				var settle := -1.0
				var over := 0.0
				var flips := 0
				var prev := signf(b0)
				for i in range(i0, f5.t.size()):
					var bb: float = f5.beta[i]
					if signf(bb) != prev and absf(bb) > 3.0:
						flips += 1
						prev = signf(bb)
					if signf(bb) != signf(b0):
						over = maxf(over, absf(bb))
					if settle < 0.0 and absf(bb) < 5.0:
						var ok := true
						for j in range(i, mini(f5.t.size(), i + 60)):
							ok = ok and absf(f5.beta[j]) < 5.0
						if ok:
							settle = f5.t[i] - f5.t[i0]
				var lat3 := 0.0
				for i in range(i0, f5.t.size()):
					lat3 = maxf(lat3, absf(f5.lat[i]))
				rec.merge({"angle_at_release_deg": snappedf(absf(b0), 0.1), "settle_s": snappedf(settle, 0.01) if settle >= 0.0 else null,
					"overshoot_deg": snappedf(over, 0.1), "sign_flips": flips, "max_lateral_m": snappedf(lat3, 0.01), "gate_episodes": f5.episodes})
			r["recovery"] = rec
		if "map" in only:
			var held := 0
			var cells := []
			for side in [-1.0, 1.0]:
				for rr in [8.0, 12.0, 16.0, 24.0, 32.0, 48.0]:
					for bb in [10.0, 20.0, 30.0, 40.0, 50.0]:
						var v0m: float = clampf(sqrt(6.0 * rr), 8.0, 18.0)
						var fm: Dictionary = drive(v, circle(rr, side), true, 0.0, v0m, 16.0, bb, "PRO")
						var vs := 0.0
						var bsum := 0.0
						var n := 0
						var bsq := 0.0
						for i in fm.t.size():
							if fm.t[i] >= 10.0:
								vs += fm.v[i]
								bsum += -side * float(fm.beta[i])
								bsq += pow(-side * float(fm.beta[i]), 2)
								n += 1
						var vm: float = vs / maxf(1, n)
						var bm: float = bsum / maxf(1, n)
						var bsd: float = sqrt(maxf(0.0, bsq / maxf(1, n) - bm * bm))
						var ok: bool = not fm.spin and n > 0 and absf(bm - bb) <= 4.0 and bsd <= 3.0
						if ok:
							held += 1
						cells.append({"side": side, "radius_m": rr, "beta_target": bb, "beta_mean": snappedf(bm, 0.1), "beta_sd": snappedf(bsd, 0.1),
							"v_kmh": snappedf(vm * 3.6, 0.1), "held": ok, "spin": fm.spin})
			r["map"] = {"held": held, "cells": cells}
		if "stepsteer" in only:
			var ss := []
			for kmh in [40.0, 60.0, 80.0, 100.0, 120.0, 140.0]:
				var m = make(v)
				m.reset(Vector2.ZERO, 0.0)
				m.velocity = Vector2(0, -kmh / 3.6)
				var pk := 0.0
				var pk_c := 0.0
				var bmax := 0.0
				for i in 144:
					var hb := 1.0 if i < 30 else 0.0
					m.step(TICK * 0.5, 1.0, 0.0 if i < 30 else 0.8, 0.0, hb)
					m.step(TICK * 0.5, 1.0, 0.0 if i < 30 else 0.8, 0.0, hb)
					if absf(rad_to_deg(m.yaw_rate)) > pk:
						pk = absf(rad_to_deg(m.yaw_rate))
						pk_c = rad_to_deg(_ceiling_stock(m))
					bmax = maxf(bmax, absf(m.drift_angle))
				ss.append({"kmh": kmh, "yaw_peak_dps": snappedf(pk, 0.1), "stock_ceiling_at_peak_dps": snappedf(pk_c, 0.1), "max_angle_deg": snappedf(bmax, 0.1)})
			r["stepsteer"] = ss
		r["ms"] = Time.get_ticks_msec() - t0
		res["variants"][v] = r
		print("MANOEUVRES %s %s done %d ms" % [car, v, r["ms"]])
		var fo := FileAccess.open(out.path_join("manoeuvres_%s.json" % car), FileAccess.WRITE)
		fo.store_string(JSON.stringify(res, " "))
		fo.close()
	print("MANOEUVRES DONE")
	quit(0)
