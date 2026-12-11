extends SceneTree
## NITRO PRO DRIVER LAB (#157): driver OFF vs ON benchmark on identical scenes and settings.
## For each mode (off / feedback / mpc) the same course and car are loaded the normal way and run
## for the same number of 120 Hz physics ticks. Recorded per tick: the wall-clock time of the whole
## engine frame (headless with --fixed-fps 120 the engine runs frames back to back, one physics
## tick each, so the time between two physics frames is the full cost of that tick: race tick and,
## when ON, the driver), the driver's own controller time (NitroProController stats), static memory
## and object count. Real-time stability = share of ticks whose frame time exceeds the 8.33 ms
## budget of a 120 Hz tick. Headless numbers isolate simulation + driver cost; rendering cost is not
## part of this benchmark. In "off" nobody drives: the car stays at the normal start.
##   --course sweepers --car red --seconds 40 [--out file.json]

const RACE = preload("res://scenes/race.tscn")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const FIX = preload("res://scripts/labs/pro_driver/pro_fixtures.gd")

func _initialize() -> void:
    call_deferred("_main")

func _arg(name: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(name)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

static func _pct(a: Array, q: float) -> float:
    if a.is_empty():
        return 0.0
    var s := a.duplicate()
    s.sort()
    return float(s[clampi(int(round(q * float(s.size() - 1))), 0, s.size() - 1)])

func _main() -> void:
    if not FileAccess.file_exists("user://NITRO_PRO_DRIVER_LAB_PROFILE"):
        printerr("FAIL: refusing to run outside an isolated LAB profile")
        quit(2)
        return
    var course := _arg("--course", "sweepers")
    var car := _arg("--car", "red")
    var ticks := int(float(_arg("--seconds", "40")) * 120.0)
    var out := {"course": course, "car": car, "ticks": ticks, "godot": Engine.get_version_info().string,
        "physics_ticks": Engine.physics_ticks_per_second, "headless": DisplayServer.get_name() == "headless",
        "processor": OS.get_processor_name(), "cores": OS.get_processor_count(), "modes": {}}
    for mode in ["off", "feedback", "mpc"]:
        ProjectSettings.set_setting("nitro/selected_track", FIX.track_path(course))
        ProjectSettings.set_setting("nitro/car_variant", CARS.valid(car))
        ProjectSettings.set_setting("nitro/park_mode", "free")
        var race = RACE.instantiate()
        root.add_child(race)
        var guard := 0
        while not race.venue_ready and guard < 6000:
            await process_frame
            guard += 1
        for i in 60:
            await physics_frame
        var s: NitroProSession = null
        if mode != "off":
            s = NitroProSession.new()
            s.attach(race, "PRO", 1, mode)
        var phys_ms: Array = []
        var mem_max := 0.0
        var objects_max := 0.0
        var t0 := Time.get_ticks_usec()
        var last := t0
        for i in ticks:
            await physics_frame
            var now := Time.get_ticks_usec()
            phys_ms.append(float(now - last) / 1000.0)
            last = now
            mem_max = maxf(mem_max, Performance.get_monitor(Performance.MEMORY_STATIC))
            objects_max = maxf(objects_max, Performance.get_monitor(Performance.OBJECT_COUNT))
        var wall := float(Time.get_ticks_usec() - t0) / 1e6
        var over := 0
        for x in phys_ms:
            if float(x) > 1000.0 / 120.0:
                over += 1
        var r := {"frame_ms_p50": snappedf(_pct(phys_ms, 0.5), 0.001), "frame_ms_p95": snappedf(_pct(phys_ms, 0.95), 0.001),
            "frame_ms_p99": snappedf(_pct(phys_ms, 0.99), 0.001), "frame_ms_max": snappedf(_pct(phys_ms, 1.0), 0.001), "ticks_over_budget": over,
            "ticks_over_budget_share": snappedf(float(over) / float(ticks), 0.0001),
            "static_memory_mb_max": snappedf(mem_max / 1048576.0, 0.01), "objects_max": int(objects_max),
            "wall_s": snappedf(wall, 0.01), "sim_s_per_wall_s": snappedf(float(ticks) / 120.0 / wall, 0.01),
            "distance_m": 0.0}
        if s != null:
            var st: Dictionary = s.ctrl.stats
            r["controller_tick_us_mean"] = snappedf(float(st.tick_us_total) / maxf(float(st.ticks), 1.0), 0.1)
            r["controller_tick_us_p95"] = s.ctrl.tick_p95_us()
            r["replans"] = st.replans
            r["replan_us_mean"] = snappedf(float(st.plan_us_total) / maxf(float(st.replans), 1.0), 0.1)
            r["replan_us_max"] = st.plan_us_max
            r["plan_build_ms"] = s.plan.plan_ms
            r["distance_m"] = snappedf(s.odometer, 0.1)
            s.stop("bench_end")
        out.modes[mode] = r
        print("PD_BENCH ", mode, " ", JSON.stringify(r))
        race.queue_free()
        await process_frame
        await process_frame
    var path := _arg("--out", "")
    if path != "":
        var f := FileAccess.open(path, FileAccess.WRITE)
        f.store_string(JSON.stringify(out, " ", false))
        f.close()
    print("PASS: pd_bench")
    quit(0)
