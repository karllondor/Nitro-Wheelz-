extends RefCounted
## Rendered roads and scenery often have no physics bodies. Index their
## static geometry once, including the instances in wooded roadside chunks.
const CELL := 12.0
var track: NitroDriftTrack
var solids: Array[Dictionary] = []
var foliage := {}

func build(source: NitroDriftTrack) -> void:
    solids.clear()
    foliage.clear()
    track = source
    for node: MeshInstance3D in track.find_children("*", "MeshInstance3D", true, false):
        var label := str(node.name).to_lower()
        if node.is_visible_in_tree() and node.mesh and _matches(label, ["wall","bridge","tunnel","portal","venue","gantry","city block","building","driving surface"]):
            var triangles := node.mesh.generate_triangle_mesh()
            if triangles:
                solids.append({"bounds":node.global_transform * node.get_aabb(),
                    "inverse":node.global_transform.affine_inverse(), "mesh":triangles})
    for node: MultiMeshInstance3D in track.find_children("*", "MultiMeshInstance3D", true, false):
        var label := str(node.name).to_lower()
        if "shadow" in label or not _matches(label, ["tree","pine","blossom","rock","post"]):
            continue
        var multi := node.multimesh
        if not node.is_visible_in_tree() or not multi or not multi.mesh:
            continue
        var local_box := multi.mesh.get_aabb()
        # Dummy RenderingServer returns identity for every instance transform.
        # Only index readable instances, so a headless run cannot invent trees
        # at the starting grid. Native and Web use the rendered transforms.
        if multi.buffer.is_empty():
            continue
        var count := multi.visible_instance_count if multi.visible_instance_count >= 0 else multi.instance_count
        for i in count:
            var box := (node.global_transform * multi.get_instance_transform(i) * local_box).grow(0.12)
            var lo := cell(box.position)
            var hi := cell(box.end)
            for x in range(lo.x,hi.x+1):
                for z in range(lo.y,hi.y+1):
                    var key := Vector2i(x,z)
                    if not foliage.has(key):
                        foliage[key] = []
                    foliage[key].append(box)

static func _matches(label: String, words: Array) -> bool:
    for word in words:
        if word in label:
            return true
    return false

static func cell(p: Vector3) -> Vector2i:
    return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func clear(focus: Vector3, eye: Vector3) -> bool:
    if focus.distance_squared_to(eye) < 0.16:
        return false
    for solid in solids:
        if solid.bounds.intersects_segment(focus,eye) != null:
            var inv: Transform3D = solid.inverse
            if not solid.mesh.intersect_segment(inv * focus, inv * eye).is_empty():
                return false
    var steps := maxi(1, ceili(focus.distance_to(eye)/1.5))
    var prev := Vector2i(2147483647,0)
    for i in range(1,steps+1):
        var p := focus.lerp(eye,float(i)/steps)
        if track.terrain and track.terrain.height_at(p.x,p.z) > p.y-0.14:
            return false
        var key := cell(p)
        if key != prev:
            for box: AABB in foliage.get(key, []):
                if box.intersects_segment(focus,eye) != null:
                    return false
            prev = key
    return true
