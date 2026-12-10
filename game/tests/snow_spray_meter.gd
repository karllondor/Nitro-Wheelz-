extends RefCounted
## Diagnostic only. The first pass counts all submitted billboard fragments,
## the second those surviving the same mask cutoff as the lit game shader.
## The measured projection excludes the car/terrain depth buffer and MSAA.
const METER = preload("res://tests/snow_spray_meter.gdshader")
const CALIBRATION := """
shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, fog_disabled;
void vertex() {
    float left = float(INSTANCE_ID)/32.0;
    POSITION = vec4(mix(left,1.0,VERTEX.x+0.5)*2.0-1.0,VERTEX.y*2.0,0.0,1.0);
}
void fragment() { ALBEDO=vec3(1.0/32.0); ALPHA=1.0; }
"""

static func _viewport(tree: SceneTree, size: Vector2i, source: Camera3D) -> SubViewport:
    var vp := SubViewport.new()
    vp.world_3d = World3D.new()
    vp.size = size
    vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    tree.root.add_child(vp)
    var camera := Camera3D.new()
    vp.add_child(camera)
    camera.projection = source.projection
    camera.keep_aspect = source.keep_aspect
    camera.fov = source.fov
    camera.size = source.size
    camera.frustum_offset = source.frustum_offset
    camera.near = source.near
    camera.far = source.far
    camera.global_transform = source.get_camera_transform()
    camera.current = true
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color.BLACK
    env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    camera.environment = env
    return vp

static func _palette(tree: SceneTree, camera: Camera3D) -> PackedInt32Array:
    var vp := _viewport(tree,Vector2i(64,4),camera)
    var shader := Shader.new()
    shader.code = CALIBRATION
    var material := ShaderMaterial.new()
    material.shader = shader
    var m := MultiMesh.new()
    m.transform_format = MultiMesh.TRANSFORM_3D
    m.mesh = QuadMesh.new()
    m.instance_count = 32
    var batch := MultiMeshInstance3D.new()
    batch.multimesh = m
    batch.material_override = material
    batch.custom_aabb = AABB(camera.global_position-Vector3.ONE*100.0,Vector3.ONE*200.0)
    for i in 32:
        m.set_instance_transform(i,Transform3D.IDENTITY)
    vp.add_child(batch)
    vp.render_target_update_mode = SubViewport.UPDATE_ONCE
    await RenderingServer.frame_post_draw
    var image := vp.get_texture().get_image()
    var levels := PackedInt32Array([0])
    for i in 32:
        levels.append(image.get_pixel(i*2+1,2).r8)
    vp.queue_free()
    return levels

static func _measure_image(image: Image, levels: PackedInt32Array) -> Dictionary:
    image.convert(Image.FORMAT_RGBA8)
    var data := image.get_data()
    var hist := PackedInt64Array()
    hist.resize(256)
    for i in range(0,data.size(),4):
        hist[data[i]] += 1
    var covered := 0
    var fragments := 0
    var max_overlap := 0
    var counted := PackedInt64Array()
    counted.resize(levels.size())
    for color in range(1,256):
        if hist[color] == 0:
            continue
        var best := 0
        for k in range(1,levels.size()):
            if abs(levels[k]-color) < abs(levels[best]-color):
                best = k
        if best > 0:
            covered += hist[color]
            fragments += best*hist[color]
            max_overlap = maxi(max_overlap,best)
            counted[best] += hist[color]
    var p95 := 0
    var cumulative := 0
    for k in range(1,counted.size()):
        cumulative += counted[k]
        if cumulative >= covered*0.95:
            p95 = k if covered else 0
            break
    return {"covered_pixels":covered,"fragment_sum":fragments,
        "mean_overlap":float(fragments)/maxi(1,covered),"p95_overlap":p95,
        "max_overlap":max_overlap,"saturated_pixels":counted[counted.size()-1]}

static func measure(fx, camera: Camera3D) -> Dictionary:
    var tree := camera.get_tree()
    var levels := await _palette(tree,camera)
    # Stop at the first saturated or indistinguishable level. Counts at the cap
    # are lower bounds; the number of such pixels is reported with every pass.
    for k in range(1,levels.size()):
        if levels[k] <= levels[k-1]:
            levels.resize(k)
            break
    if levels.size() < 3:
        return {"valid":false,"reason":"additive counter failed calibration","channel_levels":Array(levels)}
    var texture := camera.get_viewport().get_texture()
    var size := texture.get_image().get_size()
    var vp := _viewport(tree,size,camera)
    var materials: Array[ShaderMaterial] = []
    for source: int in fx.contact_batches:
        var original = fx.contact_batches[source].node
        if not original.visible:
            continue
        var batch := MultiMeshInstance3D.new()
        batch.multimesh = original.multimesh
        batch.custom_aabb = original.custom_aabb
        var mat := ShaderMaterial.new()
        mat.shader = METER
        mat.set_shader_parameter("powder_masks",fx.MASK)
        mat.set_shader_parameter("seconds",fx._contact_time)
        mat.set_shader_parameter("source_seed",source)
        batch.material_override = mat
        vp.add_child(batch)
        batch.global_transform = original.global_transform
        materials.append(mat)
    var result := {"valid":true,"size":[size.x,size.y],"channel_levels":Array(levels),
        "source_3d_scale":camera.get_viewport().scaling_3d_scale,
        "scope":"output-resolution isolated spray projection, before opaque-car and world depth rejection"}
    for include_borders in [true,false]:
        for mat in materials:
            mat.set_shader_parameter("count_empty_borders",include_borders)
        vp.render_target_update_mode = SubViewport.UPDATE_ONCE
        await RenderingServer.frame_post_draw
        result["quads" if include_borders else "mask"] = _measure_image(vp.get_texture().get_image(),levels)
    vp.queue_free()
    return result
