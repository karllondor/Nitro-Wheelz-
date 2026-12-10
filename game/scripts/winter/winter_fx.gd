extends Node3D
## One instanced weather draw and one instanced contact-spray draw per active car.
## The original rear-wheel emitter remains available to v3 takes.
## Custom data is fixed size. Emission, pause and seeks all use an explicit clock.
const FLAKES := [0,192,384,640,960]
const HZ := 10
const HISTORY := 10
const CONTACT_HISTORY := 16
const WHEELS := 4
const BANK_SIZE := CONTACT_HISTORY * WHEELS
const CONTACT_BANKS := [0,3,4,5,6]
const KIND := [0,1,2,1,0,1]
const LIFE := [1.15,0.65,1.48]
const CONTACT_SHADER = preload("res://assets/shaders/winter/contact_spray.gdshader")
# Volumetric ambient alone drives diffuse powder in daylight. A view-facing
# quad normal lit as a solid rapidly changes colour when the chase cam rotates.
const SKY_FILL := [Color("#e1dfe3"),Color("#e8e9e7"),Color("#eee3d3"),Color("#627187")]
const LAMP_GAIN := [0.16,0.055,0.15,0.60]
const MASK = preload("res://assets/shaders/winter/powder_masks.png")

class ContactBatch:
    var node: MultiMeshInstance3D
    var births := PackedInt32Array()
    var points := PackedVector3Array()
    var wheel_slots := PackedInt32Array([-1,-1,-1,-1])
    var newest_slot := -1
    var bounds_slot := -1

var contact_batches: Dictionary[int,ContactBatch] = {}
var _world
var _light_preset := 1
var _tier := 1
var _contact_visible := true
var _contact_time := 0.0
var _contact_depth := 0.120
var _cutout_mesh: ArrayMesh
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
    _world = world
    _tier = clampi(tier,1,4)
    flakes = _batch(preload("res://assets/shaders/winter/flakes.gdshader"),FLAKES.back())
    var random := RandomNumberGenerator.new()
    random.seed = 198403
    for i in flakes.multimesh.instance_count:
        flakes.multimesh.set_instance_transform(i,Transform3D.IDENTITY)
        flakes.multimesh.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
    if "legacy_snow" in world and not world.legacy_snow:
        flakes.material_override.set_shader_parameter("snow_intensity",1.16)
    if "atlas" in world:
        _contact_depth = world.atlas.visual_depth
    world.set_roofs(flakes.material_override)
    spray = _batch(preload("res://assets/shaders/winter/powder.gdshader"),HISTORY*4)
    flakes.multimesh.visible_instance_count = FLAKES[clampi(tier,1,4)]
    clear_spray()

func prime_contacts(point: Vector3, source_count: int) -> void:
    # Use the normal material and instance pipeline during the covered draw.
    # The batch is cleared before user input and never touches the snow map.
    for source in source_count:
        stamp_contact(0,1,point,Vector2(0.0,1.0),0.6,0.35,13.0,source)

func clear_spray() -> void:
    previous_slot = -1
    spray.hide()
    for batch: ContactBatch in contact_batches.values():
        _clear_batch(batch)
    for i in spray.multimesh.instance_count:
        spray.multimesh.set_instance_transform(i,Transform3D.IDENTITY)
        spray.multimesh.set_instance_custom_data(i,Color(-100,0,0,0))

func weather(car: Vector3, seconds: float, tier: int) -> void:
    _update_volume_light()
    var depth: float = _world.atlas.visual_depth if "atlas" in _world else _contact_depth
    if not is_equal_approx(depth, _contact_depth):
        _contact_depth = depth
        for batch: ContactBatch in contact_batches.values():
            batch.node.material_override.set_shader_parameter("snow_clump_scale",sqrt(_contact_depth/0.095))
    var resolved := clampi(tier,1,4)
    if _tier != resolved:
        _tier = resolved
        for batch: ContactBatch in contact_batches.values():
            batch.node.multimesh.visible_instance_count = BANK_SIZE * CONTACT_BANKS[_tier]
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
    _contact_time = seconds
    for batch: ContactBatch in contact_batches.values():
        batch.node.material_override.set_shader_parameter("seconds",seconds)
        batch.node.visible = _contact_visible and batch.newest_slot >= 0 and seconds <= float(batch.newest_slot)/HZ + LIFE[2]

func stamp(slot: int, pose: Transform3D, amount: float, drift: float) -> void:
    if slot == previous_slot:
        return
    previous_slot = slot
    if amount > 0.0:
        spray.show()
    # Moving culling volume includes retained births even on the fastest car.
    spray.custom_aabb = AABB(pose.origin-Vector3(100,15,100),Vector3(200,30,200))
    var first := posmod(slot,HISTORY)*4
    for i in 4:
        var side := -1.0 if i%2 == 0 else 1.0
        var emitter := pose.translated_local(Vector3(0.94*side,0.17,1.45))
        var lateral := side*(0.7+0.32*(i/2))-clampf(drift/40.0,-1.0,1.0)
        spray.multimesh.set_instance_transform(first+i,emitter)
        spray.multimesh.set_instance_custom_data(first+i, Color(float(posmod(slot,8*HZ))/HZ,amount,lateral,0.3+0.55*(i/2)))

func _clear_batch(batch: ContactBatch) -> void:
    batch.node.hide()
    batch.newest_slot = -1
    batch.bounds_slot = -1
    batch.wheel_slots.fill(-1)
    batch.births.fill(-1)
    for i in batch.births.size():
        batch.node.multimesh.set_instance_custom_data(i,Color(0.0,0.0,0.0,0.0))

func _sprite_mesh() -> ArrayMesh:
    if _cutout_mesh != null:
        return _cutout_mesh
    # The three baked density masks fit in |x|,|y| < .95 and |x|+|y| < 1.33.
    # Trim empty corners before fragment shading, keeping extra texels for mips.
    var corners := PackedVector2Array([
        Vector2(-0.96,-0.43),Vector2(-0.43,-0.96),Vector2(0.43,-0.96),Vector2(0.96,-0.43),
        Vector2(0.96,0.43),Vector2(0.43,0.96),Vector2(-0.43,0.96),Vector2(-0.96,0.43)])
    var points := PackedVector3Array()
    var uvs := PackedVector2Array()
    for p in corners:
        points.append(Vector3(p.x,p.y,0.0)*0.5)
        uvs.append(Vector2(p.x,-p.y)*0.5+Vector2(0.5,0.5))
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = points
    arrays[Mesh.ARRAY_TEX_UV] = uvs
    arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3,0,3,4,0,4,5,0,5,6,0,6,7])
    _cutout_mesh = ArrayMesh.new()
    _cutout_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return _cutout_mesh

func _update_volume_light() -> void:
    if _world == null or not ("snow_light_preset" in _world):
        return
    var preset := clampi(_world.snow_light_preset,0,3)
    if _light_preset == preset:
        return
    _light_preset = preset
    for batch: ContactBatch in contact_batches.values():
        _set_fill(batch.node.material_override)

func _set_fill(material: ShaderMaterial) -> void:
    material.set_shader_parameter("sky_fill",SKY_FILL[_light_preset])
    material.set_shader_parameter("lamp_gain",LAMP_GAIN[_light_preset])

func _contact_batch(source: int) -> ContactBatch:
    if contact_batches.has(source):
        return contact_batches[source]
    var batch := ContactBatch.new()
    var count := BANK_SIZE * int(CONTACT_BANKS.back())
    batch.node = _batch(CONTACT_SHADER,count)
    batch.node.multimesh.mesh = _sprite_mesh()
    batch.node.name = "ContactSpray" + str(source)
    batch.births.resize(count)
    batch.points.resize(BANK_SIZE)
    batch.node.multimesh.visible_instance_count = BANK_SIZE * CONTACT_BANKS[_tier]
    _update_volume_light()
    _set_fill(batch.node.material_override)
    batch.node.material_override.set_shader_parameter("powder_masks",MASK)
    batch.node.material_override.set_shader_parameter("source_seed",source)
    batch.node.material_override.set_shader_parameter("snow_clump_scale",sqrt(_contact_depth/0.095))
    batch.node.material_override.set_shader_parameter("seconds",_contact_time)
    _clear_batch(batch)
    contact_batches[source] = batch
    return batch

func set_contact_visible(enabled: bool) -> void:
    _contact_visible = enabled
    for batch: ContactBatch in contact_batches.values():
        batch.node.visible = enabled and batch.newest_slot >= 0 and _contact_time <= float(batch.newest_slot)/HZ + LIFE[2]

func _contact_bounds(batch: ContactBatch, slot: int, point: Vector3) -> void:
    # Keep both sides of a recovery jump in view for the actual lifetime of the wake.
    if batch.bounds_slot != slot:
        var box := AABB(point,Vector3.ZERO)
        for i in BANK_SIZE:
            if batch.births[i] >= slot-CONTACT_HISTORY+1 and batch.births[i] >= 0:
                box = box.expand(batch.points[i])
        batch.node.custom_aabb = box.grow(12.0)
        batch.bounds_slot = slot
    elif not batch.node.custom_aabb.has_point(point):
        batch.node.custom_aabb = batch.node.custom_aabb.merge(AABB(point,Vector3.ZERO).grow(12.0))

func stamp_segment(slot: int, wheel: int, stamp_data: PackedInt32Array, removed: float, speed: float, source := 0) -> void:
    if stamp_data.size() != 12:
        return
    var heading := deg_to_rad(stamp_data[11]*0.01)
    var endpoint := Vector3(stamp_data[3],stamp_data[4],stamp_data[5])*0.01
    stamp_contact(slot,wheel,endpoint,Vector2(sin(heading),cos(heading)),removed,stamp_data[9]/127.0,speed,source)

func stamp_contact(slot: int, wheel: int, contact: Vector3, direction: Vector2, removed: float, lateral: float, speed: float, source := 0) -> void:
    if slot < 0 or wheel < 0 or wheel >= WHEELS or source < 0 or source > 1:
        return
    if removed <= 0.012 or speed <= 0.35 or not contact.is_finite() or not direction.is_finite():
        return
    var batch := _contact_batch(source)
    if slot <= batch.wheel_slots[wheel]:
        return
    batch.wheel_slots[wheel] = slot
    batch.newest_slot = maxi(batch.newest_slot,slot)
    var index := posmod(slot,CONTACT_HISTORY)*WHEELS+wheel
    var yaw := atan2(direction.x,direction.y)
    var transform_at_contact := Transform3D(Basis(Vector3.UP,yaw),contact)
    var strength := sqrt(clampf(removed,0.0,1.0))*lerpf(0.18,1.0,smoothstep(0.35,12.0,speed))
    var data := Color(float(slot)/HZ,strength,clampf(lateral,-1.0,1.0),minf(speed,45.0))
    batch.points[index] = contact
    for bank in CONTACT_BANKS[_tier]:
        var id: int = bank*BANK_SIZE+index
        if KIND[bank] == 0 and _tier == 1 and wheel < 2 and (slot+wheel)%2 != 0:
            continue
        if KIND[bank] == 1 and (strength < 0.16 or (_tier == 1 and (slot+wheel)%2 == 0)):
            continue
        if KIND[bank] == 2 and _tier <= 2 and (slot+wheel)%2 != 0:
            continue
        batch.node.multimesh.set_instance_transform(id,transform_at_contact)
        batch.node.multimesh.set_instance_custom_data(id,data)
        batch.births[id] = slot
    _contact_bounds(batch,slot,contact)
    batch.node.visible = _contact_visible

func contact_stats() -> Dictionary:
    var alive := [0,0,0]
    var by_source := {}
    var allocated := 0
    var submitted := 0
    for source: int in contact_batches:
        var batch := contact_batches[source]
        var live := [0,0,0]
        var visible_count := batch.node.multimesh.visible_instance_count
        allocated += batch.births.size()
        if batch.node.visible:
            submitted += visible_count
            for i in visible_count:
                var born := batch.births[i]
                var layer: int = KIND[i/BANK_SIZE]
                var age := _contact_time-float(born)/HZ
                if born >= 0 and age >= -0.0001 and age < float(LIFE[layer]):
                    live[layer] += 1
                    alive[layer] += 1
        by_source[str(source)] = live
    return {"slot":floori(_contact_time*HZ+0.000001),"active_fine":alive[0],
        "active_clumps":alive[1],"active_ground":alive[2],"active":alive[0]+alive[1]+alive[2],
        "active_by_source":by_source,"pool_instances":allocated,"submitted_instances":submitted,
        "quality":_tier,"sources":contact_batches.size()}
