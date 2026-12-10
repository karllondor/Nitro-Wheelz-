extends RefCounted
## v0.1.63 Task 01: rendering quality profiles for every platform plus the sun-shadow
## root-cause fixes. Used by race_environment.gd; static, no scene state of its own
## except a texture cache. Everything here stays inside the GL Compatibility renderer
## (Android, Web, Linux, Windows): no backend switch, only settings that renderer
## implements (see docs/dev/handoffs/v0163-task01-rendering.md for the source audit).
##
## Root causes fixed (Godot 4.7.2 GLES3, measured in tests/capture_rendering_quality.gd):
## 1. PARALLEL_2_SPLITS gives each cascade a size x size/2 rectangle of the atlas
##    (light_storage.cpp) but sizes the normal bias for the long side. The short (coarse)
##    side is the light's local Y axis, which lies along the sun's azimuth on the ground,
##    where a low sun stretches it by 1/sin(elevation) (3.4x in GOLDEN HOUR) and the
##    ground's depth slope is steepest. Result: stair-stepped "comb" shadow edges and
##    acne stripes running diagonally across asphalt, paint and barriers. Rolling every
##    sun 90 degrees about its own direction leaves the lighting identical and turns the
##    coarse axis across the sun's azimuth (no stretch, no depth slope there).
## 2. Track walls and their advertising band were built for unshaded rendering with every
##    normal = UP. Lit, the vertical faces were shaded as floors and the shadow normal
##    offset (applied per vertex in GLES3) slid along the wall instead of off it.
## 3. asphalt / concrete / barrier-ad / sand textures are imported without mipmaps, so
##    the anisotropic mipmap filters the materials ask for cannot work: moire stripes.
## 4. Flat ground layers (road, shoulder, edge lines, start-line tiles) cast sun shadows
##    onto themselves and, spanning the track, are drawn into every cascade.

const SHADOW_CAPS := preload("res://scripts/lighting/shadow_capabilities.gd")
const HARDWARE := SHADOW_CAPS.HARDWARE
const IQ := preload("res://scripts/lighting/image_quality.gd")
const SHADOW := "rendering/lights_and_shadows/directional_shadow/"
## Application-session developer A/B trials. Same ULTRA lighting and 2x requested AA.
## Large atlas and supersampling are deliberately tested separately.
const TRIAL_ATLASES := [0, 4096, 8192, 16384, 4096, 4096]
const TRIAL_SCALES := [1.0, 1.0, 1.0, 1.0, 1.5, 2.0]

enum Profile { AUTO, LOW, MEDIUM, HIGH, ULTRA }
enum PowerVRMsaaLab { PROTECTED, NATIVE, OFF, AUTOMATIC }
const POWERVR_MSAA_LAB_FEATURE := "lab_powervr_msaa"
const POWERVR_MSAA_LAB_SETTING := "powervr_msaa_lab"
const POWERVR_MSAA_OFF_REASON := "PowerVR BXM-8-256 Android Compatibility (#141)"

const NAMES: Array[String] = ["AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA"]

## Roll of every sun about its own direction (lighting unchanged, see root cause 1).
const SUN_ROLL_DEG := 90.0
## The near (car) cascade ends where the v0.1.57 fit put it at the widest chase lens:
## near + 0.4 x (70 m - near). Every profile keeps that size (texel density, snap grid
## and bias stay as tested); only the farther cascades and the range change.
const NEAR_SPLIT := 0.4
const NEAR_RANGE := 70.0
## Four-cascade split ends as fractions of the range at the widest chase lens.
const FOUR_SPLIT_ENDS: Array[float] = [0.2, 0.45, 0.7]
## Wall meshes built with UP normals for unshaded rendering (drift_track.gd).
const WALL_MESHES: Array[String] = ["Walls from Track DNA edges", "Barrier advertising band"]
const OUTER_FACE_CLEARANCE := 0.3
## Ground-hugging layers that cast sun shadows only onto themselves (self-shadow acne
## on the asphalt) and are drawn into every cascade (their bounds span the track).
const FLAT_LAYERS: Array[String] = ["Single continuous driving surface", "Site asphalt", "Nitro Wheelz Park paving",
    "Compacted shoulder", "White edge left", "White edge right"]
const FLAT_MAX_HEIGHT := 0.08

## True for meshes that should not cast sun shadows (see FLAT_LAYERS): listed layers
## and any mesh thinner than FLAT_MAX_HEIGHT (start-line tiles, logos, decals).
static func is_flat_layer(mesh: MeshInstance3D) -> bool:
    return FLAT_LAYERS.has(str(mesh.name)) or (mesh.mesh != null and mesh.get_aabb().size.y < FLAT_MAX_HEIGHT)

## HIGH starts at 4096 and ULTRA requests 8192. Explicit HIGH/ULTRA can use
## larger tiers when the current installation has matching native evidence.
## filter: RenderingServer shadow quality; GLES3 maps HARD/VERY_LOW to 1 tap, LOW/MEDIUM
## to 5-tap PCF, HIGH/ULTRA to 13-tap PCF. splits: chase-camera cascades (top-down always
## uses 2: its slices all span the whole screen). 4 chase cascades are supported by the
## fit but no profile uses them: measured 2x shadow-pass primitives (Touge 231,794 vs
## 114,708 with trees) for no near-car gain (the near cascade cannot shrink below the car's
## ~28 m and a 4-split atlas quarter is coarser than a 2-split half). range: chase shadow distance at the
## widest lens (m). fade: fraction of the range where shadows start to fade out.
## bias/normal_bias: DirectionalLight3D values. msaa: Viewport.MSAA_*. budget: max 3D
## render pixels per platform class (0 = native resolution); above it the 3D view is
## rendered smaller and scaled up bilinearly, the 2D interface stays native.
## blend: DirectionalLight3D.directional_shadow_blend_splits (Task 01R). The GLES3 scene
## shader blends the first cascade with the second over the WHOLE first cascade,
## pssm_blend = smoothstep(0, split_1, view depth) (scene.glsl, LIGHT_USE_PSSM_BLEND), not
## over a narrow band at the split. At the chase car (~15 m of a ~32 m first split) about
## half of the car's shadow therefore came from the ~4x coarser second cascade: the
## stepped, smeared car and barrier shadows. Unblended, the near cascade alone shades
## everything in front of the split and the second cascade starts at the split (fewer
## shadow-pass casters). Measured 01C scene, 4096: car edge 7.39 -> 2.68 px, barrier
## 22.57 -> 7.16 px, same frame cost (docs/dev/handoffs/v0164-task01r-opus-rendering-challenge.md).
## The price is a texel-density step at the split instead of a blend. LOW/MEDIUM keep
## the blend (owner-approved Android default look) until a phone A/B decides. split_blend()
## applies the flag per camera: chase cameras follow it; the orthographic top-down view
## keeps the blend while its second cascade is comparable (Club/Pro events) and drops it
## when that cascade is far coarser (practice races and the Park, 4000 m far plane).
const PROFILES := {
    Profile.LOW: {"atlas": 2048, "filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "splits": 2,
        "range": 70.0, "fade": 0.8, "bias": 0.1, "normal_bias": 2.0, "msaa": Viewport.MSAA_DISABLED,
        "blend": true, "budget": {"mobile": 1.6e6, "web": 1.2e6, "desktop": 2.1e6}},
    Profile.MEDIUM: {"atlas": 4096, "filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "splits": 2,
        "range": 100.0, "fade": 0.7, "bias": 0.1, "normal_bias": 2.0, "msaa": Viewport.MSAA_DISABLED,
        "blend": true, "budget": {"mobile": 3.7e6, "web": 2.1e6, "desktop": 0.0}},
    Profile.HIGH: {"atlas": 4096, "filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "splits": 2,
        "range": 120.0, "fade": 0.7, "bias": 0.1, "normal_bias": 2.5, "msaa": Viewport.MSAA_2X,
        "blend": false, "budget": {"mobile": 3.7e6, "web": 3.7e6, "desktop": 0.0}},
    Profile.ULTRA: {"atlas": 8192, "filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "splits": 2,
        "range": 140.0, "fade": 0.7, "bias": 0.1, "normal_bias": 2.5, "msaa": Viewport.MSAA_4X,
        "blend": false, "budget": {"mobile": 0.0, "web": 0.0, "desktop": 0.0}},
}

static var _mip_cache := {}

## "mobile" (Android/iOS app), "web_mobile" (phone browser), "web" or "desktop".
static func platform() -> String:
    if OS.has_feature("web"):
        return "web_mobile" if OS.has_feature("web_android") or OS.has_feature("web_ios") else "web"
    if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
        return "mobile"
    return "desktop"

static func auto_profile(where: String = "") -> int:
    if where == "":
        where = platform()
    match where:
        "desktop":
            return Profile.HIGH
        "web_mobile":
            return Profile.LOW
        _:
            return Profile.MEDIUM

## AUTO safety net: the median frame time (ms) above which AUTO steps one profile down
## (at most twice per race, never back up), by the profile it is running. A fixed
## LOW/MEDIUM/HIGH/ULTRA choice is never changed.
const AUTO_STEP_MS := {
    "desktop": {Profile.HIGH: 20.0, Profile.MEDIUM: 34.0},
    "web": {Profile.HIGH: 34.0, Profile.MEDIUM: 40.0},
    "web_mobile": {},
    "mobile": {Profile.HIGH: 34.0, Profile.MEDIUM: 45.0},
}
const AUTO_WARMUP_S := 3.0
const AUTO_WINDOW_S := 4.0

## The profile AUTO falls back to for a measured median frame time, or -1 to stay.
static func auto_step(resolved: int, where: String, median_ms: float) -> int:
    var limits: Dictionary = AUTO_STEP_MS.get(where, {})
    if limits.has(resolved) and median_ms > float(limits[resolved]):
        return resolved - 1
    return -1

## Owner QA #141 reproduced the opaque loss with 2x/4x MSAA in Park and
## recovered visibility at 0x with the rest of HIGH/ULTRA kept intact.
static func powervr_msaa_affected(os_name: String, renderer: String, adapter: String) -> bool:
    if os_name != "Android" or renderer != "gl_compatibility":
        return false
    # Drivers report either "BXM-8-256" or "BXM 8-256", with vendor prefix.
    var name := " " + adapter.to_lower().replace("-", " ").replace("(", " ").replace(")", " ").replace(",", " ") + " "
    return name.contains(" bxm 8 256 ")

static func powervr_msaa_policy(resolved: int, where: String, os_name: String, renderer: String,
        adapter: String, lab_mode: int = PowerVRMsaaLab.AUTOMATIC) -> int:
    if where != "mobile" or resolved < Profile.HIGH or not powervr_msaa_affected(os_name, renderer, adapter):
        return PowerVRMsaaLab.NATIVE
    return PowerVRMsaaLab.OFF if lab_mode == PowerVRMsaaLab.AUTOMATIC else lab_mode

static func powervr_msaa_lab_available() -> bool:
    return OS.has_feature(POWERVR_MSAA_LAB_FEATURE) and powervr_msaa_affected(
        OS.get_name(), RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name())

static func powervr_msaa_lab_mode() -> int:
    if not powervr_msaa_lab_available():
        return PowerVRMsaaLab.AUTOMATIC
    var saved: Variant = NitroDevSettings.get_value("developer", POWERVR_MSAA_LAB_SETTING, PowerVRMsaaLab.PROTECTED)
    return saved if saved in [PowerVRMsaaLab.NATIVE, PowerVRMsaaLab.OFF] else PowerVRMsaaLab.PROTECTED

## Platform selects AUTO and the existing image budget. Shadow promotion is device-specific.
static func settings(profile: int, where: String = "", force_resolved: int = -1,
        viewport: Viewport = null, shadow_report: Dictionary = SHADOW_CAPS.load_report(), trial_mode: int = 0) -> Dictionary:
    if where == "":
        where = platform()
    var resolved := auto_profile(where) if profile == Profile.AUTO else clampi(profile, Profile.LOW, Profile.ULTRA)
    if force_resolved >= Profile.LOW:
        resolved = force_resolved
    var lab_mode := PowerVRMsaaLab.AUTOMATIC
    if where == "mobile" and resolved >= Profile.HIGH and trial_mode == 0:
        lab_mode = powervr_msaa_lab_mode() as PowerVRMsaaLab
    var msaa_policy := powervr_msaa_policy(resolved, where, OS.get_name(),
        RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), lab_mode)
    if msaa_policy == PowerVRMsaaLab.PROTECTED:
        resolved = Profile.MEDIUM
    var s: Dictionary = (PROFILES[resolved] as Dictionary).duplicate(true)
    s["profile"] = NAMES[profile] if profile >= 0 and profile < NAMES.size() else "?"
    s["resolved"] = NAMES[resolved]
    s["resolved_id"] = resolved
    s["platform"] = where
    if msaa_policy == PowerVRMsaaLab.OFF:
        s["msaa_override_reason"] = POWERVR_MSAA_OFF_REASON
    if lab_mode != PowerVRMsaaLab.AUTOMATIC:
        s["powervr_msaa_lab"] = lab_mode
    if trial_mode > 0:
        s["trial_mode"] = trial_mode
        s["msaa"] = Viewport.MSAA_2X
    resolve_atlas(s, viewport, shadow_report)
    var cls := "web" if where.begins_with("web") else where
    s["pixel_budget"] = float((s.budget as Dictionary).get(cls, 0.0))
    if where == "web_mobile":
        s["pixel_budget"] = minf(float(s.pixel_budget) if s.pixel_budget > 0.0 else 1.2e6, 1.2e6)
    s.erase("budget")
    s["roll"] = SUN_ROLL_DEG
    s["fixes"] = true
    return s

static func trial_settings(mode: int, viewport: Viewport) -> Dictionary:
    return settings(Profile.ULTRA, "", -1, viewport, SHADOW_CAPS.load_report(), clampi(mode, 1, TRIAL_ATLASES.size() - 1))

static func requested_atlas(resolved: int, auto: bool, report: Dictionary) -> int:
    if not auto:
        if resolved == Profile.HIGH and not SHADOW_CAPS.observed_trial(report, "HIGH", 8192).is_empty():
            return 8192
        if resolved == Profile.ULTRA and not SHADOW_CAPS.observed_trial(report, "ULTRA", 16384).is_empty():
            return 16384
    return int(PROFILES[resolved].atlas)

static func resolve_atlas(s: Dictionary, viewport: Viewport, report: Dictionary) -> void:
    var depth_bits := 16 if bool(ProjectSettings.get_setting_with_override(SHADOW + "16_bits")) else 24
    var pixels := native_size(viewport) if viewport != null else DisplayServer.window_get_size()
    var mode: int = int(s.get("trial_mode", 0))
    var limit := SHADOW_CAPS.viewport_limit()
    var memory := HARDWARE.physical_memory()
    var physical := int(memory.bytes) if memory.bytes != null else 0
    s["physical_memory"] = memory
    s["gpu_limits"] = SHADOW_CAPS.limits(report, limit)
    var request := requested_atlas(int(s.resolved_id), s.profile == "AUTO", report)
    if mode == 0:
        s.merge(SHADOW_CAPS.select(request, s.profile == "AUTO", str(s.resolved),
            depth_bits, pixels, int(s.msaa), report, limit, str(s.platform), physical), true)
        return
    request = int(TRIAL_ATLASES[mode])
    var scale: float = float(TRIAL_SCALES[mode])
    var baseline := SHADOW_CAPS.select(4096, false, "LAB", depth_bits, pixels, int(s.msaa), report, limit)
    s.merge(baseline, true)
    s["atlas_requested_px"] = request
    s["trial_scale_requested"] = scale
    s["trial_scale_allowed"] = 1.0
    var reason := SHADOW_CAPS.trial_rejection(request, scale, str(s.platform),
        RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(),
        limit, physical, depth_bits, pixels, report)
    if DisplayServer.get_name() == "headless" or viewport == null:
        reason = "no live native GPU viewport"
    if reason.is_empty():
        var qualified := SHADOW_CAPS.select(request, false, "LAB", depth_bits, pixels, int(s.msaa), report, limit)
        s["atlas"] = request
        s["atlas_storage_budget_bytes"] = SHADOW_CAPS.storage_budget(request, depth_bits)
        s["atlas_fallback_reason"] = ""
        s["trial_scale_allowed"] = scale
        s["atlas_qualification"] = qualified.atlas_qualification
        s["atlas_qualification_status"] = "eligible for LAB" if qualified.atlas_qualification.is_empty() else "qualified on prior run"
        s["trial_status"] = "eligible for this application session"
    else:
        s["atlas_fallback_reason"] = reason
        s["atlas_qualification_status"] = "LAB rejected"
        s["trial_status"] = "rejected: " + reason
    s["trial_max_side"] = mini(limit.x, limit.y)

static func submit_atlas(s: Dictionary) -> void:
    RenderingServer.directional_shadow_atlas_set_size(int(s.atlas),
        bool(ProjectSettings.get_setting_with_override(SHADOW + "16_bits")))
    s["atlas_submitted_px"] = int(s.atlas)

## Renderer-global part: directional atlas + filter (RenderingServer state, as the
## v0.1.59 SUN SHADOW QUALITY options already did) and the 3D viewport's MSAA and
## render scale. Safe on every platform: GLES3 clamps MSAA to the device maximum and
## disables it with a warning where unsupported (render_scene_buffers_gles3.cpp).
static func apply_global(s: Dictionary, viewport: Viewport) -> void:
    RenderingServer.directional_soft_shadow_filter_set_quality(int(s.filter))
    submit_atlas(s)
    if viewport == null:
        return
    # Production keeps ULTRA native until the supersampling experiment is qualified.
    var overrides := {"super_scales": []}
    if s.profile == "AUTO" or str(s.platform).begins_with("web"):
        overrides["pixel_budget"] = float(s.pixel_budget)
    if int(s.get("trial_mode", 0)) != 0:
        overrides["msaa"] = Viewport.MSAA_2X
        overrides["super_scales"] = [float(s.trial_scale_allowed)] if float(s.trial_scale_allowed) > 1.0 else []
        overrides["super_budget"] = 8.4e6
        overrides["max_render_side"] = int(s.trial_max_side)
        overrides["pixel_budget"] = float(s.pixel_budget) if str(s.platform).begins_with("web") else 0.0
        if str(s.platform).begins_with("web"):
            overrides["pixel_budget"] = minf(2.1e6, float(s.pixel_budget)) if float(s.pixel_budget) > 0.0 else 2.1e6
    var msaa_off := s.has("msaa_override_reason")
    if msaa_off:
        overrides["msaa"] = Viewport.MSAA_DISABLED
    IQ.apply_profile(viewport, int(s.resolved_id), str(s.platform), overrides)
    # Atlas qualification stays tied to the profile's native MSAA even after
    # a resize. The configured samples are read separately from the viewport.
    if not msaa_off:
        s["msaa"] = int(viewport.msaa_3d)
    s["render_scale"] = viewport.scaling_3d_scale

## Native 3D pixels of the viewport (its real render target, not the stretched
## canvas_items coordinate size).
static func native_size(viewport: Viewport) -> Vector2i:
    if viewport is Window:
        var w := viewport as Window
        return w.size if w.size.x > 0 else DisplayServer.window_get_size()
    if viewport is SubViewport:
        return (viewport as SubViewport).size
    return Vector2i(viewport.get_visible_rect().size)

static func render_scale(viewport: Viewport, budget: float) -> float:
    var px := native_size(viewport)
    var pixels := float(px.x) * float(px.y)
    if budget <= 0.0 or pixels <= budget:
        return 1.0
    # Keep enough pixels for the HUD-scale 3D readability on small phones.
    return clampf(snappedf(sqrt(budget / pixels), 0.05), 0.5, 1.0)

static func restore_viewport(viewport: Viewport) -> void:
    IQ.restore(viewport)

## Drop per-race texture references before the renderer is torn down.
static func clear_mip_cache() -> void:
    _mip_cache.clear()

## Task 01R: whether a camera's sun cascades blend. Chase follows the profile. Top-down
## (orthographic) blends while its second cascade is at most TOP_BLEND_MAX_RATIO times the
## first: Club/Pro events (camera far 320 m, ratio 1.2-1.7), where the unblended car shadow
## crawled 11-20 % more (Touge landscape and portrait, Fuji portrait) for a 3-4 % sharper
## edge. Practice races and the Park keep Camera3D's 4000 m far plane: a ~2 km second
## cascade (ratio ~20) then supplied 42 % of the top-down car shadow and nearly erased it,
## so those stay unblended. The flag is a scene-shader specialization (LIGHT_USE_PSSM_BLEND):
## the first switch between the cameras compiles that variant once.
const TOP_BLEND_MAX_RATIO := 2.0

static func split_blend(s: Dictionary, ortho: bool, coarse_ratio: float = 1.0) -> bool:
    if bool(s.get("blend", true)):
        return true
    return ortho and coarse_ratio <= TOP_BLEND_MAX_RATIO

static func configure_sun(light: DirectionalLight3D, s: Dictionary) -> void:
    light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(s.splits) == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    light.directional_shadow_blend_splits = bool(s.get("blend", true))
    light.directional_shadow_fade_start = float(s.fade)
    light.shadow_bias = float(s.bias)
    light.shadow_normal_bias = float(s.normal_bias)
    light.directional_shadow_max_distance = float(s.range)
    light.rotation_degrees.z = float(s.roll)

## Camera-dependent cascade fit (issue #48 follow-up). Godot fits each cascade to the
## sphere around a camera-frustum slice and snaps it to a grid of that sphere's size,
## so the radii must stay constant while race.gd zooms the lens with speed. Returns
## the radii key for the bound camera (computed at the widest lens) and applies the
## split distances for the current lens. Blended splits: cascade i spans from the
## start of cascade i-1 (renderer_scene_cull.cpp). Unblended splits (Task 01R): cascade i
## spans [d_i, d_i+1], so its radius and end follow from the previous split end.
static func fit_perspective(light: DirectionalLight3D, near: float, k_now: float, k_widest: float, s: Dictionary, cache: Dictionary) -> void:
    var range_m: float = float(s.get("range", NEAR_RANGE))
    var four: bool = int(s.get("splits", 2)) == 4
    var blend: bool = bool(s.get("blend", true))
    if not cache.has("r") or cache.get("blend", true) != blend:
        var e0 := near + NEAR_SPLIT * (NEAR_RANGE - near)
        var r: Array[float] = []
        if four:
            var e1 := maxf(range_m * FOUR_SPLIT_ENDS[1], e0 + 1.0)
            var e2 := maxf(range_m * FOUR_SPLIT_ENDS[2], e1 + 1.0)
            if blend:
                r = [slice_radius(near, e0, k_widest), slice_radius(near, e1, k_widest),
                    slice_radius(e0, e2, k_widest), slice_radius(e1, range_m, k_widest)]
            else:
                r = [slice_radius(near, e0, k_widest), slice_radius(e0, e1, k_widest),
                    slice_radius(e1, e2, k_widest), slice_radius(e2, range_m, k_widest)]
        else:
            r = [slice_radius(near, e0, k_widest), slice_radius(near if blend else e0, range_m, k_widest)]
        cache["r"] = r
        cache["blend"] = blend
    var radii: Array = cache.r
    if four:
        light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
        var d1 := slice_end(near, radii[0], k_now)
        var d2 := slice_end(near if blend else d1, radii[1], k_now)
        var d3 := slice_end(d1 if blend else d2, radii[2], k_now)
        var d4 := slice_end(d2 if blend else d3, radii[3], k_now)
        var span := maxf(d4 - near, 0.001)
        light.directional_shadow_max_distance = d4
        light.directional_shadow_split_1 = clampf((d1 - near) / span, 0.0, 1.0)
        light.directional_shadow_split_2 = clampf((d2 - near) / span, 0.0, 1.0)
        light.directional_shadow_split_3 = clampf((d3 - near) / span, 0.0, 1.0)
    else:
        light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
        var d1 := slice_end(near, radii[0], k_now)
        var far := slice_end(near if blend else d1, radii[1], k_now)
        light.directional_shadow_max_distance = far
        light.directional_shadow_split_1 = clampf((d1 - near) / maxf(far - near, 0.001), 0.0, 1.0)

## Squared half-diagonal of the view cross-section: per metre of depth squared for
## a perspective lens (vertical FOV, KEEP_HEIGHT), absolute for an orthogonal one.
static func lens_extent(ortho: bool, lens: float, aspect: float) -> float:
    var half := lens * 0.5 if ortho else tan(deg_to_rad(lens) * 0.5)
    return half * half * (1.0 + aspect * aspect)

## Godot's sphere radius of the perspective frustum slice [a, b] and its inverse for b.
static func slice_radius(a: float, b: float, k: float) -> float:
    return sqrt(0.25 * (b - a) * (b - a) + k * b * b)

static func slice_end(a: float, r: float, k: float) -> float:
    var q := 0.25 + k
    return (0.5 * a + sqrt(maxf(0.25 * a * a - 4.0 * q * (0.25 * a * a - r * r), 0.0))) / (2.0 * q)

## A copy of the texture with a full mip chain (cached per source texture), or the
## texture itself when it already has mipmaps or cannot be read back.
static func mipmapped(texture: Texture2D) -> Texture2D:
    if texture == null:
        return null
    var key: Variant = texture.resource_path if texture.resource_path != "" else texture.get_rid()
    if _mip_cache.has(key):
        return _mip_cache[key]
    var result: Texture2D = texture
    var image := texture.get_image()
    if image != null and not image.is_empty() and not image.has_mipmaps():
        image = image.duplicate() as Image
        if image.is_compressed():
            image.decompress()
        if image.generate_mipmaps() == OK:
            result = ImageTexture.create_from_image(image)
            result.resource_name = texture.resource_path.get_file() + " (mipmapped)"
    _mip_cache[key] = result
    return result

## Root cause 2: give track walls real face normals. Vertical faces point to the road
## (inner faces, end caps, the advertising band) or away from it (outer faces of
## terrain-track walls, OUTER_FACE_CLEARANCE m or more off the edge); near-horizontal
## faces point up. The winding follows, so Godot's double-sided side check shades the
## road side as the front. Positions, colours and UVs are untouched; the mesh is
## edited in place (same resource, still one surface). Returns the triangles changed.
static func repair_wall_normals(mesh_instance: MeshInstance3D, track: Node) -> int:
    var mesh := mesh_instance.mesh as ArrayMesh
    if mesh == null or mesh.get_surface_count() != 1 or mesh.has_meta("rq_normals"):
        return 0
    if not ("centerline" in track and "halfwidths" in track):
        return 0
    var line: Array = track.centerline
    var widths: PackedFloat32Array = track.halfwidths
    if line.size() < 2 or widths.size() != line.size():
        return 0
    if mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
        return 0
    var arrays := mesh.surface_get_arrays(0)
    if arrays[Mesh.ARRAY_INDEX] != null and (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
        return 0
    var grid := _point_grid(line, 8.0)
    var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var n := PackedVector3Array()
    n.resize(v.size())
    var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
    var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
    var changed := 0
    var closed: bool = track.get("closed_loop") if "closed_loop" in track else true
    for t in range(0, v.size() - 2, 3):
        var a := v[t]
        var b := v[t + 1]
        var c := v[t + 2]
        var front := (c - a).cross(b - a)  # Godot's front-face normal (clockwise winding)
        if front.length_squared() < 1e-12:
            n[t] = Vector3.UP
            n[t + 1] = Vector3.UP
            n[t + 2] = Vector3.UP
            continue
        front = front.normalized()
        var want: Vector3
        if absf(front.y) > 0.7:
            want = front if front.y > 0.0 else -front
        else:
            var centre := (a + b + c) / 3.0
            var p := Vector2(centre.x, centre.z)
            var near := _nearest_on_line(grid, line, widths, p, closed)
            var to_road: Vector2 = near.point - p
            var h := Vector2(front.x, front.z)
            want = front if h.dot(to_road) >= 0.0 else -front
            if near.clearance > OUTER_FACE_CLEARANCE:
                want = -want
        if want.dot(front) < 0.0:
            v[t + 1] = c
            v[t + 2] = b
            if colors.size() == v.size():
                var cc := colors[t + 1]
                colors[t + 1] = colors[t + 2]
                colors[t + 2] = cc
            if uvs.size() == v.size():
                var uu := uvs[t + 1]
                uvs[t + 1] = uvs[t + 2]
                uvs[t + 2] = uu
        if not want.is_equal_approx(Vector3.UP):
            changed += 1
        n[t] = want
        n[t + 1] = want
        n[t + 2] = want
    arrays[Mesh.ARRAY_VERTEX] = v
    arrays[Mesh.ARRAY_NORMAL] = n
    if colors.size() == v.size():
        arrays[Mesh.ARRAY_COLOR] = colors
    if uvs.size() == v.size():
        arrays[Mesh.ARRAY_TEX_UV] = uvs
    arrays[Mesh.ARRAY_TANGENT] = null
    var material := mesh.surface_get_material(0)
    var surface_name := mesh.surface_get_name(0)
    mesh.clear_surfaces()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    mesh.surface_set_material(0, material)
    mesh.surface_set_name(0, surface_name)
    mesh.set_meta("rq_normals", changed)
    return changed

static func _point_grid(line: Array, cell: float) -> Dictionary:
    var grid := {"cell": cell, "cells": {}}
    for i in line.size():
        var p: Vector2 = line[i]
        var key := Vector2i(floori(p.x / cell), floori(p.y / cell))
        # Packed arrays are values in GDScript: append to a copy, then store it back.
        var list: PackedInt32Array = grid.cells.get(key, PackedInt32Array())
        list.append(i)
        grid.cells[key] = list
    return grid

## Nearest point on the centreline polyline (searching the segments next to the
## nearest sample) and the distance past the road edge there.
static func _nearest_on_line(grid: Dictionary, line: Array, widths: PackedFloat32Array, p: Vector2, closed: bool) -> Dictionary:
    var cell: float = grid.cell
    var base := Vector2i(floori(p.x / cell), floori(p.y / cell))
    var best_i := -1
    var best_d := INF
    # Grow the square until it is certain to contain the nearest sample: a ring of
    # `reach` cells covers every point closer than reach x cell.
    var reach := 2
    while reach <= 32:
        best_i = -1
        best_d = INF
        for dx in range(-reach, reach + 1):
            for dy in range(-reach, reach + 1):
                var list: Variant = grid.cells.get(base + Vector2i(dx, dy))
                if list == null:
                    continue
                for i in list:
                    var d := p.distance_squared_to(line[i])
                    if d < best_d:
                        best_d = d
                        best_i = i
        if best_i >= 0 and sqrt(best_d) <= reach * cell:
            break
        reach = maxi(reach * 2, ceili(sqrt(best_d) / cell) + 1) if best_i >= 0 else reach * 2
    if best_i < 0:
        return {"point": p, "clearance": 0.0}
    var count := line.size()
    var point: Vector2 = line[best_i]
    var clearance := sqrt(best_d) - widths[best_i]
    for j in [best_i - 1, best_i]:
        if not closed and (j < 0 or j + 1 >= count):
            continue
        var i0 := posmod(j, count)
        var i1 := posmod(j + 1, count)
        var s0: Vector2 = line[i0]
        var ab: Vector2 = (line[i1] as Vector2) - s0
        var f := clampf((p - s0).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
        var q := s0 + ab * f
        var c := p.distance_to(q) - lerpf(widths[i0], widths[i1], f)
        if c < clearance:
            clearance = c
            point = q
    return {"point": point, "clearance": clearance}

## Everything a QA report needs to know about the 3D renderer as it actually runs.
static func describe(viewport: Viewport, sun: DirectionalLight3D, s: Dictionary) -> Dictionary:
    var d := {
        "platform": platform(), "os": OS.get_name(),
        "rendering_method": RenderingServer.get_current_rendering_method(),
        "rendering_driver": RenderingServer.get_current_rendering_driver_name(),
        "vendor": RenderingServer.get_video_adapter_vendor(),
        "adapter": RenderingServer.get_video_adapter_name(),
        "api": RenderingServer.get_video_adapter_api_version(),
        "profile": s.get("profile", "LEGACY"), "resolved": s.get("resolved", "LEGACY"),
        "atlas_px": int(ProjectSettings.get_setting_with_override(SHADOW + "size")) if not s.has("atlas") else int(s.atlas),
        "atlas_16_bits": bool(ProjectSettings.get_setting_with_override(SHADOW + "16_bits")),
        "filter": int(s.get("filter", ProjectSettings.get_setting_with_override(SHADOW + "soft_shadow_filter_quality"))),
        "anisotropic_level": int(ProjectSettings.get_setting_with_override("rendering/textures/default_filters/anisotropic_filtering_level")),
    }
    # The public GLES3 setter is void and there is no atlas getter. A local
    # qualification describes a prior observed draw, never this allocation.
    d["gpu_kind"] = HARDWARE.gpu_kind(d.adapter)
    d["physical_memory"] = s.physical_memory if s.has("physical_memory") else HARDWARE.physical_memory()
    d["gpu_limits"] = s.gpu_limits if s.has("gpu_limits") else SHADOW_CAPS.limits({}, SHADOW_CAPS.viewport_limit())
    for key in ["atlas_requested_px", "atlas_submitted_px", "atlas_limit_px", "atlas_live_viewport_max", "atlas_fallback_reason",
            "atlas_qualification", "atlas_qualification_status", "atlas_budget_bytes", "atlas_storage_budget_bytes",
            "trial_mode", "trial_status", "trial_scale_requested", "trial_scale_allowed", "msaa_override_reason", "powervr_msaa_lab"]:
        if s.has(key):
            d[key] = s[key]
    d["atlas_observed_px"] = null
    d["atlas_previously_verified_px"] = s.get("atlas_qualification", {}).get("width")
    if viewport != null:
        var px := native_size(viewport)
        d["window_px"] = [px.x, px.y]
        d["canvas_size"] = [viewport.get_visible_rect().size.x, viewport.get_visible_rect().size.y]
        d["render_scale"] = viewport.scaling_3d_scale
        d["render_3d_px"] = [int(px.x * viewport.scaling_3d_scale), int(px.y * viewport.scaling_3d_scale)]
        d["render_3d_px_basis"] = "viewport configuration"
        d["msaa_3d"] = int(viewport.msaa_3d)
    if sun != null:
        d["sun"] = {"name": str(sun.name), "shadow": sun.shadow_enabled, "mode": int(sun.directional_shadow_mode),
            "range": sun.directional_shadow_max_distance, "split_1": sun.directional_shadow_split_1,
            "split_2": sun.directional_shadow_split_2, "split_3": sun.directional_shadow_split_3,
            "fade_start": sun.directional_shadow_fade_start, "blend_splits": sun.directional_shadow_blend_splits, "bias": sun.shadow_bias,
            "normal_bias": sun.shadow_normal_bias, "roll": sun.rotation_degrees.z}
    d["image"] = IQ.describe(viewport)
    return d
