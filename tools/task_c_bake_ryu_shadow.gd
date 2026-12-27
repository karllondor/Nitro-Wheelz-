extends SceneTree
## Bake the measured RYU-32 body silhouette from the pinned factory import.
## godot --headless --path game --script ../tools/task_c_bake_ryu_shadow.gd
const OUTPUT := "res://scripts/vehicles/shadow_meshes/ryu32.res"
const IMPORTED_LOD := 1 # Second simplified index buffer of each opaque surface.

func _initialize() -> void:
    var scene := preload("res://assets/cars/ryu32/ryu32.glb").instantiate()
    var body := scene.find_child("RYU32_Body", true, false) as MeshInstance3D
    var source := ImporterMesh.from_mesh(body.mesh)
    var result := ArrayMesh.new()
    for s in source.get_surface_count():
        var material := source.get_surface_name(s)
        if material == "NW_Glass":
            continue # The transparent factory glass does not write shadow depth.
        if material not in ["NW_Paint", "NW_Atlas"] or source.get_surface_lod_count(s) <= IMPORTED_LOD:
            printerr("Unexpected factory material or LOD chain: ", material)
            quit(1)
            return
        var arrays := source.get_surface_arrays(s)
        var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var tags: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
        var geometry := SurfaceTool.new()
        geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
        for index in source.get_surface_lod_indices(s, IMPORTED_LOD):
            if not tags.is_empty() and tags[index].x > 0.5:
                printerr("Unexpected geometry variant in the RYU body")
                quit(1)
                return
            geometry.add_vertex(points[index])
        geometry.index()
        geometry.commit(result)
        result.surface_set_name(result.get_surface_count() - 1, material)
    result.custom_aabb = body.mesh.get_aabb()
    scene.free()
    var err := ResourceSaver.save(result, OUTPUT, ResourceSaver.FLAG_COMPRESS)
    if err != OK:
        printerr(error_string(err))
    quit(0 if err == OK else 1)
