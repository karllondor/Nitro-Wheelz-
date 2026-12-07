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
var reported_drive := false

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
    sun.light_energy = 0.88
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
    hud.new_run.connect(_new_run)
    reset_car()
    print("SNOW_READY ", JSON.stringify({"arch":Engine.get_architecture_name(), "wheels":car.wheel_mounts.size(),
            "renderer":RenderingServer.get_current_rendering_method(), "voxel":snow.pristine.get_class(),
            "adapter":RenderingServer.get_video_adapter_name()}))
    if args.has("trial") or args.has("capture") or args.has("check"):
        trial = TRIAL.new()
        add_child(trial)
        trial.start(self)

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B and trial == null:
        hud.start_selected(true)
        get_viewport().set_input_as_handled()

func _new_run(spacing: float, method: String, with_collision: bool, measure: bool) -> void:
    if trial != null:
        return
    var width := snow.tyre_width
    snow.free()
    snow = LAYER.new()
    add_child(snow)
    snow.setup(spacing, method, with_collision, width)
    wheel_count.fill(0)
    reported_drive = false
    reset_car()
    if measure:
        print("SNOW_BENCH_START ", JSON.stringify({"cell":spacing, "method":method}))
        args = {"menu_trial":true, "out":"user://snow-benchmark-%d.json" % int(Time.get_unix_time_from_system())}
        trial = TRIAL.new()
        add_child(trial)
        trial.start(self)

func finish_menu_trial(r: Dictionary) -> void:
    var times := PackedInt64Array(r.frame_us)
    times.sort()
    var latency := PackedInt64Array(r.edit_to_post_draw_us)
    latency.sort()
    var p95 := times[ceili(0.95 * times.size()) - 1] / 1000.0
    var p95_draw := latency[ceili(0.95 * latency.size()) - 1] / 1000.0 if not latency.is_empty() else 0.0
    var fps: float = r.frames / r.wall_s
    hud.result.text = "%.1f FPS  ·  p95 %.1f ms\nEdycja → koniec klatki p95 %.1f ms" % [fps, p95, p95_draw]
    hud.result.show()
    hud.show()
    print("SNOW_ANDROID_RESULT ", JSON.stringify({"arch":Engine.get_architecture_name(), "cell":snow.cell,
            "method":snow.method, "wheels":Array(wheel_count), "frames":r.frames, "rebuilds":r.rebuilds,
            "deposits":r.deposits, "cuts":r.cuts, "fps":fps, "frame_p95_ms":p95, "draw_p95_ms":p95_draw,
            "file":args.out}))
    snow.record = false
    var completed: Node = trial
    trial = null
    completed.queue_free()
    reset_car()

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
    if not reported_drive and Array(wheel_count).min() > 4 and snow.updates > 0:
        reported_drive = true
        print("SNOW_DRIVE ", JSON.stringify({"wheels":Array(wheel_count), "mesh_updates":snow.updates, "tiles":snow.volumes.size()}))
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
