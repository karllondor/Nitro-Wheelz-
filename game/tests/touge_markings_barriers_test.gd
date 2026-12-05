extends SceneTree

const Markings = preload("res://scripts/world/road_markings/touge_markings.gd")
const Road = Markings.RoadSegment
const LayeredAdapter = preload("res://scripts/world/road_markings/layered_road_adapter.gd")
const Barriers = preload("res://scripts/world/barriers/road_barriers.gd")
const Route = preload("res://scripts/world/touge_lab/touge_lab_route.gd")
const Lab = preload("res://scenes/touge_markings_barriers_lab.tscn")

var failures := 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _markings()
    _layered_adapter()
    await _collisions()
    await _recovery()
    if failures == 0:
        print("PASS: Touge paint, layer-aware barrier collision, fragment pooling and recovery")
    else:
        print("FAIL: Task 07 had %d failed assertions" % failures)
    quit(0 if failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
    if not condition:
        failures += 1
        push_error(description)


func _markings() -> void:
    var road := Route.make()
    for region: StringName in [&"tatra", &"tatry", &"ojcow", &"pl_tatra", &"pl_tatry", &"pl_ojcow", &"ie_hills", &"europe", &""]:
        _check(Markings.build(road, region, &"touge") == null, "Regional gate failed for " + region)
    _check(Markings.build(road, &"jp_touge", &"track") == null, "Circuit usage must never activate Touge paint")
    var profile := Markings.Profile.new()
    profile.seed = 12
    var no_text := Markings.build(road, &"jp_touge", &"touge", profile)
    var repeat := Markings.build(road, &"jp_touge", &"touge", profile)
    profile.text_variant = Markings.TextVariant.SPARSE
    var sparse := Markings.build(road, &"jp_touge", &"touge", profile)
    _check(no_text.mesh.get_surface_count() == 1, "Paint must be one batch")
    _check(no_text.get_child_count() == 0, "Paint must never add colliders")
    var base: Array = no_text.mesh.surface_get_arrays(0)
    var warning: Array = sparse.mesh.surface_get_arrays(0)
    _check(base == repeat.mesh.surface_get_arrays(0), "Seeded identical requests must match")
    var base_vertices: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
    var warning_vertices: PackedVector3Array = warning[Mesh.ARRAY_VERTEX]
    var no_text_uv: PackedVector2Array = base[Mesh.ARRAY_TEX_UV]
    var sparse_uv: PackedVector2Array = warning[Mesh.ARRAY_TEX_UV]
    _check(sparse_uv.size() > no_text_uv.size(), "Sparse warnings must add road stencil geometry")
    var common := PackedVector3Array()
    for i in sparse_uv.size():
        if sparse_uv[i].x < 0.0:
            common.append(warning_vertices[i])
    _check(common == base_vertices, "A/B should only change the warning stencil")
    _warning_orientation(warning, 1)
    profile.travel_direction = -1
    var reverse := Markings.build(road, &"jp_touge", &"touge", profile)
    _warning_orientation(reverse.mesh.surface_get_arrays(0), -1)

    var palette := _colors(base)
    _check(palette.has(Markings.WHITE) and palette.has(Markings.AMBER), "White and amber lines are missing")
    _check(palette.has(Markings.RED) and palette.has(Markings.RED_PAVEMENT), "Fixture must contain both red styles")
    for treatment in [Markings.RedTreatment.BANDS, Markings.RedTreatment.CONTINUOUS]:
        profile.red_treatment = treatment
        var forced := Markings.build(road, &"jp_touge", &"touge", profile)
        var colors := _colors(forced.mesh.surface_get_arrays(0))
        _check(colors.has(Markings.RED) == (treatment == Markings.RedTreatment.BANDS)
            and colors.has(Markings.RED_PAVEMENT) == (treatment == Markings.RedTreatment.CONTINUOUS),
            "Explicit red mode selection failed")
        forced.free()
    var straight := _straight(&"flat", &"ground", Vector3.ZERO)
    var folded := Road.new(&"folded", straight.layer_id, straight.arcs, straight.right, straight.left, straight.normals)
    _check(Markings.build(folded, &"jp_touge", &"touge") == null, "Folded road geometry must fail closed")
    var straight_mesh := Markings.build(straight, &"jp_touge", &"touge")
    _check(_colors(straight_mesh.mesh.surface_get_arrays(0)).size() == 2, "Straight road has corner paint")
    var excluded := Markings.build(straight, &"jp_touge", &"touge", null,
        [Vector2(6, 11), Vector2(4, 8)])
    for p: Vector3 in excluded.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
        _check(-p.z <= 4.001 or -p.z >= 10.999, "Paint inside reserved scoring or start/finish arc")
    for node in [no_text, repeat, sparse, reverse, straight_mesh, excluded]:
        node.free()
    _conformance()


func _colors(arrays: Array) -> Dictionary:
    var colors := {}
    for color: Color in arrays[Mesh.ARRAY_COLOR]:
        # ArrayMesh stores vertex colours in 8-bit channels.
        colors[Color.html(color.to_html(false))] = true
    return colors


func _warning_orientation(arrays: Array, direction: int) -> void:
    var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
    var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var first := Vector3.ZERO
    var last := Vector3.ZERO
    var found_first := false
    var found_last := false
    for i in uvs.size():
        if uvs[i].x < 0.0:
            continue
        if uvs[i].y < 0.001:
            first = points[i]
            found_first = true
        elif uvs[i].y > 0.999:
            last = points[i]
            found_last = true
    var path := Route.make()
    var a := Route.nearest(path, Vector2(first.x, first.z))
    var b := Route.nearest(path, Vector2(last.x, last.z))
    _check(found_first and found_last and (a.y + a.z - b.y - b.z) * direction > 0.0,
        "Japanese stencil should read from the selected approach")


func _conformance() -> void:
    for diagonal in [0, 1]:
        for height in [0.0, 9.0]:
            var left := PackedVector3Array([Vector3(-4, height, 0), Vector3(-2, height + 2.4, -8)])
            var right := PackedVector3Array([Vector3(4, height + 1.5, 0), Vector3(5, height - 1.0, -8)])
            var normals := PackedVector3Array([Vector3.UP, Vector3(0.1, 1.0, 0.18).normalized()])
            var deck := Road.new(&"crossing", StringName(str(height)), PackedFloat32Array([0, 8]),
                left, right, normals, PackedByteArray([diagonal]))
            var paint := Markings.build(deck, &"jp_touge", &"touge")
            var points: PackedVector3Array = paint.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
            var a := left[0]
            var b := right[0]
            var c := left[1]
            var d := right[1]
            for i in range(0, points.size(), 3):
                var center := (points[i] + points[i + 1] + points[i + 2]) / 3.0
                var ray := Vector3(center.x, height + 8.0, center.z)
                var hit_a: Variant = Geometry3D.ray_intersects_triangle(ray, Vector3.DOWN,
                    a, b, d if diagonal else c)
                var hit_b: Variant = Geometry3D.ray_intersects_triangle(ray, Vector3.DOWN,
                    a if diagonal else b, c, d)
                var hit: Variant = hit_a if hit_a != null else hit_b
                _check(hit != null and absf(hit.y - center.y) < 0.0001,
                    "Paint crossed outside its triangle or floated above the selected deck")
            paint.free()


func _layered_adapter() -> void:
    var upper := {"id": "bridge", "layer": "high", "arc": 30.0, "length": 12.0,
        "l0": Vector3(-4, 7, 0), "r0": Vector3(4, 7, 0),
        "l1": Vector3(-4, 7.4, -12), "r1": Vector3(4, 7.8, -12)}
    var exit := {"id": "bridge-exit", "layer": "high", "arc": 42.0, "length": 9.0,
        "l0": upper.l1, "r0": upper.r1, "l1": Vector3(-1, 8, -21), "r1": Vector3(7, 8, -21)}
    var lower: Dictionary = exit.duplicate()
    lower.layer = "low"
    var paint := LayeredAdapter.paint_surface([upper, exit])
    _check(paint != null and paint.is_valid() and paint.arcs.size() == 3
        and paint.segment_id == &"bridge" and paint.layer_id == &"high",
        "Task 06 paint adapter failed to chain a deck's actual spans")
    _check(LayeredAdapter.paint_surface([upper, lower]) == null, "Paint adapter chained across layers")
    var barriers := LayeredAdapter.barrier_surface(upper)
    _check(barriers.is_valid() and barriers.arcs.size() == 6 and barriers.span_at(41.5) == 4
        and barriers.left[-1] == upper.l1 and barriers.right[-1] == upper.r1,
        "Task 06 barrier adapter failed to subdivide the authored span or preserve its edges")


func _straight(id: StringName, layer: StringName, origin: Vector3) -> Road:
    var arcs := PackedFloat32Array()
    var left := PackedVector3Array()
    var right := PackedVector3Array()
    var normals := PackedVector3Array()
    for i in 9:
        arcs.append(i * 2.4)
        left.append(origin + Vector3(-4, 0, -arcs[-1]))
        right.append(origin + Vector3(4, 0, -arcs[-1]))
        normals.append(Vector3.UP)
    return Road.new(id, layer, arcs, left, right, normals)


func _collisions() -> void:
    var barriers := Barriers.new()
    root.add_child(barriers)
    var installed := _straight(&"road", &"upper", Vector3(0, 8, 0))
    var lower := _straight(&"road", &"lower", Vector3.ZERO)
    _check(not barriers.add_configured_segment(lower, null), "Legacy save unexpectedly opts in")
    _check(not barriers.add_configured_segment(lower, {"version": 2}), "Unknown schema unexpectedly opts in")
    _check(barriers.get_child_count() == 0, "Legacy metadata must allocate zero barriers")
    var options := {"version": 1, "segments": [
        {"id": "road", "layer": "upper", "left": "metal", "right": "concrete"},
        {"id": "road", "layer": "lower", "left": "breakable", "right": "none"}]}
    var duplicate := {"version": 1, "segments": [options.segments[0], options.segments[0]]}
    _check(not barriers.add_configured_segment(installed, duplicate), "Ambiguous track data must keep legacy behavior")
    _check(barriers.add_configured_segment(installed, options), "Upper configured segment rejected")
    _check(barriers.add_configured_segment(lower, options), "Lower configured segment rejected")
    _check(not barriers.add_configured_segment(lower, options), "Duplicate installation must be rejected")
    var batch := barriers.get_node("Breakable barrier run") as MeshInstance3D
    var intact_vertices := (batch.mesh as ArrayMesh).surface_get_array_len(0)
    _check(batch.mesh.get_surface_count() == 1, "Intact breakable panels must share one visual batch")
    await physics_frame
    var driver := CharacterBody3D.new()
    driver.collision_layer = 0
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = Vector3(1.8, 0.60, 1.0)
    driver.add_child(shape)
    root.add_child(driver)
    await physics_frame
    _check(_drive(driver, Vector3(0, 8.63, -6), Vector3(-6, 0, 0)) != null, "Metal must stop the car")
    _check(_drive(driver, Vector3(0, 8.63, -6), Vector3(6, 0, 0)) != null, "Concrete must stop the car")
    _check(_drive(driver, Vector3(0, 0.63, -6), Vector3(6, 0, 0)) == null
        and driver.position.x > 5.9, "NONE must allow a complete exit")
    var contact := _drive(driver, Vector3(0, 0.63, -6), Vector3(-6, 0, 0))
    _check(contact != null, "Intact breakable barrier must stop the car")
    if contact != null:
        var struck := contact.get_collider() as StaticBody3D
        _check(struck.get_meta("span") == 2 and struck.get_meta("layer_id") == &"lower",
            "Impact must identify exact segment span and deck")
    _check(not barriers.apply_impact(&"road", &"lower", 2, -1, 7.99), "Sub-threshold scrape broke panel")
    _check(barriers.apply_impact(&"road", &"lower", 2, -1, 8.0), "Threshold hit failed to break panel")
    _check(not barriers.apply_impact(&"road", &"lower", 2, -1, 12.0), "Repeated hit emitted another burst")
    _check(barriers.blocks(&"road", &"upper", 2, -1), "Lower hit affected upper deck")
    _check(not barriers.blocks(&"road", &"lower", 2, -1), "Destroyed analytic barrier still blocks")
    await physics_frame
    await physics_frame
    _check(_drive(driver, Vector3(0, 0.63, -6), Vector3(-6, 0, 0)) == null,
        "Destroyed panel leaves an invisible collider")
    _check((batch.mesh as ArrayMesh).surface_get_array_len(0) < intact_vertices, "Destroyed panel stayed in the visual batch")
    _check(_drive(driver, Vector3(0, 0.63, -8.4), Vector3(-6, 0, 0)) != null,
        "A destroyed panel removed its intact neighbor")
    for i in [0, 1, 3, 4, 5]:
        barriers.apply_impact(&"road", &"lower", i, -1, 12.0)
    _check(barriers.fragment_count() == 24, "Burst pool failed to saturate at 24")
    for i in 196:
        await physics_frame
    _check(barriers.fragment_count() == 0, "Pooled fragments did not expire")
    barriers.apply_impact(&"road", &"lower", 6, -1, 12.0)
    _check(barriers.fragment_count() == 8, "Expired pool slots could not be reused")
    barriers.reset_barriers()
    await physics_frame
    await physics_frame
    _check(barriers.fragment_count() == 0 and barriers.blocks(&"road", &"lower", 2, -1)
        and _drive(driver, Vector3(0, 0.63, -6), Vector3(-6, 0, 0)) != null,
        "Restart failed to restore collider and recycle all fragments")
    _check((batch.mesh as ArrayMesh).surface_get_array_len(0) == intact_vertices, "Restart failed to restore the visual batch")
    driver.queue_free()
    barriers.queue_free()


func _drive(driver: CharacterBody3D, start: Vector3, movement: Vector3) -> KinematicCollision3D:
    driver.position = start
    return driver.move_and_collide(movement)


func _recovery() -> void:
    var lab := Lab.instantiate()
    lab.driving = false
    lab.show_controls = false
    root.add_child(lab)
    lab.scorer.total = 125
    lab.scorer.chain_points = 40
    lab.scorer.in_chain = true
    lab.scorer.multiplier = 2.5
    var safe: Vector2 = lab.safe_position
    lab.model.position = safe + Vector2(0, -7)
    lab.update_departure()
    _check(lab.offroad and lab.recoveries == 0, "An ordinary offroad exit should stay driveable")
    lab.model.position = safe + Vector2(0, -14)
    lab.update_departure()
    _check(not lab.offroad and lab.recoveries == 1 and lab.model.position == safe,
        "Recovery did not restore the last road pose")
    _check(lab.scorer.total == 125 and lab.scorer.chain_points == 0.0 and lab.scorer.multiplier == 1.0,
        "Recovery should discard only the unbanked chain")
    lab.update_departure()
    _check(lab.recoveries == 1, "Recovery repeated on a safe pose")
    lab.queue_free()
