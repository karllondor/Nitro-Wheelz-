extends SceneTree
## Issue #109 A86 Godot evidence (developer tool, needs a display; NOT in run_godot_checks.sh):
##   OUT_DIR=/abs/dir xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_a86.gd
## The real race car nodes (CARS.make + car_lamps.gd, the same code the race uses) in a dark studio:
##  * <id>_day.png            lamps off (KITSUNE pop-ups closed); <id>_paint_<name>.png repaints;
##  * <id>_front_close.png / <id>_rear_close.png   close-ups (race body, day);
##  * <id>_night_front.png    NIGHT preset: main beams + fogs (KITSUNE pop-ups opened by the car);
##  * <id>_popup_<n>.png      KITSUNE only: pop-ups part-way (0 / 0.5 / 1), beams still dark until open;
##  * <id>_night_rear.png     tail lamps at position level;  <id>_brake.png brake;  <id>_reverse.png reverse;
##  * <id>_steer.png          front wheels steered 25 degrees, from above.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const LAMPS = preload("res://scripts/lighting/car_lamps.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const IDS: Array[String] = ["a86_kitsune", "a86_kaiju"]

var out_dir := "user://a86/"
var cam: Camera3D
var env: Environment

func _initialize() -> void:
    call_deferred("_run")

func _frames(n: int) -> void:
    for i in range(n):
        await process_frame

func _shot(name: String) -> void:
    await _frames(4)
    root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
    print("CAPTURE ", name)

func _studio() -> Node3D:
    var world := Node3D.new()
    root.add_child(world)
    env = Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.05, 0.05, 0.07)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.5, 0.52, 0.6)
    env.ambient_light_energy = 0.35
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    var we := WorldEnvironment.new()
    we.environment = env
    world.add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
    sun.light_energy = 0.55
    sun.shadow_enabled = true
    world.add_child(sun)
    var floor_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(60.0, 60.0)
    floor_mesh.mesh = plane
    var fm := StandardMaterial3D.new()
    fm.albedo_color = Color(0.16, 0.16, 0.17)
    fm.roughness = 0.85
    floor_mesh.material_override = fm
    world.add_child(floor_mesh)
    cam = Camera3D.new()
    cam.fov = 40.0
    world.add_child(cam)
    cam.current = true
    return world

func _look(from: Vector3, at: Vector3) -> void:
    cam.position = from
    cam.look_at(at, Vector3.UP)

func _run() -> void:
    var env_dir := OS.get_environment("OUT_DIR")
    if env_dir != "":
        out_dir = env_dir
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("user://") else out_dir)
    if out_dir.begins_with("user://"):
        out_dir = ProjectSettings.globalize_path(out_dir)
    var world := _studio()
    for id in IDS:
        var car: NitroGlbCar = CARS.make(id)
        world.add_child(car)
        var lamps = LAMPS.new()
        lamps.setup(car, id)
        lamps.set_reflection(1.0)
        await _frames(2)
        var front := Vector3(-4.2, 1.5, -6.2)
        var rear := Vector3(4.0, 1.6, 6.4)
        var mid := Vector3(0.0, 0.6, 0.0)
        lamps.set_local(TIME.Preset.DAY, false, false)
        car.set_motion(0.0, 0.0, 1.0 / 60.0)
        _look(front, mid)
        await _shot(id + "_day")
        # paint change on the textured body (the garage's PAINT button does the same)
        var prof: Dictionary = CARS.profile(id)
        var sig: Dictionary = car.cosmetic.duplicate()
        for p in [1, 3]:
            var paint: Dictionary = (prof["cosmetics"]["paints"] as Array)[p]
            var choice := sig.duplicate()
            choice["paint_color_hex"] = paint["hex"]
            choice["paint_finish"] = paint["finish"]
            car.apply_paint(choice)
            await _shot("%s_paint_%s" % [id, str(paint["name"]).to_lower().replace(" ", "_")])
        car.apply_paint(sig)
        # close-ups of the front corner and the rear lamps
        _look(Vector3(-2.3, 1.15, -4.0), Vector3(-0.3, 0.55, -1.6))
        await _shot(id + "_front_close")
        _look(Vector3(2.0, 1.2, 4.0), Vector3(0.3, 0.65, 1.7))
        await _shot(id + "_rear_close")
        lamps.set_local(TIME.Preset.NIGHT, false, false)
        if car.has_popups():
            for f in [0.0, 0.5, 1.0]:
                car.set_popups(f)
                _look(Vector3(-2.2, 1.6, -4.4), Vector3(0.0, 0.7, -1.6))
                await _shot("%s_popup_%d" % [id, int(f * 100.0)])
        for i in 60:
            car.set_motion(0.0, 0.0, 1.0 / 60.0)
        _look(front, mid)
        await _shot(id + "_night_front")
        _look(rear, mid)
        await _shot(id + "_night_rear")
        lamps.set_local(TIME.Preset.NIGHT, true, false)
        await _shot(id + "_brake")
        lamps.set_local(TIME.Preset.NIGHT, false, false)
        car.set_motion(0.0, -2.0, 1.0 / 60.0)
        await _shot(id + "_reverse")
        car.set_motion(0.0, 0.0, 1.0 / 60.0)
        lamps.set_local(TIME.Preset.DAY, false, false)
        for i in 60:
            car.set_motion(0.0, 0.0, 1.0 / 60.0)
        car.set_motion(deg_to_rad(25.0), 0.0, 1.0 / 60.0)
        _look(Vector3(0.0, 7.5, -0.01), mid)
        await _shot(id + "_steer")
        car.set_motion(0.0, 0.0, 1.0 / 60.0)
        car.queue_free()
        await _frames(2)
    quit(0)
