extends SceneTree
## NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): render the TRACK ZONES LAB (real track nodes +
## read-only zone overlay) top-down for the Gate A visual review. Needs a rendering display, e.g.
##   xvfb-run -s "-screen 0 1600x1600x24" Godot --path game --resolution 1600x1600 \
##     --script res://tests/track_intel/nti_capture.gd -- --out /abs/dir [--only name1,name2]
## Writes PNGs + shots.json (track, view, geometry hash, camera) into --out only.

const LAB = preload("res://scenes/labs/track_zones_lab.tscn")

## [name, track key, reversed, zones on, focus]. focus: "fit" | "corner:<id>" | "s:<station>:<extent m>"
## | "crossing:<extent m>" | "seam:<extent m>" | "width:<extent m>" (largest legal-width change).
const SHOTS := [
    ["01_sweepers_overview_zones_off", "sweepers", false, false, "fit"],
    ["02_sweepers_overview_zones_on", "sweepers", false, true, "fit"],
    ["03_sweepers_overview_reversed", "sweepers", true, true, "fit"],
    ["04_sweepers_seam_detail", "sweepers", false, true, "seam:70"],
    ["05_sweepers_seam_detail_reversed", "sweepers", true, true, "seam:70"],
    ["06_sweepers_corner_detail_off", "sweepers", false, false, "corner:C02:90"],
    ["07_sweepers_corner_detail_on", "sweepers", false, true, "corner:C02:90"],
    ["08_driftwood_overview", "driftwood", false, true, "fit"],
    ["09_driftwood_tightest_corner", "driftwood", false, true, "tightest:140"],
    ["10_shin_kawa_variable_width", "shin_kawa", false, true, "width:120"],
    ["11_workshop_road_overview", "workshop", false, true, "fit"],
    ["12_workshop_road_detail", "workshop", false, true, "corner:C02:90"],
    ["13_touge_route_overview", "touge", false, true, "fit"],
    ["14_touge_route_detail", "touge", false, true, "tightest:90"],
    ["15_fuji_node_editor_overview", "fuji", false, true, "fit"],
    ["16_tiles_overview", "tiles", false, true, "fit"],
    ["17_tiles_tightest_join", "tiles", false, true, "tightest:110"],
    ["18_park_route_overview", "park_route", false, true, "fit"],
    ["19_park_route_crossing", "park_route", false, true, "crossing:40"],
    ["20_park_eight_large_crossing", "park_eight_large", false, true, "fit"],
    ["21_park_eight_small", "park_eight_small", false, true, "fit"],
    ["22_park_donut_left", "park_donut_left", false, true, "fit"],
    ["23_cargo_overview", "cargo", false, true, "fit"],
    ["24_cargo_crossing_detail", "cargo", false, true, "crossing:60"],
    ["25_testandori_overview", "testandori", false, true, "fit"],
    ["26_lab_ui_park_route", "park_route", false, true, "fit", "ui"],
]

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
        printerr("FAIL: nti_capture needs --out <abs dir> and a rendering display (xvfb-run)")
        quit(2)
        return
    DirAccess.make_dir_recursive_absolute(out)
    var only := _arg("--only").split(",", false)
    var lab = LAB.instantiate()
    root.add_child(lab)
    var record := []
    var loaded := ""
    for shot in SHOTS:
        var name_: String = shot[0]
        if not only.is_empty() and not only.has(name_):
            continue
        if loaded != shot[1]:
            lab.reversed_view = false
            lab.load_track(shot[1])
            loaded = shot[1]
            if lab.overlay == null or lab.geometry == null:
                printerr("FAIL: lab could not build %s" % shot[1])
                quit(1)
                return
            for f in 4:
                await process_frame
        lab.set_reversed(bool(shot[2]))
        lab.overlay.visible = bool(shot[3])
        if lab.ui_layer != null:
            lab.ui_layer.visible = shot.size() > 5 and str(shot[5]) == "ui"
        var view := _focus(lab, str(shot[4]))
        for f in 6:
            await process_frame
        await RenderingServer.frame_post_draw
        var img: Image = root.get_texture().get_image()
        var path := out.path_join(name_ + ".png")
        img.save_png(path)
        var g = lab.geometry
        record.append({"shot": name_, "track": shot[1], "title": g.title, "direction": g.direction,
            "zones_visible": bool(shot[3]), "focus": str(shot[4]), "view": view,
            "geometry_hash": g.geometry_hash(), "zones_hash": g.zones_hash(), "size": [img.get_width(), img.get_height()],
            "renderer": RenderingServer.get_current_rendering_driver_name(), "adapter": RenderingServer.get_video_adapter_name()})
        print("SHOT ", name_, " ", img.get_size(), " ", view)
    var f := FileAccess.open(out.path_join("shots.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify(record, "  "))
    f.close()
    print("PASS: %d NTI captures in %s" % [record.size(), out])
    quit()

func _focus(lab, spec: String) -> Dictionary:
    var g = lab.geometry
    var parts := spec.split(":")
    var centre := Vector2.ZERO
    var extent := 80.0
    match parts[0]:
        "fit":
            lab.fit()
            return {"mode": "fit", "camera_size": lab.camera.size, "centre": [lab.camera.position.x, lab.camera.position.z]}
        "corner":
            extent = float(parts[2])
            for c in g.corner_runs():
                if c.id == parts[1]:
                    centre = g.planar(g.index_of_s(float(c.apex_s)))
        "tightest":
            extent = float(parts[1])
            var best := 0.0
            for k in g.n:
                if absf(g.kappa[k]) > best:
                    best = absf(g.kappa[k])
                    centre = g.planar(k)
        "seam":
            extent = float(parts[1])
            centre = g.planar(0)
        "crossing":
            extent = float(parts[1])
            var acc := Vector2.ZERO
            var count := 0
            for k in g.n:
                if g.flags[k] & g.F_CROSSING:
                    acc += g.planar(k)
                    count += 1
            centre = acc / maxf(count, 1.0)
        "width":
            extent = float(parts[1])
            var best2 := -1.0
            for k in g.n:
                var d := absf(g.legal_width(k + 1) - g.legal_width(k - 1))
                if d > best2:
                    best2 = d
                    centre = g.planar(k)
        "s":
            extent = float(parts[2])
            centre = g.planar(g.index_of_s(float(parts[1])))
    lab.focus(centre, Vector2(extent, extent))
    return {"mode": parts[0], "centre": [snappedf(centre.x, 0.01), snappedf(centre.y, 0.01)], "extent_m": extent,
        "camera_size": lab.camera.size}
