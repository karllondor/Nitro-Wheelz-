extends Node3D
## Weather and the pair of rear-wheel plumes each take one instanced draw.
## Custom data is fixed size. Emission, pause and seeks all use an explicit clock.
const FLAKES := [0,192,384,640,960]
const HZ := 10
const HISTORY := 10
var flakes: MultiMeshInstance3D
var spray: MultiMeshInstance3D
var previous_slot := -1

func _batch(shader: Shader, count: int) -> MultiMeshInstance3D:
    var m := MultiMesh.new()
    m.transform_format = MultiMesh.TRANSFORM_3D
    m.use_custom_data = true
    m.mesh = QuadMesh.new()
    m.instance_count = count
    var node := MultiMeshInstance3D.new()
    node.multimesh = m
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mat := ShaderMaterial.new()
    mat.shader = shader
    node.material_override = mat
    add_child(node)
    return node

func setup(world, tier: int) -> void:
    flakes = _batch(preload("res://assets/shaders/winter/flakes.gdshader"),FLAKES.back())
    var random := RandomNumberGenerator.new()
    random.seed = 198403
    for i in flakes.multimesh.instance_count:
        flakes.multimesh.set_instance_transform(i,Transform3D.IDENTITY)
        flakes.multimesh.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
    world.set_roofs(flakes.material_override)
    spray = _batch(preload("res://assets/shaders/winter/powder.gdshader"),HISTORY*4)
    flakes.multimesh.visible_instance_count = FLAKES[clampi(tier,1,4)]
    clear_spray()

func clear_spray() -> void:
    previous_slot = -1
    for i in spray.multimesh.instance_count:
        spray.multimesh.set_instance_transform(i,Transform3D.IDENTITY)
        spray.multimesh.set_instance_custom_data(i,Color(-100,0,0,0))

func weather(car: Vector3, seconds: float, tier: int) -> void:
    flakes.multimesh.visible_instance_count = FLAKES[clampi(tier,1,4)]
    var focus := car+Vector3.UP*7.0
    var camera := get_viewport().get_camera_3d()
    if camera != null:
        var look := -camera.global_basis.z
        var reach := clampf((car.y-camera.global_position.y)/minf(-0.05,look.y),0.0,70.0)
        focus = camera.global_position+look*reach
        focus.y = maxf(car.y+7.0,camera.global_position.y-8.0) if camera.projection == Camera3D.PROJECTION_PERSPECTIVE else car.y+7.0
    flakes.position = focus-Vector3.UP*7.0
    flakes.custom_aabb = AABB(Vector3(-40,-9,-40),Vector3(80,30,80))
    flakes.material_override.set_shader_parameter("focus",focus)
    flakes.material_override.set_shader_parameter("seconds",seconds)

func powder_clock(seconds: float) -> void:
    spray.material_override.set_shader_parameter("seconds",fposmod(seconds,8.0))

func stamp(slot: int, pose: Transform3D, amount: float, drift: float) -> void:
    if slot == previous_slot:
        return
    previous_slot = slot
    # Moving culling volume includes retained births even on the fastest car.
    spray.custom_aabb = AABB(pose.origin-Vector3(100,15,100),Vector3(200,30,200))
    var first := posmod(slot,HISTORY)*4
    for i in 4:
        var side := -1.0 if i%2 == 0 else 1.0
        var emitter := pose.translated_local(Vector3(0.94*side,0.17,1.45))
        var lateral := side*(0.7+0.32*(i/2))-clampf(drift/40.0,-1.0,1.0)
        spray.multimesh.set_instance_transform(first+i,emitter)
        spray.multimesh.set_instance_custom_data(first+i, Color(float(posmod(slot,8*HZ))/HZ,amount,lateral,0.3+0.55*(i/2)))
