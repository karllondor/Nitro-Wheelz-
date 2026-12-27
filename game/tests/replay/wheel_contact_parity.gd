extends SceneTree
## Optional native captures. A flat portion of the shipped Oval supplies an
## independent, known road plane for the live and saved geometry of every car.
const Race = preload("res://scenes/race.tscn")
const Stage = preload("res://scripts/replay/replay_stage.gd")
const Store = preload("res://scripts/replay/replay_store.gd")
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
const ROAD_Y := 0.05
var failures := 0
var folder := OS.get_environment("REPLAY_CONTACT_DIR")
var baseline := OS.get_environment("REPLAY_CONTACT_BASELINE") == "1"

func _initialize() -> void:
    call_deferred("_run")

func _bottoms(car: Node3D) -> PackedFloat32Array:
    var heights := PackedFloat32Array()
    for wheel: Node3D in car.rolling_wheels:
        var bottom := INF
        for mesh: MeshInstance3D in wheel.find_children("*","MeshInstance3D",true,false):
            if not mesh.is_visible_in_tree() or not mesh.mesh or mesh.visibility_range_begin > 0:
                continue
            for surface in mesh.mesh.get_surface_count():
                for vertex: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
                    bottom = minf(bottom,(mesh.global_transform * vertex).y - ROAD_Y)
        heights.append(bottom)
    return heights

func _capture(name: String) -> void:
    if folder.is_empty():
        return
    await RenderingServer.frame_post_draw
    if root.get_texture().get_image().save_png(folder.path_join(name+".png")) != OK:
        failures += 1

func _run() -> void:
    if not Store.saved().is_empty() or FileAccess.file_exists(Store.DIR.path_join(Store.LAST)):
        push_error("Use a fresh disposable profile for the contact comparison")
        quit(1)
        return
    if not folder.is_empty():
        if DisplayServer.get_name() == "headless" or DirAccess.dir_exists_absolute(folder):
            push_error("Choose a new directory and a native display for the source frames")
            quit(1)
            return
        DirAccess.make_dir_recursive_absolute(folder)
        NitroDevSettings.set_render_quality(9)
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    ProjectSettings.set_setting("nitro/selected_time_of_day",1)
    for id in Cars.ORDER:
        ProjectSettings.set_setting("nitro/car_variant",id)
        var race = Race.instantiate()
        root.add_child(race)
        race.set_physics_process(false)
        race.set_process(false)
        for child in race.get_children():
            if child is CanvasLayer:
                child.hide()
        Input.action_press("throttle",0.82)
        for tick in 180:
            race._physics_process(1.0/120)
        Input.action_release("throttle")
        var car: Node3D = race.car_root
        var cam := Camera3D.new()
        race.add_child(cam)
        cam.current = true
        cam.fov = 52
        cam.look_at_from_position(car.to_global(Vector3(-4.5,0.78,2.2)),car.to_global(Vector3(0,0.38,0.2)),Vector3.UP)
        race.race_environment.fit_shadows(cam,root.get_visible_rect().size.aspect(),83.5,0.0)
        var live := _bottoms(car)
        await _capture(id+"-live")
        var file := Store.save(race.replay_recorder.take)
        var disk = Store.read(file)
        if not disk or disk.meta.car != id:
            push_error("Failed to reload recorded car "+id)
            quit(1)
            return
        var live_pose := car.global_transform
        car.hide()
        race.skid_node.hide()
        var stage := Stage.new()
        race.add_child(stage)
        stage.setup(disk,race.track,race.race_environment)
        stage.display(disk.duration(),true)
        stage.camera.global_transform = cam.global_transform
        stage.camera.fov = cam.fov
        stage.environment.fit_shadows(stage.camera,root.get_visible_rect().size.aspect(),83.5,0.0)
        var playback := _bottoms(stage.car)
        await _capture(id+"-replay")
        print("CONTACT ",id," t=",disk.duration()," live_m=",live," replay_m=",playback)
        if not live_pose.is_equal_approx(stage.car.global_transform) or live.size()!=4 or playback.size()!=4:
            failures += 1
        for i in live.size():
            if not is_finite(live[i]) or not is_finite(playback[i]) or absf(live[i]-playback[i]) > 0.002:
                failures += 1
            if not baseline and maxf(absf(live[i]),absf(playback[i])) > 0.002:
                failures += 1
        race.free()
        await process_frame
    print("PASS: seven live and saved wheel-contact comparisons" if failures == 0 else "FAIL: wheel-contact comparisons "+str(failures))
    quit(0 if failures == 0 else 1)
