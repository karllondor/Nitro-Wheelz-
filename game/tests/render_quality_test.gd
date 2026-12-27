extends SceneTree
## v0.1.63 Task 01: rendering quality profiles and the sun-shadow root-cause fixes
## (render_quality.gd, race_environment.gd) on the real race scene, headless.
## Negative controls: the legacy v0.1.62 option still has UP normals on the walls,
## no sun roll and the 70 m range, so the checks below demonstrably detect the defects.
const RQ = preload("res://scripts/lighting/render_quality.gd")
const ENV = preload("res://scripts/lighting/race_environment.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const RACE = preload("res://scenes/race.tscn")
const BOOT = preload("res://scenes/boot.tscn")
const PARK = preload("res://scripts/park/park_layout.gd")
const TRACK := "res://tracks/testandori_raceway.json"
var failures := PackedStringArray()

func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() == 2 and args[0] == "--expect-render-option":
        var expected := int(args[1])
        var actual := ENV.shadow_quality()
        print("Cold process render option: ", ENV.SHADOW_QUALITY_NAMES[actual])
        quit(0 if actual == expected else 1)
        return
    call_deferred("_run")

func _check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)

func _run() -> void:
    var cfg := ConfigFile.new()
    cfg.load(DEV.PATH)
    var had_option := cfg.has_section_key("developer", "shadow_quality")
    var old_option: Variant = cfg.get_value("developer", "shadow_quality", ENV.SHADOW_QUALITY_DEFAULT)
    _profiles()
    _powervr_msaa_policy()
    await _powervr_msaa_override()
    _shadow_limits()
    _trial_policy()
    _physical_memory()
    _render_scale()
    _mipmaps()
    _receiver_geometry()
    await _race_checks()
    await _trial_lifecycle()
    await _menu_write_failure()
    await _surface_polish_lifecycle()
    cfg = ConfigFile.new()
    cfg.load(DEV.PATH)
    if had_option:
        cfg.set_value("developer", "shadow_quality", old_option)
    elif cfg.has_section_key("developer", "shadow_quality"):
        cfg.erase_section_key("developer", "shadow_quality")
    cfg.save(DEV.PATH)
    if failures.is_empty():
        print("PASS: render quality profiles per platform, safe clamps, render budget, mipmaps, wall and kerb normals, sun roll, profile cascade fits, legacy option unchanged")
        quit(0)
    else:
        printerr("FAIL: " + "; ".join(failures))
        quit(1)

func _powervr_msaa_policy() -> void:
    for profile in [RQ.Profile.AUTO, RQ.Profile.LOW, RQ.Profile.MEDIUM, RQ.Profile.HIGH, RQ.Profile.ULTRA]:
        var expected := RQ.PowerVRMsaaLab.OFF if profile >= RQ.Profile.HIGH else RQ.PowerVRMsaaLab.NATIVE
        for adapter in ["PowerVR Rogue BXM-8-256", "IMG BXM 8-256", "PowerVR (BXM-8-256)"]:
            _check(RQ.powervr_msaa_policy(profile, "mobile", "Android", "gl_compatibility", adapter) == expected,
                "only HIGH/ULTRA are forced to 0x on BXM-8-256 Android GL")
        for adapter in ["PowerVR BXM-8-2560", "PowerVR BXM-4-64", "Mali-G615 MC6", "Adreno", ""]:
            _check(RQ.powervr_msaa_policy(profile, "mobile", "Android", "gl_compatibility", adapter) == RQ.PowerVRMsaaLab.NATIVE,
                "unrelated GPU %s retains the profile MSAA path" % adapter)
        _check(RQ.powervr_msaa_policy(profile, "mobile", "Android", "mobile", "IMG BXM-8-256") == RQ.PowerVRMsaaLab.NATIVE,
            "Android non-Compatibility renderer retains the profile MSAA path")
        _check(RQ.powervr_msaa_policy(profile, "desktop", "Linux", "gl_compatibility", "IMG BXM-8-256") == RQ.PowerVRMsaaLab.NATIVE,
            "desktop Compatibility retains the profile MSAA path")
    for mode in [RQ.PowerVRMsaaLab.PROTECTED, RQ.PowerVRMsaaLab.NATIVE, RQ.PowerVRMsaaLab.OFF]:
        _check(RQ.powervr_msaa_policy(RQ.Profile.ULTRA, "mobile", "Android", "gl_compatibility", "IMG BXM-8-256", mode) == mode,
            "dedicated LAB retains its explicit A/B choices")
    _check(RQ.powervr_msaa_lab_mode() == RQ.PowerVRMsaaLab.AUTOMATIC,
        "ordinary builds use the automatic restriction instead of the LAB preference")

func _powervr_msaa_override() -> void:
    var viewport := SubViewport.new()
    viewport.size = Vector2i(1080, 2400)
    root.add_child(viewport)
    for profile in [RQ.Profile.HIGH, RQ.Profile.ULTRA]:
        var native := RQ.settings(profile, "mobile", -1, viewport, {})
        var off := native.duplicate(true)
        off["msaa_override_reason"] = RQ.POWERVR_MSAA_OFF_REASON
        RQ.apply_global(native, viewport)
        var before := RQ.describe(viewport, null, native)
        RQ.apply_global(off, viewport)
        var after := RQ.describe(viewport, null, off)
        _check(before.resolved == RQ.NAMES[profile] and after.resolved == before.resolved,
            "PowerVR restriction retains the effective HIGH/ULTRA profile")
        var expected_samples := 2 if profile == RQ.Profile.HIGH else 4
        _check(before.image.msaa_samples_requested == expected_samples and after.image.msaa_samples_requested == 0
            and after.msaa_override_reason == RQ.POWERVR_MSAA_OFF_REASON,
            "PowerVR restriction configures 0x MSAA and records why")
        for key in ["filter", "atlas_requested_px", "atlas_submitted_px", "atlas_16_bits", "render_scale", "render_3d_px"]:
            _check(before[key] == after[key], "PowerVR restriction preserves " + key)
        viewport.size = Vector2i(1220, 2712)
        await process_frame
        RQ.resolve_atlas(off, viewport, {})
        _check(off.msaa == native.msaa and off.atlas == native.atlas and viewport.msaa_3d == Viewport.MSAA_DISABLED,
            "viewport resize retains native atlas qualification inputs and keeps MSAA off")
        viewport.size = Vector2i(1080, 2400)
    RQ.restore_viewport(viewport)
    viewport.free()

func _profiles() -> void:
    _check(ENV.SHADOW_QUALITY_NAMES.slice(0, 5) == ["STANDARD", "SOFT", "SOFT + 4096", "SOFT + 4096 HIGH PRECISION", "HARD + 4096"],
        "legacy options keep their indices")
    _check(ENV.SHADOW_QUALITY_NAMES[ENV.SHADOW_QUALITY_DEFAULT] == "AUTO", "AUTO is the default option")
    var expect := {"mobile": "MEDIUM", "web": "MEDIUM", "web_mobile": "LOW", "desktop": "HIGH"}
    for where in expect:
        var s := RQ.settings(RQ.Profile.AUTO, where)
        _check(s.resolved == expect[where], "AUTO on %s -> %s (got %s)" % [where, expect[where], s.resolved])
        for p in [RQ.Profile.LOW, RQ.Profile.MEDIUM, RQ.Profile.HIGH, RQ.Profile.ULTRA]:
            var q := RQ.settings(p, where, -1, null, {})
            _check(int(q.atlas) in [2048, 4096, 8192] and int(q.splits) in [2, 4] and float(q.range) >= 70.0
                and float(q.fade) > 0.0 and float(q.fade) < 1.0 and is_equal_approx(float(q.roll), RQ.SUN_ROLL_DEG),
                "%s on %s is a complete, valid profile" % [q.resolved, where])
            if where != "desktop":
                _check(int(q.atlas) <= 4096 and int(q.splits) == 2, "%s on %s never submits unqualified 8192 or 4 cascades" % [q.resolved, where])
    var android := RQ.settings(RQ.Profile.AUTO, "mobile")
    _check(android.filter == RenderingServer.SHADOW_QUALITY_SOFT_LOW and android.atlas == 4096 and android.msaa == Viewport.MSAA_DISABLED,
        "Android AUTO keeps the owner's SOFT + 4096 and adds no MSAA cost")
    var ultra := RQ.settings(RQ.Profile.ULTRA, "desktop", -1, null, {})
    _check(ultra.atlas_requested_px == 8192 and ultra.atlas <= 4096 and ultra.splits == 2 and ultra.msaa == Viewport.MSAA_4X, "unqualified ULTRA requests 8192, falls back safely, retains MSAA 4x")
    _check(RQ.auto_step(RQ.Profile.HIGH, "desktop", 25.0) == RQ.Profile.MEDIUM and RQ.auto_step(RQ.Profile.HIGH, "desktop", 15.0) == -1
        and RQ.auto_step(RQ.Profile.MEDIUM, "web", 60.0) == RQ.Profile.LOW and RQ.auto_step(RQ.Profile.LOW, "desktop", 200.0) == -1
        and RQ.auto_step(RQ.Profile.MEDIUM, "mobile", 33.0) == -1 and RQ.auto_step(RQ.Profile.LOW, "web_mobile", 200.0) == -1,
        "AUTO fallback thresholds")
    var low := RQ.settings(RQ.Profile.LOW, "desktop")
    _check(is_equal_approx(float(low.range), 70.0) and low.atlas == 2048, "LOW keeps the v0.1.62 70 m range on a 2048 atlas")
    # Task 01R: HIGH/ULTRA shade everything before the split from the near cascade only.
    for where in ["desktop", "mobile", "web", "web_mobile"]:
        _check(RQ.settings(RQ.Profile.LOW, where).blend and RQ.settings(RQ.Profile.MEDIUM, where).blend
            and not RQ.settings(RQ.Profile.HIGH, where).blend and not RQ.settings(RQ.Profile.ULTRA, where).blend,
            "%s: LOW/MEDIUM keep split blending, HIGH/ULTRA do not" % where)
    var high := RQ.settings(RQ.Profile.HIGH, "mobile")
    var medium := RQ.settings(RQ.Profile.MEDIUM, "mobile")
    _check(RQ.split_blend(high, true, 1.7) and not RQ.split_blend(high, true, 20.0) and not RQ.split_blend(high, false)
        and RQ.split_blend(medium, false) and RQ.split_blend(medium, true, 20.0),
        "split_blend: chase follows the profile, top-down blends only with a comparable second cascade")

## Synthetic policy tests: no actual GPU qualification or driver evidence.
func _shadow_limits() -> void:
    var cap = RQ.SHADOW_CAPS
    var px := Vector2i(960, 540)
    var limit := Vector2i(8192, 8192)
    var trial := {"fbo_complete": true, "width": 8192, "height": 8192, "depth_bits": 16, "msaa_observed_samples": 4,
        "window_width": 960, "window_height": 540, "msaa": Viewport.MSAA_4X, "p95_ms": 23.0}
    var report := {"limits": {"texture": 8192, "viewport_x": 8192, "viewport_y": 8192},
        "budget_bytes": 128 * 1024 * 1024, "trials": {"ULTRA/8192": trial}}
    _check(cap.select(8192, false, "ULTRA", 16, px, Viewport.MSAA_4X, report, limit).atlas == 8192,
        "qualified ULTRA can select 8192")
    var high := trial.duplicate()
    high.msaa = Viewport.MSAA_2X
    high.msaa_observed_samples = 2
    report.trials["HIGH/8192"] = high
    _check(RQ.requested_atlas(RQ.Profile.HIGH, false, report) == 8192
        and cap.select(8192, false, "HIGH", 16, px, Viewport.MSAA_2X, report, limit).atlas == 8192
        and RQ.requested_atlas(RQ.Profile.HIGH, true, report) == 4096, "only explicit qualified HIGH promotes to 8192")
    var ultra_16k := trial.duplicate()
    ultra_16k.width = 16384
    ultra_16k.height = 16384
    var limits_16k := Vector2i(16384, 16384)
    var report_16k := {"limits": {"texture": 16384, "viewport_x": 16384, "viewport_y": 16384},
        "budget_bytes": 512 * 1024 * 1024, "trials": {"ULTRA/16384": ultra_16k}}
    _check(RQ.requested_atlas(RQ.Profile.ULTRA, false, report_16k) == 16384
        and cap.select(16384, false, "ULTRA", 16, px, Viewport.MSAA_4X, report_16k, limits_16k, "mobile", 12 * RQ.HARDWARE.GIB).atlas == 16384,
        "explicit ULTRA can select a proven 16K allocation")
    _check(cap.select(8192, true, "ULTRA", 16, px, Viewport.MSAA_4X, report, limit).atlas == 4096,
        "AUTO remains at 4096")
    _check(cap.select(8192, false, "ULTRA", 16, px, Viewport.MSAA_4X, {}, limit).atlas == 4096,
        "fresh device falls back safely")
    trial.p95_ms = 40.0
    _check(cap.select(8192, false, "ULTRA", 16, px, Viewport.MSAA_4X, report, limit).atlas == 4096,
        "slow trial does not promote")
    trial.p95_ms = 23.0
    trial.fbo_complete = false
    var missing: Dictionary = cap.select(8192, false, "ULTRA", 16, px, Viewport.MSAA_4X, report, limit)
    _check(missing.atlas == 4096 and "incomplete" in missing.atlas_fallback_reason, "incomplete depth FBO does not promote")
    trial.fbo_complete = true
    trial.msaa_observed_samples = null
    _check(cap.select(8192, false, "ULTRA", 16, px, Viewport.MSAA_4X, report, limit).atlas == 4096,
        "requested AA cannot stand in for observed samples")
    trial.msaa_observed_samples = 4
    _check(cap.select(8192, false, "ULTRA", 16, Vector2i(1920,1080), Viewport.MSAA_4X, report, limit).atlas == 4096,
        "larger workload needs qualification")
    _check("unavailable" in cap.select(8192, false, "ULTRA", 16, px, Viewport.MSAA_4X, report, limit, "mobile", 0).atlas_fallback_reason,
        "prior qualification cannot bypass a missing physical memory reading")
    var device: Dictionary = {"method": "gl_compatibility", "adapter": "Synthetic GPU", "engine": "original"}
    report.merge({"context": device.duplicate(), "schema": cap.SCHEMA, "policy": cap.POLICY})
    _check(cap.validate_report(report, device) == report, "matching qualification context")
    device.engine = "updated"
    _check("context changed" in cap.validate_report(report, device).report_status, "changed engine rejects stale qualification")
    device.adapter = "llvmpipe"
    _check(cap.validate_report(report, device).report_status == "native GPU not identified", "software reports cannot qualify real hardware")

## Native trial guard tests are synthetic. No actual allocation is claimed.
func _trial_policy() -> void:
    var cap = RQ.SHADOW_CAPS
    var lim := Vector2i(16384,16384)
    var px := Vector2i(1920,1080)
    var ram: int = 16 * 1024 * 1024 * 1024
    var gpu := "Synthetic hardware GPU"
    var backend := "gl_compatibility"
    _check(cap.trial_rejection(8192,1.0,"mobile",backend,gpu,lim,ram,16,px,{}).is_empty(), "8K native trial eligible")
    _check(cap.trial_rejection(16384,1.0,"desktop",backend,gpu,lim,ram,16,px,{}).is_empty(), "16K desktop trial eligible")
    _check(not cap.trial_rejection(16384,1.0,"mobile",backend,gpu,lim,ram,16,px,{}).is_empty(), "16K mobile requires observed prior allocation")
    _check(not cap.trial_rejection(8192,1.0,"web",backend,gpu,lim,ram,16,px,{}).is_empty(), "browser trial rejected")
    _check(not cap.trial_rejection(8192,1.0,"desktop",backend,"llvmpipe",lim,ram,16,px,{}).is_empty(), "software GPU trial rejected")
    _check(not cap.trial_rejection(8192,1.0,"mobile",backend,gpu,Vector2i.ZERO,ram,16,px,{}).is_empty(), "unknown limit rejected")
    _check("physical RAM unavailable" in cap.trial_rejection(8192,1.0,"mobile",backend,gpu,lim,0,16,px,{}), "unavailable RAM rejected and identified")
    _check("insufficient physical RAM" in cap.trial_rejection(8192,1.0,"mobile",backend,gpu,lim,RQ.HARDWARE.GIB,16,px,{}), "insufficient RAM rejected and identified")
    _check(cap.trial_rejection(8192,1.0,"mobile",backend,gpu,lim,6 * RQ.HARDWARE.GIB,16,px,{}).is_empty(), "6 GiB meets the LAB guard")
    _check(not cap.trial_rejection(8192,1.0,"desktop",backend,gpu,lim,ram,24,px,{}).is_empty(), "D24 trial rejected")
    _check(cap.trial_rejection(4096,2.0,"desktop",backend,gpu,lim,ram,16,px,{}).is_empty(), "1080p 200% trial eligible")
    _check(cap.trial_rejection(4096,1.5,"mobile",backend,gpu,lim,ram,16,Vector2i(1080,2400),{}).is_empty(), "phone 150% trial eligible")
    _check("8.4 MP" in cap.trial_rejection(4096,2.0,"mobile",backend,gpu,lim,ram,16,Vector2i(1080,2400),{}),
        "phone 200% over pixel budget")
    _check("renderbuffer limit" in cap.trial_rejection(4096,1.5,"mobile",backend,gpu,lim,ram,16,Vector2i(1080,2400),
        {"limits":{"renderbuffer":3072}}), "supersampling checks actual reported renderbuffer limits")
    _check("texture limit" in cap.trial_rejection(8192,1.0,"mobile",backend,gpu,lim,ram,16,px,{"limits":{"texture":4096}}),
        "observed texture limit can reject 8K even when the viewport permits it")
    _check(not cap.trial_rejection(8192,2.0,"desktop",backend,gpu,lim,ram,16,px,{}).is_empty(), "no combined large-atlas and supersample trial")
    var report := {"limits":{"texture":16384,"viewport_x":16384,"viewport_y":16384},
        "budget_bytes":512*1024*1024,"trials":{"LAB/16384":{"fbo_complete":true,
        "width":16384,"height":16384,"depth_bits":16,"window_width":1920,"window_height":1080,
        "msaa":Viewport.MSAA_2X,"msaa_observed_samples":2,"p95_ms":23.0}}}
    var phone_bytes := 12 * RQ.HARDWARE.GIB
    _check(cap.trial_rejection(16384,1.0,"mobile",backend,gpu,lim,phone_bytes,16,px,report).is_empty(),
        "16K mobile with owner-class physical memory and matching synthetic qualification is eligible")
    report.trials["LAB/16384"].fbo_complete = false
    _check("incomplete" in cap.trial_rejection(16384,1.0,"mobile",backend,gpu,lim,phone_bytes,16,px,report),
        "16K mobile reports unsupported allocation separately from RAM")
    report.trials["LAB/4096"] = {"fbo_complete": false}
    _check(cap.select(4096, false, "LAB", 16, px, Viewport.MSAA_2X, report, lim).atlas == 2048,
        "an explicitly failed baseline FBO is not submitted as the LAB fallback")

func _physical_memory() -> void:
    var hw = RQ.HARDWARE
    var bytes := 12 * RQ.HARDWARE.GIB
    _check(hw.physical_page_bytes(3145728, 4096) == bytes and hw.physical_page_bytes(786432, 16384) == bytes,
        "Android physical page counts are converted to bytes using the OS page size")
    _check(hw.physical_page_bytes(-1, 4096) == 0 and hw.physical_page_bytes(0, 4096) == 0
        and hw.physical_page_bytes(null, 4096) == 0 and hw.physical_page_bytes(3145728, 0) == 0,
        "missing and invalid Android page reports stay unavailable")
    _check(hw.memtotal_bytes("MemTotal:\t 12582912  kB") == bytes and hw.memtotal_bytes("SwapTotal: 6291456 kB") == 0
        and hw.memtotal_bytes("MemTotal: 12582912 MB") == 0, "procfs fallback counts only physical MemTotal in KiB")
    _check(hw.memory_info(0, "unused").bytes == null and hw.memory_info(-1, "unused").status == "unavailable",
        "unknown memory remains null in diagnostics")

func _trial_lifecycle() -> void:
    var previous := [root.msaa_3d, root.scaling_3d_scale]
    await _trial_failed_persistence()
    for mode in range(1, RQ.TRIAL_ATLASES.size()):
        var index: int = ENV.TRIAL_BASE + mode - 1
        var option: String = ENV.SHADOW_QUALITY_NAMES[index]
        _check(DEV.set_value("developer", "shadow_quality", index) == OK, "arm " + option)
        var saved := ConfigFile.new()
        _check(saved.load(DEV.PATH) == OK and saved.get_value("developer", "shadow_quality", -1) == ENV.SHADOW_QUALITY_DEFAULT,
            "AUTO already persisted before any scene binds for " + option)
        _check(ENV.shadow_quality() == index, "Developer selection reflects active " + option)
        var race = _start()
        var env = race.race_environment
        var d: Dictionary = env.describe()
        _check(d.get("trial_mode",0) == mode and d.get("atlas_requested_px",0) == RQ.TRIAL_ATLASES[mode]
            and is_equal_approx(float(d.get("trial_scale_requested",0)),float(RQ.TRIAL_SCALES[mode])), "requested trial diagnostics " + option)
        if DisplayServer.get_name() == "headless":
            _check(int(d.get("atlas_submitted_px",0)) <= 4096 and str(d.get("trial_status","")).begins_with("rejected:"),
                "headless large allocation safely refused " + option)
        _check(d.get("atlas_observed_px") == null, "no fabricated allocation observation")
        _check(d.image.msaa_samples_observed == null and d.image.framebuffer_observed_px == null
            and d.physical_memory.has("source") and d.has("atlas_qualification_status"), "render diagnostics label unmeasured data")
        race.queue_free()
        await process_frame
        _check([root.msaa_3d, root.scaling_3d_scale] == previous, "viewport restored after " + option)
    _check_cold_option(ENV.SHADOW_QUALITY_DEFAULT, "force-close recovery from LAB")

    var lab: int = ENV.SHADOW_QUALITY_NAMES.find("LAB SS 200%")
    var race = _start()
    current_scene = race
    race._restart()
    for camera_mode in race.CAMERA_NAMES.size():
        race.set_camera_mode(camera_mode, false)
        for preset in TIME.LABELS.size():
            race._apply_time_of_day(preset)
            _check(race.race_environment.describe().option == ENV.SHADOW_QUALITY_NAMES[lab], "restart/camera/time keeps LAB")
    root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
    root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
    _check(race.race_environment.describe().option == ENV.SHADOW_QUALITY_NAMES[lab], "pause/resume keeps LAB")
    race._leave_to_menu()
    await scene_changed
    _check(current_scene.scene_file_path == "res://scenes/boot.tscn" and ENV.shadow_quality() == lab,
        "main menu keeps the LAB selection")
    var original_car = ProjectSettings.get_setting("nitro/car_variant")
    ProjectSettings.set_setting("nitro/car_variant", "blue")
    current_scene._race("res://tracks/driftwood_circuit.json")
    await scene_changed
    _check(current_scene.race_environment.describe().option == ENV.SHADOW_QUALITY_NAMES[lab]
        and current_scene.track.track_data_path.ends_with("driftwood_circuit.json"), "new track and car bind the same LAB")
    current_scene._leave_to_menu()
    await scene_changed
    current_scene._start_park("free")
    await scene_changed
    _check(current_scene.park != null and current_scene.track.track_data_path == PARK.TRACK_PATH
        and current_scene.race_environment.describe().option == ENV.SHADOW_QUALITY_NAMES[lab], "Park practice retains LAB")
    current_scene._leave_to_menu()
    await scene_changed
    current_scene.queue_free()
    await process_frame
    ProjectSettings.set_setting("nitro/car_variant", original_car)

    for option in range(ENV.PROFILE_BASE, ENV.TRIAL_BASE):
        _check(DEV.set_value("developer", "shadow_quality", option) == OK and ENV.shadow_quality() == option,
            "explicit production selection cancels LAB")
        _check_cold_option(option, "production profile persists")
    _check(DEV.set_value("developer", "shadow_quality", lab) == OK, "rearm LAB")
    _check(DEV.set_value("developer", "shadow_quality", ENV.SHADOW_QUALITY_DEFAULT) == OK
        and ENV.shadow_quality() == ENV.SHADOW_QUALITY_DEFAULT, "explicit AUTO cancels LAB")
    var next = _start()
    _check(not next.race_environment._cfg.has("trial_mode"), "regular race uses production profile")
    next.queue_free()
    await process_frame

    var preserved := ConfigFile.new()
    preserved.load(DEV.PATH)
    _check(DEV.set_value("developer", "shadow_quality", lab) == OK, "arm before developer reset")
    DEV.reset_defaults()
    _check(ENV.shadow_quality() == ENV.SHADOW_QUALITY_DEFAULT, "developer reset clears LAB")
    var legacy_saved := ConfigFile.new()
    legacy_saved.set_value("developer", "shadow_quality", lab)
    legacy_saved.save(DEV.PATH)
    _check_cold_option(ENV.SHADOW_QUALITY_DEFAULT, "legacy saved LAB cannot arm on cold start")
    preserved.save(DEV.PATH)
    print("Session LAB checked: restart, camera, time of day, app notifications, menu, track/car change, Park, cancellation and cold process")

func _trial_failed_persistence() -> void:
    var high: int = ENV.SHADOW_QUALITY_NAMES.find("HIGH")
    _check(DEV.set_value("developer", "shadow_quality", high) == OK, "persist HIGH test fixture")
    _check(DirAccess.make_dir_absolute(DEV.RENDER_SAVE_STAGE) == OK, "block staging write with a directory")
    _check(DEV.set_value("developer", "shadow_quality", ENV.TRIAL_BASE + 2) != OK and ENV.shadow_quality() == high,
        "failed AUTO persistence rejects LAB and keeps the previous production selection")
    DirAccess.remove_absolute(DEV.RENDER_SAVE_STAGE)
    var race = _start()
    _check(not race.race_environment._cfg.has("trial_mode"), "no experimental settings after failed persistence")
    race.queue_free()
    await process_frame

func _menu_write_failure() -> void:
    var high: int = ENV.SHADOW_QUALITY_NAMES.find("HIGH")
    var low: int = ENV.SHADOW_QUALITY_NAMES.find("LOW")
    _check(DEV.set_value("developer", "shadow_quality", high) == OK, "persist HIGH for graphics controls")
    var menu = BOOT.instantiate()
    root.add_child(menu)
    await process_frame
    menu.show_page("settings")
    (menu.find_child("Tab graphics", true, false) as Button).pressed.emit()
    var stage_error := DirAccess.make_dir_absolute(DEV.RENDER_SAVE_STAGE)
    _check(stage_error == OK, "block render profile writes in the menu test")
    (menu.find_child("Render profile LOW", true, false) as Button).pressed.emit()
    var selected := menu.find_child("Render profile HIGH", true, false) as Button
    _check(selected.theme_type_variation == "NWSegmentOn" and menu.status_label.text.contains("could not be saved"),
        "Settings restores and displays the saved profile when a write fails")
    (menu.find_child("DEVELOPER", true, false) as Button).pressed.emit()
    (menu.find_child("Developer tab graphics", true, false) as Button).pressed.emit()
    var quality := menu.find_child("Render quality", true, false) as OptionButton
    quality.select(ENV.TRIAL_BASE)
    quality.item_selected.emit(ENV.TRIAL_BASE)
    var error_label := menu.find_child("Render quality save error", true, false) as Label
    _check(quality.selected == high and ENV.shadow_quality() == high and error_label.visible,
        "Developer restores the actual option and reports denied LAB on failed AUTO persistence")
    if stage_error == OK:
        DirAccess.remove_absolute(DEV.RENDER_SAVE_STAGE)
    quality.select(low)
    quality.item_selected.emit(low)
    _check(quality.selected == low and ENV.shadow_quality() == low and not error_label.visible,
        "Developer displays a successful retry and clears the error")
    menu.queue_free()
    await process_frame

func _check_cold_option(expected: int, context: String) -> void:
    var output: Array = []
    var result := OS.execute(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy",
        "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/render_quality_test.gd",
        "--", "--expect-render-option", str(expected)], output, true)
    _check(result == 0, "%s (%s)" % [context, output])

func _render_scale() -> void:
    var vp := SubViewport.new()
    vp.size = Vector2i(2400, 1080)
    root.add_child(vp)
    _check(is_equal_approx(RQ.render_scale(vp, 0.0), 1.0), "no budget = native 3D resolution")
    _check(is_equal_approx(RQ.render_scale(vp, 3.7e6), 1.0), "a 2400x1080 phone renders natively under the MEDIUM mobile budget")
    vp.size = Vector2i(2880, 1800)
    var s := RQ.render_scale(vp, 2.1e6)
    _check(s < 1.0 and s >= 0.5 and absf(2880.0 * 1800.0 * s * s - 2.1e6) < 0.25e6, "hi-DPI web canvas is capped near its budget (%.2f)" % s)
    vp.size = Vector2i(7680, 4320)
    _check(is_equal_approx(RQ.render_scale(vp, 1.2e6), 0.5), "render scale never drops below 0.5")
    var before := [vp.msaa_3d, vp.scaling_3d_scale]
    var high := RQ.settings(RQ.Profile.HIGH, "web")
    RQ.apply_global(high, vp)
    _check(vp.msaa_3d == Viewport.MSAA_2X and vp.scaling_3d_scale < 1.0 and vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR,
        "profile sets MSAA and the bilinear 3D scale")
    var native := RQ.settings(RQ.Profile.HIGH, "mobile")
    RQ.apply_global(native, vp)
    _check(is_equal_approx(vp.scaling_3d_scale, 1.0), "native HIGH uses full image resolution")
    RQ.apply_global(RQ.settings(RQ.Profile.ULTRA, "desktop"), vp)
    _check(is_equal_approx(vp.scaling_3d_scale, 1.0) and vp.msaa_3d == Viewport.MSAA_4X, "production ULTRA does not force supersampling")
    RQ.restore_viewport(vp)
    _check([vp.msaa_3d, vp.scaling_3d_scale] == before, "leaving the race restores the viewport")
    vp.queue_free()

func _mipmaps() -> void:
    var source := Image.create(64, 64, false, Image.FORMAT_RGB8)
    source.fill(Color(0.3, 0.3, 0.3))
    var plain := ImageTexture.create_from_image(source)
    var mipped := RQ.mipmapped(plain)
    var image := mipped.get_image() if mipped != null else null
    if image == null:
        print("NOTE: this rendering server cannot read textures back; mipmap readback checked by capture runs")
        return
    _check(mipped != plain and image.has_mipmaps() and image.get_width() == 64, "texture without mipmaps gets a mip chain")
    _check(RQ.mipmapped(plain) == mipped, "mipmapped copies are cached")
    _check(RQ.mipmapped(mipped) == mipped, "a texture with mipmaps is used as it is")
    var asphalt: Texture2D = load("res://assets/surfaces/asphalt.webp")
    var a := RQ.mipmapped(asphalt)
    if asphalt.get_image() != null:
        _check(a.get_image().has_mipmaps() and a.get_width() == asphalt.get_width(), "asphalt (imported without mipmaps) gets a mip chain")

## A straight 10% grade makes the expected slope exact on each kerb top and
## both bevels. The two strips are mirrored and must both face the sky.
func _receiver_geometry() -> void:
    var track := NitroDriftTrack.new()
    track.with_props = false
    var line: Array[Vector2] = [Vector2(0, 30), Vector2(0, 10), Vector2(0, -10), Vector2(0, -30)]
    track.build_from_samples(line, 7.0, false, "kerb grade", false, PackedFloat32Array([-3, -1, 1, 3]))
    var kerbs := track.get_node("Blue white kerbs") as MeshInstance3D
    var arrays := kerbs.mesh.surface_get_arrays(0)
    var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var downward := 0
    var misaligned := 0
    for i in range(0, v.size(), 3):
        var front := (v[i+2] - v[i]).cross(v[i+1] - v[i]).normalized()
        if front.y <= 0.0:
            downward += 1
        for j in 3:
            if front.dot(n[i+j]) < 0.9999:
                misaligned += 1
    _check(v.size() > 0 and downward == 0, "both kerbs wind clockwise from above (%d downward triangles)" % downward)
    _check(misaligned == 0, "stored kerb top and bevel normals follow the grade (%d wrong normals)" % misaligned)
    track.event_layout = {"zones":[{"a":24.0, "b":36.0, "d":1.0, "band":1.2, "kind":"OUTSIDE"}]}
    track.EVENT_PAINT.build(track)
    var paint := track.get_node("Road paint") as MeshInstance3D
    var patch := paint.mesh.surface_get_arrays(0)
    var points: PackedVector3Array = patch[Mesh.ARRAY_VERTEX]
    var uv: PackedVector2Array = patch[Mesh.ARRAY_TEX_UV] if patch[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
    var mapped := not points.is_empty() and uv.size() == points.size()
    if mapped:
        for i in points.size():
            if not uv[i].is_equal_approx(Vector2(points[i].x, points[i].z) / 7.0):
                mapped = false
                break
    _check(mapped, "clipped paint supplies the road shader with world-space UVs")
    track.free()

func _start(option: String = "") -> Node:
    if not option.is_empty():
        _check(DEV.set_value("developer", "shadow_quality", ENV.SHADOW_QUALITY_NAMES.find(option)) == OK, "select " + option)
    ProjectSettings.set_setting("nitro/selected_track", TRACK)
    var race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    return race

## Triangles of the wall mesh whose stored normal contradicts the geometry: vertical
## faces with a vertical normal, or a normal opposite to the winding's front face.
func _bad_wall_normals(race) -> int:
    var walls: MeshInstance3D = race.track.find_child("Walls from Track DNA edges", true, false)
    var arrays := walls.mesh.surface_get_arrays(0)
    var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var bad := 0
    for t in range(0, v.size() - 2, 3):
        var front := (v[t + 2] - v[t]).cross(v[t + 1] - v[t])
        if front.length_squared() < 1e-12:
            continue
        front = front.normalized()
        if n[t].dot(front) < 0.99:
            bad += 1
    return bad

func _wall_checks(race) -> void:
    var walls: MeshInstance3D = race.track.find_child("Walls from Track DNA edges", true, false)
    var arrays := walls.mesh.surface_get_arrays(0)
    var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var line: Array = race.track.centerline
    var toward := 0
    var away := 0
    for t in range(0, v.size() - 2, 3):
        if absf(n[t].y) > 0.7:
            continue
        var c := (v[t] + v[t + 1] + v[t + 2]) / 3.0
        var p := Vector2(c.x, c.z)
        var best: Vector2 = line[0]
        for q in line:
            if p.distance_squared_to(q) < p.distance_squared_to(best):
                best = q
        if Vector2(n[t].x, n[t].z).dot(best - p) > 0.0:
            toward += 1
        else:
            away += 1
    # Testandori is flat: walls have an inner face only (+ open-route end caps), all facing the road.
    _check(toward > 100 and away <= toward / 50, "vertical wall faces point to the road (%d toward, %d away)" % [toward, away])

func _sum(race) -> Vector3:
    var walls: MeshInstance3D = race.track.find_child("Walls from Track DNA edges", true, false)
    var total := Vector3.ZERO
    for p in walls.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
        total += p * p + p
    return total

func _race_checks() -> void:
    var view := root.get_visible_rect().size
    var aspect := view.x / view.y
    # Negative control: the v0.1.62 renderer (option 2) is untouched.
    var race = _start("SOFT + 4096")
    var legacy_bad := _bad_wall_normals(race)
    var legacy_sum := _sum(race)
    var env = race.race_environment
    _check(legacy_bad > 100, "negative control: v0.1.62 walls have UP normals on vertical faces (%d)" % legacy_bad)
    _check(env.quality_profile() == -1 and env.walls_repaired == 0 and env.textures_mipmapped == 0 and env.flat_casters_off == 0
        and (race.track.find_child("Single continuous driving surface", true, false) as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
        "legacy option applies no v0.1.63 fix (the road still casts onto itself)")
    for preset in [TIME.Preset.DAWN, TIME.Preset.GOLDEN_HOUR, TIME.Preset.DAY]:
        race._apply_time_of_day(preset)
        _check(is_zero_approx(env._sun.rotation_degrees.z), "legacy sun is not rolled")
    race.chase.fov = race.CHASE_FOV_WIDEST
    env.fit_shadows(race.chase, aspect, race.CHASE_FOV_WIDEST, 0.0)
    _check(is_equal_approx(env._sun.directional_shadow_max_distance, 70.0) and env._sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
        "legacy chase range stays 70 m, 2 cascades")
    _check(env._sun.directional_shadow_blend_splits, "legacy option keeps blended splits")
    race.queue_free()
    await process_frame
    # MEDIUM (Android / Web AUTO): every fix, 100 m.
    race = _start("MEDIUM")
    env = race.race_environment
    _check(_bad_wall_normals(race) == 0, "MEDIUM walls: normals follow the geometry and winding (%d bad)" % _bad_wall_normals(race))
    _check(_sum(race).is_equal_approx(legacy_sum), "wall repair keeps every vertex position")
    _check(env.walls_repaired > 100, "walls repaired (%d triangles)" % env.walls_repaired)
    _wall_checks(race)
    var collision: CollisionShape3D = race.track.find_child("Exactly matched wall triangle collision mesh", true, false).get_child(0)
    _check((collision.shape as ConcavePolygonShape3D).data.size() > 0, "wall collision untouched")
    for preset in [TIME.Preset.DAWN, TIME.Preset.GOLDEN_HOUR, TIME.Preset.DAY]:
        race._apply_time_of_day(preset)
        var sun: DirectionalLight3D = env._sun
        var angles: Vector3 = env.DAY_SUN_ROTATION if preset == TIME.Preset.DAY else Vector3(env.LOOKS[preset].angle.x, env.LOOKS[preset].angle.y, 0.0)
        var direction := Basis.from_euler(Vector3(angles.x, angles.y, 0.0) * PI / 180.0).z
        _check(is_equal_approx(sun.rotation_degrees.z, RQ.SUN_ROLL_DEG) and sun.basis.z.is_equal_approx(direction),
            "%s sun rolled 90 deg about an unchanged direction" % TIME.LABELS[preset])
    var road: MeshInstance3D = race.track.find_child("Single continuous driving surface", true, false)
    _check(road.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and env.flat_casters_off >= 4
        and (race.track.find_child("Walls from Track DNA edges", true, false) as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
        "flat ground layers stop casting onto themselves (%d), walls still cast" % env.flat_casters_off)
    var pavement: Texture2D = (road.get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("pavement")
    if pavement != null and pavement.get_image() != null:
        _check(pavement.get_image().has_mipmaps(), "road pavement texture has mipmaps")
    _check(env._preset_sun.directional_shadow_blend_splits and env._day_light.directional_shadow_blend_splits,
        "MEDIUM keeps blended splits on both suns")
    _check_fit(race, aspect, 100.0, 2)
    race.queue_free()
    await process_frame
    # AUTO (desktop -> HIGH): a slow measured window steps down at most twice, then settles.
    race = _start("AUTO")
    env = race.race_environment
    _check(env._cfg.resolved == "HIGH" and env._gov.auto and not env._gov.done, "desktop AUTO runs HIGH with the fallback armed")
    for slow in [30.0, 50.0, 80.0]:
        env._gov.last = Time.get_ticks_usec() - int(slow * 1000.0)
        env._gov.skip_until = 0
        env._gov.window_us = int(RQ.AUTO_WINDOW_S * 1000000.0)
        env._gov.samples = PackedFloat32Array([slow, slow, slow])
        env._govern()
    var steps: Array = env._gov.steps
    _check(steps.size() == 2 and steps[0].to == "MEDIUM" and steps[1].to == "LOW" and env._cfg.resolved == "LOW" and env._gov.done
        and env._sun.shadow_normal_bias == RQ.PROFILES[RQ.Profile.LOW].normal_bias and race.get_viewport().msaa_3d == Viewport.MSAA_DISABLED,
        "AUTO steps HIGH -> MEDIUM -> LOW on slow frames and stops (%s)" % [steps])
    _check_fit(race, aspect, 70.0, 2)
    race.queue_free()
    await process_frame
    race = _start("MEDIUM")
    _check(not race.race_environment._gov.auto, "a fixed profile is never changed by the fallback")
    race.queue_free()
    await process_frame
    # ULTRA (desktop): 140 m. The 4-cascade fit (evaluated, used by no profile) must also
    # keep every cascade's size while the lens zooms; top-down always uses 2.
    race = _start("ULTRA")
    var rig := Vector2(race.OVERHEAD_BACK, race.OVERHEAD_UP)
    var top_depth := rig.dot(Vector2(race.OVERHEAD_BACK + race.OVERHEAD_LOOK_AHEAD, race.OVERHEAD_UP).normalized())
    var top_widest: float = race.OVERHEAD_BASE_LANDSCAPE / race._zoom_factor_for_speed(INF)
    env = race.race_environment
    # Task 01R: the chase cameras shade from unblended cascades, top-down keeps the blend,
    # on whichever sun is active (preset and DAY), in both directions of a camera switch.
    # Top-down blends with the Club/Pro event far plane (320 m), not with Camera3D's 4000 m.
    var keep_far: float = race.overhead.far
    for preset in [TIME.Preset.GOLDEN_HOUR, TIME.Preset.DAY]:
        race._apply_time_of_day(preset)
        env.fit_shadows(race.chase, aspect, race.CHASE_FOV_WIDEST, 0.0)
        var chase_blend: bool = env._sun.directional_shadow_blend_splits
        race.overhead.far = 320.0
        env.fit_shadows(race.overhead, aspect, top_widest, top_depth)
        var event_blend: bool = env._sun.directional_shadow_blend_splits
        race.overhead.far = 4000.0
        env.fit_shadows(race.overhead, aspect, top_widest, top_depth)
        var open_blend: bool = env._sun.directional_shadow_blend_splits
        env.fit_shadows(race.chase, aspect, race.CHASE_FOV_WIDEST, 0.0)
        _check(not chase_blend and event_blend and not open_blend and not env._sun.directional_shadow_blend_splits,
            "ULTRA %s: chase unblended, top-down blended at 320 m and unblended at 4000 m, back to unblended (%s %s %s)" % [
            TIME.LABELS[preset], chase_blend, event_blend, open_blend])
    race.overhead.far = keep_far
    _check_fit(race, aspect, 140.0, 2)
    race.race_environment._cfg["splits"] = 4
    race.race_environment._fit = {}
    _check_fit(race, aspect, 140.0, 4)
    race.race_environment.fit_shadows(race.overhead, aspect, top_widest, top_depth)
    _check(race.race_environment._sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "top-down uses 2 cascades")
    race.queue_free()
    await process_frame

## Godot's cascade sphere for a frustum slice (endpoints -> centroid -> farthest endpoint).
func _radius(camera: Camera3D, aspect: float, a: float, b: float) -> float:
    var p := Projection.create_perspective(camera.fov, aspect, a, b, true)
    var inv := p.inverse()
    var corners: Array[Vector3] = []
    var centre := Vector3.ZERO
    for x in [-1.0, 1.0]:
        for y in [-1.0, 1.0]:
            for z in [-1.0, 1.0]:
                var v: Vector4 = inv * Vector4(x, y, z, 1.0)
                corners.append(Vector3(v.x, v.y, v.z) / v.w)
                centre += corners.back() / 8.0
    var r := 0.0
    for c in corners:
        r = maxf(r, centre.distance_to(c))
    return r

func _check_fit(race, aspect: float, range_m: float, splits: int) -> void:
    var env = race.race_environment
    var sun: DirectionalLight3D = env._sun
    var radii := []
    for fov in [75.5, 78.0, 80.5, race.CHASE_FOV_WIDEST]:
        race.chase.fov = fov
        env.fit_shadows(race.chase, aspect, race.CHASE_FOV_WIDEST, 0.0)
        var near: float = race.chase.near
        var far: float = sun.directional_shadow_max_distance
        var d := [near]
        for s in [sun.directional_shadow_split_1, sun.directional_shadow_split_2, sun.directional_shadow_split_3].slice(0, splits - 1):
            d.append(near + s * (far - near))
        d.append(far)
        var r := []
        # Blended: cascade i starts where cascade i-1 starts; unblended (Task 01R): at its own split.
        var blended := sun.directional_shadow_blend_splits
        for i in splits:
            r.append(_radius(race.chase, aspect, d[i - 1] if blended and i > 0 else d[i], d[i + 1]))
        radii.append(r)
    _check(sun.directional_shadow_mode == (DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if splits == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS),
        "%d chase cascades" % splits)
    _check(absf(sun.directional_shadow_max_distance - range_m) < 0.05, "widest lens reaches the %.0f m range (%.2f)" % [range_m, sun.directional_shadow_max_distance])
    for i in splits:
        var lo := INF
        var hi := 0.0
        for r in radii:
            lo = minf(lo, r[i])
            hi = maxf(hi, r[i])
        _check(hi - lo < 0.002 * hi, "cascade %d of %d keeps its size while the lens zooms (%.2f..%.2f)" % [i, splits, lo, hi])

## Verify both visual variants without weakening the existing receiver or image policy.
func _surface_polish_lifecycle() -> void:
    var config := ConfigFile.new()
    config.load(DEV.PATH)
    var had := config.has_section_key("developer", "surface_polish")
    var previous: Variant = config.get_value("developer", "surface_polish", true)
    for enabled in [false, true]:
        DEV.set_value("developer", "surface_polish", enabled)
        var race = _start("HIGH")
        var env = race.race_environment
        race._apply_time_of_day(TIME.Preset.GOLDEN_HOUR)
        var expected := Color("#ffc58b") if enabled else Color("#ffb870")
        _check(bool(env.describe().get("surface_polish", not enabled)) == enabled and env._sun.light_color.is_equal_approx(expected),
            "polish flag and Golden Hour palette follow the saved A/B selection")
        var atlas: int = int(env.describe().get("atlas_submitted_px", 0))
        var msaa := root.msaa_3d
        race._apply_time_of_day(TIME.Preset.DAY)
        _check(env._sun.light_color.is_equal_approx(env.DAY_SUN_COLOR) and int(env.describe().get("atlas_submitted_px",0)) == atlas
            and root.msaa_3d == msaa, "visual polish does not change the atlas/AA or DAY sun color")
        race.queue_free()
        await process_frame
    config = ConfigFile.new()
    config.load(DEV.PATH)
    if had:
        config.set_value("developer", "surface_polish", previous)
    elif config.has_section_key("developer", "surface_polish"):
        config.erase_section_key("developer", "surface_polish")
    config.save(DEV.PATH)
    RenderingServer.global_shader_parameter_set(&"nitro_surface_polish", bool(previous))
