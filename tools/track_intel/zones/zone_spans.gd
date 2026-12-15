extends SceneTree
## #164 REF LAB 1.5: the outer-zone spans of every hub track, file vs the LAB corner rule
## (nti_reference_layout.apply_corner_spans). Prints one ZONES line per track; --out writes JSON.
const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const REF_TRACK = preload("res://scripts/track_intel/reference/nti_reference_track.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--out")
	var report := []
	for t in HUB.TRACKS:
		var tr = REF_TRACK.new()
		tr.track_data_path = t["path"]
		tr.with_props = false
		tr.with_environment = false
		tr.build()
		var before := {}
		for z in tr.layout.zones:
			before[z["id"]] = [float(z["s0"]), float(z["s1"])]
		var ch: Array = tr.layout.apply_corner_spans()
		var rows := []
		for z in tr.layout.zones:
			rows.append({"id": z["id"], "kind": z["kind"], "s": snappedf(float(z["s"]), 0.1),
				"file": [snappedf(before[z["id"]][0], 0.1), snappedf(before[z["id"]][1], 0.1)],
				"lab_1_5": [snappedf(float(z["s0"]), 0.1), snappedf(float(z["s1"]), 0.1)],
				"length_m": snappedf(float(z["length"]), 0.1), "source": str(z.get("length_source", "layout file"))})
		report.append({"ref": t["ref"], "name": t["name"], "path": t["path"], "changed": ch.size(), "zones": rows})
		var txt := ""
		for r in rows:
			if r["kind"] == "OZ":
				txt += "%s %.0f-%.0f -> %.0f-%.0f (%.0f m)  " % [r["id"], r["file"][0], r["file"][1], r["lab_1_5"][0], r["lab_1_5"][1], r["length_m"]]
		print("ZONES %s %s" % [t["ref"], txt])
		tr.free()
	if i >= 0:
		var f := FileAccess.open(a[i + 1], FileAccess.WRITE)
		f.store_string(JSON.stringify({"rule": "REF LAB 1.5 outer zone = corner span (nti_reference_layout.apply_corner_spans)", "tracks": report}, "  "))
	quit()
