extends SceneTree
## v0.1.64 Task 01D: acceptance test of the production connection (added together with the hook that
## delegates render_quality.gd's viewport image handling to image_quality.gd). It enters a real race,
## checks that the race's own diagnostics show the image module's result, switches to a legacy option
## and leaves the race WITHOUT calling image_quality.gd directly: the window must return by itself.
## Fails on a checkout where the hook is not applied (negative control).
const IQ = preload("res://scripts/lighting/image_quality.gd")
const RQ = preload("res://scripts/lighting/render_quality.gd")
const ENV = preload("res://scripts/lighting/race_environment.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const RACE = preload("res://scenes/race.tscn")
const TRACK := "res://tracks/testandori_raceway.json"
var failures := PackedStringArray()

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)

func _enter(option: int) -> Node:
    DEV.set_value("developer", "shadow_quality", option)
    ProjectSettings.set_setting("nitro/selected_track", TRACK)
    ProjectSettings.set_setting("nitro/car_variant", "white")
    var race := RACE.instantiate()
    root.add_child(race)
    current_scene = race
    for i in 10:
        await process_frame
    while not race.track.pending_terrain.is_empty() or not race.is_physics_processing():
        await process_frame
    return race

func _leave(race: Node) -> void:
    race.queue_free()
    await process_frame
    await process_frame

func _run() -> void:
    var cfg := ConfigFile.new()
    cfg.load(DEV.PATH)
    var had_option := cfg.has_section_key("developer", "shadow_quality")
    var old_option: Variant = cfg.get_value("developer", "shadow_quality", ENV.SHADOW_QUALITY_DEFAULT)
    var initial := [root.msaa_3d, root.scaling_3d_mode, root.scaling_3d_scale]
    _check((RQ as GDScript).get_script_constant_map().has("IQ"), "render_quality.gd delegates to image_quality.gd (hook applied)")
    if not failures.is_empty():
        printerr("FAIL: " + "; ".join(failures))
        quit(1)
        return
    for profile in [RQ.Profile.HIGH, RQ.Profile.ULTRA, RQ.Profile.LOW]:
        var race := await _enter(ENV.PROFILE_BASE + profile)
        var d: Dictionary = race.race_environment.describe()
        var expect := IQ.settings(profile, RQ.platform())
        _check(d.has("image") and d.image.get("applied", false) and d.image.resolved == IQ.NAMES[profile], "%s: the race reports the image module's diagnostics" % IQ.NAMES[profile])
        var want: int = expect.super_msaa if root.scaling_3d_scale > 1.0 else expect.msaa
        _check(root.msaa_3d == want, "%s: window MSAA is the image profile's (%d vs %d, scale %s)" % [IQ.NAMES[profile], root.msaa_3d, want, root.scaling_3d_scale])
        _check(int(d.msaa_3d) == root.msaa_3d and is_equal_approx(float(d.render_scale), root.scaling_3d_scale), "%s: legacy diagnostic fields match the viewport" % IQ.NAMES[profile])
        _check(d.has("sun") and d.sun.shadow == true, "%s: the sun diagnostics are still reported" % IQ.NAMES[profile])
        await _leave(race)
        _check([root.msaa_3d, root.scaling_3d_mode, root.scaling_3d_scale] == initial, "%s: leaving the race restores the window by itself (%s vs %s)" % [IQ.NAMES[profile], [root.msaa_3d, root.scaling_3d_mode, root.scaling_3d_scale], initial])
        _check(not root.has_meta(IQ.META), "%s: no image record is left on the window" % IQ.NAMES[profile])
    # Legacy option (0-4): the race must not keep any image profile.
    var legacy := await _enter(1)
    _check([root.msaa_3d, root.scaling_3d_scale] == [initial[0], initial[2]] and not legacy.race_environment.describe().image.applied, "a legacy option keeps the project image settings")
    await _leave(legacy)
    cfg = ConfigFile.new()
    cfg.load(DEV.PATH)
    if had_option:
        cfg.set_value("developer", "shadow_quality", old_option)
    elif cfg.has_section_key("developer", "shadow_quality"):
        cfg.erase_section_key("developer", "shadow_quality")
    cfg.save(DEV.PATH)
    if failures.is_empty():
        print("PASS: image_quality.gd is connected to the race: diagnostics, native HIGH/ULTRA, budgeted LOW, legacy option untouched, restoration on leaving")
        quit(0)
    else:
        printerr("FAIL: " + "; ".join(failures))
        quit(1)
