extends SceneTree
## #164 REF LAB 1.5: wall_clearance_min() must equal min(wall_clearance()) over the ten body probes.
## Poses all over every union route (centre to beyond the walls, every heading), seeded, plus timings.
##   godot --headless --path game --script ../tools/track_intel/perf/clearance_sweep.gd -- [--poses 3000]
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const REF_TRACK = preload("res://scripts/track_intel/reference/nti_reference_track.gd")

var old_closer := 0

## exact union sd without the U_SAFE deep-cell shortcut (every segment, every nose): a slow referee
func _sd_exact(tr, q: Vector2) -> float:
	var z: float = tr._u_sdn_brute(q).z
	for f in tr.u_fillets:
		z = minf(z, tr._u_fillet_sdn(f, q).z)
	return z

func _dense(tr, q: Vector2, rmax: float) -> float:
	var u := Vector3(0.0, 0.0, _sd_exact(tr, q))
	if u.z >= 0.0 or u.z <= -rmax:
		return -u.z
	var best := rmax + 0.01
	for k in 3600:
		var dir := Vector2.from_angle(TAU * k / 3600.0)
		var r: float = -u.z
		while r < best:
			var z: float = _sd_exact(tr, q + dir * r)
			if z >= -0.001:
				best = r
				break
			r += maxf(-z, 0.001)
	return best

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--poses")
	var poses: int = int(a[i + 1]) if i >= 0 else 3000
	var fails := 0
	for t in HUB.TRACKS:
		for key in ["path", "v11", "v13"]:
			if not t.has(key):
				continue
			var tr = REF_TRACK.new()
			tr.track_data_path = t[key]
			tr.with_props = false
			tr.with_environment = false
			tr.build()
			var rng := RandomNumberGenerator.new()
			rng.seed = 1645
			var mism := 0
			var big := 0
			var max_diff := 0.0
			var old_us := 0
			var new_us := 0
			var worst_old := 0
			var worst_new := 0
			var n: int = tr.centerline.size()
			for k in poses:
				var j: int = rng.randi_range(0, n - 2)
				var c: Vector2 = tr.centerline[j]
				var tan: Vector2 = (tr.centerline[j + 1] - c).normalized()
				var nrm := Vector2(-tan.y, tan.x)
				var pos: Vector2 = c + nrm * rng.randf_range(-1.1, 1.1) * float(tr.halfwidths[j])
				var h: float = rng.randf_range(-PI, PI)
				var fwd := Vector2(sin(h), -cos(h))
				var rgt := Vector2(cos(h), sin(h))
				var pts := PackedVector2Array()
				for o in tr.BODY_PROBES:
					pts.append(pos + fwd * (o.x * tr.body_half_length) + rgt * (o.y * tr.body_half_width))
				var t0 := Time.get_ticks_usec()
				var old := INF
				for q in pts:
					old = minf(old, tr.wall_clearance(q, j))
				var t1 := Time.get_ticks_usec()
				var nw: float = tr.wall_clearance_min(pts, j)
				var t2 := Time.get_ticks_usec()
				old_us += t1 - t0
				new_us += t2 - t1
				worst_old = maxi(worst_old, t1 - t0)
				worst_new = maxi(worst_new, t2 - t1)
				var diff: float = absf(nw - old) if old < 6.0 or nw < 6.0 else 0.0
				max_diff = maxf(max_diff, diff)
				if diff > 0.01:
					big += 1
					if big <= 4:
						# referee: sphere tracing with 3600 rays, 1 mm tolerance, on the exact union sd (no deep-cell shortcut)
						var dense := INF
						for q in pts:
							dense = minf(dense, _dense(tr, q, 6.0) + 0.05)
						var closer: String = "NEW" if absf(nw - dense) < absf(old - dense) else "OLD"
						# the boundary pieces are the drawn edge polyline (chords of the offset curve), up to ~2 cm
						# inside the capsule edge the sd uses on curves: allowed 2.5 cm
						if absf(nw - dense) > 0.025:
							old_closer += 1
						print("  DIFF>1cm %s pose %d at (%.2f, %.2f) old %.4f new %.4f referee %.4f -> %s closer, new off by %.4f" % [t["ref"], k, pos.x, pos.y, old, nw, dense, closer, absf(nw - dense)])
				if (old <= 0.03) != (nw <= 0.03):
					mism += 1
			fails += mism
			print("SWEEP %s %-5s union=%s poses=%d contact_flips=%d diff>1cm=%d max_diff=%.4f  old mean %.3f ms max %.2f ms | new mean %.3f ms max %.2f ms" % [t["ref"], key,
				str(tr.physical_union), poses, mism, big, max_diff, old_us / 1000.0 / poses, worst_old / 1000.0, new_us / 1000.0 / poses, worst_new / 1000.0])
			tr.free()
	print("SWEEP RESULT %s (%d contact flips; %d checked differences where 1.5 is off the exact referee by more than 2.5 cm)" % ["PASS" if fails == 0 and old_closer == 0 else "FAIL", fails, old_closer])
	quit(0 if fails == 0 and old_closer == 0 else 1)
