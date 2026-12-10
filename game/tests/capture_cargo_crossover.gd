extends SceneTree
## Cargo Crossover stills. Run with a display and OUT_DIR, e.g.
## xvfb-run -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 \
##     --resolution 1600x900 --script res://tests/capture_cargo_crossover.gd
const RACE = preload("res://scenes/race.tscn")
const SITE = preload("res://scripts/park/park_site.gd")
const PARK_PATH := "res://tracks/nitro_wheelz_park.json"
const DT := 1.0 / 120.0

var _race: Node3D
var _camera: Camera3D
var _out: String

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    _out = OS.get_environment("OUT_DIR")
    if _out.is_empty():
        _out = ProjectSettings.globalize_path("user://cargo_crossover")
    DirAccess.make_dir_recursive_absolute(_out)
    ProjectSettings.set_setting("nitro/selected_track", PARK_PATH)
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting("nitro/car_variant", "red")
    _race = RACE.instantiate()
    root.add_child(_race)
    _race.set_physics_process(false)
    _camera = Camera3D.new()
    _camera.far = 2900.0
    _race.add_child(_camera)
    # 1. Plan view of the whole yard, north up (compare with the concept sheet).
    _race.hud.hide()
    _race.touch.hide()
    _pose(Vector2(150, 30), 0.0, false)
    _camera.current = true
    _camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    _camera.keep_aspect = Camera3D.KEEP_HEIGHT
    _camera.size = 182
    _camera.position = Vector3(258, 600, 115)
    _camera.rotation_degrees = Vector3(-90, 0, 0)
    await _shot("01_cargo_crossover_plan")
    # 2. The crossover from the south-east: run-up, approach ramp, tunnel, landing ramp.
    await _wide("02_crossover_overview", Vector3(300, 26, 135), Vector3(262, 2, 98), Vector2(318, 98.2), -PI * 0.5)
    await _wide("03_crossover_from_lower_road", Vector3(264.5, 7, 138), Vector3(264.5, 2.5, 98), Vector2(264.5, 125), PI)
    # 4. Real drive: the run-up, the take-off, the flight over the roof and the landing ramp (chase).
    _camera.current = false
    _race.hud.show()
    await _drive_jump(60.0, {300.0: "04_chase_run_up", 281.0: "05_chase_on_approach_ramp",
        266.5: "06_chase_over_tunnel_roof", 249.0: "07_chase_landing_ramp"})
    # 5. Too slow for the big jump: the car drops onto the roof and drives down the ramp.
    await _drive_jump(30.0, {262.0: "08_slow_jump_on_roof", 250.0: "09_slow_jump_down_the_ramp"})
    # 6. The lower road through the tunnel, two corners lined by paint, the straights by containers.
    _pose(Vector2(264.49, 86.0), PI, true)
    await _shot("10_chase_lower_road_into_tunnel")
    _pose(Vector2(331.0, 87.0), PI * 0.5, true)
    await _shot("11_chase_right_serpentine_hairpin")
    _pose(Vector2(230.0, 120.4), PI * 0.5, true)
    await _shot("12_chase_left_slalom")
    _pose(Vector2(215.0, 46.84), PI * 0.5, true)
    await _shot("13_chase_north_straight_containers")
    # 7. CARGO RUN: stopped in the start box the START button shows; then the run panel.
    _pose(SITE.CARGO_START_BOX.get_center() + Vector2(4, 0), PI * 0.5, true)
    _race._physics_process(DT)
    _race._update_visuals()
    await _shot("14_cargo_run_start_button")
    _race.park.cargo_run.persist = false
    _race.park.cargo_run.press_button()
    for tick in range(500):
        Input.action_press("throttle", clampf(0.3 + (45.0 - _race.model.speed_kmh()) * 0.1, 0.0, 1.0))
        _race._physics_process(DT)
    Input.action_release("throttle")
    _race._update_visuals()
    await _shot("15_cargo_run_panel")
    _race.queue_free()
    await process_frame
    print("PASS: Cargo Crossover stills in ", _out)
    quit()

func _drive_jump(kmh: float, shots: Dictionary) -> void:
    _pose(SITE.CARGO_RETRY, SITE.CARGO_RETRY_HEADING, true)
    for tick in range(1400):
        Input.action_press("throttle", clampf(0.3 + (kmh - _race.model.speed_kmh()) * 0.1, 0.0, 1.0))
        _race._physics_process(DT)
        for x: float in shots.keys():
            if _race.model.position.x <= x:
                _race._update_visuals()
                await _shot(shots[x])
                print("%s x=%.1f height=%.2f %.0f km/h" % [shots[x], _race.model.position.x, _race.park.air.height, _race.model.speed_kmh()])
                shots.erase(x)
                break
        if shots.is_empty():
            break
    Input.action_release("throttle")

func _pose(at: Vector2, heading: float, chase: bool) -> void:
    _race.park._reset_air()
    _race.car_y = 0.0
    _race.car_y_vel = 0.0
    _race.model.reset(at, heading)
    _race.camera_mode = 1 if chase else 0
    _race.overhead.current = not chase and not _camera.current
    _race.chase.current = chase
    _race._snap_cameras()
    _race._update_visuals()

func _wide(filename: String, from: Vector3, target: Vector3, at: Vector2, heading: float) -> void:
    _pose(at, heading, false)
    _camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    _camera.fov = 60.0
    _camera.position = from
    _camera.look_at(target)
    _camera.current = true
    await _shot(filename)

func _shot(filename: String) -> void:
    var camera := root.get_viewport().get_camera_3d()
    var track := _race.track as NitroParkTrack
    if camera != null and track.site != null:
        track.site.update_roofs(_race.model.position, Vector2(camera.global_position.x, camera.global_position.z),
            _race.park.air.height)
    for i in range(10):
        await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    var path := _out.path_join(filename + ".png")
    if frame.save_png(path) != OK:
        printerr("Capture failed: ", path)
        quit(1)
