extends RefCounted
## Compatibility has no RenderingDevice or public directional depth RID. A local
## qualification pairs GL attachment observations with measured race timings.
## The shipping race reads it on bind. Without a matching trial it retains the
## baseline size and reports the reason in NITRO_RENDER.
const PATH := "user://nitro_shadow_qualification_v0164.json"
const BASELINE := 4096
# A sustained 30 fps is the floor for promoting an explicit developer profile.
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
        "device": OS.get_model_name(), "method": RenderingServer.get_current_rendering_method(),
        "driver": RenderingServer.get_current_rendering_driver_name(),
        "vendor": RenderingServer.get_video_adapter_vendor(), "adapter": RenderingServer.get_video_adapter_name(),
        "api": RenderingServer.get_video_adapter_api_version()}

static func load_report(path: String = PATH) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null or file.get_length() > 64 * 1024:
        return {}
    var data = JSON.parse_string(file.get_as_text())
    var device := context()
    if device.method != "gl_compatibility" or device.adapter == "":
        return {}
    if data is Dictionary and data.get("schema") == 2 and data.get("policy") == "camera-aware-native-v0164" and data.get("context") == device:
        return data
    return {}

## Bounds for an explicitly requested, one-race experiment. These do not
## establish GL allocation success or free VRAM. 16K on mobile additionally
## requires independent measured allocation evidence for the current policy.
## Performance is measured during QA, not used to silently erase the choice.
static func trial_rejection(atlas: int, scale: float, where: String, method: String,
        adapter: String, limit: Vector2i, physical: int, depth_bits: int,
        pixels: Vector2i, report: Dictionary) -> String:
    if where not in ["desktop", "mobile"] or method != "gl_compatibility":
        return "developer trial requires native Compatibility"
    if atlas not in [4096, 8192, 16384] or scale not in [1.0, 1.5, 2.0]:
        return "invalid trial setting"
    if atlas > 4096 and scale > 1.0:
        return "test atlas and supersampling separately"
    var name := adapter.to_lower()
    if name.is_empty() or "llvmpipe" in name or "softpipe" in name or "swiftshader" in name or "lavapipe" in name or "software" in name or "dummy" in name:
        return "real GPU not identified"
    if depth_bits != 16:
        return "trial requires D16 depth format"
    if mini(limit.x, limit.y) < atlas:
        return "live viewport dimension limit unknown or below atlas request"
    if (atlas >= 8192 or scale > 1.0) and physical < 6 * 1024 * 1024 * 1024:
        return "at least 6 GiB reported physical RAM required"
    if atlas == 16384:
        if where == "desktop":
            if physical < 16 * 1024 * 1024 * 1024:
                return "16K desktop trial requires 16 GiB reported RAM"
        else:
            var proof := select(16384, false, "ULTRA", depth_bits, pixels, Viewport.MSAA_2X, report, limit)
            if int(proof.atlas) != 16384:
                return "16K mobile needs current independent GL allocation qualification"
    if scale > 1.0:
        if pixels.x <= 0 or pixels.y <= 0:
            return "native image dimensions unknown"
        if float(pixels.x) * float(pixels.y) * scale * scale > 8.4e6:
            return "supersampling exceeds 8.4 MP experiment budget"
        if maxi(pixels.x, pixels.y) * scale > mini(8192, mini(limit.x, limit.y)):
            return "supersampling exceeds render target side limit"
    return ""

## Tests and the capture tool use the same selector as a race. A dimension limit
## is an upper bound. Only a complete, measured attachment admits a larger tier.
static func select(request: int, auto: bool, profile: String, depth_bits: int,
        window_px: Vector2i, msaa: int, report: Dictionary, live_viewport: Vector2i) -> Dictionary:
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
    var trials: Dictionary = report.trials if report.get("trials") is Dictionary else {}
    var measured: Dictionary = {}
    while chosen > BASELINE:
        var key := "%s/%d" % [profile, chosen]
        var trial: Dictionary = trials[key] if trials.get(key) is Dictionary else {}
        var why := ""
        if not all_limits or budget == 0 or trial.is_empty():
            why = "missing device limits, allocation budget or profile trial"
        elif (trial.get("fbo_complete") != true or trial.get("width") != chosen
                or trial.get("height") != chosen or trial.get("depth_bits") != depth_bits):
            why = "depth framebuffer allocation unverified"
        elif (trial.get("msaa") != msaa or window_px.x <= 0 or window_px.y <= 0
                or _number(trial, "window_width") < window_px.x or _number(trial, "window_height") < window_px.y):
            why = "current viewport or AA outside the tested workload"
        elif _number(trial, "p95_ms") <= 0.0:
            why = "race p95 unmeasured"
        elif _number(trial, "p95_ms") > MAX_P95_MS:
            why = "race p95 %.1f ms exceeds %.1f ms" % [trial.p95_ms, MAX_P95_MS]
        else:
            measured = trial
            break
        reasons.append("%d %s" % [chosen, why])
        chosen >>= 1
    return {"atlas": chosen, "atlas_requested_px": request, "atlas_limit_px": max_px,
        "atlas_live_viewport_max": [live_viewport.x, live_viewport.y],
        "atlas_fallback_reason": ", ".join(reasons), "atlas_qualification": measured,
        "atlas_budget_bytes": budget, "atlas_storage_budget_bytes": storage_budget(chosen, depth_bits)}

static func storage_budget(size: int, depth_bits: int) -> int:
    # D24 drivers can allocate a 32-bit word. This is a budget, not VRAM readback.
    return size * size * (2 if depth_bits == 16 else 4)

static func _number(data: Dictionary, key: String) -> float:
    var value = data.get(key)
    if (value is float or value is int) and is_finite(float(value)) and value > 0:
        return float(value)
    return 0.0
