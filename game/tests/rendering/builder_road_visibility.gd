extends "res://tests/capture_rendering_quality.gd"
## Compare the same asphalt fragments with and without the shoulder, leaving
## terrain, walls, near/far, and the actual editor camera in place.
func _run() -> void:
    if DisplayServer.get_name() == "headless" or out.is_empty():
        printerr("Set OUT_DIR and use a rendering display.")
        quit(1)
        return
    if FileAccess.file_exists("user://nitro_terrain_builder_draft.json"):
        printerr("Use an empty test profile to preserve the existing Builder draft.")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    await _build_touge()
    ProjectSettings.set_setting("nitro/terrain_edit_track", TOUGE_PATH)
    var builder = BUILDER.instantiate()
    root.add_child(builder)
    builder.set_process(false)
    _freeze_animation(builder)
    var track: NitroDriftTrack = builder.road_root.get_node("Race road")
    var asphalt: MeshInstance3D = track.get_node("Single continuous driving surface")
    var shoulder: MeshInstance3D = track.get_node("Compacted shoulder")
    var marker := StandardMaterial3D.new()
    marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    marker.albedo_color = Color.GREEN
    marker.cull_mode = BaseMaterial3D.CULL_DISABLED
    var results: Array = []
    var failed := false
    var initial_fits: int = builder.diag_rebuilds
    var initial_mesh := asphalt.mesh.get_rid()
    for pose in [[315.379, 175.0, 58.0, 25.0], [934.0, 125.0, 34.0, 145.0], [760.0, 850.0, 72.0, -30.0],
            [315.379, 1880.0, 76.0, 55.0], [420.0, 1900.0, 80.0, 75.0], [315.379, 1880.0, 39.0, -115.0], [315.379, 1880.0, 19.0, 95.0]]:
        var p: Vector2 = track._road_at_arc(pose[0]).centre
        builder.cam_target = Vector3(p.x, track.road_height_at(p), p.y)
        builder.goal_target = builder.cam_target
        builder.cam_dist = pose[1]
        builder.goal_dist = builder.cam_dist
        builder.goal_pitch = pose[2]
        builder.goal_yaw = pose[3]
        builder._orbit(Vector2(8, -3))
        var natural := await _frame()
        var key := "builder-%d" % results.size()
        if natural.save_png(out.path_join(key + ".png")) != OK:
            failed = true
        asphalt.material_override = marker
        var composed := await _frame()
        shoulder.hide()
        var clear := await _frame()
        shoulder.show()
        for chunk in builder.world.chunk_nodes.values():
            chunk.hide()
        var no_ground := await _frame()
        for chunk in builder.world.chunk_nodes.values():
            chunk.show()
        builder.world.structures.hide()
        var no_structures := await _frame()
        builder.world.structures.show()
        builder.world.scenery.hide()
        var no_scenery := await _frame()
        builder.world.scenery.show()
        asphalt.material_override = null
        var shoulder_counts := _blocked(clear, composed)
        var terrain_counts := _blocked(no_ground, composed)
        results.append({"pose": pose, "near": builder.camera.near, "far": builder.camera.far,
            "road_interior": shoulder_counts.x, "shoulder_over_road": shoulder_counts.y,
            "terrain_over_road": terrain_counts.y, "structures_over_road": _blocked(no_structures, composed).y,
            "scenery_over_road": _blocked(no_scenery, composed).y})
        # Terrain can legitimately occlude distant asphalt. The compacted
        # shoulder must never cover the interior of the driving surface.
        if shoulder_counts.x < 40 or shoulder_counts.y > 2:
            failed = true
    if initial_mesh != asphalt.mesh.get_rid() or initial_fits != builder.diag_rebuilds:
        failed = true
    print("BUILDER_VISIBILITY ", JSON.stringify({"poses": results, "fit_delta": builder.diag_rebuilds - initial_fits}))
    builder.free()
    await process_frame
    await process_frame
    quit(int(failed))

func _green(im: Image, x: int, y: int) -> bool:
    var pixel := im.get_pixel(x, y)
    return pixel.g > 0.85 and maxf(pixel.r, pixel.b) < 0.15

func _blocked(reference: Image, actual: Image) -> Vector2i:
    var count := Vector2i.ZERO
    for y in range(1, reference.get_height() - 1):
        for x in range(1, reference.get_width() - 1):
            if _green(reference, x, y) and _green(reference, x - 1, y) and _green(reference, x + 1, y) \
                    and _green(reference, x, y - 1) and _green(reference, x, y + 1):
                count.x += 1
                if not _green(actual, x, y):
                    count.y += 1
    return count
