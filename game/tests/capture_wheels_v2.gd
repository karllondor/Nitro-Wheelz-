extends SceneTree
## Wheel Factory 2.0 Godot evidence (developer tool, needs a display):
##   OUT_DIR=/abs/dir xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_wheels_v2.gd
## Puts the E30 factory car (any NitroGlbCar works) in a plain studio and writes:
##  * <design>_car.png: the car in showroom mode (HQ wheels), three-quarter view;
##  * <design>_rot_<0..4>.png: close-up of the front-right wheel while it rolls
##    through one period of its face in quarter steps (the caliper on the
##    upright stays put; the face of the last frame matches the first);
##  * <design>_steer.png: front wheels steered 25 degrees (caliper follows);
##  * lod_<lod>.png: the same wheel drawn at each LOD from the same camera (race
##    car mode) and lod_switch.txt with the LOD visible at 10 / 25 / 45 / 80 m.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const DESIGNS: Array[String] = ["wheel_tri03_crimson", "wheel_mesh_cyan", "wheel_five05_silver", "wheel_five05_black"]
## Rotation period of each face (TRI: spokes 120 deg, its 4 lugs repeat every 90 deg; MESH: lattice
## 15 deg and lugs 90 deg; FIVE: spokes and lugs 72 deg): the spokes of the last frame match the first.
const PERIOD := {"wheel_tri03_crimson": 120.0, "wheel_mesh_cyan": 90.0, "wheel_five05_silver": 72.0, "wheel_five05_black": 72.0}

var out_dir := "user://wheels_v2/"
var cam: Camera3D

func _initialize() -> void:
    call_deferred("_run")

func _frames(n: int) -> void:
    for i in range(n):
        await process_frame

func _shot(name: String) -> void:
    await _frames(4)
    var img: Image = root.get_viewport().get_texture().get_image()
    img.save_png(out_dir.path_join(name + ".png"))
    print("CAPTURE ", name)

func _studio() -> Node3D:
    var world := Node3D.new()
    root.add_child(world)
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.13, 0.135, 0.15)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55, 0.57, 0.62)
    env.ambient_light_energy = 0.55
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    var we := WorldEnvironment.new()
    we.environment = env
    world.add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    world.add_child(sun)
    var fill := DirectionalLight3D.new()
    fill.rotation_degrees = Vector3(-20.0, 200.0, 0.0)
    fill.light_energy = 0.35
    world.add_child(fill)
    var floor_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(40.0, 40.0)
    floor_mesh.mesh = plane
    var fm := StandardMaterial3D.new()
    fm.albedo_color = Color(0.20, 0.205, 0.215)
    fm.roughness = 0.8
    floor_mesh.material_override = fm
    world.add_child(floor_mesh)
    cam = Camera3D.new()
    world.add_child(cam)
    cam.current = true
    return world

func _front_right(car: NitroGlbCar) -> Node3D:
    for roll in car.rolling_wheels:
        var p := car.to_local(roll.global_position)
        if p.x > 0.0 and p.z < 0.0:
            return roll
    return car.rolling_wheels[0]

func _run() -> void:
    var env_dir := OS.get_environment("OUT_DIR")
    if env_dir != "":
        out_dir = env_dir
    DirAccess.make_dir_recursive_absolute(out_dir)
    var world := _studio()
    var car: NitroGlbCar = CARS.make("e30") as NitroGlbCar
    car.showroom = true
    world.add_child(car)
    await _frames(2)
    var choice: Dictionary = car.cosmetic.duplicate()
    for id in DESIGNS:
        choice["wheel_asset_id"] = id
        car.apply_wheels(choice)
        await _frames(2)
        cam.fov = 32.0
        cam.position = Vector3(4.6, 1.55, -4.4)
        cam.look_at(Vector3(0.0, 0.45, 0.0))
        await _shot("%s_car" % id)
        var roll := _front_right(car)
        var hub := roll.global_position
        cam.fov = 24.0
        cam.position = hub + Vector3(1.55, 0.22, -0.42)
        cam.look_at(hub + Vector3(0.0, 0.0, 0.03))
        for q in range(5):
            var deg: float = float(PERIOD[id]) * q / 4.0
            for r in car.rolling_wheels:
                r.rotation.x = -deg_to_rad(deg)
            await _shot("%s_rot_%d" % [id, q])
        for r in car.rolling_wheels:
            r.rotation.x = 0.0
        car.set_motion(0.45, 0.0, 0.0)
        cam.fov = 30.0
        cam.position = hub + Vector3(2.2, 0.55, -1.6)
        cam.look_at(hub)
        await _shot("%s_steer" % id)
        car.set_motion(0.0, 0.0, 0.0)
    # LOD strip: race mode, same camera, each LOD forced visible in turn
    car.showroom = false
    choice["wheel_asset_id"] = DESIGNS[0]
    car.apply_wheels(choice)
    await _frames(2)
    var roll0 := _front_right(car)
    var hub0 := roll0.global_position
    cam.fov = 24.0
    cam.position = hub0 + Vector3(1.55, 0.22, -0.42)
    cam.look_at(hub0 + Vector3(0.0, 0.0, 0.03))
    var report := PackedStringArray()
    for lod in ["HQ", "LOD0", "LOD1", "LOD2"]:
        for r in car.rolling_wheels:
            for m in r.find_children("Wheel_*", "MeshInstance3D", true, false):
                var mi := m as MeshInstance3D
                mi.visible = str(mi.name) == "Wheel_" + lod
                mi.visibility_range_begin = 0.0
                mi.visibility_range_end = 0.0
        await _shot("lod_%s" % lod)
    # restore the race ranges and report which LOD is drawn at a distance
    car.apply_wheels(choice)
    await _frames(2)
    var l0: MeshInstance3D = _front_right(car).find_child("Wheel_LOD0", true, false)
    var l1: MeshInstance3D = _front_right(car).find_child("Wheel_LOD1", true, false)
    var l2: MeshInstance3D = _front_right(car).find_child("Wheel_LOD2", true, false)
    for d in [10.0, 25.0, 45.0, 80.0]:
        var shown := "LOD0" if d < l0.visibility_range_end else ("LOD1" if d < l1.visibility_range_end else "LOD2")
        report.append("%.0f m: %s (LOD0 < %.0f m, LOD1 < %.0f m, LOD2 from %.0f m)" % [d, shown,
            l0.visibility_range_end, l1.visibility_range_end, l2.visibility_range_begin])
    var f := FileAccess.open(out_dir.path_join("lod_switch.txt"), FileAccess.WRITE)
    f.store_string("\n".join(report) + "\n")
    f.close()
    print("PASS: captured Wheel Factory 2.0 evidence into ", out_dir)
    quit(0)
