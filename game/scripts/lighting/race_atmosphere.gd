extends MeshInstance3D
## Race-local weather. The sky material is updated on preset changes only.
## Both the visible cloud and the projection read this node's single clock.
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const SKY_SHADER = preload("res://assets/shaders/race_atmosphere.gdshader")
const CLOUD_SHADER = preload("res://assets/shaders/race_clouds.gdshader")
const SKY_ONLY_SHADER = preload("res://assets/shaders/race_cloud_sky_only.gdshader")
const NOISE = preload("res://assets/shaders/race_cloud_banks.png")
const LOOKS := {
    TIME.Preset.DAWN: {
        "angle": Vector2(-25, 38), "sun": Color("#efc5a9"), "energy": 0.64,
        "ambient": Color("#9eaccf"), "ambient_energy": 0.55, "reflection": 0.58, "art": Color(0.55, 0.55, 0.73),
        "sky": Color("#7878b5"), "middle": Color("#e2b6ba"), "horizon": Color("#ffd1a6"), "haze": Color("#d7babc"),
        "disc": Color("#fff3d2"), "cloud_base": Color("#ad9bb1"), "cloud_top": Color("#f9e1d1"),
        "coverage": 0.48, "opacity": 0.84, "shadow_strength": 0.066},
    TIME.Preset.DAY: {
        "angle": Vector2(-45, -50), "sun": Color(1.0, 0.96, 0.90), "energy": 1.15,
        "ambient": Color("#b6cbea"), "ambient_energy": 0.66, "reflection": 1.0, "art": Color.WHITE,
        "sky": Color("#326db4"), "middle": Color("#6fa7df"), "horizon": Color("#c0deec"), "haze": Color("#bdd5df"),
        "disc": Color("#fff8df"), "cloud_base": Color("#a7b8cc"), "cloud_top": Color("#fffef8"),
        "coverage": 0.46, "opacity": 0.96, "shadow_strength": 0.105},
    TIME.Preset.GOLDEN_HOUR: {
        "angle": Vector2(-30, -64), "sun": Color("#ffb870"), "energy": 1.03,
        "ambient": Color("#d5bcab"), "ambient_energy": 0.57, "reflection": 0.78, "art": Color(0.86, 0.72, 0.61),
        "sky": Color("#887fab"), "middle": Color("#ef8e87"), "horizon": Color("#ffb773"), "haze": Color("#e3a48d"),
        "disc": Color("#fff1bc"), "cloud_base": Color("#b37889"), "cloud_top": Color("#ffdcc2"),
        "coverage": 0.46, "opacity": 0.86, "shadow_strength": 0.082},
    TIME.Preset.NIGHT: {
        "angle": Vector2(-48, -21), "sun": Color("#a3bafb"), "energy": 0.16,
        "ambient": Color("#98aad9"), "ambient_energy": 0.33, "reflection": 0.31, "art": Color(0.30, 0.36, 0.54),
        "sky": Color("#0b1532"), "middle": Color("#18284b"), "horizon": Color("#334364"), "haze": Color("#303d5b"),
        "disc": Color("#e1eaff"), "cloud_base": Color("#1c2944"), "cloud_top": Color("#46516c"),
        "coverage": 0.54, "opacity": 0.54, "shadow_strength": 0.0}
}

var cloud_seed := 0
var phase_seconds := 0.0
var clouds_enabled := true
var _night := false
var _clouds := ShaderMaterial.new()
var _previous_tick := 0
var _replay_controlled := false

func setup(track: Node3D, cloud_layer_enabled: bool) -> void:
    name = "Race atmosphere"
    var identity := "park"
    if track is NitroDriftTrack:
        identity = track.track_id
        if is_instance_valid(track.terrain):
            identity += "/" + str(track.terrain.desc.get("seed", 0))
    _clouds.shader = CLOUD_SHADER
    _clouds.set_shader_parameter("noise_map", NOISE)
    set_seed(identity.hash())
    _clouds.render_priority = Material.RENDER_PRIORITY_MIN
    var screen := QuadMesh.new()
    screen.size = Vector2(2, 2)
    mesh = screen
    material_override = _clouds
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    RenderingServer.instance_set_ignore_culling(get_instance(), true)
    track.add_child(self)
    set_clouds_enabled(cloud_layer_enabled)

func set_clouds_enabled(enabled: bool) -> void:
    clouds_enabled = enabled
    set_process(enabled and not _replay_controlled)
    _previous_tick = 0
    _configure_visibility()

func set_seed(value: int) -> void:
    cloud_seed = value
    var rng := RandomNumberGenerator.new()
    rng.seed = cloud_seed
    _clouds.set_shader_parameter("seed_offset", Vector2(rng.randf_range(-3300,3300),rng.randf_range(-3300,3300)))

## A replay supplies its captured clock. This does not alter the saved setting.
func set_replay_controlled(enabled: bool) -> void:
    _replay_controlled = enabled
    _previous_tick = 0
    set_process(clouds_enabled and not enabled)

func _enter_tree() -> void:
    if _night:
        _configure_visibility()

func _exit_tree() -> void:
    if RenderingServer.frame_pre_draw.is_connected(_cull_night_sky):
        RenderingServer.frame_pre_draw.disconnect(_cull_night_sky)

func _configure_visibility() -> void:
    var monitor_camera := clouds_enabled and _night and is_inside_tree()
    if monitor_camera and not RenderingServer.frame_pre_draw.is_connected(_cull_night_sky):
        RenderingServer.frame_pre_draw.connect(_cull_night_sky)
    elif not monitor_camera and RenderingServer.frame_pre_draw.is_connected(_cull_night_sky):
        RenderingServer.frame_pre_draw.disconnect(_cull_night_sky)
    if monitor_camera:
        _cull_night_sky()
    else:
        visible = clouds_enabled

func _cull_night_sky() -> void:
    # All orthographic rays are parallel. With no opaque NIGHT shadow term,
    # the shader would discard every sample below this horizon cutoff.
    var viewport := get_viewport()
    var camera := viewport.get_camera_3d()
    visible = viewport.use_xr or camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL \
        or -camera.global_basis.z.normalized().y >= 0.018

func _process(_delta: float) -> void:
    if _replay_controlled:
        return
    # Godot caps frame delta after slow frames. Wind is expressed in real
    # metres/second and must also resume cleanly after a pause or replay seek.
    var now := Time.get_ticks_usec()
    if _previous_tick != 0:
        phase_seconds += (now - _previous_tick) * 0.000001 * Engine.time_scale
    _previous_tick = now
    _clouds.set_shader_parameter("phase_seconds", phase_seconds)

func _notification(what: int) -> void:
    if what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED, NOTIFICATION_APPLICATION_RESUMED]:
        _previous_tick = 0

func set_phase(seconds: float) -> void:
    _previous_tick = Time.get_ticks_usec()
    phase_seconds = maxf(0.0, seconds)
    _clouds.set_shader_parameter("phase_seconds", phase_seconds)

static func make_sky() -> Sky:
    var material := ShaderMaterial.new()
    material.shader = SKY_SHADER
    var sky := Sky.new()
    sky.process_mode = Sky.PROCESS_MODE_QUALITY
    sky.radiance_size = Sky.RADIANCE_SIZE_128
    sky.sky_material = material
    return sky

func apply(env: Environment, preset: int, to_light: Vector3, ambient: Color) -> void:
    var look: Dictionary = LOOKS[preset]
    var sky_material := env.sky.sky_material as ShaderMaterial
    sky_material.set_shader_parameter("zenith", look.sky)
    sky_material.set_shader_parameter("middle", look.middle)
    sky_material.set_shader_parameter("horizon", look.horizon)
    sky_material.set_shader_parameter("disc_color", look.disc)
    sky_material.set_shader_parameter("to_light", to_light)
    sky_material.set_shader_parameter("moon", preset == TIME.Preset.NIGHT)
    env.background_mode = Environment.BG_SKY
    env.background_energy_multiplier = 1.0
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_sky_contribution = 0.0
    env.ambient_light_color = ambient
    env.ambient_light_energy = look.ambient_energy
    # At NIGHT the car shaders still supply their calibrated body/glass
    # reflections. Sampling the very dark sky on every opaque surface added
    # 34 ms on the software GL control for a mean 0.13/255 channel difference.
    env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if preset == TIME.Preset.NIGHT else Environment.REFLECTION_SOURCE_SKY
    env.fog_light_color = look.haze
    env.fog_sky_affect = 0.0
    _night = preset == TIME.Preset.NIGHT
    _configure_visibility()
    var shader := SKY_ONLY_SHADER if _night else CLOUD_SHADER
    if _clouds.shader != shader:
        _clouds.shader = shader
    _clouds.set_shader_parameter("to_light", to_light)
    for key in ["cloud_base", "cloud_top", "coverage", "opacity", "shadow_strength"]:
        _clouds.set_shader_parameter(key, look[key])
