extends "res://tests/capture_rendering_quality.gd"
## Sample stationary road coordinates as the production chase camera advances.
## Keep the player hidden for this diagnostic so it cannot occlude the last samples.
const STATION := 942.657098650887
const DISTANCES := [-24.0, -20.0, -16.0, -12.0, -8.0, -4.0, 0.0, 4.0, 8.0]
func _run() -> void:
    if out.is_empty() or DisplayServer.get_name() == "headless":
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    DEV.set_value("developer", "tree_shadows", true)
    DEV.set_value("developer", "shadow_quality", 8)
    seed(1)
    var fuji := OS.get_environment("TRACK") == "fuji"
    if fuji:
        ProjectSettings.set_setting("nitro/selected_track", "res://tracks/fuji_speedway_short.json")
    else:
        OS.set_environment("KERB_ARC_M", str(STATION))
        await _build_touge()
        ProjectSettings.set_setting("nitro/selected_track", TOUGE_PATH)
    ProjectSettings.set_setting("nitro/car_variant", "blue")
    race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    _freeze_animation(race)
    race._apply_time_of_day(TIME.Preset.GOLDEN_HOUR)
    race.set_camera_mode(1, false)
    race.car_root.hide()
    var env = race.race_environment
    sun = env._sun
    sun.rotation_degrees.x = -17.0 # Keep the C1 reproduction after C2 changes the preset.
    if env.describe().get("atlas_submitted_px") != 4096 or env._trees.is_empty():
        printerr("Missing tree casters or 4096 submission")
        quit(1)
        return
    if fuji:
        var fuji_witnesses := await _wall_control(822.019679314659)
        print("Fuji off-track ray and receiver witnesses ", fuji_witnesses)
        quit(0 if fuji_witnesses > 0 else 1)
        return
    var points: Array[Vector3] = []
    for along in range(-12, 33):
        var section: Dictionary = race.track._road_at_arc(STATION + along)
        for across in range(-4, 5):
            var p: Vector2 = section.centre + section.across * across
            points.append(Vector3(p.x, race.track.road_height_at(p) + 0.05, p.y))
    # Ray intersections on the actual stationary tree meshes, accelerated with
    # a local AABB per instance. All shaders in this capture have sway frozen.
    var ray_hits := 0
    var target := points[123]
    var to_sun := sun.global_basis.z.normalized()
    for tree in env._trees:
        var mm: MultiMesh = tree.multimesh
        var faces := mm.mesh.get_faces()
        for k in mm.instance_count:
            var xf: Transform3D = (tree.global_transform * mm.get_instance_transform(k)).affine_inverse()
            var local_origin := xf * target
            var local_dir := xf.basis * to_sun
            if mm.mesh.get_aabb().intersects_ray(local_origin, local_dir) == null:
                continue
            for t in range(0, faces.size(), 3):
                var hit = Geometry3D.ray_intersects_triangle(local_origin, local_dir, faces[t], faces[t + 1], faces[t + 2])
                if hit != null:
                    ray_hits += 1
                    print("TREE RAY ", tree.get_path(), " instance ", k, " dist ", (xf.affine_inverse() * hit).distance_to(target))
                    break
    print("RAY origin=", target, " direction=", to_sun)
    var camera: Camera3D = race.chase
    var rows: Array = []
    var crossed: Array[float] = []
    for distance in DISTANCES:
        _park_at_kerb(STATION + distance)
        var record := {"offset": distance, "camera": str(camera.global_transform), "split": sun.directional_shadow_split_1,
            "range": sun.directional_shadow_max_distance, "camera_near": camera.near, "fade_start": sun.directional_shadow_fade_start}
        var lit := await _frame(1)
        for tree in env._trees:
            tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        var clear := await _frame(1)
        for tree in env._trees:
            tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        if distance == -16.0 or distance == -12.0:
            var probe_uv := camera.unproject_position(target) / root.get_visible_rect().size
            var xy := Vector2i(probe_uv * Vector2(lit.get_size()))
            crossed.append(clear.get_pixelv(xy).get_luminance() - lit.get_pixelv(xy).get_luminance())
            print("PROBE offset=", distance, " original=", lit.get_pixelv(xy).get_luminance(), " clear=", clear.get_pixelv(xy).get_luminance())
            # Change one input at a time. Restore it before the next experiment.
            var previous_pancake := sun.directional_shadow_pancake_size
            sun.directional_shadow_pancake_size = 100.0
            await _diagnostic_frame("pancake100", distance, xy)
            sun.directional_shadow_pancake_size = previous_pancake
            for tree in env._trees:
                tree.extra_cull_margin = 128.0
            await _diagnostic_frame("bounds128", distance, xy)
            for tree in env._trees:
                tree.extra_cull_margin = 0.0
            var old_split := sun.directional_shadow_split_1
            for split in [0.16, 0.32]:
                sun.directional_shadow_split_1 = split
                await _diagnostic_frame("split" + str(split), distance, xy)
            sun.directional_shadow_split_1 = old_split
            var old_bias := sun.shadow_bias
            var old_normal := sun.shadow_normal_bias
            sun.shadow_bias = 0.0
            await _diagnostic_frame("bias0", distance, xy)
            sun.shadow_bias = old_bias
            sun.shadow_normal_bias = 0.0
            await _diagnostic_frame("normal0", distance, xy)
            sun.shadow_normal_bias = old_normal
        var differences := PackedFloat32Array()
        var visible := 0
        for p in points:
            var uv := camera.unproject_position(p) / root.get_visible_rect().size
            if camera.is_position_behind(p) or uv.x < 0.02 or uv.x > 0.98 or uv.y < 0.05 or uv.y > 0.96:
                differences.append(-1.0)
                continue
            visible += 1
            var xy := Vector2i(uv * Vector2(lit.get_size()))
            differences.append(clear.get_pixelv(xy).get_luminance() - lit.get_pixelv(xy).get_luminance())
        var stem := out.path_join("approach-%02d" % rows.size())
        lit.save_png(stem + ".png")
        clear.save_png(stem + "-control.png")
        record["in_view"] = visible
        record["tree_luminance_delta"] = differences
        rows.append(record)
    var tree_bounds := []
    for tree in env._trees:
        tree_bounds.append({"path": str(race.track.get_path_to(tree)), "aabb": str(tree.global_transform * tree.get_aabb()),
            "range": tree.visibility_range_end, "range_margin": tree.visibility_range_end_margin,
            "instances": tree.multimesh.instance_count})
    var f := FileAccess.open(out.path_join("trees.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify({"station": STATION, "points": points, "frames": rows, "trees": tree_bounds}, "  "))
    f.close()
    var off_track := await _wall_control(STATION)
    if ray_hits < 1 or crossed.size() != 2 or crossed.min() < 0.055 or absf(crossed[0] - crossed[1]) > 0.025 or off_track == 0:
        printerr("FAIL: physical tree or outside-wall receiver lost its shadow")
        quit(1)
        return
    print("PASS: cedar shadow survives the near cascade handover and the wall projects onto adjacent ground")
    quit()

func _wall_control(arc: float) -> int:
    # Positive control for off-asphalt projection from the actual race wall.
    race.car_root.show()
    _park_at_kerb(arc)
    race.set_camera_mode(0, false)
    race._snap_cameras()
    var wall := race.track.find_child("Walls from Track DNA edges", true, false) as GeometryInstance3D
    var ad := race.track.find_child("Barrier advertising band", true, false) as GeometryInstance3D
    print("WALL caster=", wall.cast_shadow, " advertising=", ad.cast_shadow, " trees=", race.race_environment._trees.size())
    var wall_on := await _frame(1)
    wall_on.save_png(out.path_join("wall.png"))
    wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var wall_off := await _frame(1)
    wall_off.save_png(out.path_join("wall-control.png"))
    var off_track := _off_track_witnesses(wall as MeshInstance3D, wall_on, wall_off, arc)
    print("OFF_TRACK positive wall-ray + receiver pixel witnesses ", off_track)
    wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    var car_count := await _outside_car_control(arc)
    print("OFF_TRACK positive body-ray + receiver pixel witnesses ", car_count)
    return off_track if car_count > 0 else 0

func _outside_car_control(arc: float) -> int:
    # Stage the car beyond the down-sun barrier. Compare only the opaque RYU body
    # caster, leaving its visible body, four wheels and the barrier in place.
    var toward := sun.global_basis.z.normalized()
    var best := -1.0
    var station := arc
    for offset in range(-120, 121, 4):
        var candidate: Dictionary = race.track._road_at_arc(arc + offset)
        var alignment := absf(Vector2(candidate.across).dot(Vector2(toward.x, toward.z)))
        if alignment > best:
            best = alignment
            station = arc + offset
    arc = station
    _park_at_kerb(arc)
    print("BODY_RECEIVER arc=", arc, " alignment=", best)
    var section: Dictionary = race.track._road_at_arc(arc)
    var across: Vector2 = section.across
    var side := -signf(across.dot(Vector2(toward.x, toward.z)))
    var width: float = race.track.sample_info(section.centre).width
    var pos: Vector2 = section.centre + across * (width + 9.0) * side
    race.model.reset(pos, race.model.heading)
    race.road_y = race.track.terrain.height_at(pos.x, pos.y)
    race.car_y = race.road_y
    race._update_visuals()
    race._snap_cameras()
    var body := race.car_root.find_child("Body shadow", true, false) as MeshInstance3D
    if not body:
        return 0
    var bvh := TriangleMesh.new()
    bvh.create_from_faces(body.global_transform * body.mesh.get_faces())
    var lit := await _frame(1)
    body.hide()
    var control := await _frame(1)
    body.show()
    lit.save_png(out.path_join("outside-car.png"))
    control.save_png(out.path_join("outside-car-control.png"))
    var verified := 0
    for along in range(-48, 49):
        var sample_section: Dictionary = race.track._road_at_arc(arc + along * 0.2)
        var edge: float = race.track.sample_info(sample_section.centre).width
        for step in range(20, 91):
            var xz: Vector2 = sample_section.centre + sample_section.across * (edge + step * 0.2) * side
            var ground := Vector3(xz.x, race.track.terrain.height_at(xz.x, xz.y) + 0.015, xz.y)
            var screen: Vector2 = race.overhead.unproject_position(ground)
            var uv := screen / root.get_visible_rect().size
            if uv.x < 0.02 or uv.x > 0.98 or uv.y < 0.05 or uv.y > 0.96:
                continue
            if not bvh.intersect_segment(race.overhead.project_ray_origin(screen), ground).is_empty():
                continue
            if bvh.intersect_ray(ground, toward).is_empty():
                continue
            var pixel := Vector2i(uv * Vector2(lit.get_size()))
            if control.get_pixelv(pixel).get_luminance() - lit.get_pixelv(pixel).get_luminance() > 0.035:
                verified += 1
    return verified

func _diagnostic_frame(key: String, offset: float, pixel: Vector2i) -> void:
    var frame := await _frame(1)
    print("CONTROL offset=", offset, " ", key, " luma=", frame.get_pixelv(pixel).get_luminance())
    frame.save_png(out.path_join("%s-%d.png" % [key, int(offset)]))

func _off_track_witnesses(wall: MeshInstance3D, lit: Image, clear: Image, arc: float) -> int:
    # Ground outside the compacted shoulder. Reject samples occluded by the
    # wall itself when viewed from the top-down camera.
    var bvh := TriangleMesh.new()
    bvh.create_from_faces(wall.global_transform * wall.mesh.get_faces())
    var camera: Camera3D = race.overhead
    var verified := 0
    for arc_offset in range(-24, 25):
        var section: Dictionary = race.track._road_at_arc(arc + arc_offset)
        var width: float = race.track.sample_info(section.centre).width
        for side in [-1.0, 1.0]:
            for beyond_edge in [4.0, 4.5, 5.0, 5.5, 6.0]:
                var xz: Vector2 = section.centre + section.across * (width + beyond_edge) * side
                var probe := Vector3(xz.x, race.track.terrain.height_at(xz.x, xz.y) + 0.015, xz.y)
                var screen := camera.unproject_position(probe)
                var uv := screen / root.get_visible_rect().size
                if uv.x < 0.02 or uv.x > 0.98 or uv.y < 0.05 or uv.y > 0.96:
                    continue
                if not bvh.intersect_segment(camera.project_ray_origin(screen), probe).is_empty():
                    continue
                if bvh.intersect_ray(probe, sun.global_basis.z.normalized()).is_empty():
                    continue
                var pixel := Vector2i(uv * Vector2(lit.get_size()))
                if clear.get_pixelv(pixel).get_luminance() - lit.get_pixelv(pixel).get_luminance() > 0.035:
                    verified += 1
    return verified
