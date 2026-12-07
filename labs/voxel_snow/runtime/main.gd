extends Node3D
const PARK = preload("res://scripts/park/park_track.gd")
const CONES = preload("res://scripts/park/park_cones.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const LAYER = preload("res://lab/snow_layer.gd")
const SPRAY = preload("res://lab/wheel_spray.gd")
const HUD = preload("res://lab/hud.gd")
const TRIAL = preload("res://lab/trial.gd")
const SPAWN := Vector2(0, 47)
const COURSE_X := 8.5
const COURSE_Z := 10.0

var model := DRIVE.new()
var car: NitroGlbCar
var park := PARK.new()
var cones := CONES.new()
var snow := LAYER.new()
var camera := Camera3D.new()
var hud := HUD.new()
var previous := PackedVector2Array()
var spray: Array[Node3D] = []
var chase := true
var trial
var wheel_count := PackedInt32Array([0, 0, 0, 0])
var args := {}
var hud_clock := 0.0

func _ready() -> void:
    for arg in OS.get_cmdline_user_args():
        var pair := arg.trim_prefix("--").split("=", true, 1)
        args[pair[0]] = pair[1] if pair.size() == 2 else "true"
    var spacing := float(args.get("cell", "0.08"))
    var method := str(args.get("method", "frame"))
    if not spacing in [0.04, 0.08, 0.16] or not method in ["frame", "wheel"]:
        push_error("Expected cell 0.04/0.08/0.16 and method frame/wheel")
        get_tree().quit(2)
        return
    add_child(park)
    var sun := park.get_node("Moonlight") as DirectionalLight3D
    sun.rotation_degrees = Vector3(-32, -48, 0)
    sun.light_energy = 1.18
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 45
    var guide: Array[Dictionary] = []
    for i in 12:
        var a := TAU * i / 12.0
        for offset: float in [-1.8, 1.8]:
            var p := LAYER.CENTRE + Vector2(cos(a) * (COURSE_X + offset), sin(a) * (COURSE_Z + offset))
            guide.append({"pos":p, "group":"snow_loop"})
    add_child(cones)
    cones.build(guide)
    var factory := CARS.factory_model("red")
    car = NitroGlbCar.new().setup("red", {"model":factory.model}, factory.look)
    add_child(car)
    CARS.configure_model(model, "red")
    var tyre: Dictionary = NitroCarCosmetics.wheels()[factory.look.wheel_asset_id]
    add_child(snow)
    snow.setup(spacing, method, args.has("collision"), float(tyre.tyre_width_m))
    for _hub in car.wheel_mounts:
        var effect := SPRAY.new()
        add_child(effect)
        spray.append(effect)
    add_child(camera)
    camera.current = true
    camera.fov = 56
    add_child(hud)
    hud.setup()
    hud.reset_car.connect(reset_car)
    hud.change_camera.connect(func(): chase = not chase)
    reset_car()
    if args.has("trial") or args.has("capture") or args.has("check"):
        trial = TRIAL.new()
        add_child(trial)
        trial.start(self)

func reset_car() -> void:
    model.reset(SPAWN, 0.0)
    previous.clear()
    _pose(0.0)
    _camera(1.0, true)

func _physics_process(dt: float) -> void:
    if trial != null:
        return
    drive(dt)

func drive(dt: float) -> void:
    if Input.is_action_just_pressed("race_restart"):
        reset_car()
    if Input.is_action_just_pressed("camera_toggle"):
        chase = not chase
    model.step(dt, Input.get_axis("steer_left", "steer_right"), Input.get_action_strength("throttle"),
            Input.get_action_strength("brake"), Input.get_action_strength("handbrake"))
    var hit: Dictionary = park.resolve_body(model.position, model.heading, model.velocity)
    if hit.hit:
        model.position = hit.position
        model.velocity = hit.velocity
    _pose(dt)
    cones.step(dt, model.position, model.heading, model.velocity, 2.08, 0.955)

func _pose(dt: float) -> void:
    car.position = Vector3(model.position.x, LAYER.PAVING, model.position.y)
    car.rotation.y = -model.heading
    car.set_motion(model.steering_angle, model.signed_forward_speed_mps(), dt)
    var fresh := PackedVector2Array()
    for i in car.wheel_mounts.size():
        var hub: Node3D = car.wheel_mounts[i]
        var p := Vector2(hub.global_position.x, hub.global_position.z)
        fresh.append(p)
        if previous.size() != car.wheel_mounts.size() or dt <= 0.0:
            continue
        var travel := (p - previous[i]) / dt
        var axis := model.right().rotated(model.steering_angle if i < 2 else 0.0)
        var slip := clampf(travel.dot(axis) / maxf(2.5, travel.length() * 0.5), -1, 1)
        var before := snow.cuts
        snow.stamp(previous[i], p, axis, slip)
        var removed := snow.cuts > before
        if removed:
            wheel_count[i] += 1
        spray[i].update(Vector3(p.x, LAYER.PAVING + LAYER.FRESH, p.y), travel, slip, removed)
    previous = fresh

func _process(dt: float) -> void:
    if trial != null:
        return
    snow.flush()
    _camera(dt)
    hud_clock += dt
    if hud_clock >= 0.15:
        hud.status.text = "%d km/h    ·    %d mm    ·    %d FPS" % [model.speed_kmh(), snow.cell * 1000, Engine.get_frames_per_second()]
        hud_clock = 0

func _camera(dt: float, snap := false) -> void:
    var at := car.position
    var forward := Vector3(model.forward().x, 0, model.forward().y)
    var target := at - forward * 6.6 + Vector3.UP * 3.65 if chase else at + Vector3(0, 14, 5.5)
    camera.position = target if snap else camera.position.lerp(target, 1.0 - exp(-dt * 9))
    camera.look_at(at + forward * (1.5 if chase else 0.0))
