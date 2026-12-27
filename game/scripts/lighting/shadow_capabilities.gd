extends RefCounted
## Compatibility has no RenderingDevice or public directional depth RID. A local
## qualification pairs GL attachment observations with measured race timings.
## The shipping race reads it on bind. Without a matching trial it retains the
## baseline size and reports the reason in NITRO_RENDER.
const PATH := "user://nitro_shadow_qualification_v0164.json"
const SCHEMA := 3
const POLICY := "camera-aware-native-v0165-task-b"
const HARDWARE := preload("res://scripts/lighting/render_hardware.gd")
const BASELINE := 4096
# A sustained 30 fps is the floor for promoting an explicit profile.
const MAX_P95_MS := 1000.0 / 30.0

## Window's 4.7.2 constructor copies RenderingServer::get_maximum_viewport_size
## before any user window constraints. An off-tree Window has updates disabled
## and never creates a native window. This reads GL_MAX_VIEWPORT_DIMS on GLES3.
static func viewport_limit() -> Vector2i:
    # A dummy renderer has no meaningful native limits; avoid allocating a
    # throw-away viewport texture in headless network/regression tests.
    if DisplayServer.get_name() == "headless":
        return Vector2i.ZERO
    var window := Window.new()
    var dimensions := window.max_size
    window.free()
    return dimensions

static func context() -> Dictionary:
    return {"engine": Engine.get_version_info().hash, "os": OS.get_name(),
        "os_version": OS.get_version(), "device": OS.get_model_name(),
        "game_version": str(ProjectSettings.get_setting("application/config/version")),
        "method": RenderingServer.get_current_rendering_method(),
        "driver": RenderingServer.get_current_rendering_driver_name(),
        "driver_info": " / ".join(OS.get_video_adapter_driver_info()),
        "vendor": RenderingServer.get_video_adapter_vendor(), "adapter": RenderingServer.get_video_adapter_name(),
        "api": RenderingServer.get_video_adapter_api_version()}

static func load_report(path: String = PATH) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null or file.get_length() > 64 * 1024:
        return {"report_status": "unreadable"}
    var data = JSON.parse_string(file.get_as_text())
    return validate_report(data, context())

static func validate_report(data: Variant, device: Dictionary) -> Dictionary:
    if device.method != "gl_compatibility" or HARDWARE.gpu_kind(device.adapter) != "reported_adapter":
        return {"report_status": "native GPU not identified"}
    if not data is Dictionary or data.get("schema") != SCHEMA or data.get("policy") != POLICY:
        return {"report_status": "incompatible qualification format or policy"}
    if data.get("context") != device:
        return {"report_status": "engine, device or GPU context changed"}
    return data

static func limits(report: Dictionary, live_viewport: Vector2i) -> Dictionary:
    var reported: Dictionary = report.limits if report.get("limits") is Dictionary else {}
    var result := {"viewport_live": [live_viewport.x, live_viewport.y] if live_viewport != Vector2i.ZERO else null}
    for key in ["texture", "renderbuffer", "viewport_x", "viewport_y"]:
        var value := int(_number(reported, key))
        result[key] = value if value > 0 else null
    result["record_source"] = "prior native GL observation" if not reported.is_empty() else null
    return result

static func memory_rejection(atlas: int, scale: float, where: String, physical: int) -> String:
    var required_gib := 0
    if atlas == 16384 and where == "desktop":
        required_gib = 16
    elif atlas >= 8192 or scale > 1.0:
        required_gib = 6
    if required_gib == 0:
        return ""
    if physical <= 0:
        return "physical RAM unavailable (requires %d GiB)" % required_gib
    if physical < required_gib * HARDWARE.GIB:
        return "insufficient physical RAM (%.2f GiB, requires %d GiB)" % [
            float(physical) / HARDWARE.GIB, required_gib]
    return ""

static func observed_trial(report: Dictionary, profile: String, size: int) -> Dictionary:
    var trials: Dictionary = report.trials if report.get("trials") is Dictionary else {}
    var trial = trials.get("%s/%d" % [profile, size])
    return trial if trial is Dictionary else {}

static func _observation_rejection(trial: Dictionary, size: int, depth_bits: int, window_px: Vector2i, msaa: int) -> String:
    if trial.is_empty():
        return "matching depth framebuffer observation unavailable"
    if trial.get("fbo_complete") == false:
        return "prior depth framebuffer was incomplete"
    if trial.get("fbo_complete") != true or trial.get("width") != size or trial.get("height") != size or trial.get("depth_bits") != depth_bits:
        return "depth framebuffer dimensions or depth format unverified"
    var samples = trial.get("msaa_observed_samples")
    var observed_aa: bool = samples == 0 if msaa == Viewport.MSAA_DISABLED else samples in [2, 4, 8, 16, 32]
    if trial.get("msaa") != msaa or not observed_aa:
        return "current AA setting has no matching native sample observation"
    if window_px.x <= 0 or window_px.y <= 0 or _number(trial, "window_width") < window_px.x or _number(trial, "window_height") < window_px.y:
        return "current viewport exceeds the measured workload"
    var p95 := _number(trial, "p95_ms")
    if p95 <= 0.0:
        return "race frame-time p95 unmeasured"
    if p95 > MAX_P95_MS:
        return "race p95 %.1f ms exceeds %.1f ms" % [p95, MAX_P95_MS]
    return ""

## Bounds for an explicit session experiment. 16K mobile also requires prior
## allocation and frame timing evidence for the LAB workload.
static func trial_rejection(atlas: int, scale: float, where: String, method: String,
        adapter: String, limit: Vector2i, physical: int, depth_bits: int,
        pixels: Vector2i, report: Dictionary) -> String:
    if where not in ["desktop", "mobile"] or method != "gl_compatibility":
        return "developer trial requires native Compatibility"
    if atlas not in [4096, 8192, 16384] or scale not in [1.0, 1.5, 2.0]:
        return "invalid trial setting"
    if atlas > 4096 and scale > 1.0:
        return "test atlas and supersampling separately"
    var gpu := HARDWARE.gpu_kind(adapter)
    if gpu != "reported_adapter":
        return "software renderer" if gpu == "software" else "GPU adapter unavailable"
    if depth_bits != 16:
        return "trial requires D16 depth format"
    if limit.x <= 0 or limit.y <= 0:
        return "live GL viewport limit unavailable"
    if mini(limit.x, limit.y) < atlas:
        return "live GL viewport limit %dx%d below %d atlas" % [limit.x, limit.y, atlas]
    var gl := limits(report, limit)
    if gl.texture != null and int(gl.texture) < atlas:
        return "observed GL texture limit %d below %d atlas" % [gl.texture, atlas]
    var ram_reason := memory_rejection(atlas, scale, where, physical)
    if not ram_reason.is_empty():
        return ram_reason
    var trial := observed_trial(report, "LAB", atlas)
    if trial.get("fbo_complete") == false:
        return "prior %d depth framebuffer was incomplete" % atlas
    var budget := int(_number(report, "budget_bytes"))
    if budget > 0 and storage_budget(atlas, depth_bits) > budget:
        return "shadow byte budget %d below %d atlas requirement" % [budget, atlas]
    if atlas == 16384 and where == "mobile":
        var proof := select(atlas, false, "LAB", depth_bits, pixels, Viewport.MSAA_2X, report, limit)
        if int(proof.atlas) != atlas:
            return "16K mobile qualification required: " + str(proof.atlas_fallback_reason)
    if scale > 1.0:
        if pixels.x <= 0 or pixels.y <= 0:
            return "native image dimensions unknown"
        if float(pixels.x) * float(pixels.y) * scale * scale > 8.4e6:
            return "supersampling exceeds 8.4 MP experiment budget"
        var target := Vector2(pixels) * scale
        if target.x > limit.x or target.y > limit.y or maxf(target.x, target.y) > 8192:
            return "supersampling exceeds viewport or 8192 render target side limit"
        for key in ["texture", "renderbuffer"]:
            if gl[key] != null and maxf(target.x, target.y) > float(gl[key]):
                return "supersampling exceeds observed GL %s limit %d" % [key, gl[key]]
    return ""

## Tests and the capture tool use the same selector as a race. A dimension limit
## is an upper bound. Only a complete, measured attachment admits a larger tier.
static func select(request: int, auto: bool, profile: String, depth_bits: int,
        window_px: Vector2i, msaa: int, report: Dictionary, live_viewport: Vector2i,
        where: String = "", physical: int = 0) -> Dictionary:
    var limits: Dictionary = report.limits if report.get("limits") is Dictionary else {}
    var ceiling := mini(request, BASELINE) if auto else request
    var reasons := PackedStringArray()
    if ceiling < request:
        reasons.append("AUTO keeps the 4096 atlas budget")
    var max_px := 0
    var all_limits := true
    for key in ["texture", "viewport_x", "viewport_y"]:
        var bound := int(_number(limits, key))
        if bound == 0:
            all_limits = false
        elif max_px == 0 or bound < max_px:
            max_px = bound
    for dimension: int in [live_viewport.x, live_viewport.y]:
        if dimension > 0 and (max_px == 0 or dimension < max_px):
            max_px = dimension
    if max_px > 0 and max_px < ceiling:
        ceiling = max_px
        reasons.append("GL texture/viewport dimension limit %d" % max_px)
    var budget := int(_number(report, "budget_bytes"))
    # Round down. Godot's setter rounds to the nearest power of two and does not
    # validate it against GL. Renderbuffers are not part of this depth FBO.
    var chosen := nearest_po2(ceiling)
    if chosen > ceiling:
        chosen >>= 1
    if budget > 0 and storage_budget(chosen, depth_bits) > budget:
        reasons.append("shadow byte budget %d" % budget)
        while chosen > 0 and storage_budget(chosen, depth_bits) > budget:
            chosen >>= 1
    var measured: Dictionary = {}
    while chosen > BASELINE:
        var trial := observed_trial(report, profile, chosen)
        var why := memory_rejection(chosen, 1.0, where, physical) if not where.is_empty() else ""
        if why.is_empty():
            why = _promotion_rejection(report, trial, chosen, depth_bits, window_px, msaa, all_limits, budget)
        if why.is_empty():
            measured = trial
            break
        reasons.append("%d %s" % [chosen, why])
        chosen >>= 1
    if chosen == BASELINE and observed_trial(report, profile, chosen).get("fbo_complete") == false:
        reasons.append("%d depth framebuffer was incomplete" % chosen)
        chosen >>= 1
    return {"atlas": chosen, "atlas_requested_px": request, "atlas_limit_px": max_px,
        "atlas_live_viewport_max": [live_viewport.x, live_viewport.y],
        "atlas_fallback_reason": ", ".join(reasons), "atlas_qualification": measured,
        "atlas_qualification_status": "qualified on prior run" if not measured.is_empty() else (
            "fallback" if chosen < request else "baseline"),
        "atlas_budget_bytes": budget, "atlas_storage_budget_bytes": storage_budget(chosen, depth_bits)}

static func _promotion_rejection(report: Dictionary, trial: Dictionary, size: int, depth_bits: int,
        window_px: Vector2i, msaa: int, all_limits: bool, budget: int) -> String:
    if report.is_empty():
        return "device qualification unavailable"
    if report.has("report_status"):
        return str(report.report_status)
    if not all_limits:
        return "qualified GL texture or viewport limit unavailable"
    if budget == 0:
        return "qualified shadow allocation budget unavailable"
    return _observation_rejection(trial, size, depth_bits, window_px, msaa)

static func storage_budget(size: int, depth_bits: int) -> int:
    # D24 drivers can allocate a 32-bit word. This is a budget, not VRAM readback.
    return size * size * (2 if depth_bits == 16 else 4)

static func _number(data: Dictionary, key: String) -> float:
    var value = data.get(key)
    if (value is float or value is int) and is_finite(float(value)) and value > 0:
        return float(value)
    return 0.0
