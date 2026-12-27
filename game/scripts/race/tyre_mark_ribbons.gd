extends Node3D
## Bounded tyre ribbons. Only the active chunk is rebuilt; completed chunks
## remain immutable. Cross-sections are shared exactly at joins/chunk seams.
const SHADER = preload("res://assets/shaders/skid_marks.gdshader")
const PARK_LAYOUT = preload("res://scripts/park/park_layout.gd")
const HALF_WIDTH: float = 0.15
const PAIRS_PER_CHUNK: int = 24
const MAX_CHUNKS: int = 15
const MIN_STEP: float = 0.025
const MAX_STEP: float = 2.0
# Asphalt is 0.05 m; event paint is 0.081 m above the road datum.
# Give the ribbon a 14 mm clearance over the highest event paint.
const ROAD_LIFT: float = 0.095

# Park's technical circuit and access roads are separate meshes outside the
# central plaza. Index the actual rendered paving once in a coarse 2D grid.
const PARK_CELL: float = 12.0
var park_triangles: Array[PackedVector3Array] = []
var park_cells: Dictionary = {}
var park_pad := PackedVector2Array()
var chunks: Array[MeshInstance3D] = []
var snow_tracks := false
var active_mesh: ImmediateMesh
var active_pairs: int = 0
var active_vertices := PackedVector3Array()
var active_normals := PackedVector3Array()
var active_uvs := PackedVector2Array()
var last_left: Vector2 = Vector2.INF
var last_right: Vector2 = Vector2.INF
# A section is [left vertex, left normal, right vertex, right normal].
var previous_left := PackedVector3Array()
var previous_right := PackedVector3Array()
var previous_left_dir: Vector2 = Vector2.ZERO
var previous_right_dir: Vector2 = Vector2.ZERO
var update_count: int = 0
var update_usec_total: int = 0
var update_usec_max: int = 0
var last_rebuilt_vertices: int = 0

func break_stroke() -> void:
    last_left = Vector2.INF
    last_right = Vector2.INF
    previous_left.clear()
    previous_right.clear()
    previous_left_dir = Vector2.ZERO
    previous_right_dir = Vector2.ZERO

func clear_marks() -> void:
    break_stroke()
    for node in chunks:
        remove_child(node)
        node.queue_free()
    chunks.clear()
    active_mesh = null
    active_pairs = 0
    active_vertices.clear()
    active_normals.clear()
    active_uvs.clear()
    update_count = 0
    update_usec_total = 0
    update_usec_max = 0
    last_rebuilt_vertices = 0

func _seed(left: Vector2,right: Vector2) -> void:
    break_stroke()
    last_left = left
    last_right = right

## Returns true if the stroke has a valid anchor. Wheel sections are reused
## rather than recomputed, preventing transparent overlaps or rectangular gaps.
func sample_pair(track, is_park: bool, hint: int, left: Vector2,right: Vector2) -> bool:
    if not last_left.is_finite() or not last_right.is_finite():
        _seed(left,right)
        return true
    var dl: Vector2 = left-last_left
    var dr: Vector2 = right-last_right
    if dl.length() < MIN_STEP or dr.length() < MIN_STEP:
        return true
    if dl.length() > MAX_STEP or dr.length() > MAX_STEP:
        _seed(left,right)
        return true
    var ld: Vector2 = dl.normalized()
    var rd: Vector2 = dr.normalized()
    # At a cusp (e.g. immediate direction reversal) start a fresh ribbon
    # instead of folding the previous cross-section across itself.
    if previous_left_dir.dot(ld) < -0.15 or previous_right_dir.dot(rd) < -0.15:
        _seed(left,right)
        return true
    var la: PackedVector3Array = previous_left
    var ra: PackedVector3Array = previous_right
    if la.is_empty():
        la = _section(track,is_park,hint,last_left,ld)
    if ra.is_empty():
        ra = _section(track,is_park,hint,last_right,rd)
    var lb: PackedVector3Array = _section(track,is_park,hint,left,ld)
    var rb: PackedVector3Array = _section(track,is_park,hint,right,rd)
    if la.is_empty() or ra.is_empty() or lb.is_empty() or rb.is_empty():
        break_stroke()
        return false
    if active_mesh == null or active_pairs >= PAIRS_PER_CHUNK:
        _new_chunk()
    _append_quad(la,lb)
    _append_quad(ra,rb)
    active_pairs += 1
    _refresh_active()
    previous_left = lb
    previous_right = rb
    previous_left_dir = ld
    previous_right_dir = rd
    last_left = left
    last_right = right
    return true

func _section(track,is_park: bool,hint: int,centre: Vector2,direction: Vector2) -> PackedVector3Array:
    var side := Vector2(-direction.y,direction.x)*HALF_WIDTH
    var a := sample_surface(track,is_park,hint,centre-side)
    var b := sample_surface(track,is_park,hint,centre+side)
    if a.is_empty() or b.is_empty():
        return PackedVector3Array()
    return PackedVector3Array([a[0],a[1],b[0],b[1]])

## Exact projected asphalt triangle barycentrics, not centreline height.
## The race already supplies the nearest centreline index. Search nearby
## triangles only, with a rare fallback for long/wide or tightly curved roads.
func sample_surface(track,is_park: bool,hint: int,p: Vector2) -> PackedVector3Array:
    if is_park:
        var paved := _sample_park(p)
        if snow_tracks and paved.is_empty():
            # Park's grass plane is 8 cm below the paving datum.
            return PackedVector3Array([Vector3(p.x,-0.064,p.y),Vector3.UP])
        return paved
    var count: int = track._segment_count()
    if count <= 0:
        return PackedVector3Array()
    if hint >= 0:
        var local := _surface_near(track,hint,p,count)
        if not local.is_empty():
            return local
    var nearest: int = int(track.sample_info(p)["index"])
    if nearest != hint:
        return _surface_near(track,nearest,p,count)
    return PackedVector3Array()

func _park_cell(p: Vector2) -> Vector2i:
    return Vector2i(floori(p.x/PARK_CELL),floori(p.y/PARK_CELL))

func cache_park_surface(track: Node3D) -> void:
    park_cells.clear()
    park_triangles.clear()
    var site := track.find_child("Site asphalt",true,false) as MeshInstance3D
    if site == null or site.mesh == null:
        return
    for surface in range(site.mesh.get_surface_count()):
        var arrays: Array = site.mesh.surface_get_arrays(surface)
        var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var indices := PackedInt32Array()
        if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
            indices = arrays[Mesh.ARRAY_INDEX]
        var count: int = indices.size() if not indices.is_empty() else vertices.size()
        for k in range(0,count-2,3):
            var tri := PackedVector3Array()
            for offset in range(3):
                var index: int = indices[k+offset] if not indices.is_empty() else k+offset
                tri.append(site.global_transform*vertices[index])
            var a := Vector2(tri[0].x,tri[0].z)
            var b := Vector2(tri[1].x,tri[1].z)
            var c := Vector2(tri[2].x,tri[2].z)
            if absf((b-a).cross(c-a)) < 0.000001:
                continue
            var low := _park_cell(Vector2(minf(a.x,minf(b.x,c.x)),minf(a.y,minf(b.y,c.y))))
            var high := _park_cell(Vector2(maxf(a.x,maxf(b.x,c.x)),maxf(a.y,maxf(b.y,c.y))))
            var id: int = park_triangles.size()
            park_triangles.append(tri)
            for x in range(low.x,high.x+1):
                for z in range(low.y,high.y+1):
                    var key := Vector2i(x,z)
                    if not park_cells.has(key):
                        park_cells[key] = []
                    park_cells[key].append(id)

func park_paved_at(p: Vector2) -> bool:
    return PARK_LAYOUT.pad_distance(p) <= 0 or not _sample_park(p).is_empty()

func _sample_park(p: Vector2) -> PackedVector3Array:
    if park_pad.is_empty():
        # Match the twelve chords per corner in NitroParkTrack._build_pad().
        park_pad = PARK_LAYOUT.pad_outline(0.0,12)
    if Geometry2D.is_point_in_polygon(p,park_pad):
        return PackedVector3Array([Vector3(p.x,ROAD_LIFT,p.y),Vector3.UP])
    var ids: Array = park_cells.get(_park_cell(p),[])
    var best := PackedVector3Array()
    for id in ids:
        var tri: PackedVector3Array = park_triangles[int(id)]
        # _triangle expects heights above the road datum. Site paving itself is
        # at y=0.041 or 0.043; keep the same 45 mm lift above actual asphalt.
        var sample := _triangle(p,Vector2(tri[0].x,tri[0].z),Vector2(tri[1].x,tri[1].z),
            Vector2(tri[2].x,tri[2].z),tri[0].y-0.05,tri[1].y-0.05,tri[2].y-0.05)
        if not sample.is_empty() and (best.is_empty() or sample[0].y > best[0].y):
            best = sample
    return best

func _surface_near(track,hint: int,p: Vector2,count: int) -> PackedVector3Array:
    for offset in [0,-1,1,-2,2,-3,3]:
        var i: int = hint+int(offset)
        if track.closed_loop:
            i = posmod(i,count)
        elif i < 0 or i >= count:
            continue
        var j: int = (i+1)%track.centerline.size()
        var a: Vector2 = track.left_edge[i]
        var b: Vector2 = track.right_edge[i]
        var c: Vector2 = track.left_edge[j]
        var d: Vector2 = track.right_edge[j]
        var h0: float = track.hy(i)
        var h1: float = track.hy(j)
        var first := _triangle(p,a,c,b,h0,h1,h0)
        if not first.is_empty():
            return first
        var second := _triangle(p,b,c,d,h0,h1,h1)
        if not second.is_empty():
            return second
    return PackedVector3Array()

static func _triangle(p: Vector2,a: Vector2,b: Vector2,c: Vector2,
        ha: float,hb: float,hc: float) -> PackedVector3Array:
    var ab: Vector2 = b-a
    var ac: Vector2 = c-a
    var denominator: float = ab.cross(ac)
    if absf(denominator) < 0.000001:
        return PackedVector3Array()
    var u: float = (p-a).cross(ac)/denominator
    var v: float = ab.cross(p-a)/denominator
    if u < -0.00001 or v < -0.00001 or u+v > 1.00001:
        return PackedVector3Array()
    var y: float = ha+(hb-ha)*u+(hc-ha)*v
    var normal := Vector3(ab.x,hb-ha,ab.y).cross(Vector3(ac.x,hc-ha,ac.y)).normalized()
    if normal.y < 0.0:
        normal = -normal
    return PackedVector3Array([Vector3(p.x,y+ROAD_LIFT,p.y),normal])

func _new_chunk() -> void:
    if chunks.size() >= MAX_CHUNKS:
        var oldest: MeshInstance3D = chunks.pop_front()
        remove_child(oldest)
        oldest.queue_free()
    var node := MeshInstance3D.new()
    node.name = "Skid ribbon chunk"
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    active_mesh = ImmediateMesh.new()
    node.mesh = active_mesh
    var mat := ShaderMaterial.new()
    mat.shader = SHADER
    mat.set_shader_parameter("strength",0.52 if snow_tracks else 0.45)
    if snow_tracks:
        mat.set_shader_parameter("tint",Color("#6b8297"))
    mat.set_shader_parameter("core",0.70)
    node.material_override = mat
    add_child(node)
    chunks.append(node)
    active_pairs = 0
    active_vertices.clear()
    active_normals.clear()
    active_uvs.clear()
    # Update only a small fixed number of uniforms when a chunk rolls over.
    for i in range(chunks.size()):
        var material := chunks[i].material_override as ShaderMaterial
        material.set_shader_parameter("age_opacity",lerpf(0.85,1.0,float(i)/float(maxi(chunks.size()-1,1))) if chunks.size()>1 else 1.0)

func _append_quad(a: PackedVector3Array,b: PackedVector3Array) -> void:
    _append_vertex(a,0,0.0)
    _append_vertex(b,0,0.0)
    _append_vertex(a,2,1.0)
    _append_vertex(a,2,1.0)
    _append_vertex(b,0,0.0)
    _append_vertex(b,2,1.0)

func _append_vertex(section: PackedVector3Array,index: int,u: float) -> void:
    active_vertices.append(section[index])
    active_normals.append(section[index+1])
    active_uvs.append(Vector2(u,0.0))

func _refresh_active() -> void:
    var start: int = Time.get_ticks_usec()
    active_mesh.clear_surfaces()
    active_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(active_vertices.size()):
        active_mesh.surface_set_normal(active_normals[i])
        active_mesh.surface_set_uv(active_uvs[i])
        active_mesh.surface_set_color(Color.WHITE)
        active_mesh.surface_add_vertex(active_vertices[i])
    active_mesh.surface_end()
    var elapsed: int = Time.get_ticks_usec()-start
    update_count += 1
    update_usec_total += elapsed
    update_usec_max = maxi(update_usec_max,elapsed)
    last_rebuilt_vertices = active_vertices.size()

func triangle_count() -> int:
    if chunks.is_empty():
        return 0
    return ((chunks.size()-1)*PAIRS_PER_CHUNK+active_pairs)*4
