extends RefCounted
## VISUALS 2.0: the filmic look of a race and the scene that glossy materials reflect.
## Everything is set once per time of day (never per frame):
##  * tone mapping with a soft highlight shoulder instead of the linear clip. On its
##    own it runs inside the scene shader, so LOW and MEDIUM pay no extra pass;
##  * glow and a light colour grade on HIGH / ULTRA only (one post pass);
##  * the nitro_* global shader values read by nitro_scene.gdshaderinc.
## Winter keeps its approved palette, exposure and sun; it only gets the reflections.
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const SMOKE = preload("res://scripts/race/tyre_smoke.gd")
## Light on tyre smoke, divided by the exposure of the preset.
const AIR := {TIME.Preset.DAWN: Color(0.58, 0.49, 0.56), TIME.Preset.DAY: Color(0.80, 0.82, 0.86),
    TIME.Preset.GOLDEN_HOUR: Color(0.86, 0.60, 0.47), TIME.Preset.NIGHT: Color(0.29, 0.30, 0.40)}

const LOOK := {
    TIME.Preset.DAWN: {"exposure": 1.62, "sun": 1.70, "ambient": 0.92, "contrast": 1.05, "saturation": 1.12,
        "glow": 0.55, "sky": 0.74, "vivid": 1.35, "clouds": 1.05, "mirror": 1.0, "ridge": "#6c6b9c", "wood": "#3c3f55", "snow": "#ffd9cf", "land": Color(0.055, 0.052, 0.070)},
    TIME.Preset.DAY: {"exposure": 1.42, "sun": 1.60, "ambient": 0.88, "contrast": 1.05, "saturation": 1.05,
        "glow": 0.40, "sky": 0.92, "vivid": 1.40, "tint": Color(1.10, 0.93, 1.12), "clouds": 1.50, "mirror": 0.85, "ridge": "#5d86ad", "wood": "#3b5145", "snow": "#ffffff", "land": Color(0.050, 0.085, 0.030)},
    TIME.Preset.GOLDEN_HOUR: {"exposure": 1.55, "sun": 1.70, "ambient": 1.02, "contrast": 1.06, "saturation": 1.10,
        "glow": 0.65, "sky": 0.68, "vivid": 1.55, "clouds": 0.92, "mirror": 1.0, "ridge": "#8a5a7d", "wood": "#47323f", "snow": "#ffc9a8", "land": Color(0.070, 0.045, 0.028)},
    TIME.Preset.NIGHT: {"exposure": 2.15, "sun": 1.7, "ambient": 1.55, "contrast": 1.04, "saturation": 1.08,
        "glow": 0.85, "sky": 0.66, "vivid": 1.20, "clouds": 0.80, "mirror": 2.4, "ridge": "#16223f", "wood": "#0a1120", "snow": "#5a6c98", "land": Color(0.006, 0.008, 0.014)},
}

static func apply(env: Environment, sun: DirectionalLight3D, preset: int, look: Dictionary, detail: int,
        winter: bool, track: Node3D) -> void:
    var own: Dictionary = LOOK[preset]
    var sky_material := env.sky.sky_material as ShaderMaterial if env.sky != null else null
    if sky_material != null:
        var on := detail >= 0 and not winter
        var terrain: bool = track is NitroDriftTrack and is_instance_valid(track.terrain)
        sky_material.set_shader_parameter("tint", own.get("tint", Color.WHITE) if on else Color.WHITE)
        sky_material.set_shader_parameter("ridge_far_color", Color(own.ridge))
        sky_material.set_shader_parameter("ridge_near_color", Color(own.wood))
        sky_material.set_shader_parameter("snow_color", Color(own.snow))
        var clouds := track.get_node_or_null("Race atmosphere") as MeshInstance3D
        for material: ShaderMaterial in [sky_material, clouds.material_override if clouds != null else null]:
            if material != null:
                material.set_shader_parameter("ridges", 1.0 if on else 0.0)
                material.set_shader_parameter("vivid", own.vivid if on else 1.0)
                material.set_shader_parameter("energy", (own.sky if material == sky_material else own.clouds) if on else 1.0)
                # Regions bring their own mountains: keep only a low distant line there.
                material.set_shader_parameter("landmark", 0.0 if terrain else 1.0)
                material.set_shader_parameter("ridge_scale", 0.55 if terrain else 1.0)
    if detail >= 0 and not winter:
        sun.light_energy *= own.sun
        env.ambient_light_energy *= own.ambient
        if preset == TIME.Preset.GOLDEN_HOUR:
            # Cool sky fill against the warm sun: the shadows turn violet, not brown.
            env.ambient_light_color = Color("#a7acd8")
        env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
        env.tonemap_exposure = own.exposure
        env.tonemap_white = 3.0
        env.adjustment_contrast = own.contrast
        env.adjustment_saturation = own.saturation
        env.glow_intensity = own.glow
        env.glow_strength = 1.0
        env.glow_bloom = 0.0
        env.glow_hdr_threshold = 1.0
        env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
    SMOKE.set_air(AIR[preset] if detail >= 0 and not winter else Color.WHITE)
    set_detail(env, detail if not winter else mini(detail, 1))
    # What cars, glass, chrome, water and asphalt mirror.
    var warm := linear(sun.light_color) * sun.light_energy
    var fill := linear(env.ambient_light_color) * env.ambient_light_energy
    var mirror: float = own.mirror if not winter else 1.0
    _global(&"nitro_scene", 1.0)
    _global(&"nitro_night", {TIME.Preset.DAWN: 0.55, TIME.Preset.GOLDEN_HOUR: 0.30, TIME.Preset.NIGHT: 1.0}.get(preset, 0.0))
    _global(&"nitro_exposure", 0.80 if winter or detail < 0 else (0.78 if preset == TIME.Preset.DAY else 0.90))
    _global(&"nitro_detail", float(maxi(detail, 0)))
    _global(&"nitro_sky_top", linear(look.sky) * mirror)
    _global(&"nitro_sky_mid", linear(look.middle) * mirror)
    _global(&"nitro_sky_low", linear(look.horizon) * mirror)
    var land: Color = own.land
    _global(&"nitro_land", Vector3(land.r, land.g, land.b) if not winter else fill * 0.55)
    # Sunlit asphalt or snow seen in the lower half of a panel.
    var to_light := sun.global_basis.z if sun.is_inside_tree() else sun.basis.z
    _global(&"nitro_floor", (warm * maxf(to_light.y, 0.0) / PI + fill) * (0.055 if not winter else 0.55))
    _global(&"nitro_sun", warm)
    _global(&"nitro_sun_dir", to_light.normalized())

## Cheap to call again when AUTO steps the profile down.
static func set_detail(env: Environment, detail: int) -> void:
    env.glow_enabled = detail >= 2
    env.adjustment_enabled = detail >= 2
    _global(&"nitro_detail", float(maxi(detail, 0)))

## Back to the studio of the garage and menus.
static func release() -> void:
    SMOKE.set_air(Color.WHITE)
    _global(&"nitro_scene", 0.0)
    _global(&"nitro_night", 0.0)
    _global(&"nitro_exposure", 1.0)
    _global(&"nitro_detail", 2.0)

static func linear(colour: Color) -> Vector3:
    var c := colour.srgb_to_linear()
    return Vector3(c.r, c.g, c.b)

static func _global(key: StringName, value: Variant) -> void:
    RenderingServer.global_shader_parameter_set(key, value)
