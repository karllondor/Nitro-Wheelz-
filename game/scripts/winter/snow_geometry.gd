extends RefCounted
## Finite camera-local tessellation of existing road triangles. Every cell
## caches clipped, tessellated source triangles with original UVs and colours.
## Contacts only upload pages; vertex displacement consumes the same field.
const TILE := 4.0
var faces: Array[Dictionary] = []
var materials: Array[ShaderMaterial] = []
var active := {}
var groups: Array[Dictionary] = []
var mesh_cache := {}
const CACHE_LIMIT := 36
var update_us := 0
var build_us := 0
var rebuilt := 0
var _cell := Vector2i(2147483647,0)
var _pitch := 0
var atlas
var built := 0

func setup(track: Node3D, states: Array[Dictionary], page_atlas) -> void:
    atlas = page_atlas
    var entries := {}
    for entry in states:
        entries[[entry.mesh,entry.index]] = entry.responsive
    var banned := {}
    for node in track.find_children("*","MultiMeshInstance3D",true,false):
        if node.material_override:
            banned[node.material_override] = true
    for node: MeshInstance3D in track.find_children("*","MeshInstance3D",true,false):
        if node.mesh == null or (str(node.name) not in ["Single continuous driving surface","Site asphalt","Nitro Wheelz Park paving"] and not node.has_meta("snow_pavement")):
            continue
        for surface in node.mesh.get_surface_count():
            var mat: Material = entries.get([node,-1],
                entries.get([node,surface],node.get_active_material(surface)))
            if not mat is ShaderMaterial or mat.shader != preload("res://assets/shaders/winter/pavement.gdshader") or banned.has(mat):
                continue
            if not mat in materials:
                materials.append(mat)
            var coat: ShaderMaterial = ShaderMaterial.new()
            coat.shader = mat.shader
            for parameter in mat.shader.get_shader_uniform_list():
                var field := StringName(parameter.name)
                var value: Variant = mat.get_shader_parameter(field)
                if value != null and not str(field).begins_with("snow_page") and field not in [&"snow_profiles",&"snow_tiles"]:
                    coat.set_shader_parameter(field,value)
            coat.set_shader_parameter("snow_grid_patch",true)
            atlas.bind_material(coat)
            var group := {"node":node,"material":coat,"cells":{},"broad":[]}
            groups.append(group)
            var arrays := node.mesh.surface_get_arrays(surface)
            var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var indices := PackedInt32Array()
            if arrays[Mesh.ARRAY_INDEX] != null:
                indices = arrays[Mesh.ARRAY_INDEX]
            var indexed := not indices.is_empty()
            var count := indices.size() if indexed else points.size()
            for i in range(0,count-2,3):
                var p := PackedVector3Array()
                var uv := PackedVector2Array()
                var color := PackedColorArray()
                for j in 3:
                    var k := indices[i+j] if indexed else i+j
                    p.append(node.global_transform*points[k])
                    uv.append(arrays[Mesh.ARRAY_TEX_UV][k] if arrays[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO)
                    color.append(arrays[Mesh.ARRAY_COLOR][k] if arrays[Mesh.ARRAY_COLOR] != null else Color.WHITE)
                var a := Vector2(p[0].x,p[0].z)
                var b := Vector2(p[1].x,p[1].z)
                var c := Vector2(p[2].x,p[2].z)
                var determinant := (b-a).cross(c-a)
                if absf(determinant) < 0.000001:
                    continue
                var bounds := Rect2(a,Vector2.ZERO).expand(b).expand(c)
                # Index short source triangles once. Large pads remain a small
                # shared list instead of allocating a world-sized table.
                var lo := Vector2i((bounds.position/TILE).floor())
                var hi := Vector2i((bounds.end/TILE).floor())
                if (hi.x-lo.x+1)*(hi.y-lo.y+1) > 64:
                    group.broad.append(faces.size())
                else:
                    for z in range(lo.y,hi.y+1):
                        for x in range(lo.x,hi.x+1):
                            var cell := Vector2i(x,z)
                            if not group.cells.has(cell):
                                group.cells[cell] = []
                            group.cells[cell].append(faces.size())
                faces.append({"p":p,"uv":uv,"color":color,"bounds":bounds,"node":node,"mat":mat,
                    "u":Vector2(c.y-a.y,a.x-c.x)/determinant,"v":Vector2(a.y-b.y,b.x-a.x)/determinant})

class SurfaceBuffers:
    var positions := PackedVector3Array()
    var normals := PackedVector3Array()
    var colors := PackedColorArray()
    var uvs := PackedVector2Array()
    var indices := PackedInt32Array()

    func triangle(a: Vector2,b: Vector2,c: Vector2,face: Dictionary,pitch: float) -> void:
        var longest := maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))
        var n := maxi(1,ceili(longest/pitch))
        var start := positions.size()
        var p: PackedVector3Array = face.p
        var normal := (p[1]-p[0]).cross(p[2]-p[0]).normalized()
        if normal.y < 0:
            normal = -normal
        var origin := Vector2(p[0].x,p[0].z)
        for row in range(n+1):
            var row_start := positions.size()
            for col in range(n-row+1):
                var xz := a+((b-a)*col+(c-a)*row)/float(n)
                var u: float = face.u.dot(xz-origin)
                var v: float = face.v.dot(xz-origin)
                var w := 1.0-u-v
                positions.append(Vector3(xz.x,w*p[0].y+u*p[1].y+v*p[2].y,xz.y))
                normals.append(normal)
                uvs.append(face.uv[0]*w+face.uv[1]*u+face.uv[2]*v)
                colors.append(face.color[0]*w+face.color[1]*u+face.color[2]*v)
                if row < n and col < n-row:
                    var i := row_start+col
                    var next := i+n-row+1
                    indices.append(i)
                    indices.append(i+1)
                    indices.append(next)
                    if col+1 < n-row:
                        indices.append(i+1)
                        indices.append(next+1)
                        indices.append(next)
        assert(positions.size()>start)

func _surface(group: Dictionary,tile: Rect2,pitch: float) -> ArrayMesh:
    var edges := PackedVector2Array([tile.position,Vector2(tile.end.x,tile.position.y),
        tile.end,Vector2(tile.position.x,tile.end.y)])
    var buffers := SurfaceBuffers.new()
    var cell := Vector2i((tile.position/TILE).round())
    for idx: int in group.broad+group.cells.get(cell,[]):
        var face := faces[idx]
        if not tile.intersects(face.bounds):
            continue
        var polygon := PackedVector2Array()
        for point: Vector3 in face.p:
            polygon.append(Vector2(point.x,point.z))
        var result := Geometry2D.intersect_polygons(polygon,edges)
        for clipped: PackedVector2Array in result:
            if Geometry2D.is_polygon_clockwise(clipped):
                clipped.reverse()
            for j in range(1,clipped.size()-1):
                buffers.triangle(clipped[0],clipped[j],clipped[j+1],face,pitch)
    if buffers.indices.is_empty():
        return null
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = buffers.positions
    arrays[Mesh.ARRAY_NORMAL] = buffers.normals
    arrays[Mesh.ARRAY_COLOR] = buffers.colors
    arrays[Mesh.ARRAY_TEX_UV] = buffers.uvs
    arrays[Mesh.ARRAY_INDEX] = buffers.indices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return mesh

func _remove(key: Vector3i) -> void:
    var node: MeshInstance3D = active[key]
    node.free()
    active.erase(key)

func update(focus: Vector3, quality: int, has_tracks: bool) -> void:
    var enabled: bool = has_tracks and (atlas.experiment == 1 or (atlas.experiment == 2 and quality >= 2))
    var mm := 40 if quality >= 3 or atlas.experiment == 1 else 80
    if not enabled:
        if _pitch > 0:
            for key: Vector3i in active.keys():
                _remove(key)
            for mat in materials:
                mat.set_shader_parameter("snow_window",Vector4.ZERO)
            _pitch = 0
        return
    var override_mm := OS.get_environment("WINTER3_PITCH").to_int()
    if override_mm in [40,80,125]:
        mm = override_mm
    var cell := Vector2i((Vector2(focus.x,focus.z)/TILE).floor())
    for group in groups:
        group.material.set_shader_parameter("snow_mesh_focus",Vector2(focus.x,focus.z))
    if cell == _cell and mm == _pitch:
        return
    var rect := Rect2(Vector2(cell-Vector2i.ONE)*TILE,Vector2.ONE*3.0*TILE)
    if mm != _pitch:
        mesh_cache.clear()
    for key: Vector3i in active.keys():
        if mm != _pitch or absi(key.x-cell.x)>1 or absi(key.z-cell.y)>1:
            _remove(key)
    for i in groups.size():
        var group := groups[i]
        for z in range(cell.y-1,cell.y+2):
            for x in range(cell.x-1,cell.x+2):
                var key := Vector3i(x,i,z)
                if active.has(key):
                    continue
                if not mesh_cache.has(key):
                    if mesh_cache.size() >= CACHE_LIMIT:
                        mesh_cache.erase(mesh_cache.keys()[0])
                    var began := Time.get_ticks_usec()
                    mesh_cache[key] = _surface(group,Rect2(Vector2(x,z)*TILE,Vector2.ONE*TILE),mm*0.001)
                    build_us += Time.get_ticks_usec()-began
                    rebuilt += 1
                if mesh_cache[key] == null:
                    continue
                var patch := MeshInstance3D.new()
                patch.mesh = mesh_cache[key]
                patch.name = "Local snow surface"
                patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
                group.node.add_child(patch)
                patch.top_level = true
                patch.global_transform = Transform3D.IDENTITY
                patch.extra_cull_margin = 0.15
                patch.material_override = group.material
                active[key] = patch
                built += 1
    var window := Vector4(rect.position.x,rect.position.y,rect.end.x,rect.end.y)
    for mat in materials:
        mat.set_shader_parameter("snow_window",window)
    _pitch = mm
    _cell = cell
