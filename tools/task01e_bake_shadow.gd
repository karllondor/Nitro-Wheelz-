extends SceneTree
## Bake depth geometry from the pinned Godot import. Run from the repository root:
## godot --headless --path game --script ../tools/task01e_bake_shadow.gd
const OUT := "res://scripts/vehicles/shadow_meshes/"
const LADA := "res://assets/cars/lada_2106/lada_2106.glb"
const PARK := "res://assets/cars/park_damage/white_lada.gltf"

func _initialize() -> void:
    for spec in [[LADA, 1, "red"], [LADA, 2, "white"], [PARK, 2, "park_white"]]:
        var scene: Node = load(spec[0]).instantiate()
        var body := scene.find_child("Lada_2106_Body", true, false) as MeshInstance3D
        var proxy := ArrayMesh.new()
        var source := ImporterMesh.from_mesh(body.mesh)
        for s in source.get_surface_count():
            var material := source.get_surface_material(s).resource_name
            if material == "NW_Glass":
                continue # Blend-only glass has no GLES3 shadow pass.
            assert(material == "NW_Paint" or material == "NW_Atlas")
            var arrays := source.get_surface_arrays(s)
            var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var tags: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
            var remap := PackedInt32Array()
            var unique := PackedVector3Array()
            var lookup := {}
            for v in positions.size():
                # Same per-vertex operation as the factory paint and atlas shaders.
                var p := positions[v] if tags[v].x <= 0.5 or absf(tags[v].x - spec[1]) <= 0.25 else Vector3.ZERO
                if not lookup.has(p):
                    lookup[p] = unique.size()
                    unique.append(p)
                remap.append(lookup[p])
            var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
            var lods := {}
            for level in source.get_surface_lod_count(s):
                var indices := source.get_surface_lod_indices(s, level)
                lods[source.get_surface_lod_size(s, level)] = _faces(indices, remap)
            var depth_arrays := []
            depth_arrays.resize(Mesh.ARRAY_MAX)
            depth_arrays[Mesh.ARRAY_VERTEX] = unique
            depth_arrays[Mesh.ARRAY_INDEX] = _faces(faces, remap)
            if "--coarse" in OS.get_cmdline_user_args():
                var levels := lods.keys()
                levels.sort()
                depth_arrays[Mesh.ARRAY_INDEX] = lods[levels.back()]
                lods.clear()
            proxy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, depth_arrays, [], lods)
            proxy.surface_set_name(proxy.get_surface_count() - 1, material)
        proxy.custom_aabb = body.mesh.get_aabb()
        var path: String = OUT + spec[2] + ".res"
        var err := ResourceSaver.save(proxy, path, ResourceSaver.FLAG_COMPRESS)
        scene.free()
        if err != OK:
            printerr("Could not save ", path, ": ", error_string(err))
            quit(1)
            return
        print("Wrote ", path)
    quit()

func _faces(indices: PackedInt32Array, remap: PackedInt32Array) -> PackedInt32Array:
    var faces := PackedInt32Array()
    for i in range(0, indices.size(), 3):
        var a := remap[indices[i]]
        var b := remap[indices[i+1]]
        var c := remap[indices[i+2]]
        if a != b and b != c and c != a:
            faces.append(a)
            faces.append(b)
            faces.append(c)
    return faces
