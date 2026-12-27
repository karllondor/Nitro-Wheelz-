extends RefCounted

## VISUALS 2.0: unshaded smoke would glow like a lamp after sunset. race_environment.gd
## sets the light of the current time of day; live emitters and new ones follow it.
static var _air := Color.WHITE
static var _materials: Array[WeakRef] = []

static func set_air(colour: Color) -> void:
    _air = colour
    var live: Array[WeakRef] = []
    for entry in _materials:
        var material: StandardMaterial3D = entry.get_ref()
        if material != null:
            material.albedo_color = colour
            live.append(entry)
    _materials = live

static func smoke_puff_texture() -> ImageTexture:
    var img := Image.create(64,64,false,Image.FORMAT_RGBA8)
    for y in range(64):
        for x in range(64):
            var p := Vector2(float(x)+0.5-32.0,float(y)+0.5-32.0)/32.0
            var d: float = p.length()
            # Billows: a few rolling lobes push the soft edge in and out.
            var a: float = p.angle()
            var lobes: float = 0.10*sin(a*3.0+0.6)+0.07*sin(a*5.0+2.1)+0.05*sin(a*8.0+4.0)
            var curl: float = sin(p.x*9.0+sin(p.y*7.0)*1.6)*sin(p.y*8.0-sin(p.x*6.0)*1.4)
            var body: float = 1.0-smoothstep(0.10,0.94+lobes*0.5-0.10,d)
            var alpha: float = clampf(body*(1.0+0.34*curl*smoothstep(0.06,0.45,d)),0.0,1.0)
            img.set_pixel(x,y,Color(1.0,1.0,1.0,alpha*(1.0-smoothstep(0.90,1.0,d))))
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
    mat.albedo_color = _air
    _materials.append(weakref(mat))
    var quad: ArrayMesh = smoke_quad(mat)
    var fade := Gradient.new()
    fade.set_color(0,Color(0.78,0.78,0.84,0.40))
    fade.add_point(0.22,Color(0.95,0.95,0.99,0.46))
    fade.add_point(0.60,Color(0.90,0.90,0.96,0.22))
    fade.set_color(fade.get_point_count()-1,Color(0.82,0.82,0.92,0.0))
    var grow := Curve.new()
    grow.add_point(Vector2(0.0,0.9))
    grow.add_point(Vector2(0.35,2.3))
    grow.add_point(Vector2(1.0,4.1))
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
