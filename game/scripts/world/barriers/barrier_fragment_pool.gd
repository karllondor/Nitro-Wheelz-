extends MultiMeshInstance3D
## One cosmetic batch per barrier system. No physics bodies are allocated.

const CAPACITY := 24
const BURST := 8
const LIFETIME := 1.55
const SIZE := 0.115  # halved with the half-height barriers (owner 2026-12-11)
const GRAVITY := 12.0

var _positions := PackedVector3Array()
var _velocities := PackedVector3Array()
var _spin := PackedVector3Array()
var _ages := PackedFloat32Array()
var _floor := PackedFloat32Array()


func _init() -> void:
    var cube := BoxMesh.new()
    cube.size = Vector3(SIZE, SIZE, SIZE)
    var finish := StandardMaterial3D.new()
    finish.albedo_color = Color("#a89980")
    finish.roughness = 0.95
    cube.material = finish
    multimesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = cube
    multimesh.instance_count = CAPACITY
    multimesh.visible_instance_count = 0
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for i in CAPACITY:
        _positions.append(Vector3.ZERO)
        _velocities.append(Vector3.ZERO)
        _spin.append(Vector3.UP)
        _ages.append(0.0)
        _floor.append(0.0)
    set_physics_process(false)


func _ready() -> void:
    set_physics_process(active_count() > 0)


func active_count() -> int:
    return multimesh.visible_instance_count


func burst(center: Vector3, outward: Vector3, ground: float, speed: float, seed: int) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed
    var count := active_count()
    var lateral := Vector3(-outward.z, 0.0, outward.x)
    for i in range(count, mini(count + BURST, CAPACITY)):
        _positions[i] = center + lateral * rng.randf_range(-0.55, 0.55)
        _velocities[i] = outward * rng.randf_range(1.0, minf(speed * 0.5, 6.0)) \
            + lateral * rng.randf_range(-1.4, 1.4) + Vector3.UP * rng.randf_range(1.6, 3.3)
        _spin[i] = Vector3(rng.randf_range(0.5, 1.0), rng.randf(), rng.randf()).normalized()
        _floor[i] = ground
        _ages[i] = 0.0
        _write_transform(i)
        count += 1
    multimesh.visible_instance_count = count
    set_physics_process(count > 0)


func clear_fragments() -> void:
    multimesh.visible_instance_count = 0
    set_physics_process(false)


func _physics_process(delta: float) -> void:
    var count := active_count()
    var i := 0
    while i < count:
        _ages[i] += delta
        if _ages[i] >= LIFETIME:
            count -= 1
            _positions[i] = _positions[count]
            _velocities[i] = _velocities[count]
            _spin[i] = _spin[count]
            _ages[i] = _ages[count]
            _floor[i] = _floor[count]
            continue
        _velocities[i].y -= GRAVITY * delta
        _positions[i] += _velocities[i] * delta
        if _positions[i].y < _floor[i] + SIZE * 0.5:
            _positions[i].y = _floor[i] + SIZE * 0.5
            _velocities[i] *= Vector3(0.65, -0.25, 0.65)
        _write_transform(i)
        i += 1
    multimesh.visible_instance_count = count
    set_physics_process(count > 0)


func _write_transform(i: int) -> void:
    multimesh.set_instance_transform(i, Transform3D(Basis(_spin[i], _ages[i] * 8.0), _positions[i]))
