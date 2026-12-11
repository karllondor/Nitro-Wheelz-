extends SceneTree
## NITRO TRACK INTELLIGENCE 1.0 · Phase B (#159): render the DRIFT LINE DEBUG VIEW (real track nodes in
## the selected event mode + direction, real event paint, read-only overlays, legend, validator) for
## the Gate B owner review. Needs a rendering display, e.g.
##   xvfb-run -s "-screen 0 1920x1920x24" Godot --path game --resolution 1920x1080 \
##     --script res://tests/track_intel/nti_event_capture.gd -- --out /abs/dir [--only a,b]
## Writes PNGs + shots.json into --out only. Portrait shots resize the window to 1080x1920.

const LAB = preload("res://scenes/labs/event_intel_lab.tscn")
const BRIDGE = preload("res://scripts/track_intel/nti_event_bridge.gd")

## [name, track, mode, direction, focus, toggles, extra]. focus: "fit" | "s:<authored s>:<extent m>".
## extra: car / profile / "portrait".
const SHOTS := [
    ["01_workshop_practice_authored", "workshop", "practice", 1, "fit", {}, {}],
    ["02_workshop_club_authored", "workshop", "club", 1, "fit", {}, {}],
    ["03_workshop_pro_authored", "workshop", "pro", 1, "fit", {}, {}],
    ["04_workshop_practice_reversed", "workshop", "practice", -1, "fit", {}, {}],
    ["05_workshop_club_reversed", "workshop", "club", -1, "fit", {}, {}],
    ["06_workshop_pro_reversed", "workshop", "pro", -1, "fit", {}, {}],
    ["07_workshop_practice_detail_guidance", "workshop", "practice", 1, "s:330:130", {"candidates": true}, {}],
    ["08_workshop_club_detail", "workshop", "club", 1, "s:330:130", {}, {}],
    ["09_workshop_pro_detail", "workshop", "pro", 1, "s:330:130", {}, {}],
    ["10_workshop_pro_detail_paint_only", "workshop", "pro", 1, "s:330:130", {"judged": false, "bands": false, "markers": false, "labels": false}, {}],
    ["11_workshop_pro_detail_overlay_only", "workshop", "pro", 1, "s:330:130", {"paint": false, "bands": false, "markers": false, "labels": false}, {}],
    ["12_workshop_club_detail_reversed", "workshop", "club", -1, "s:330:130", {}, {}],
    ["13_workshop_pro_detail_reversed", "workshop", "pro", -1, "s:330:130", {}, {}],
    ["14_workshop_club_candidates_vs_judged", "workshop", "club", 1, "s:330:130", {"candidates": true, "bands": false}, {}],
    ["15_workshop_pro_footprint_profile_pro", "workshop", "pro", 1, "s:330:130", {"footprint": true, "bands": false}, {"profile": "PRO", "car": "blue"}],
    ["16_fuji_practice_authored", "fuji", "practice", 1, "fit", {}, {}],
    ["17_fuji_club_authored", "fuji", "club", 1, "fit", {}, {}],
    ["18_fuji_pro_authored", "fuji", "pro", 1, "fit", {}, {}],
    ["19_fuji_club_reversed", "fuji", "club", -1, "fit", {}, {}],
    ["20_fuji_pro_reversed", "fuji", "pro", -1, "fit", {}, {}],
    ["21_fuji_club_kerb_detail", "fuji", "club", 1, "s:180:90", {"kerbs": true}, {}],
    ["22_fuji_pro_kerb_detail", "fuji", "pro", 1, "s:180:90", {"kerbs": true}, {}],
    ["23_fuji_pro_kerb_detail_reversed", "fuji", "pro", -1, "s:180:90", {"kerbs": true}, {}],
    ["24_touge_practice_authored", "touge", "practice", 1, "fit", {"candidates": true}, {}],
    ["25_touge_club_authored", "touge", "club", 1, "fit", {}, {}],
    ["26_touge_pro_authored", "touge", "pro", 1, "fit", {}, {}],
    ["27_touge_club_reversed", "touge", "club", -1, "fit", {}, {}],
    ["28_touge_pro_reversed", "touge", "pro", -1, "fit", {}, {}],
    ["29_sweepers_club_lab_what_if", "sweepers", "club", 1, "fit", {"candidates": true}, {}],
    ["30_portrait_workshop_club_authored", "workshop", "club", 1, "fit", {}, {"portrait": true}],
    ["31_portrait_workshop_pro_reversed", "workshop", "pro", -1, "fit", {}, {"portrait": true}],
    ["32_portrait_fuji_pro_kerb_detail", "fuji", "pro", 1, "s:180:70", {"kerbs": true}, {"portrait": true}],
    # Read-only preview of the track the Terrain Builder last SAVED (only when the profile holds one).
    ["33_builder_saved_track_club", "my_terrain", "club", 1, "fit", {}, {}],
    ["34_builder_saved_track_pro_reversed", "my_terrain", "pro", -1, "fit", {}, {}],
]
const DEFAULT_TOGGLES := {"bands": true, "edges": true, "kerbs": true, "candidates": false, "judged": true, "paint": true,
    "markers": true, "footprint": false, "labels": true, "legend": true}

var out := ""

func _initialize() -> void:
    _run.call_deferred()

func _arg(n: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(n)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _run() -> void:
    out = _arg("--out")
    if out == "" or DisplayServer.get_name() == "headless":
        printerr("FAIL: nti_event_capture needs --out <abs dir> and a rendering display (xvfb-run)")
        quit(2)
        return
    DirAccess.make_dir_recursive_absolute(out)
    var only := _arg("--only").split(",", false)
    var landscape := root.size
    var lab = LAB.instantiate()
    root.add_child(lab)
    var meta: Array = []
    var failures := 0
    var loaded := ""
    for shot in SHOTS:
        var nm: String = shot[0]
        if not only.is_empty() and not only.has(nm):
            continue
        var extra: Dictionary = shot[6]
        if str(shot[1]).begins_with("my_") and lab.data_for(shot[1]).is_empty():
            print("SKIP %s: no saved Builder track in this profile (read-only; nothing created)" % nm)
            continue
        var want := Vector2i(1080, 1920) if bool(extra.get("portrait", false)) else landscape
        if root.size != want:
            root.size = want
            for f in 6:
                await process_frame
        var tg := DEFAULT_TOGGLES.duplicate()
        tg.merge(shot[5], true)
        lab.toggles = tg
        lab.car = str(extra.get("car", "e30"))
        lab.profile = str(extra.get("profile", "SAFE"))
        if loaded != shot[1]:
            lab.load_track(shot[1])
            loaded = shot[1]
        lab.mode = shot[2]
        lab.direction = shot[3]
        lab.sheet_tab = int(extra.get("tab", 0))
        lab.rebuild()
        lab._layout_ui()
        for f in 3:
            await process_frame
        var cam := _focus(lab, shot[4])
        for f in 8:
            await process_frame
        var img: Image = root.get_texture().get_image()
        var path := out.path_join(nm + ".png")
        var err := img.save_png(path)
        if err != OK:
            failures += 1
        var an: Dictionary = lab.analysis
        var v: Dictionary = an.validation
        meta.append({"name": nm, "track": shot[1], "title": lab.geometry.title, "mode": shot[2], "direction": shot[3],
            "production_event": an.production_event, "production_mode": an.production_mode, "lab_what_if": an.lab_what_if,
            "geometry_hash": lab.geometry.geometry_hash(), "layout_hash": an.layout_hash,
            "judged_zones": (an.layout.zones as Array).size(), "candidates": (an.candidates as Array).size(),
            "structural": v.structural, "dynamic": v.dynamic, "counts": v.counts, "toggles": tg,
            "car": lab.car, "profile": lab.profile, "profile_vs_bands": str((v.profiles.get(lab.profile, {}) as Dictionary).get("structural", "N/A")),
            "viewport": [img.get_width(), img.get_height()], "camera": cam, "png_sha256": FileAccess.get_sha256(path),
            "source_file_sha256": FileAccess.get_sha256(str(lab.entry(shot[1])[2])) if str(shot[1]).begins_with("my_") else ""})
        print("shot %s %dx%d %s %s %+d zones %d structural %s" % [nm, img.get_width(), img.get_height(), shot[1], shot[2], shot[3], (an.layout.zones as Array).size(), v.structural])
    var f2 := FileAccess.open(out.path_join("shots.json"), FileAccess.WRITE)
    f2.store_string(JSON.stringify({"renderer": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(),
        "godot": Engine.get_version_info().string, "shots": meta}, "  ", false))
    f2.close()
    if failures == 0:
        print("PASS: %d event debug view shots" % meta.size())
    quit(0 if failures == 0 else 1)

func _focus(lab, spec: String) -> Dictionary:
    var parts := spec.split(":")
    if parts[0] == "fit":
        lab.fit()
        return {"mode": "fit", "camera_size": lab.camera.size, "position": [lab.camera.position.x, lab.camera.position.z]}
    # "s:<authored s>:<extent>": the same place on the map in both directions (reversed s' = L - s).
    var g = lab.geometry
    var s := float(parts[1])
    if lab.direction < 0:
        s = g.length - s
    var p: Vector3 = g.frame_at(s).position
    lab.focus(Vector2(p.x, p.z), Vector2(float(parts[2]), float(parts[2])))
    return {"mode": "s", "authored_s": float(parts[1]), "extent_m": float(parts[2]), "camera_size": lab.camera.size,
        "position": [lab.camera.position.x, lab.camera.position.z]}
