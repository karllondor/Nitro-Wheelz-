extends RefCounted

static func smoke_puff_texture() -> ImageTexture:
    var img := Image.create(64,64,false,Image.FORMAT_RGBA8)
    for y in range(64):
        for x in range(64):
            var d: float = Vector2(float(x)+0.5-32.0,float(y)+0.5-32.0).length()/32.0
            img.set_pixel(x,y,Color(1.0,1.0,1.0,clampf(1.0-d,0.0,1.0)))
    return ImageTexture.create_from_image(img)

static func smoke_quad(mat: Material) -> ArrayMesh:
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5,-0.5,0.0),Vector3(0.5,-0.5,0.0),
        Vector3(0.5,0.5,0.0),Vector3(-0.5,0.5,0.0)])
    arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK])
    arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)])
    arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE,Color.WHITE,Color.WHITE,Color.WHITE])
    # Godot's front faces are CLOCKWISE seen from +Z (the side the camera sees).
    arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,2,1,0,3,2])
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    mesh.surface_set_material(0,mat)
    return mesh

static func create_pair(parent: Node3D) -> Array[CPUParticles3D]:
    var pair: Array[CPUParticles3D] = []
    # Restrained white tyre smoke from both rear wheels while sliding.
    # CPU particles keep GL Compatibility / Android support predictable.
    var puff: ImageTexture = smoke_puff_texture()
    var mat := StandardMaterial3D.new()
    mat.albedo_texture = puff
    mat.vertex_color_use_as_albedo = true
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    # keep_scale = true is the fix for the black young particles (see
    # smoke_puff_texture); plain billboarding needs no particle-only shader inputs.
    mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    mat.billboard_keep_scale = true
    mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    var quad: ArrayMesh = smoke_quad(mat)
    var fade := Gradient.new()
    fade.set_color(0,Color(0.92,0.92,0.98,0.42))
    fade.set_color(1,Color(0.80,0.80,0.90,0.0))
    var grow := Curve.new()
    grow.add_point(Vector2(0.0,0.9))
    grow.add_point(Vector2(1.0,3.4))
    for side in [-1.0,1.0]:
        var smoke := CPUParticles3D.new()
        smoke.name = "Tyre smoke "+("left" if side < 0.0 else "right")
        smoke.mesh = quad
        smoke.amount = 36
        smoke.lifetime = 1.15
        smoke.local_coords = false
        smoke.emitting = false
        smoke.direction = Vector3(0.0,0.6,1.0)
        smoke.spread = 35.0
        smoke.initial_velocity_min = 0.6
        smoke.initial_velocity_max = 1.8
        smoke.gravity = Vector3(0.0,0.35,0.0)
        smoke.damping_min = 0.8
        smoke.damping_max = 1.4
        smoke.scale_amount_min = 0.9
        smoke.scale_amount_max = 1.4
        smoke.scale_amount_curve = grow
        smoke.color_ramp = fade
        smoke.use_fixed_seed = true
        smoke.seed = 9749 if side < 0.0 else 3251
        smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        parent.add_child(smoke)
        pair.append(smoke)
    return pair

## Tie the native simulation to the run clock. A render stall, pause or slow
## replay changes the number of draws, not how much smoke one second makes.
static func advance(emitter: CPUParticles3D, on: bool, dt: float) -> void:
    emitter.emitting = on
    emitter.set_process_internal(false)
    emitter.force_update_transform()
    emitter.request_particles_process(dt if on else 0.0, 0.0 if on else dt)
