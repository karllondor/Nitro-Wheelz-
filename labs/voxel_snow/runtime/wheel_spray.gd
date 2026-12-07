extends Node3D
## Two bounded pools per wheel. Emitted particles stay in park coordinates.
var dust: CPUParticles3D
var clods: CPUParticles3D

func _ready() -> void:
    dust = _pool(true)
    clods = _pool(false)

func _pool(powder: bool) -> CPUParticles3D:
    var p := CPUParticles3D.new()
    p.emitting = false
    p.local_coords = false
    p.amount = 22 if powder else 7
    p.lifetime = 0.52 if powder else 0.38
    p.spread = 26.0
    p.gravity = Vector3.DOWN * (2.7 if powder else 9.8)
    p.scale_amount_min = 0.65
    p.scale_amount_max = 1.4
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.88, 0.94, 1.0)
    mat.vertex_color_use_as_albedo = true
    if powder:
        var image := GradientTexture2D.new()
        image.width = 32
        image.height = 32
        image.fill = GradientTexture2D.FILL_RADIAL
        image.fill_from = Vector2(0.5, 0.5)
        image.fill_to = Vector2(1, 0.5)
        image.gradient = Gradient.new()
        image.gradient.colors = PackedColorArray([Color(1,1,1,0.52), Color(1,1,1,0.0)])
        mat.albedo_texture = image
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
        var quad := QuadMesh.new()
        quad.size = Vector2(0.30, 0.30)
        p.mesh = quad
    else:
        var clod := SphereMesh.new()
        clod.radius = 0.037
        clod.height = 0.055
        clod.radial_segments = 5
        clod.rings = 2
        p.mesh = clod
    p.mesh.material = mat
    p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(p)
    return p

func update(contact: Vector3, travel: Vector2, slip: float, loose: bool) -> void:
    global_position = contact
    var strength := absf(slip)
    var moving := loose and travel.length() > 1.0
    var tangent := -travel.normalized()
    var direction := Vector3(tangent.x, 0.85 + strength, tangent.y).normalized()
    for p in [dust, clods]:
        p.direction = direction
        p.initial_velocity_min = 1.1 + strength
        p.initial_velocity_max = 2.3 + strength * 2.0
    dust.emitting = moving
    clods.emitting = moving and strength > 0.32
