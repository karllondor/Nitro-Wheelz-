extends RefCounted
## v0.1.64 Task 01D: image clarity for the 3D view - effective 3D resolution and the anti-aliasing
## the GL Compatibility renderer really implements. Static, viewport-only: it never touches the sun,
## the shadow atlas or any lighting state (those belong to render_quality.gd / race_environment.gd).
##
## Backend audit (Godot 4.7.2 gl_compatibility, measured by tests/task01d_capture.gd and
## tests/task01d_image_quality_test.gd, see docs/dev/handoffs/v0164-task01d-image-quality.md):
##   MSAA 2x / 4x / 8x     implemented (render_scene_buffers_gles3). The driver clamps the sample
##                         count to its maximum SILENTLY: llvmpipe renders 8x as 4x.
##   Scaling 3D BILINEAR   implemented, below AND above 1.0 (above 1.0 is supersampling: the 3D
##                         buffer really is larger, the screen blit filters it back down).
##   Scaling 3D FSR1/FSR2, FXAA (screen_space_aa), TAA
##                         NOT implemented: the engine prints "only available when using the
##                         Forward+ (or Mobile) renderer" and the property still reads back the
##                         requested value. Readback therefore proves nothing; this module never
##                         sets them, reports any such request under "fallbacks", and keeps its own
##                         record of what it applied.
## The 2D layer (HUD, text, menus) is composited at native resolution by the engine regardless of
## scaling_3d_scale; this module only changes Viewport.msaa_3d, scaling_3d_mode and scaling_3d_scale.
##
## Contract (profile IDs and platform names match render_quality.gd; AUTO=0 LOW=1 MEDIUM=2 HIGH=3 ULTRA=4,
## platforms desktop / mobile / web / web_mobile):
##   settings(profile, where)                         effective, clamped image settings
##   apply_profile(viewport, profile, where, overrides) applies them to a live viewport, returns diagnostics
##   restore(viewport)                                undoes it (menu / garage / legacy options)
##   describe(viewport)                               honest diagnostics of any viewport
## AUTO (0): a direct call resolves to the platform default (desktop HIGH, web_mobile LOW, otherwise
## MEDIUM) and keeps the performance-oriented pixel budgets (AUTO_BUDGET) that a fixed HIGH/ULTRA
## choice does not have. render_quality.gd normally passes its already-resolved id, i.e. the
## explicit-profile behaviour.

enum Profile { AUTO, LOW, MEDIUM, HIGH, ULTRA }
const NAMES: Array[String] = ["AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA"]

## Viewport meta that holds what the viewport had before the first apply (lives and dies with the
## viewport: no static registry, no stale entries, no instance-id reuse).
const META := &"nitro_image_quality"
## The engine range of Viewport.scaling_3d_scale is 0.25..2.0; below 0.5 the 3D view is unreadable.
const MIN_SCALE := 0.5
const MAX_SCALE := 2.0
## Longest side of a supersampled 3D buffer (the minimum GL_MAX_TEXTURE_SIZE of desktop GL is 16384;
## 8192 keeps well inside every desktop driver and leaves room for the MSAA resolve targets).
const MAX_RENDER_SIDE := 8192

## Requested features this backend ignores, by the key an override may carry.
const UNSUPPORTED := {
    "fsr": "the portable LAB profiles select bilinear",
    "fxaa": "the portable LAB profiles select native MSAA or OFF",
    "taa": "temporal AA is outside the portable profile",
}

## Per profile (values chosen from tests/task01d_capture.gd evidence, see the handoff).
## msaa: Viewport.MSAA_*. budget: max 3D pixels per platform class for an explicit profile
## (0 = never scaled down, the "native" promise of HIGH/ULTRA).
## ULTRA, desktop builds only: super_scales (scaling_3d_scale > 1, tried in order) applies while the
## 3D buffer stays inside super_budget pixels and MAX_RENDER_SIDE; then MSAA drops to super_msaa
## (2x MSAA on a 2.0x buffer measured best on edge error AND motion stability at 2.5x the cost of
## HIGH on software GL; 1.5x was rejected: its motion stability was not consistently better than
## HIGH). Beyond the budget (above about 1080p) ULTRA is native 4x MSAA. Mobile and web never supersample.
const PROFILES := {
    Profile.LOW: {"msaa": Viewport.MSAA_DISABLED, "budget": {"mobile": 1.6e6, "web": 1.2e6, "desktop": 2.1e6}},
    Profile.MEDIUM: {"msaa": Viewport.MSAA_DISABLED, "budget": {"mobile": 3.7e6, "web": 2.1e6, "desktop": 0.0}},
    Profile.HIGH: {"msaa": Viewport.MSAA_2X, "budget": {"mobile": 0.0, "web": 0.0, "desktop": 0.0}},
    Profile.ULTRA: {"msaa": Viewport.MSAA_4X, "budget": {"mobile": 0.0, "web": 0.0, "desktop": 0.0},
        "super_scales": [2.0], "super_budget": 8.4e6, "super_msaa": Viewport.MSAA_2X},
}
## Budgets used when AUTO (0) itself is applied, the old performance-oriented pixel limits.
const AUTO_BUDGET := {
    Profile.LOW: {"mobile": 1.6e6, "web": 1.2e6, "desktop": 2.1e6},
    Profile.MEDIUM: {"mobile": 3.7e6, "web": 2.1e6, "desktop": 0.0},
    Profile.HIGH: {"mobile": 3.7e6, "web": 3.7e6, "desktop": 0.0},
    Profile.ULTRA: {"mobile": 3.7e6, "web": 3.7e6, "desktop": 0.0},
}

static func platform() -> String:
    if OS.has_feature("web"):
        return "web_mobile" if OS.has_feature("web_android") or OS.has_feature("web_ios") else "web"
    if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
        return "mobile"
    return "desktop"

static func auto_profile(where: String) -> int:
    match where:
        "desktop":
            return Profile.HIGH
        "web_mobile":
            return Profile.LOW
        _:
            return Profile.MEDIUM

static func msaa_samples(msaa: int) -> int:
    return [0, 2, 4, 8][clampi(msaa, 0, 3)]

static func msaa_from_samples(samples: int) -> int:
    return 0 if samples < 2 else (1 if samples < 4 else (2 if samples < 8 else 3))

## Features enabled by the shared quality profiles. Historical keys describe
## the policy. The renderer can support additional, separately tested effects.
static func capabilities() -> Dictionary:
    return {"rendering_method": RenderingServer.get_current_rendering_method(), "scope": "portable quality profiles", "msaa": true,
        "scaling_bilinear": true, "supersampling": true, "fsr": false, "fxaa": false, "taa": false}

## Effective settings of a profile on a platform; no viewport needed. Keys: profile, resolved, resolved_id,
## platform, auto, msaa (Viewport.MSAA_*), msaa_samples, scaling_mode, pixel_budget (0 = never scaled down),
## super_scales / super_budget / super_msaa / max_render_side (desktop ULTRA supersampling), sharpen
## (always 0.0: an offline matched-scale test raised the error at every strength, see the handoff).
static func settings(profile: int, where: String = "") -> Dictionary:
    if where == "":
        where = platform()
    var is_auto := profile == Profile.AUTO
    var resolved := auto_profile(where) if is_auto else clampi(profile, Profile.LOW, Profile.ULTRA)
    var p: Dictionary = PROFILES[resolved]
    var cls := "web" if where.begins_with("web") else where
    var budgets: Dictionary = (AUTO_BUDGET[resolved] if is_auto else p.budget) as Dictionary
    var budget := float(budgets.get(cls, 0.0))
    if where == "web_mobile" and (is_auto or resolved < Profile.HIGH):
        budget = minf(budget if budget > 0.0 else 1.2e6, 1.2e6)
    var s := {
        "profile": NAMES[clampi(profile, 0, NAMES.size() - 1)], "resolved": NAMES[resolved], "resolved_id": resolved,
        "platform": where, "auto": is_auto,
        "msaa": int(p.msaa), "msaa_samples": msaa_samples(int(p.msaa)),
        "scaling_mode": Viewport.SCALING_3D_MODE_BILINEAR,
        "pixel_budget": budget,
        "super_scales": [] as Array[float], "super_budget": 0.0, "super_msaa": int(p.msaa), "max_render_side": MAX_RENDER_SIDE,
        "sharpen": 0.0,
    }
    if not is_auto and where == "desktop" and p.has("super_scales"):
        s["super_scales"] = (p.super_scales as Array).duplicate()
        s["super_budget"] = float(p.super_budget)
        s["super_msaa"] = int(p.super_msaa)
    return s

## The 3D scale for a native viewport size and settings: down to the pixel budget (bilinear upscale,
## never below MIN_SCALE) or up to the first supersampling candidate that fits both limits.
static func compute_scale(native: Vector2i, s: Dictionary) -> float:
    var px := float(native.x) * float(native.y)
    if px <= 0.0:
        return 1.0
    for candidate in s.get("super_scales", []):
        var c := float(candidate)
        if c > 1.0 and c <= MAX_SCALE and px * c * c <= float(s.super_budget) \
                and float(maxi(native.x, native.y)) * c <= float(s.max_render_side):
            return c
    var budget := float(s.get("pixel_budget", 0.0))
    if budget <= 0.0 or px <= budget:
        return 1.0
    return clampf(snappedf(sqrt(budget / px), 0.05), MIN_SCALE, 1.0)

## Real pixels of the viewport's render target (not the stretched canvas_items coordinate size).
static func native_size(viewport: Viewport) -> Vector2i:
    if viewport is Window:
        var w := viewport as Window
        return w.size if w.size.x > 0 else DisplayServer.window_get_size()
    if viewport is SubViewport:
        return (viewport as SubViewport).size
    return Vector2i(viewport.get_visible_rect().size)

## Apply a profile to a live viewport. overrides (all optional, for experiments and tests):
## msaa (Viewport.MSAA_*), scale (explicit scaling_3d_scale, clamped), pixel_budget, super_scales,
## super_budget, and the unsupported requests fsr / fxaa / taa (recorded, never applied).
## The settings the viewport had before the FIRST apply are remembered and restore() returns to them.
## The viewport's own size_changed signal re-evaluates the scale, so a resized window or a rotated
## phone never keeps the old budget decision.
static func apply_profile(viewport: Viewport, profile: int, where: String = "", overrides: Dictionary = {}) -> Dictionary:
    if viewport == null or not is_instance_valid(viewport):
        return {"applied": false, "error": "no viewport"}
    var s := settings(profile, where)
    var fallbacks: Array[String] = []
    for key in UNSUPPORTED:
        if bool(overrides.get(key, false)):
            fallbacks.append("%s requested: %s" % [key, UNSUPPORTED[key]])
    for key in ["pixel_budget", "super_scales", "super_budget"]:
        if overrides.has(key):
            s[key] = overrides[key]
    if overrides.has("max_render_side"):
        s["max_render_side"] = clampi(int(overrides.max_render_side), 1, MAX_RENDER_SIDE)
    if overrides.has("msaa"):
        s["msaa"] = clampi(int(overrides.msaa), 0, 3)
        s["msaa_samples"] = msaa_samples(int(s.msaa))
    if not viewport.has_meta(META):
        viewport.set_meta(META, {"msaa": viewport.msaa_3d, "mode": viewport.scaling_3d_mode,
            "scale": viewport.scaling_3d_scale})
    var state: Dictionary = viewport.get_meta(META)
    state["request"] = {"profile": profile, "where": where, "overrides": overrides.duplicate()}
    state["fallbacks"] = fallbacks
    state["settings"] = s
    viewport.set_meta(META, state)
    _write(viewport)
    var resized := _on_size_changed.bind(viewport)
    if not viewport.size_changed.is_connected(resized):
        viewport.size_changed.connect(resized)
    return describe(viewport)

## Write the stored request to the viewport at its current size.
static func _write(viewport: Viewport) -> void:
    var state: Dictionary = viewport.get_meta(META)
    var s: Dictionary = state.settings
    var overrides: Dictionary = (state.request as Dictionary).overrides
    var scale := compute_scale(native_size(viewport), s)
    if overrides.has("scale"):
        scale = clampf(float(overrides.scale), MIN_SCALE, MAX_SCALE)
    var msaa := int(s.msaa)
    if scale > 1.0 and not overrides.has("msaa"):
        msaa = int(s.super_msaa)
    state["msaa_applied"] = msaa
    viewport.msaa_3d = msaa as Viewport.MSAA
    viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
    if not is_equal_approx(viewport.scaling_3d_scale, scale):
        viewport.scaling_3d_scale = scale
    state["applied_scale"] = scale
    viewport.set_meta(META, state)

static func _on_size_changed(viewport: Viewport) -> void:
    if is_instance_valid(viewport) and viewport.has_meta(META):
        _write(viewport)

## Back to what the viewport had before the first apply. Safe for a viewport that was never touched.
static func restore(viewport: Viewport) -> void:
    if viewport == null or not is_instance_valid(viewport) or not viewport.has_meta(META):
        return
    var state: Dictionary = viewport.get_meta(META)
    var resized := _on_size_changed.bind(viewport)
    if viewport.size_changed.is_connected(resized):
        viewport.size_changed.disconnect(resized)
    viewport.msaa_3d = int(state.msaa) as Viewport.MSAA
    viewport.scaling_3d_mode = int(state.mode) as Viewport.Scaling3DMode
    viewport.scaling_3d_scale = float(state.scale)
    viewport.remove_meta(META)

## The viewport configuration gives the calculated 3D size and requested samples.
## Compatibility exposes neither the allocated 3D framebuffer nor its sample count.
static func describe(viewport: Viewport) -> Dictionary:
    var d := {
        "rendering_method": RenderingServer.get_current_rendering_method(),
        "rendering_driver": RenderingServer.get_current_rendering_driver_name(),
        "adapter": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(),
        "capabilities": capabilities(), "applied": false, "hud_native": true,
    }
    if viewport == null or not is_instance_valid(viewport):
        return d
    var native := native_size(viewport)
    d["native_px"] = [native.x, native.y]
    d["canvas_size"] = [viewport.get_visible_rect().size.x, viewport.get_visible_rect().size.y]
    d["render_scale"] = viewport.scaling_3d_scale
    d["render_3d_px"] = [int(native.x * viewport.scaling_3d_scale), int(native.y * viewport.scaling_3d_scale)]
    d["render_3d_px_basis"] = "viewport configuration"
    d["framebuffer_observed_px"] = null
    d["msaa_3d"] = int(viewport.msaa_3d)
    d["msaa_samples_requested"] = msaa_samples(int(viewport.msaa_3d))
    d["msaa_samples_observed"] = null
    d["scaling_mode"] = int(viewport.scaling_3d_mode)
    d["video_mem_mb"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
    d["video_mem_scope"] = "Godot renderer allocation counter; coverage depends on backend"
    if not viewport.has_meta(META):
        return d
    var state: Dictionary = viewport.get_meta(META)
    var s: Dictionary = state.settings
    d["applied"] = true
    d["profile"] = s.profile
    d["resolved"] = s.resolved
    d["resolved_id"] = s.resolved_id
    d["platform"] = s.platform
    d["auto"] = s.auto
    d["pixel_budget"] = s.pixel_budget
    d["supersampled"] = float(state.applied_scale) > 1.0
    d["msaa_configured_samples"] = msaa_samples(int(state.msaa_applied))
    d["scaled_down"] = float(state.applied_scale) < 1.0
    d["scaling_mode_applied"] = "BILINEAR"
    d["fallbacks"] = (state.fallbacks as Array).duplicate()
    d["sharpen"] = 0.0
    return d

## Effective MSAA sample coverage on THIS device, measured instead of assumed (GL clamps the sample
## count silently): renders a rotated, unshaded quad in a small throw-away SubViewport and counts the
## distinct grey levels along its edge. levels - 1 is the sample count the rasteriser really resolves
## (2 levels = no AA). Awaitable; frees its viewport; needs a Node inside the scene tree as host.
static func probe_coverage_levels(host: Node, msaa: int) -> int:
    var sv := SubViewport.new()
    sv.size = Vector2i(96, 96)
    sv.own_world_3d = true
    sv.msaa_3d = msaa as Viewport.MSAA
    sv.render_target_update_mode = SubViewport.UPDATE_ONCE
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color.BLACK
    var we := WorldEnvironment.new()
    we.environment = env
    var quad := MeshInstance3D.new()
    var mesh := QuadMesh.new()
    mesh.size = Vector2(4, 4)
    quad.mesh = mesh
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color.WHITE
    quad.material_override = material
    quad.rotation_degrees = Vector3(0, 0, 17)
    var cam := Camera3D.new()
    cam.position = Vector3(0, 0, 4)
    sv.add_child(we)
    sv.add_child(quad)
    sv.add_child(cam)
    host.add_child(sv)
    for i in 3:
        await host.get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image := sv.get_texture().get_image()
    var seen := {}
    for y in image.get_height():
        for x in image.get_width():
            seen[int(image.get_pixel(x, y).r * 255.0)] = true
    sv.queue_free()
    return seen.size()
