extends SceneTree
## v0.1.64 Task 01D: image_quality.gd on live viewports. Runs headless in CI (properties, signals,
## restoration, a real race scene) and, when a rendering display exists, also the GL checks (marked
## LIVE; headless prints "LIVE: NOT RUN"). Negative controls are in-line: an unsupported request must
## be reported, a never-applied viewport must be left alone, the old budget decision must not survive a resize.
const IQ = preload("res://scripts/lighting/image_quality.gd")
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

func _run() -> void:
    var cfg := ConfigFile.new()
    cfg.load(DEV.PATH)
    var had_option := cfg.has_section_key("developer", "shadow_quality")
    var old_option: Variant = cfg.get_value("developer", "shadow_quality", ENV.SHADOW_QUALITY_DEFAULT)
    _settings_table()
    _scale_rules()
    _ultra_supersampling()
    _source_has_no_shadow_state()
    await _subviewport_lifecycle()
    await _resize()
    await _no_leaks()
    await _race_scene()
    var live := "NOT RUN (headless)"
    if DisplayServer.get_name() != "headless":
        await _live_gl()
        live = "ran"
    cfg = ConfigFile.new()
    cfg.load(DEV.PATH)
    if had_option:
        cfg.set_value("developer", "shadow_quality", old_option)
    elif cfg.has_section_key("developer", "shadow_quality"):
        cfg.erase_section_key("developer", "shadow_quality")
    cfg.save(DEV.PATH)
    if failures.is_empty():
        print("PASS: image quality profiles, scale rules, unsupported-mode fallback, live viewport apply/restore, resize, no leaks, shadows untouched, real race scene (LIVE GL: %s)" % live)
        quit(0)
    else:
        printerr("FAIL: " + "; ".join(failures))
        quit(1)

func _settings_table() -> void:
    _check(IQ.NAMES == ["AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA"] and IQ.Profile.ULTRA == 4, "profile ids are AUTO=0..ULTRA=4")
    var expect := {"desktop": "HIGH", "mobile": "MEDIUM", "web": "MEDIUM", "web_mobile": "LOW"}
    for where in expect:
        var a := IQ.settings(IQ.Profile.AUTO, where)
        _check(a.resolved == expect[where] and a.auto and a.platform == where, "direct AUTO on %s resolves to %s" % [where, expect[where]])
        _check(IQ.settings(IQ.Profile.AUTO, where).hash() == a.hash(), "AUTO is deterministic on " + where)
        for p in [IQ.Profile.LOW, IQ.Profile.MEDIUM, IQ.Profile.HIGH, IQ.Profile.ULTRA]:
            var s := IQ.settings(p, where)
            _check(int(s.resolved_id) == p and not s.auto, "%s on %s is an explicit profile" % [IQ.NAMES[p], where])
            _check(int(s.scaling_mode) == Viewport.SCALING_3D_MODE_BILINEAR and float(s.sharpen) == 0.0,
                "%s on %s only uses bilinear scaling and no sharpening" % [IQ.NAMES[p], where])
            _check(int(s.msaa) == IQ.msaa_from_samples(int(s.msaa_samples)) and int(s.msaa_samples) in [0, 2, 4, 8], "%s MSAA is a real sample count" % IQ.NAMES[p])
    # Native promise: an explicit HIGH or ULTRA is never scaled down on any platform; LOW/MEDIUM stay practical.
    var phone := Vector2i(3200, 1440)
    for where in expect:
        for p in [IQ.Profile.HIGH, IQ.Profile.ULTRA]:
            var s := IQ.settings(p, where)
            _check(float(s.pixel_budget) == 0.0 and IQ.compute_scale(phone, s) >= 1.0, "%s on %s keeps native resolution at 3200x1440" % [IQ.NAMES[p], where])
        _check(IQ.settings(IQ.Profile.LOW, where).pixel_budget > 0.0, "LOW on %s stays budgeted" % where)
    var mobile_auto := IQ.settings(IQ.Profile.AUTO, "mobile")
    _check(float(mobile_auto.pixel_budget) > 0.0 and IQ.settings(IQ.Profile.HIGH, "mobile").pixel_budget == 0.0,
        "AUTO keeps its pixel budget while a fixed profile on the same platform does not")
    _check(int(IQ.settings(IQ.Profile.ULTRA, "desktop").msaa) >= int(IQ.settings(IQ.Profile.HIGH, "desktop").msaa)
        and int(IQ.settings(IQ.Profile.HIGH, "desktop").msaa) > Viewport.MSAA_DISABLED, "AA is monotonic: LOW/MEDIUM off, HIGH on, ULTRA at least HIGH")
    _check(IQ.settings(IQ.Profile.LOW, "desktop").msaa == Viewport.MSAA_DISABLED and IQ.settings(IQ.Profile.MEDIUM, "mobile").msaa == Viewport.MSAA_DISABLED, "LOW and MEDIUM keep MSAA off")
    var unknown := IQ.settings(99, "desktop")
    _check(unknown.resolved == "ULTRA" and unknown.profile == "ULTRA", "an out-of-range profile clamps to ULTRA, not a crash")
    var caps := IQ.capabilities()
    _check(not caps.fsr and not caps.fxaa and not caps.taa and caps.msaa and caps.scaling_bilinear, "capabilities tell the truth about gl_compatibility")

func _scale_rules() -> void:
    var low_mobile := IQ.settings(IQ.Profile.LOW, "mobile")
    _check(is_equal_approx(IQ.compute_scale(Vector2i(2400, 1080), low_mobile), 0.8), "LOW mobile 2400x1080 -> 0.8 (budget 1.6 MP) got %s" % IQ.compute_scale(Vector2i(2400, 1080), low_mobile))
    _check(IQ.compute_scale(Vector2i(1280, 720), low_mobile) == 1.0, "a small window under the budget stays native")
    _check(IQ.compute_scale(Vector2i(0, 0), low_mobile) == 1.0, "an empty size does not divide by zero")
    _check(IQ.compute_scale(Vector2i(8000, 8000), low_mobile) == IQ.MIN_SCALE, "the 3D view is never scaled below the readable floor")
    # Supersampling candidates: only where a profile defines them, only inside both limits.
    var s := {"super_scales": [2.0, 1.5], "super_budget": 8.5e6, "max_render_side": 4000, "pixel_budget": 0.0}
    _check(IQ.compute_scale(Vector2i(1280, 720), s) == 2.0, "720p fits 2.0x supersampling")
    _check(IQ.compute_scale(Vector2i(1920, 1080), s) == 2.0 or IQ.compute_scale(Vector2i(1920, 1080), s) == 1.5, "1080p picks a candidate that fits")
    _check(IQ.compute_scale(Vector2i(3840, 2160), s) == 1.0, "4K does not supersample (over budget and over the side limit)")
    _check(IQ.compute_scale(Vector2i(2100, 400), {"super_scales": [2.0], "super_budget": 1e9, "max_render_side": 4000, "pixel_budget": 0.0}) == 1.0,
        "the long-side limit alone rejects a candidate")

func _ultra_supersampling() -> void:
    var ultra := IQ.settings(IQ.Profile.ULTRA, "desktop")
    _check(ultra.super_scales == [2.0], "desktop ULTRA offers exactly the evidence-backed 2.0x supersample")
    _check(IQ.compute_scale(Vector2i(1280, 720), ultra) == 2.0 and IQ.compute_scale(Vector2i(1920, 1080), ultra) == 2.0, "720p and 1080p supersample 2.0x")
    _check(IQ.compute_scale(Vector2i(2560, 1440), ultra) == 1.0 and IQ.compute_scale(Vector2i(3840, 2160), ultra) == 1.0, "1440p and 4K stay native: the 3D buffer would exceed its pixel budget")
    _check(IQ.compute_scale(Vector2i(1080, 2400), ultra) == 1.0, "a 1080x2400 portrait window stays native (10.4 MP supersampled)")
    for where in ["mobile", "web", "web_mobile"]:
        _check(IQ.settings(IQ.Profile.ULTRA, where).super_scales.is_empty(), "ULTRA never supersamples on " + where)
    for p in [IQ.Profile.LOW, IQ.Profile.MEDIUM, IQ.Profile.HIGH]:
        _check(IQ.settings(p, "desktop").super_scales.is_empty(), "%s never supersamples" % IQ.NAMES[p])
    _check(IQ.settings(IQ.Profile.AUTO, "desktop").super_scales.is_empty(), "direct AUTO never supersamples")
    var sv := _make_viewport(Vector2i(1280, 720))
    var d := IQ.apply_profile(sv, IQ.Profile.ULTRA, "desktop")
    _check(is_equal_approx(sv.scaling_3d_scale, 2.0) and sv.msaa_3d == Viewport.MSAA_2X and d.supersampled and d.render_3d_px == [2560, 1440],
        "ULTRA at 720p: 2.0x buffer with 2x MSAA (scale %s, msaa %d)" % [sv.scaling_3d_scale, sv.msaa_3d])
    sv.size = Vector2i(2560, 1440)
    _ultra_resize_check(sv)
    IQ.restore(sv)
    sv.queue_free()

func _ultra_resize_check(sv: SubViewport) -> void:
    # the resize hook re-evaluates synchronously enough for the next frame; emit to avoid waiting
    sv.size_changed.emit()
    _check(is_equal_approx(sv.scaling_3d_scale, 1.0) and sv.msaa_3d == Viewport.MSAA_4X,
        "ULTRA after growing to 1440p: native with its full 4x MSAA (scale %s, msaa %d)" % [sv.scaling_3d_scale, sv.msaa_3d])

func _source_has_no_shadow_state() -> void:
    var text := FileAccess.get_file_as_string("res://scripts/lighting/image_quality.gd")
    var code := PackedStringArray()
    for line in text.split("\n"):
        if not line.strip_edges().begins_with("##") and not line.strip_edges().begins_with("#"):
            code.append(line)
    var body := "\n".join(code)
    for banned in ["directional_shadow", "DirectionalLight3D", "shadow_enabled", "shadow_bias", "soft_shadow", "RenderingServer.directional"]:
        _check(not body.contains(banned), "image_quality.gd must not touch shadow state (found %s)" % banned)

func _make_viewport(size: Vector2i) -> SubViewport:
    var sv := SubViewport.new()
    sv.size = size
    sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
    root.add_child(sv)
    return sv

func _subviewport_lifecycle() -> void:
    var sv := _make_viewport(Vector2i(1600, 900))
    sv.msaa_3d = Viewport.MSAA_2X
    sv.scaling_3d_scale = 0.9
    sv.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
    var sun := DirectionalLight3D.new()
    sun.directional_shadow_max_distance = 77.0
    sun.shadow_bias = 0.123
    sun.shadow_normal_bias = 1.5
    root.add_child(sun)
    var sun_before := [sun.directional_shadow_max_distance, sun.shadow_bias, sun.shadow_normal_bias, sun.shadow_enabled, int(sun.directional_shadow_mode)]
    # Never-applied viewport: restore is a no-op and describe says so.
    IQ.restore(sv)
    _check(sv.msaa_3d == Viewport.MSAA_2X and is_equal_approx(sv.scaling_3d_scale, 0.9), "restore() on an untouched viewport changes nothing")
    _check(not IQ.describe(sv).applied, "describe() reports an untouched viewport as not applied")
    _check(IQ.apply_profile(null, IQ.Profile.HIGH, "desktop") == {"applied": false, "error": "no viewport"}, "a null viewport is refused cleanly")
    # HIGH desktop: native + MSAA, real result.
    var d := IQ.apply_profile(sv, IQ.Profile.HIGH, "desktop")
    _check(d.applied and d.resolved == "HIGH" and sv.msaa_3d == IQ.settings(IQ.Profile.HIGH, "desktop").msaa and is_equal_approx(sv.scaling_3d_scale, 1.0),
        "HIGH applies native scale and its MSAA to a live viewport")
    _check(d.native_px == [1600, 900] and d.render_3d_px == [1600, 900] and d.hud_native, "diagnostics use native pixels and keep the HUD native")
    _check(d.fallbacks.is_empty() and d.scaling_mode_applied == "BILINEAR", "no fallback for a supported request")
    # Unsupported requests: reported, never applied.
    var before_aa := [sv.screen_space_aa, sv.use_taa]
    d = IQ.apply_profile(sv, IQ.Profile.ULTRA, "desktop", {"fsr": true, "fxaa": true, "taa": true})
    _check(d.fallbacks.size() == 3, "FSR, FXAA and TAA requests are each reported as a fallback (got %d)" % d.fallbacks.size())
    _check([sv.screen_space_aa, sv.use_taa] == before_aa, "unsupported anti-aliasing modes are never switched on")
    _check(sv.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "scaling stays bilinear after an FSR request")
    var ultra := IQ.settings(IQ.Profile.ULTRA, "desktop")
    _check(sv.msaa_3d == (ultra.super_msaa if sv.scaling_3d_scale > 1.0 else ultra.msaa), "the supported part of the profile still applies")
    # Overrides: explicit MSAA and scale are clamped to the supported range.
    d = IQ.apply_profile(sv, IQ.Profile.HIGH, "desktop", {"msaa": 9, "scale": 9.0})
    _check(sv.msaa_3d == Viewport.MSAA_8X and is_equal_approx(sv.scaling_3d_scale, IQ.MAX_SCALE), "override values are clamped to MSAA 8x and scale 2.0")
    d = IQ.apply_profile(sv, IQ.Profile.HIGH, "desktop", {"scale": 0.1})
    _check(is_equal_approx(sv.scaling_3d_scale, IQ.MIN_SCALE), "an override below the readable floor is raised to it")
    # The original is the pre-FIRST-apply state, however many applies came between.
    IQ.restore(sv)
    _check(sv.msaa_3d == Viewport.MSAA_2X and is_equal_approx(sv.scaling_3d_scale, 0.9) and sv.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR,
        "restore() returns the state from before the first apply")
    _check(not sv.has_meta(IQ.META) and not IQ.describe(sv).applied, "restore() clears the record")
    # An outdated default must not survive: change the viewport, apply again, restore again.
    sv.msaa_3d = Viewport.MSAA_4X
    sv.scaling_3d_scale = 0.7
    IQ.apply_profile(sv, IQ.Profile.LOW, "mobile")
    IQ.restore(sv)
    _check(sv.msaa_3d == Viewport.MSAA_4X and is_equal_approx(sv.scaling_3d_scale, 0.7), "a second cycle remembers the NEW pre-apply state, not the first one")
    _check([sun.directional_shadow_max_distance, sun.shadow_bias, sun.shadow_normal_bias, sun.shadow_enabled, int(sun.directional_shadow_mode)] == sun_before,
        "no sun / shadow property changed while images were applied")
    sun.queue_free()
    sv.queue_free()
    await process_frame

func _resize() -> void:
    var sv := _make_viewport(Vector2i(1280, 720))
    IQ.apply_profile(sv, IQ.Profile.LOW, "mobile")
    _check(is_equal_approx(sv.scaling_3d_scale, 1.0), "LOW mobile at 1280x720 is native")
    sv.size = Vector2i(2400, 1080)
    await process_frame
    _check(is_equal_approx(sv.scaling_3d_scale, 0.8), "landscape phone size triggers the LOW budget (scale %s)" % sv.scaling_3d_scale)
    sv.size = Vector2i(1080, 2400)
    await process_frame
    _check(is_equal_approx(sv.scaling_3d_scale, 0.8), "the same pixel count in portrait gives the same decision")
    sv.size = Vector2i(800, 600)
    await process_frame
    _check(is_equal_approx(sv.scaling_3d_scale, 1.0), "shrinking the viewport removes the old downscale")
    var d := IQ.describe(sv)
    _check(d.native_px == [800, 600] and d.render_3d_px == [800, 600], "describe follows the resized viewport")
    # A fixed HIGH never scales down at any size.
    IQ.apply_profile(sv, IQ.Profile.HIGH, "mobile")
    sv.size = Vector2i(3200, 1440)
    await process_frame
    _check(is_equal_approx(sv.scaling_3d_scale, 1.0), "HIGH mobile stays native after a resize to 3200x1440")
    IQ.restore(sv)
    sv.size = Vector2i(2400, 1080)
    await process_frame
    _check(is_equal_approx(sv.scaling_3d_scale, 1.0), "after restore() a resize no longer changes the viewport")
    _check(sv.size_changed.get_connections().is_empty(), "restore() disconnects the resize hook")
    sv.queue_free()
    await process_frame

func _no_leaks() -> void:
    var sv := _make_viewport(Vector2i(1600, 900))
    # Warm-up: first use allocates one-time engine caches; only steady-state growth is a leak.
    for i in 30:
        IQ.apply_profile(sv, 1 + (i % 4), ["desktop", "mobile", "web", "web_mobile"][i % 4], {"fsr": true})
        sv.size = Vector2i(1280 + i, 720)
        await process_frame
        IQ.restore(sv)
    await process_frame
    # The recorder can retain one writer batch between frames. Compare both
    # renderer snapshots with all queued journal writes completed.
    _finish_journal_writes()
    var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
    var resources := Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
    var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
    for i in 200:
        IQ.apply_profile(sv, 1 + (i % 4), ["desktop", "mobile", "web", "web_mobile"][i % 4], {"fsr": i % 2 == 0})
        sv.size = Vector2i(1280 + i, 720)
        if i % 3 == 0:
            await process_frame
        IQ.restore(sv)
    await process_frame
    _finish_journal_writes()
    _check(Performance.get_monitor(Performance.OBJECT_COUNT) == objects, "200 apply/restore cycles leave the object count unchanged (%d -> %d)" % [objects, Performance.get_monitor(Performance.OBJECT_COUNT)])
    _check(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT) == resources, "no resources are leaked by repeated apply/restore")
    _check(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes, "no nodes are leaked by repeated apply/restore")
    _check(sv.size_changed.get_connections().is_empty() and not sv.has_meta(IQ.META), "no signal connection or record survives the cycles")
    sv.queue_free()
    await process_frame

func _finish_journal_writes() -> void:
    var recorder := root.get_node_or_null("BlackBox")
    if recorder and recorder.active:
        _check(recorder.journal.flush() == OK, "Diagnostic journal drained before memory snapshot")

func _race_scene() -> void:
    # Legacy option 1 (SOFT): the race's own render-quality code leaves the window image alone, so
    # this checks image_quality.gd by itself (the coordinated path is task01d_integration_test.gd).
    DEV.set_value("developer", "shadow_quality", 1)
    ProjectSettings.set_setting("nitro/selected_track", TRACK)
    ProjectSettings.set_setting("nitro/car_variant", "white")
    var initial := [root.msaa_3d, root.scaling_3d_mode, root.scaling_3d_scale]
    var race := RACE.instantiate()
    root.add_child(race)
    current_scene = race
    for i in 10:
        await process_frame
    while not race.track.pending_terrain.is_empty() or not race.is_physics_processing():
        await process_frame
    var env = race.race_environment
    var shadows_before: Dictionary = env.describe().get("sun", {})
    _check(not shadows_before.is_empty(), "the race exposes its sun diagnostics")
    var d := IQ.apply_profile(root, IQ.Profile.ULTRA, "desktop")
    var ultra := IQ.settings(IQ.Profile.ULTRA, "desktop")
    _check(d.applied and root.msaa_3d == (ultra.super_msaa if root.scaling_3d_scale > 1.0 else ultra.msaa), "ULTRA applies to the real race window (scale %s, msaa %d)" % [root.scaling_3d_scale, root.msaa_3d])
    await process_frame
    var shadows_after: Dictionary = env.describe().get("sun", {})
    _check(shadows_before == shadows_after, "the race's sun state is identical before and after applying an image profile")
    _check(env.describe().has("option") and env.describe().has("sun"), "the race's render-quality diagnostics are still intact")
    # Leaving the race: whatever the race stack restored, restore() ends at the pre-race window state.
    race.queue_free()
    await process_frame
    await process_frame
    IQ.restore(root)
    _check([root.msaa_3d, root.scaling_3d_mode, root.scaling_3d_scale] == initial, "after leaving the race the window is back to its pre-race image settings (%s vs %s)" % [[root.msaa_3d, root.scaling_3d_mode, root.scaling_3d_scale], initial])
    _check(not root.has_meta(IQ.META), "no image record is left on the window")

## Display checks: the effective result, measured instead of assumed.
func _live_gl() -> void:
    var host := Node.new()
    root.add_child(host)
    var off := await IQ.probe_coverage_levels(host, Viewport.MSAA_DISABLED)
    var on := await IQ.probe_coverage_levels(host, Viewport.MSAA_4X)
    _check(off == 2, "LIVE: no MSAA gives hard 2-level edges (got %d)" % off)
    _check(on > off, "LIVE: 4x MSAA smooths the edge (%d levels vs %d)" % [on, off])
    host.queue_free()
    # Supersampling really enlarges the 3D buffer; ignored modes change nothing visible.
    var scene := Node3D.new()
    var camera := Camera3D.new()
    camera.position = Vector3(0, 0, 4)
    var quad := MeshInstance3D.new()
    quad.mesh = QuadMesh.new()
    scene.add_child(camera)
    scene.add_child(quad)
    root.add_child(scene)
    camera.make_current()
    var memory := {}
    for scale in [1.0, 2.0]:
        IQ.apply_profile(root, IQ.Profile.LOW, "desktop", {"scale": scale, "msaa": 0})
        for i in 4:
            await process_frame
        await RenderingServer.frame_post_draw
        memory[scale] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
    IQ.restore(root)
    scene.queue_free()
    _check(memory[2.0] > memory[1.0], "LIVE: scale 2.0 allocates a larger 3D buffer (%d vs %d bytes)" % [memory[2.0], memory[1.0]])
