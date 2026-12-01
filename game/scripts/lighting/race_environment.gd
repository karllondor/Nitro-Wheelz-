extends RefCounted
## Per-race resources. DAY keeps the original environment but uses its own
## afternoon sun; all four presets use lit pavement and paint.
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const ROAD_NAMES := ["Nitro Wheelz Park paving", "Site asphalt", "Single continuous driving surface"]
const ROAD_SHADER = preload("res://assets/shaders/road_lighting.gdshader")
const PAINT_SHADER = preload("res://assets/shaders/pavement_paint.gdshader")
const VERGE_SHADER = preload("res://assets/shaders/park_verge.gdshader")
const DEV = preload("res://scripts/dev_settings.gd")
const RQ = preload("res://scripts/lighting/render_quality.gd")
## Issue #48 (DEVELOPER > SUN SHADOW QUALITY): STANDARD keeps the platform
## defaults (Android: HARD filter, 2048 px atlas: stepped edges). Owner phone A/B
## of v0.1.58: SOFT + 4096 runs smoothly and was the default v0.1.59-v0.1.62.
## v0.1.63 Task 01: indices 0-4 stay exactly the v0.1.62 renderer (for phone A/B);
## 5-9 are render_quality.gd profiles with the shadow root-cause fixes (sun roll,
## wall normals, mipmaps), profile ranges and MSAA / 3D render budgets. AUTO is the
## default: Android and desktop-browser Web -> MEDIUM (SOFT + 4096 as chosen by the
## owner, 100 m), Linux/Windows -> HIGH, phone browsers -> LOW.
const SHADOW_QUALITY_NAMES := ["STANDARD", "SOFT", "SOFT + 4096", "SOFT + 4096 HIGH PRECISION", "HARD + 4096",
    "AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA",
    "LAB 4096", "LAB 8192", "LAB 16384", "LAB SS 150%", "LAB SS 200%"]
const PROFILE_BASE := 5
const SHADOW_QUALITY_DEFAULT := PROFILE_BASE + RQ.Profile.AUTO
const TRIAL_BASE := PROFILE_BASE + RQ.Profile.ULTRA + 1
## v0.1.62 cascade fit (legacy options): 2 splits, 70 m.
const LEGACY_FIT := {"splits": 2, "range": 70.0}
# Artistic afternoon, not a geographical/seasonal solar simulation.
const DAY_SUN_ROTATION := Vector3(-45.0, -50.0, 0.0)
const DAY_SUN_COLOR := Color(1.0, 0.96, 0.90)
const DAY_SUN_ENERGY := 1.15
const SHADOW_SETTING := "rendering/lights_and_shadows/directional_shadow/"
const LOOKS := {
    TIME.Preset.DAWN: {
        "angle": Vector2(-10, 38), "sun": Color("#ffbc94"), "energy": 0.64,
        "ambient": Color("#8595d7"), "ambient_energy": 0.54,
        "sky": Color("#364475"), "horizon": Color("#b47987"), "haze": Color("#7579a1"),
        "art": Color(0.55, 0.55, 0.73), "reflection": 0.58
    },
    TIME.Preset.GOLDEN_HOUR: {
        "angle": Vector2(-17, -64), "sun": Color("#ffb870"), "energy": 1.03,
        "ambient": Color("#d5bcab"), "ambient_energy": 0.57,
        "sky": Color("#675f8a"), "horizon": Color("#e2a06e"), "haze": Color("#ac816f"),
        "art": Color(0.86, 0.72, 0.61), "reflection": 0.78
    },
    TIME.Preset.NIGHT: {
        "angle": Vector2(-48, -21), "sun": Color("#8fa7fb"), "energy": 0.13,
        "ambient": Color("#889de0"), "ambient_energy": 0.28,
        "sky": Color("#0b132d"), "horizon": Color("#192748"), "haze": Color("#202b49"),
        "art": Color(0.30, 0.36, 0.54), "reflection": 0.31
    }
}

var _world: WorldEnvironment
var _sun: DirectionalLight3D
var _day: Environment
var _alternate: Environment
var _sky: ProceduralSkyMaterial
var _preset_sun: DirectionalLight3D
var _day_light: DirectionalLight3D
var _surface_states: Array[Dictionary] = []
var _tinted_shaders: Array[ShaderMaterial] = []
var _labels: Array[Dictionary] = []
var _shadow_meshes: Array[MeshInstance3D] = []
var _preset := -1
var _road_lit := false
## Issue #48: cascade sphere radii fixed for the bound camera ({} = not yet).
var _fit := {}
var shadow_fit_enabled := true
var _trees: Array[GeometryInstance3D] = []
var _tree_blobs: Array[Node3D] = []
## Effective render_quality settings ({} = legacy option 0-4).
var _cfg := {}
var _track: Node3D
var _viewport: Viewport
var walls_repaired := 0
var textures_mipmapped := 0
var flat_casters_off := 0
var _reported := false
## AUTO frame-time fallback state (see _govern).
var _gov := {}
static var _quality_changed := false
static var _shadow_owner := 0
var _trial_mode := 0
var _surface_polish := true

func bind(track: Node3D) -> void:
    _surface_polish = surface_polish_enabled()
    RenderingServer.global_shader_parameter_set(&"nitro_surface_polish", _surface_polish)
    # Terrain tracks can bind twice as their world finishes building.
    if is_instance_valid(_day_light):
        _day_light.free()
    if is_instance_valid(_preset_sun):
        _preset_sun.visible = true
    _day_light = null
    _preset_sun = null
    _sun = null
    _world = null
    _surface_states.clear()
    _tinted_shaders.clear()
    _labels.clear()
    _shadow_meshes.clear()
    _trees.clear()
    _tree_blobs.clear()
    _preset = -1
    _road_lit = false
    _fit = {}
    _track = track
    _viewport = track.get_viewport() if track.is_inside_tree() else null
    # Bind may run twice during terrain construction. Consume the saved
    # selection only once, and keep the experiment for this race session.
    if _trial_mode == 0 and shadow_quality() >= TRIAL_BASE:
        var pending := shadow_quality() - TRIAL_BASE + 1
        DEV.set_value("developer", "shadow_quality", SHADOW_QUALITY_DEFAULT)
        var saved := ConfigFile.new()
        # Never attempt a large allocation unless a fresh read proves the
        # next launch will start in AUTO, including after a driver/OS kill.
        if saved.load(DEV.PATH) == OK and int(saved.get_value("developer", "shadow_quality", -1)) == SHADOW_QUALITY_DEFAULT:
            _trial_mode = pending
        else:
            print("NITRO_RENDER trial denied: cannot persist safe next-launch profile")
    _cfg = RQ.trial_settings(_trial_mode, _viewport) if _trial_mode > 0 else quality_settings(_viewport)
    walls_repaired = 0
    textures_mipmapped = 0
    flat_casters_off = 0
    _reported = false
    _gov = {"auto": _cfg.get("profile", "") == "AUTO", "last": 0, "skip_until": 0, "window_us": 0,
        "samples": PackedFloat32Array(), "steps": [], "done": false, "median_ms": 0.0}
    var worlds := track.find_children("*", "WorldEnvironment", true, false)
    var suns := track.find_children("*", "DirectionalLight3D", true, false)
    if worlds.is_empty() or suns.is_empty():
        return
    _world = worlds.back() as WorldEnvironment
    _preset_sun = suns.back() as DirectionalLight3D
    _sun = _preset_sun
    _day = _world.environment
    # A fresh independent light for DAY. Do not stack two active sun lights.
    _day_light = DirectionalLight3D.new()
    _day_light.name = "Afternoon DAY Sun"
    _day_light.rotation_degrees = DAY_SUN_ROTATION
    _day_light.light_color = DAY_SUN_COLOR
    _day_light.light_energy = DAY_SUN_ENERGY
    _day_light.visible = false
    _day_light.shadow_enabled = false
    _preset_sun.get_parent().add_child(_day_light)
    _alternate = _day.duplicate() as Environment
    _alternate.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    _alternate.ambient_light_sky_contribution = 0.0
    _alternate.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
    _alternate.sky = Sky.new()
    _alternate.sky.process_mode = Sky.PROCESS_MODE_QUALITY
    _sky = ProceduralSkyMaterial.new()
    _sky.sun_angle_max = 9.0
    _sky.sun_curve = 0.17
    _alternate.sky.sky_material = _sky
    _alternate.background_mode = Environment.BG_SKY
    _alternate.background_energy_multiplier = 1.0
    _alternate.fog_enabled = true
    _alternate.fog_mode = Environment.FOG_MODE_DEPTH
    _alternate.fog_depth_begin = 115.0
    _alternate.fog_depth_end = 1800.0
    _alternate.fog_density = 0.38
    # Issue #48: the chase camera sits ~15 m from the car, past the old 11 m
    # first-cascade split (0.1 x 110 m), so the car and its shadow were drawn from
    # the coarse 110 m cascade. A 28 m first cascade (0.4 x 70 m) at the widest
    # chase lens holds car and nearby barriers; blending hides the handover.
    # fit_shadows() keeps these cascade sizes while the lens zooms.
    for light in [_preset_sun, _day_light]:
        light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
        light.directional_shadow_max_distance = 70.0
        light.directional_shadow_split_1 = 0.4
        light.directional_shadow_blend_splits = true
        if not _cfg.is_empty():
            RQ.configure_sun(light, _cfg)
    for mesh in track.find_children("*", "MeshInstance3D", true, false):
        _remember_mesh(mesh as MeshInstance3D)
    for node in track.find_children("*", "Label3D", true, false):
        _labels.append({"node": node, "color": (node as Label3D).modulate})
    apply_shadow_quality(_viewport, _cfg)
    _shadow_owner = get_instance_id()
    if _viewport != null and not track.tree_exiting.is_connected(_restore_viewport):
        track.tree_exiting.connect(_restore_viewport, CONNECT_ONE_SHOT)
    if _viewport != null and (int(_cfg.get("atlas_requested_px", 0)) > RQ.SHADOW_CAPS.BASELINE or _trial_mode > 0) and not _gov.auto:
        if not _viewport.size_changed.is_connected(_resize_shadow_atlas):
            _viewport.size_changed.connect(_resize_shadow_atlas)
    if tree_shadows():
        for node in track.find_children("*", "MultiMeshInstance3D", true, false):
            var label := str(node.name)
            if label.begins_with("Trees ") or label.begins_with("Forest Lab "):
                _trees.append(node)
            elif label == "Tree shadows":
                _tree_blobs.append(node)

## Separate A/B setting: do not change shadow tier or AA to compare art cost.
static func surface_polish_enabled() -> bool:
    return bool(DEV.get_value("developer", "surface_polish", true))

static func shadow_quality() -> int:
    return clampi(int(DEV.get_value("developer", "shadow_quality", SHADOW_QUALITY_DEFAULT)), 0, SHADOW_QUALITY_NAMES.size() - 1)

## render_quality.gd profile of the stored option, -1 for the legacy options 0-4.
static func quality_profile() -> int:
    var q := shadow_quality()
    if q >= TRIAL_BASE:
        return RQ.Profile.AUTO # trials only start in bind after persisted recovery
    return q - PROFILE_BASE if q >= PROFILE_BASE else -1

## Effective profile settings on this platform ({} for the legacy options).
static func quality_settings(viewport: Viewport = null) -> Dictionary:
    var profile := quality_profile()
    return {} if profile < 0 else RQ.settings(profile, "", -1, viewport)

## Renderer state as it runs (profile, atlas, filter, MSAA, 3D render size, sun).
func describe() -> Dictionary:
    var d := RQ.describe(_viewport, _sun, _cfg)
    if _cfg.is_empty():
        var legacy := _legacy_shadow_settings(shadow_quality())
        d["filter"] = legacy.filter
        d["atlas_px"] = legacy.size_px
        d["atlas_16_bits"] = legacy.use_16_bits
        d["atlas_requested_px"] = legacy.size_px
        d["atlas_submitted_px"] = legacy.size_px if _quality_changed else null
    d["option"] = SHADOW_QUALITY_NAMES[TRIAL_BASE + _trial_mode - 1] if _trial_mode > 0 else SHADOW_QUALITY_NAMES[shadow_quality()]
    d["walls_repaired_triangles"] = walls_repaired
    d["textures_mipmapped"] = textures_mipmapped
    d["flat_casters_off"] = flat_casters_off
    d["tree_sun_shadows"] = tree_shadows()
    d["surface_polish"] = _surface_polish
    if not _gov.is_empty() and _gov.auto:
        d["auto_fallback"] = {"steps": _gov.steps, "last_median_ms": _gov.median_ms, "settled": _gov.done}
    return d

## AUTO only: after AUTO_WARMUP_S, the median frame time of each AUTO_WINDOW_S window
## decides whether to step one profile down (render_quality.auto_step: e.g. desktop
## HIGH -> MEDIUM below 50 fps). At most two steps, never back up, so the look
## changes at most twice and cannot oscillate. Fixed profiles are never changed.
## Runs from fit_shadows(), which race.gd calls once per rendered frame.
func _govern() -> void:
    if _gov.is_empty() or not _gov.auto or _gov.done or _cfg.is_empty():
        return
    var now := Time.get_ticks_usec()
    var last: int = _gov.last
    _gov.last = now
    if last == 0:
        _gov.skip_until = now + int(RQ.AUTO_WARMUP_S * 1000000.0)
        return
    if now < int(_gov.skip_until):
        return
    var samples: PackedFloat32Array = _gov.samples
    samples.append(float(now - last) / 1000.0)
    _gov.samples = samples
    _gov.window_us = int(_gov.window_us) + (now - last)
    if int(_gov.window_us) < int(RQ.AUTO_WINDOW_S * 1000000.0):
        return
    samples.sort()
    var median := samples[samples.size() / 2]
    _gov.median_ms = median
    _gov.samples = PackedFloat32Array()
    _gov.window_us = 0
    var step := RQ.auto_step(int(_cfg.resolved_id), str(_cfg.platform), median)
    if step < 0 or (_gov.steps as Array).size() >= 2:
        _gov.done = true
        return
    _cfg = RQ.settings(RQ.Profile.AUTO, str(_cfg.platform), step, _viewport)
    for light in [_preset_sun, _day_light]:
        if is_instance_valid(light):
            RQ.configure_sun(light, _cfg)
    apply_shadow_quality(_viewport, _cfg)
    _fit = {}
    (_gov.steps as Array).append({"to": _cfg.resolved, "median_ms": median})
    # New shader variants compile after the switch: skip that stutter.
    _gov.skip_until = now + 1500000
    print("NITRO_RENDER AUTO fallback to %s (median frame %.1f ms)" % [_cfg.resolved, median])

func _resize_shadow_atlas() -> void:
    if _shadow_owner != get_instance_id() or _cfg.is_empty() or _gov.auto:
        return
    var previous := int(_cfg.atlas)
    RQ.resolve_atlas(_cfg, _viewport, RQ.SHADOW_CAPS.load_report())
    if _trial_mode > 0:
        # Re-evaluate both image and atlas after a native window resize.
        RQ.apply_global(_cfg, _viewport)
    elif previous != int(_cfg.atlas):
        RQ.submit_atlas(_cfg)
    if previous != int(_cfg.atlas) or _trial_mode > 0:
        _fit = {}
        print("NITRO_RENDER " + JSON.stringify(describe()))

func _restore_viewport() -> void:
    if is_instance_valid(_viewport) and _viewport.size_changed.is_connected(_resize_shadow_atlas):
        _viewport.size_changed.disconnect(_resize_shadow_atlas)
    if _shadow_owner == get_instance_id():
        _shadow_owner = 0
        if int(_cfg.get("atlas_submitted_px", 0)) > RQ.SHADOW_CAPS.BASELINE:
            # The atlas is global. Release this race's large depth texture before
            # the garage draws, unless a newer race already owns the setting.
            var defaults := _legacy_shadow_settings(0)
            RenderingServer.directional_shadow_atlas_set_size(defaults.size_px, defaults.use_16_bits)
            RenderingServer.directional_soft_shadow_filter_set_quality(defaults.filter)
        RQ.restore_viewport(_viewport)
        RQ.clear_mip_cache()

## Compact owner QA readout, no GPU queries or disk reads per frame.
func render_diag_text() -> String:
    if _cfg.is_empty() or not is_instance_valid(_viewport):
        return "RENDER LEGACY"
    var pixels := RQ.native_size(_viewport)
    var scale := _viewport.scaling_3d_scale
    var label: String = SHADOW_QUALITY_NAMES[TRIAL_BASE + _trial_mode - 1] if _trial_mode > 0 else str(_cfg.resolved)
    var line := "RENDER %s  atlas %s/%s submitted" % [label, _cfg.get("atlas_submitted_px", "?"), _cfg.get("atlas_requested_px", "?")]
    line += "\n3D %dx%d  scale %.2f  AA %dx req." % [int(pixels.x*scale), int(pixels.y*scale), scale, RQ.IQ.msaa_samples(int(_viewport.msaa_3d))]
    if not str(_cfg.get("atlas_fallback_reason", "")).is_empty():
        line += "\nFALLBACK: " + str(_cfg.get("atlas_fallback_reason","")).substr(0,72)
    return line

static func tree_shadows() -> bool:
    return bool(DEV.get_value("developer", "tree_shadows", false))

## SOFT: Godot's SOFT LOW filter instead of the mobile HARD one; SOFT + 4096 also
## doubles the sun shadow atlas. Global renderer state, set when a race binds.
## Profiles (5-9) set atlas, filter, MSAA and the 3D render scale via render_quality.
static func apply_shadow_quality(viewport: Viewport = null, cfg: Dictionary = {}) -> void:
    var quality := shadow_quality()
    if quality >= PROFILE_BASE:
        RQ.apply_global(cfg if not cfg.is_empty() else quality_settings(viewport), viewport)
        _quality_changed = true
        return
    RQ.restore_viewport(viewport)
    if quality == 0 and not _quality_changed:
        return
    var legacy := _legacy_shadow_settings(quality)
    RenderingServer.directional_soft_shadow_filter_set_quality(legacy.filter)
    RenderingServer.directional_shadow_atlas_set_size(legacy.size_px, legacy.use_16_bits)
    _quality_changed = true

static func _legacy_shadow_settings(quality: int) -> Dictionary:
    var filter: int = ProjectSettings.get_setting_with_override(SHADOW_SETTING + "soft_shadow_filter_quality")
    var size: int = ProjectSettings.get_setting_with_override(SHADOW_SETTING + "size")
    if quality == 4:
        filter = RenderingServer.SHADOW_QUALITY_HARD
    elif quality >= 1:
        filter = maxi(filter, RenderingServer.SHADOW_QUALITY_SOFT_LOW)
    if quality >= 2:
        size = maxi(size, 4096)
    # Controlled A/B: same filter/size, higher depth precision only. The
    # default stays index 2; no extra GPU cost unless deliberately selected.
    var use_16_bits: bool = bool(ProjectSettings.get_setting_with_override(SHADOW_SETTING + "16_bits"))
    if quality == 3:
        use_16_bits = false
    return {"filter": filter, "size_px": size, "use_16_bits": use_16_bits}

## Issue #48 (shadows breathe as the car speeds up / slows down): Godot fits each
## sun cascade to the bounding sphere of a slice of the CAMERA frustum and snaps
## it to a texel grid of that sphere's size (renderer_scene_cull.cpp,
## _light_instance_setup_directional_shadow). The sphere follows chase.fov and
## overhead.size, which race.gd animates with speed, so every speed change
## rescaled the whole shadow map: texel rows anchored at the world origin swept
## across every car and barrier shadow edge, frame after frame. Here the split
## distances move instead, keeping each cascade's sphere radius (texel size,
## snap grid and depth bias) constant while the lens zooms. Chase: the radii of
## the bound 0.4 x 70 m cascades at the widest lens. Top-down (Godot ignores the
## max distance for orthogonal cameras and splits the near..far range): one
## cascade from the lens to twice the depth of the car at the widest zoom.
## v0.1.63: the chase range and cascade count come from the quality profile (legacy
## options: 2 cascades, 70 m as before); the near cascade keeps its v0.1.57 size. The
## top-down view always uses 2 cascades: an orthogonal slice spans the whole screen at
## any depth, so more cascades only add shadow passes.
func fit_shadows(camera: Camera3D, aspect: float, widest: float, focus_depth: float) -> void:
    _govern()
    if _sun == null or camera == null or not shadow_fit_enabled or aspect <= 0.0:
        return
    var ortho := camera.projection == Camera3D.PROJECTION_ORTHOGONAL
    var key := [camera.get_instance_id(), aspect, widest, focus_depth, camera.near]
    if _fit.get("key") != key:
        if ortho:
            _fit = {"key": key, "r0": sqrt(focus_depth * focus_depth + _lens_extent(true, widest, aspect))}
        else:
            _fit = {"key": key}
    var near := camera.near
    if ortho:
        _sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
        var r0: float = _fit.r0
        var extent := _lens_extent(true, camera.size, aspect)
        var depth := 2.0 * sqrt(maxf(r0 * r0 - extent, 1.0))
        _sun.directional_shadow_split_1 = clampf(depth / maxf(camera.far - near, 0.001), 0.0, 1.0)
        # Task 01R: radius of the blended second cascade (the whole near..far slice) at the
        # widest zoom, like r0, so the decision is constant for the race and cannot flap.
        var half := 0.5 * (camera.far - near)
        _set_blend(RQ.split_blend(_cfg, true, sqrt(half * half + _lens_extent(true, widest, aspect)) / maxf(r0, 0.001)))
    else:
        _set_blend(RQ.split_blend(_cfg, false))
        RQ.fit_perspective(_sun, near, _lens_extent(false, camera.fov, aspect), _lens_extent(false, widest, aspect),
            LEGACY_FIT if _cfg.is_empty() else _cfg, _fit)

## Task 01R: profiles only (legacy options keep their blended splits); set on change only.
func _set_blend(blend: bool) -> void:
    if not _cfg.is_empty() and _sun.directional_shadow_blend_splits != blend:
        _sun.directional_shadow_blend_splits = blend

## Chase shadow range at the widest lens for the active option (m).
func chase_range() -> float:
    return float((LEGACY_FIT if _cfg.is_empty() else _cfg).range)

## Squared half-diagonal of the view cross-section; sphere radius of a perspective
## frustum slice [a, b] and its inverse (shared with render_quality.gd).
static func _lens_extent(ortho: bool, lens: float, aspect: float) -> float:
    return RQ.lens_extent(ortho, lens, aspect)

static func _slice_radius(a: float, b: float, k: float) -> float:
    return RQ.slice_radius(a, b, k)

static func _slice_end(a: float, r: float, k: float) -> float:
    return RQ.slice_end(a, r, k)

func _remember_mesh(mesh: MeshInstance3D) -> void:
    if mesh.mesh == null:
        return
    if not _cfg.is_empty() and RQ.WALL_MESHES.has(str(mesh.name)):
        walls_repaired += RQ.repair_wall_normals(mesh, _track)
    if not _cfg.is_empty() and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and RQ.is_flat_layer(mesh):
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        flat_casters_off += 1
    if str(mesh.name).begins_with("Vegetation quadrant") or mesh.name in ["Workshop walls and canopy posts", "Parked cars"]:
        _shadow_meshes.append(mesh)
    if mesh.material_override != null:
        _remember_material(mesh, -1, mesh.material_override)
        return
    for index in mesh.mesh.get_surface_count():
        _remember_material(mesh, index, mesh.get_active_material(index))

func _remember_material(mesh: MeshInstance3D, index: int, original: Material) -> void:
    if original is ShaderMaterial and original.shader in [PAINT_SHADER, VERGE_SHADER]:
        var tinted := original.duplicate() as ShaderMaterial
        _set_material(mesh, index, tinted)
        _tinted_shaders.append(tinted)
    elif original is StandardMaterial3D and original.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
        # Issue #48: event Road paint (drift zones, centre dashes; vertex colours,
        # shared slope normals like the asphalt) lies 31 mm over the asphalt and
        # now shares its lighting: sun, cast shadows, ambient and the headlight
        # response, switched together with it. With no pavement texture the
        # shader's sampler is white, so the zone colours come from the vertices.
        var paint := mesh.has_meta("fixed_paint_palette")
        var road := paint or ROAD_NAMES.has(str(mesh.name))
        var responsive: Material
        if road:
            var physical := ShaderMaterial.new()
            physical.shader = ROAD_SHADER
            if not paint:
                physical.set_shader_parameter("pavement", _texture(original.albedo_texture))
            responsive = physical
        else:
            var lit := original.duplicate() as StandardMaterial3D
            lit.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
            lit.roughness = 0.92
            lit.metallic_specular = 0.12
            if lit.albedo_texture != null:
                lit.albedo_texture = _texture(lit.albedo_texture)
            responsive = lit
        var entry := {"mesh": mesh, "index": index,
            "override": mesh.get_surface_override_material(index) if index >= 0 else original,
            "responsive": responsive, "road": road}
        if _surface_polish and responsive is StandardMaterial3D and mesh.name in ["Blue white kerbs", "Walls from Track DNA edges"]:
            entry["base_color"] = responsive.albedo_color
            entry["day_tint"] = Color(0.82, 0.82, 0.82) if mesh.name == "Blue white kerbs" else Color(0.92, 0.94, 0.96)
        _surface_states.append(entry)

## Root cause 3 (profiles only): the surface textures are imported without mipmaps.
func _texture(texture: Texture2D) -> Texture2D:
    if _cfg.is_empty() or texture == null:
        return texture
    var result := RQ.mipmapped(texture)
    if result != texture:
        textures_mipmapped += 1
    return result

func _roll() -> float:
    return 0.0 if _cfg.is_empty() else float(_cfg.roll)

func apply(preset: int, headlights: bool) -> void:
    if _world == null or not TIME.valid(preset) or (preset == _preset and headlights == _road_lit):
        return
    var day := preset == TIME.Preset.DAY
    var change_preset := preset != _preset
    _preset = preset
    _road_lit = headlights
    var art := Color.WHITE
    if change_preset:
        _preset_sun.visible = not day
        _day_light.visible = day
        _day_light.shadow_enabled = day
        _sun = _day_light if day else _preset_sun
        _fit = {}
        if day:
            _world.environment = _day
            _preset_sun.shadow_enabled = false
            _day_light.rotation_degrees = DAY_SUN_ROTATION + Vector3(0.0, 0.0, _roll())
            _day_light.light_color = DAY_SUN_COLOR
            _day_light.light_energy = DAY_SUN_ENERGY
        else:
            var look: Dictionary = LOOKS[preset]
            if _surface_polish and preset == TIME.Preset.GOLDEN_HOUR:
                look = look.duplicate()
                look["sun"] = Color("#ffc58b")
                look["ambient"] = Color("#c8c0bc")
            art = look.art
            _sky.sky_top_color = look.sky
            _sky.sky_horizon_color = look.horizon
            _sky.ground_horizon_color = look.horizon.darkened(0.28)
            _sky.ground_bottom_color = look.sky.darkened(0.28)
            _alternate.ambient_light_color = look.ambient
            _alternate.ambient_light_energy = look.ambient_energy
            _alternate.fog_light_color = look.haze
            _world.environment = _alternate
            _sun.rotation_degrees = Vector3(look.angle.x, look.angle.y, _roll())
            _sun.light_color = look.sun
            _sun.light_energy = look.energy
            _sun.shadow_enabled = preset != TIME.Preset.NIGHT
        for shader in _tinted_shaders:
            shader.set_shader_parameter("time_of_day_tint", art)
        for entry in _labels:
            entry.node.modulate = entry.color * art
        for mesh in _shadow_meshes:
            mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _sun.shadow_enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        # DEVELOPER > TREE SUN SHADOWS: real tree shadows replace the blob quads.
        var sun_trees := _sun.shadow_enabled
        for tree in _trees:
            tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sun_trees else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        for blob in _tree_blobs:
            blob.visible = not sun_trees
    for entry in _surface_states:
        if change_preset and entry.has("day_tint"):
            entry.responsive.albedo_color = entry.base_color * entry.day_tint if day else entry.base_color
        # DAY needs the same shadow-receiving materials as the other presets.
        _set_material(entry.mesh, entry.index, entry.responsive)
    if not _reported:
        # One line per race for QA logs (logcat / browser console / terminal):
        # the renderer as it actually runs on this device.
        _reported = true
        print("NITRO_RENDER " + JSON.stringify(describe()))

static func reflection(preset: int) -> float:
    return 1.0 if preset == TIME.Preset.DAY else float(LOOKS[preset].reflection)

static func _set_material(mesh: MeshInstance3D, index: int, material: Material) -> void:
    if index < 0:
        mesh.material_override = material
    else:
        mesh.set_surface_override_material(index, material)
