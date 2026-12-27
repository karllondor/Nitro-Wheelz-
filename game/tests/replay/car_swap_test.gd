extends SceneTree
## Run after recording_test in a disposable profile. A complete lap around
## the catalog returns to the same drawable car before comparing allocations.
const Studio = preload("res://scenes/replay/studio.tscn")
const Store = preload("res://scripts/replay/replay_store.gd")
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
const Take = preload("res://scripts/replay/replay_take.gd")
const Drone = preload("res://scripts/replay/replay_drone.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)

func _run() -> void:
    var take := Store.read(Store.LAST)
    if not take:
        push_error("Run recording_test in this profile first")
        quit(1)
        return
    var captures := OS.get_environment("REPLAY_SWAP_CAPTURE_DIR")
    if not captures.is_empty():
        NitroDevSettings.set_render_quality(9)
    var studio := Studio.instantiate()
    studio.current_take = take
    root.add_child(studio)
    await create_timer(0.35).timeout
    studio.seek(5.0)
    studio.rate = 0.5
    var stage = studio.stage
    stage.director.mode = stage.director.DRONE
    stage.director.frame(studio.seconds,stage.row)
    var pose: Transform3D = stage.car_pose()
    var eye: Transform3D = stage.camera.global_transform
    var original_meta := take.meta.duplicate(true)
    var original_bytes := FileAccess.get_sha256(Store.DIR.path_join(Store.LAST))
    var warm := {}
    var max_contact_error := 0.0
    for cycle in 5:
        for i in Cars.ORDER.size():
            var previous: WeakRef = weakref(stage.car)
            studio.cycle_car()
            check(previous.get_ref() == null,"Outgoing model released")
            check(stage.car_pose().is_equal_approx(pose) and stage.camera.global_transform.is_equal_approx(eye)
                and stage.director.mode == stage.director.DRONE and studio.seconds == 5.0 and studio.rate == 0.5, "Recorded line, clock and shot")
            check(stage.audio.synth.layout == Cars.engine(stage.variant).layout, "Synth uses selected profile")
            if cycle == 0:
                var clearance := _mesh_contact(stage)
                max_contact_error = maxf(max_contact_error,clearance)
                check(clearance < 0.006, "Rendered tyre contact "+stage.variant+" error m="+str(clearance))
                if not captures.is_empty() and DisplayServer.get_name() != "headless":
                    studio.bar.hide()
                    var cam: Camera3D = stage.camera
                    var fov := cam.fov
                    cam.fov = 58.0
                    cam.look_at_from_position(stage.car.to_global(Vector3(-3.5,1.5,5.8)),
                        stage.car.to_global(Vector3(0,0.6,0)),Vector3.UP)
                    await RenderingServer.frame_post_draw
                    root.get_texture().get_image().save_png(captures.path_join("car-"+stage.variant+".png"))
                    cam.global_transform = eye
                    cam.fov = fov
                    studio.bar.show()
            await process_frame
        await process_frame
        var usage := {"nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
            "resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
            "scenes":NitroGlbCar._scenes.size(),"materials":NitroGlbCar._converted.size(),
            "video":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
            "heap":OS.get_static_memory_usage()}
        print("SWAP round=",cycle+1," ",usage)
        if cycle == 1:
            warm = usage
        elif cycle > 1:
            for key in ["nodes","resources","scenes","materials"]:
                check(usage[key] == warm[key], "Warm "+key+" plateau")
            check(usage.video <= warm.video + 1024*1024 and usage.heap <= warm.heap + 256*1024,"Warm render/heap budget")
    check(take.meta == original_meta and FileAccess.get_sha256(Store.DIR.path_join(Store.LAST)) == original_bytes,
        "Recorded metadata and saved file remain byte-identical")
    _obstructions(studio)
    var ramp := NitroDriftTrack.new()
    ramp.with_environment = false
    ramp.build_from_samples([Vector2(0,-50),Vector2.ZERO,Vector2(0,50)],8,false,"contact-ramp",false, PackedFloat32Array([-6,0,6]))
    stage.car.position = Vector3.ZERO
    stage.car.rotation = Vector3(-0.10,0.40,0.05)
    var sprung: Transform3D = stage.car.transform
    stage.ground.fit(ramp)
    var slope := Plane(Vector3(0,1,-0.12).normalized(),Vector3.UP*ramp.ASPHALT_HEIGHT)
    var grade_error := _mesh_contact(stage,slope)
    check(grade_error < 0.006 and stage.car.transform == sprung,"Tyres meet a 12% grade with body pitch and roll")
    print("GRADE mesh-plane error m=",grade_error)
    ramp.free()
    _flight()
    studio._close()
    await process_frame
    await process_frame
    print("CONTACT maximum mesh-plane error m=",max_contact_error)
    if failures == 0:
        print("PASS: 35 replay swaps, measured tyre vertices, stable library and signed flight")
    quit(1 if failures else 0)

func _obstructions(studio) -> void:
    var stage = studio.stage
    var director = stage.director
    var focus: Vector3 = stage.car_pose() * Vector3(0,0.95,0)
    var trailer: Vector3 = stage.camera.global_position
    var halfway := focus.lerp(trailer,0.5)
    for kind in ["Concrete barrier", "Bridge deck", "Trees"]:
        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE * 1.5
        var obstacle: GeometryInstance3D
        if kind == "Trees":
            if DisplayServer.get_name() == "headless":
                continue # Dummy does not retain readable MultiMesh transforms.
            var batch := MultiMeshInstance3D.new()
            batch.multimesh = MultiMesh.new()
            batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
            batch.multimesh.mesh = mesh
            batch.multimesh.instance_count = 1
            batch.multimesh.set_instance_transform(0,Transform3D(Basis.IDENTITY,halfway))
            obstacle = batch
        else:
            var solid := MeshInstance3D.new()
            solid.mesh = mesh
            solid.position = halfway
            obstacle = solid
        obstacle.name = kind
        stage.track.add_child(obstacle)
        director.sight.build(stage.track)
        director.frame(studio.seconds,stage.row)
        var new_eye: Vector3 = stage.camera.global_position
        check(not director.sight.clear(focus,trailer) and director.sight.clear(focus,new_eye)
            and new_eye.distance_to(focus) < halfway.distance_to(focus),kind+" shortens the FPV flight")
        obstacle.free()
    director.sight.build(stage.track)

func _mesh_contact(stage, road := Plane(Vector3.UP,NitroDriftTrack.ASPHALT_HEIGHT)) -> float:
    # Read actual transformed LOD0 vertices, independent of the fitted envelope.

    var max_error := 0.0
    for wheel in stage.ground.wheels:
        var bottom := INF
        for mesh: MeshInstance3D in wheel.find_children("*","MeshInstance3D",true,false):
            if not mesh.visible or mesh.visibility_range_begin > 0 or not mesh.mesh:
                continue
            for s in mesh.mesh.get_surface_count():
                var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
                for v in vertices:
                    bottom = minf(bottom,road.distance_to(mesh.global_transform*v))
        max_error = maxf(max_error,absf(bottom))
    return max_error

func _flight() -> void:
    var take := Take.new()
    var pos := Vector3.ZERO
    for tick in range(361):
        var t := tick / 30.0
        var row := PackedFloat32Array()
        row.resize(Take.WIDTH)
        row[Take.T] = t
        row[Take.QW] = 1
        var phase := floori(t / 2.0)
        var drift := 34.0 if phase == 1 else (-34.0 if phase == 3 else 0.0)
        var velocity := Vector3(sin(deg_to_rad(drift)),0,-cos(deg_to_rad(drift)))*10
        if phase == 4:
            velocity = Vector3.ZERO
        if phase >= 5:
            velocity = Vector3.BACK*8
        pos += velocity/30
        row[Take.X] = pos.x
        row[Take.Z] = pos.z
        row[Take.DRIFT] = drift
        take.frames.append_array(row)
    var flight := Drone.new()
    flight.plan(take)
    check(flight.offsets[115].x < -4 and flight.offsets[235].x > 4,"Outside of both signed slides")
    check(absf(flight.offsets[175].x-flight.offsets[0].x) < 1.0,"Returns to the REF 06 neutral offset after straightening")
    var front := Drone.new()
    front.plan(take, true)
    check(front.offsets[115].x < front.offsets[0].x-2.0 and front.offsets[235].x > front.offsets[0].x+3.0,
        "Front Drone responds to both drift signs")
    check(front.offsets[359].z < 0.0,"Front Drone keeps the car's nose in view while reversing")
    check(flight.offsets[359].z < 0,"Looks into reverse travel")
    for tick in range(1,361):
        check(flight.offsets[tick].is_finite() and flight.offsets[tick].distance_to(flight.offsets[tick-1]) < 1.0,
            "Continuous flight through stop and direction change")
