extends SceneTree
## Issue #109 developer probe (needs a display; NOT in run_godot_checks.sh). The REAL garage scene with each A86
## car selected: which body GLB / albedo it loaded, texture and video memory reported by the renderer, and a
## screenshot of the garage as the player sees it. Desktop GL Compatibility numbers; NOT a phone measurement.
##   OUT_DIR=/abs/dir [QUALITY=AUTO|LOW|MEDIUM|HIGH|ULTRA] xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/a86_garage_probe.gd
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const GARAGE_SCENE = "res://scenes/garage.tscn"
const IDS: Array[String] = ["e30", "a86_kitsune", "a86_kaiju"]

func _initialize() -> void:
    call_deferred("_run")

func _frames(n: int) -> void:
    for i in range(n):
        await process_frame

func _mem() -> Dictionary:
    return {"texture_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
        "video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
        "buffer_mb": snappedf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, 0.1),
        "static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)}

func _run() -> void:
    var out_dir := OS.get_environment("OUT_DIR")
    if out_dir == "":
        out_dir = ProjectSettings.globalize_path("user://a86_garage/")
    DirAccess.make_dir_recursive_absolute(out_dir)
    var q := OS.get_environment("QUALITY")
    var restore: int = DEV.render_quality()
    if q != "":
        DEV.set_render_quality(DEV.RENDER_PROFILE_BASE + ["AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA"].find(q))
    var report := {"quality_option": DEV.RENDER_QUALITY_NAMES[DEV.render_quality()], "hq_allowed": NitroGlbCar.showroom_hq_allowed(), "cars": {}}
    var garage: Control = (load(GARAGE_SCENE) as PackedScene).instantiate()
    root.add_child(garage)
    await _frames(30)
    report["garage_only"] = _mem()
    for id in IDS:
        var t0 := Time.get_ticks_usec()
        garage.call("_choose", id)
        await process_frame
        var spawn_ms := (Time.get_ticks_usec() - t0) / 1000.0
        await _frames(40)
        var car = garage.get("car")
        var entry: Dictionary = _mem()
        entry["spawn_ms_first_frame"] = snappedf(spawn_ms, 0.1)
        if car is NitroGlbCar:
            var tex: Texture2D = (car as NitroGlbCar).paint_material.get_shader_parameter("albedo_tex")
            entry["loaded_glb"] = (car as NitroGlbCar).loaded_glb
            entry["albedo_px"] = tex.get_width() if tex != null else 0
        # frame time over 120 frames (desktop, Xvfb: indicative only)
        var f0 := Time.get_ticks_usec()
        await _frames(120)
        entry["mean_frame_ms_desktop_xvfb"] = snappedf((Time.get_ticks_usec() - f0) / 120000.0, 0.01)
        report["cars"][id] = entry
        root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("garage_%s.png" % id))
        print("GARAGE ", id, " ", JSON.stringify(entry))
    var f := FileAccess.open(out_dir.path_join("garage_probe.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify(report, "  ", false))
    f.close()
    if q != "":
        DEV.set_render_quality(restore)   # the probe must not change the player's setting
    print("DONE garage probe ", JSON.stringify(report))
    quit(0)
