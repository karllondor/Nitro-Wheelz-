extends Node3D
const Adapter = preload("track_adapter.gd")
const World = preload("crossover_world.gd")
const Run = preload("checkpoint_run.gd")
const Drive = preload("res://scripts/driving/drive_model.gd")
const Lada = preload("res://scripts/vehicles/lada_lowpoly.gd")
const Lamps = preload("res://scripts/lighting/car_lamps.gd")
const TimeOfDay = preload("res://scripts/lighting/time_of_day.gd")
const Judge = preload("res://scripts/events/event_judge.gd")
const Scorer = preload("res://scripts/race/drift_scorer.gd")
const Touch = preload("res://scripts/ui/race_touch.gd")
const Navigation = preload("res://scripts/ui/lab_navigation.gd")
const Season = preload("res://scripts/winter/season.gd")
const WinterWorld = preload("res://scripts/winter/winter_world.gd")
const SnowFX = preload("res://scripts/winter/winter_fx.gd")
const SnowPass = preload("res://scripts/winter/snow_pass.gd")
const SnowDrive = preload("res://scripts/winter/surface_drive.gd")
const Lighting = preload("res://scripts/lighting/race_environment.gd")
const FIXTURE := "res://scripts/world/multilevel/crossover.json"
const GATES := [["west-abutment", 0.0], ["high-deck", 0.5], ["stone-bore", 0.5],
    ["low-pass", 0.5], ["west-rise", 0.5]]

var adapter := Adapter.new()
var run := Run.new()
var model := Drive.new()
var scorer := Scorer.new()
var judge := Judge.new()
var judge_course := {}
var car := Lada.new()
var lamps := Lamps.new()
var body := CharacterBody3D.new()
var camera := Camera3D.new()
var world := World.new()
var status := Label.new()
var touch: NitroRaceTouch
var navigation: Navigation
## Capture/test tools can exercise the mobile controls on a desktop viewport.
var force_touch_controls := false
var contact := {}
var winter: WinterWorld
var snow_pass: SnowPass
var snow_fx: SnowFX
var snow_time := 0.0
var snow_tier := 1
var preset := TimeOfDay.Preset.DAY
var impact := 0.0
var high_camera := false
var structures := true
var _hud_clock := 0.0

func _ready() -> void:
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
    if adapter.configure(data) != OK:
        push_error(adapter.error)
        set_physics_process(false)
        return
    if Season.selected() == Season.Id.WINTER:
        winter = WinterWorld.new()
        model = SnowDrive.new()
        world.winter = true
        preset = TimeOfDay.selected()
        snow_tier = int(Lighting.quality_settings(get_viewport()).get("resolved_id",1))
    add_child(world)
    world.build(adapter.route, structures)
    var sky := WorldEnvironment.new()
    sky.environment = Environment.new()
    sky.environment.background_mode = Environment.BG_SKY
    sky.environment.sky = Sky.new()
    sky.environment.sky.sky_material = ProceduralSkyMaterial.new()
    sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    sky.environment.ambient_light_color = Color("#e0e6ee")
    sky.environment.ambient_light_energy = 0.43
    add_child(sky)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-45, -36, 0)
    sun.shadow_enabled = true
    add_child(sun)
    body.collision_layer = 0
    body.collision_mask = Adapter.SOLID_MASK
    var shape := BoxShape3D.new()
    shape.size = Vector3(2.1, 1.48, 4.6)
    var hull := CollisionShape3D.new()
    hull.shape = shape
    hull.position.y = 0.87
    body.add_child(hull)
    add_child(body)
    body.add_child(car)
    car.scale = Vector3.ONE * 1.15
    lamps.setup(car, "red")
    lamps.mode = Lamps.Mode.ON
    if winter != null:
        winter.bind(world,[])
        var look: Dictionary = Lighting.LOOKS[preset]
        sun.rotation_degrees = Lighting.DAY_SUN_ROTATION if preset == TimeOfDay.Preset.DAY else Vector3(look.angle.x,look.angle.y,0)
        sun.light_energy = Lighting.DAY_SUN_ENERGY if preset == TimeOfDay.Preset.DAY else look.energy
        winter.grade(sky.environment,sun,preset)
        snow_fx = SnowFX.new()
        add_child(snow_fx)
        snow_fx.setup(winter,snow_tier)
        snow_pass = SnowPass.new(car,world,winter,model as SnowDrive,snow_fx)
    add_child(camera)
    camera.current = true
    camera.near = 0.12
    camera.fov = 67
    var hud := CanvasLayer.new()
    add_child(hud)
    hud.add_child(status)
    status.position = Vector2(14, 12)
    status.add_theme_constant_override("outline_size", 4)
    if force_touch_controls or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
        touch = Touch.new()
        hud.add_child(touch)
        touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        touch.camera_requested.connect(func(): high_camera = not high_camera)
        touch.pause_requested.connect(func(): restart(run.direction > 0))
    navigation = Navigation.new()
    navigation.status_label = status
    add_child(navigation)
    restart(false)

func restart(reverse: bool) -> void:
    if winter != null:
        winter.snow_map.reset()
        snow_fx.clear_spray()
        snow_time = 0.0
    run.start(adapter.route, GATES, reverse)
    scorer.reset()
    judge = Judge.new()
    var zones: Array[Dictionary] = []
    for id in ["high-deck", "low-pass"]:
        var zone_frame := adapter.route.frame(id, 0.5)
        var middle: float = adapter.race_info(zone_frame, run.direction).progress * adapter.route.length_m
        zones.append({"id": id, "kind": "CLIP", "a": middle - 6.0, "b": middle + 6.0,
            "turn": -1, "d": 3.5, "band": 1.5, "pace": 8.0})
    zones.sort_custom(func(a, b): return a.a < b.a)
    judge_course = {"length_metres": adapter.route.length_m, "event_mode": "club",
        "event_layout": {"zones": zones}, "body_half_length": 2.3, "body_half_width": 1.05}
    place(run.last, run.direction)
    _update_hud()

func place(sample: Dictionary, direction: int) -> void:
    contact = sample
    var forward: Vector3 = sample.tangent * direction
    model.reset(Adapter.Route.xz(sample.position), atan2(forward.x, -forward.z))
    body.position = sample.position
    _orient(sample.normal)
    if snow_pass != null:
        snow_pass.place(body.transform,sample)

func recover() -> void:
    scorer.lose_chain("RESPAWN")
    place(run.respawn(), run.direction)

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_V:
            restart(run.direction > 0)

func _physics_process(dt: float) -> void:
    if Input.is_action_just_pressed("camera_toggle"):
        high_camera = not high_camera
    if Input.is_action_just_pressed("race_restart"):
        recover()
    var steer := Input.get_axis("steer_left", "steer_right")
    var gas := Input.get_action_strength("throttle")
    var brake := Input.get_action_strength("brake")
    var handbrake := Input.get_action_strength("handbrake")
    if touch != null:
        steer = touch.steer if touch.active_joystick else steer
        gas = maxf(gas, touch.throttle)
        brake = maxf(brake, touch.brake)
        handbrake = maxf(handbrake, touch.handbrake)
    drive(dt, steer, gas, brake, handbrake)
    update_eye()
    _hud_clock += dt
    if _hud_clock >= 0.15:
        _hud_clock = 0.0
        _update_hud()

## Only the lab bridges the production planar drivetrain to XYZ contacts.
func drive(dt: float, steer: float, gas: float, brake: float, handbrake: float) -> void:
    var from := body.position
    model.step(dt * 0.5, steer, gas, brake, handbrake)
    model.step(dt * 0.5, steer, gas, brake, handbrake)
    var target := Vector3(model.position.x, from.y, model.position.y)
    # Allow for the miter's change in route arc per metre of wheel travel.
    var budget := from.distance_to(target) * 2.0 + 0.1
    var proposed := adapter.sample(target, contact, budget)
    if not proposed.is_empty():
        target.y = proposed.position.y
    _orient(contact.normal)
    var hit := body.move_and_collide(target - from)
    impact = 0.0
    if hit != null:
        var normal := Adapter.Route.xz(hit.get_normal()).normalized()
        impact = maxf(0, -model.velocity.dot(normal))
        model.velocity += normal * impact
        model.yaw_rate *= 0.35
        scorer.wall_hit(impact)
    var actual := adapter.sample(body.position, contact, budget + 0.1)
    if actual.is_empty() or not actual.on_road:
        recover()
        return
    contact = actual
    body.position.y = contact.position.y
    model.position = Adapter.Route.xz(body.position)
    _orient(contact.normal)
    if snow_pass != null:
        snow_time += dt
        snow_pass.advance(body.transform,contact,dt,gas,brake,handbrake,false,hit != null,snow_time)
        car.set_motion(model.steering_angle,model.signed_forward_speed_mps(),dt)
    run.advance(contact)
    score_contact(dt)
    lamps.set_local(preset, brake > 0.1, handbrake > 0.1)
    var layer := World.receiver(contact.layer_id)
    if layer == World.COMMON:
        layer = World.UPPER if contact.position.y >= 6.5 else World.LOWER
    for spot in lamps.spots + lamps.rear_spots:
        spot.light_cull_mask = World.COMMON | layer

func _process(_delta: float) -> void:
    if winter != null and snow_fx != null:
        winter.update_snow_view(body.position,snow_tier)
        snow_fx.weather(body.position,snow_time,snow_tier)

func score_contact(dt: float) -> void:
    var bonus := 0.0
    judge.valid_base = false
    if run.on_current_lap():
        var info := adapter.race_info(contact, run.direction)
        bonus = judge.tick(dt, judge_course, model, info, {"impact_speed": impact}, run.lap, scorer)
    if absf(model.drift_angle) >= Scorer.SPIN_ANGLE:
        scorer.lose_chain("SPIN")
    scorer.update(dt, judge.valid_base, model.drift_angle, model.speed_mps(), INF)
    if scorer.in_chain:
        scorer.chain_points += bonus

func _orient(normal: Vector3) -> void:
    var f := model.forward()
    var forward := Vector3(f.x, 0, f.y).slide(normal).normalized()
    body.basis = Basis.looking_at(forward, normal)

func update_eye() -> void:
    var pivot := body.position + Vector3.UP * 1.38
    var distance := 17.0 if high_camera else 8.8
    var height := 20.0 if high_camera else 3.5
    var desired := pivot + body.basis.z * distance + Vector3.UP * height
    var shot := adapter.camera_path(get_world_3d().direct_space_state, pivot, desired)
    camera.position = shot.eye if shot.usable else pivot
    var aim := pivot - body.basis.z * 2
    camera.look_at(aim)

func _update_hud() -> void:
    status.text = "Crossover Pass   ·   %s   ·   Lap %d   ·   Gate %d   ·   %d pts\n%s   /   %s   ·   %.0f km/h" % [
        "Reverse" if run.direction < 0 else "Forward", run.lap, run.passed, scorer.pending_total(),
        contact.segment_id, contact.layer_id, model.speed_kmh()]
    if touch == null:
        status.text += "\nDrive: arrows / WASD   ·   R respawn   ·   V reverse course   ·   C camera"
