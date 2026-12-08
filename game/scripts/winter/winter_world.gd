extends RefCounted
const Surface = preload("surface.gd")
const SnowMap = preload("snow_map.gd")
const SnowAtlas = preload("snow_atlas.gd")
const LEGACY_ROAD = preload("res://assets/shaders/winter/pavement_legacy.gdshader")
const ROAD = preload("res://assets/shaders/winter/pavement.gdshader")
const DETAIL = preload("res://assets/surfaces/cloud_noise.png")
const OBJECT = preload("res://assets/shaders/winter/scenery.gdshader")
const COVER_SHADERS := ["terrain_ground","terrain_vegetation","forest_lab_tree","park_verge","city_facade"]
const ROAD_NAMES := ["Single continuous driving surface","Site asphalt","Nitro Wheelz Park paving"]
const PROTECTED := ["paint","kerb","edge left","edge right","paving edge","guide","logo","banner","sign","shadow","start line","chequer","clip","scoring","marker","advert","checkpoint","gate","lamp","decal","cone","stripe","finish line"]
var geometry := preload("snow_geometry.gd").new()
var snow_map := SnowMap.new()
var atlas := SnowAtlas.new()
var legacy_snow := false
var snow_light_preset := 1
var bounds := PackedVector4Array()
var ceilings := PackedFloat32Array()
var _park := false
var _geometry_track: Node3D
var _geometry_states: Array[Dictionary] = []
var _cache := {}
var _pavements: Array[ShaderMaterial] = []

func bind(track: Node3D, states: Array[Dictionary]) -> void:
    _park = track is NitroParkTrack
    _cache.clear()
    _pavements.clear()
    atlas.clear_materials()
    bounds.clear()
    ceilings.clear()
    # Use the actual roof mesh (the camera may hide it from above).
    for roof: MeshInstance3D in track.find_children("*","MeshInstance3D",true,false):
        if roof.has_meta("snow_shelter"):
            var box: AABB = roof.global_transform * roof.get_aabb()
            bounds.append(Vector4(box.position.x,box.position.z,box.end.x,box.end.z))
            ceilings.append(box.end.y-0.02)
    for entry in states:
        entry.responsive = _material(entry.mesh,entry.responsive)
        if entry.responsive is ShaderMaterial:
            entry.erase("day_tint")
    for node in track.find_children("*","GeometryInstance3D",true,false):
        if node is MeshInstance3D and node.mesh != null:
            if node.material_override != null:
                node.material_override = _material(node,node.material_override)
            else:
                for index in node.mesh.get_surface_count():
                    var original: Material = node.get_active_material(index)
                    var coated := _material(node,original)
                    if coated != original:
                        node.set_surface_override_material(index,coated)
        elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
            var original: Material = node.material_override
            if original == null and node.multimesh.mesh.get_surface_count() == 1:
                original = node.multimesh.mesh.surface_get_material(0)
            if original != null:
                node.material_override = _material(node,original)

    if not legacy_snow and DisplayServer.get_name() != "headless":
        _geometry_track = track
        _geometry_states = states

func _material(node: Node, original: Material) -> Material:
    if original == null or node.has_meta("fixed_paint_palette") or node.has_meta("winter_keep_paint"):
        return original
    var label := str(node.name).to_lower()
    for word in PROTECTED:
        if label.contains(word):
            return original
    var road := str(node.name) in ROAD_NAMES or node.has_meta("snow_pavement")
    var verge := str(node.name) in ["Ground outside track", "Compacted shoulder"]
    var deck := str(node.name) == "Modular ramp decks"
    var receiver := road or (not legacy_snow and (verge or deck))
    var key := "%s/%s/%s" % [original.get_instance_id(), receiver, verge]
    if _cache.has(key):
        return _cache[key]
    var coat := ShaderMaterial.new()
    if receiver:
        coat.shader = LEGACY_ROAD if legacy_snow else ROAD
        if legacy_snow:
            coat.set_shader_parameter("pad", _park)
        else:
            coat.set_shader_parameter("shoulder", 1.0 if verge else 0.0)
            coat.set_shader_parameter("world_uv", str(node.name) == "Ground outside track")
            atlas.bind_material(coat)
            _pavements.append(coat)
        set_roofs(coat)
        var texture: Texture2D
        if original is BaseMaterial3D:
            texture = original.albedo_texture
            if not legacy_snow:
                coat.set_shader_parameter("substrate", original.albedo_color)
        elif original is ShaderMaterial:
            if original.shader.resource_path.ends_with("park_verge.gdshader"):
                texture = original.get_shader_parameter("grass")
                coat.set_shader_parameter("substrate", Color("#637351"))
            else:
                texture = original.get_shader_parameter("pavement")
        coat.set_shader_parameter("pavement", texture)
        if not legacy_snow:
            coat.set_shader_parameter("textured_substrate", texture != null)
    elif original is ShaderMaterial:
        if not original.shader or original.shader.resource_path.get_file().get_basename() not in COVER_SHADERS:
            return original
        # race_environment already made a per-venue verge material and holds it
        # for time-of-day tint updates. Keep that binding across preset changes.
        coat = original if original.shader.resource_path.ends_with("park_verge.gdshader") else original.duplicate()
        coat.set_shader_parameter("winter_cover",true)
        if not legacy_snow and original.shader.resource_path.ends_with("terrain_ground.gdshader"):
            atlas.bind_material(coat)
    elif original is BaseMaterial3D:
        if original.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or original.emission_enabled:
            return original
        coat.shader = OBJECT
        coat.set_shader_parameter("base",original.albedo_color)
        coat.set_shader_parameter("use_color",original.vertex_color_use_as_albedo)
        coat.set_shader_parameter("detail",original.albedo_texture)
        coat.set_shader_parameter("uv_scale",Vector2(original.uv1_scale.x,original.uv1_scale.y))
    else:
        return original
    coat.set_shader_parameter("snow_detail",DETAIL)
    _cache[key] = coat
    return coat

func update_snow_view(world_pos: Vector3, quality: int) -> void:
    if not legacy_snow:
        snow_map.focus(world_pos)
        atlas.update(snow_map, world_pos, quality)
        var present := not atlas._layers.is_empty()
        var wants_mesh := atlas.experiment == 1 or (atlas.experiment == 2 and quality >= 2)
        if geometry.atlas == null and is_instance_valid(_geometry_track) and present and wants_mesh:
            geometry.setup(_geometry_track,_geometry_states,atlas)
        if geometry.atlas != null:
            var began := Time.get_ticks_usec()
            geometry.update(world_pos,quality,present)
            geometry.update_us += Time.get_ticks_usec()-began

func set_roofs(mat: ShaderMaterial) -> void:
    mat.set_shader_parameter("roof_count",mini(bounds.size(),8))
    if bounds.is_empty():
        return
    var rects := bounds.duplicate()
    var heights := ceilings.duplicate()
    rects.resize(8)
    heights.resize(8)
    mat.set_shader_parameter("roof_bounds",rects)
    mat.set_shader_parameter("roof_y",heights)

func exposure(p: Vector2, y: float) -> float:
    var result := 1.0
    for i in bounds.size():
        if y < ceilings[i]:
            var b := bounds[i]
            var edge := maxf(maxf(b.x-p.x,p.x-b.z),maxf(b.y-p.y,p.y-b.w))
            result = minf(result,smoothstep(0.0,1.2,edge))
    return result

func depth_mm(point: Vector3) -> float:
    return snow_map.depth_mm(point) * exposure(Vector2(point.x, point.z), point.y)

func at(p: Vector2, y: float, info: Dictionary) -> Vector4:
    var lane := Surface.park_lane(p) if _park else float(info.distance)/maxf(float(info.width),0.1)
    return Surface.weights(p,lane,exposure(p,y))

const GRADES := [
    ["#839fc6","#ebb5a8","#ffc79c","#aabfdd","#f1c0a7",0.72],
    ["#7199bc","#bad3e2","#e2e7e7","#c0d4e9","#fff2dd",0.83],
    ["#818eaf","#d8b5a2","#ffca8b","#b0c7dc","#ffbc78",0.71],
    ["#101e39","#243857","#526787","#9cb6dc","#a6c2ff",0.46]
]

func grade(env: Environment, sun: DirectionalLight3D, preset: int) -> void:
    snow_light_preset = preset
    var g: Array = GRADES[preset]
    var sky: Material = env.sky.sky_material if env.sky else null
    if sky is ShaderMaterial:
        sky.set_shader_parameter("zenith", Color(g[0]))
        sky.set_shader_parameter("middle", Color(g[1]))
        sky.set_shader_parameter("horizon", Color(g[2]))
    elif sky is ProceduralSkyMaterial:
        sky.sky_top_color = Color(g[0])
        sky.sky_horizon_color = Color(g[2])
        sky.ground_horizon_color = Color(g[2]).lerp(Color(g[1]), 0.30)
        sky.ground_bottom_color = Color(g[3]).darkened(0.44)
    env.ambient_light_color = Color(g[3])
    env.ambient_light_energy = g[5]
    env.fog_light_color = Color(g[2]).lerp(Color(g[3]),0.45)
    sun.light_color = Color(g[4])
    # Diffuse sky fill stays cool under the warm low sun. Retain the recorded
    # v3 palette when viewing an original Winter LAB take.
    if not legacy_snow and preset == 2:
        sun.light_color = Color("#ffcf9e")
        env.ambient_light_color = Color("#a5bee7")
        env.ambient_light_energy = 0.76
    var snow_values := [1.13, 1.0, 1.06, 1.16]
    for group in geometry.groups:
        group.material.set_shader_parameter("snow_value",snow_values[preset])
    for material in _pavements:
        material.set_shader_parameter("snow_value", snow_values[preset])
