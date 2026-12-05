extends SceneTree
## Normal race scene, live Park switches and actual input actions.
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const LAMPS = preload("res://scripts/lighting/car_lamps.gd")
const PROTOCOL = preload("res://scripts/net/net_protocol.gd")
const RACE = preload("res://scenes/race.tscn")
const BOOT = preload("res://scenes/boot.tscn")
var failures := PackedStringArray()

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)

func _run() -> void:
    _check(TIME.selected() == TIME.Preset.DAY, "new race defaults to DAY")
    ProjectSettings.set_setting("nitro/car_variant", "white")
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting("nitro/selected_track", PROTOCOL.PARK_PATH)
    var race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    var original_weather: Environment = race.race_environment._world.environment
    var original_pos: Vector2 = race.model.position
    var original_yaw: float = race.model.heading
    var original_cone: Vector2 = race.park.cones.positions[0] + Vector2(0.9, -0.45)
    race.park.cones.positions[0] = original_cone
    var prop: MeshInstance3D = race.park.stunts.visuals[3]
    prop.position += Vector3(0.8, 0, 0.7)
    var original_prop := prop.position
    race.park.damage.mounts[0] = 1
    race.park.damage.parts[0].set_mounts(1)
    var bumper: MeshInstance3D = race.park.damage.parts[0].mesh
    var bumper_pose := bumper.transform
    race.set_camera_mode(1,false)
    race._toggle_pause()
    var picker: HBoxContainer = race.pause_menu.find_child("TIME OF DAY", true, false)
    var modes: HBoxContainer = race.pause_menu.find_child("VEHICLE LIGHTS", true, false)
    _check(picker != null and modes != null, "Park pause contains both selectors")
    if picker != null:
        var expected_rotations := {
            TIME.Preset.DAWN: Vector3(-25, 38, 0), TIME.Preset.GOLDEN_HOUR: Vector3(-30, -64, 0),
            TIME.Preset.DAY: Vector3(-45, -50, 0), TIME.Preset.NIGHT: Vector3(-48, -21, 0),
        }
        for preset in [TIME.Preset.DAWN,TIME.Preset.GOLDEN_HOUR,TIME.Preset.DAY,TIME.Preset.NIGHT]:
            (picker.get_node(TIME.LABELS[preset]) as Button).pressed.emit()
            _check(race.time_of_day == preset and race.lamps.spots[0].visible == TIME.requires_headlights(preset),
                "Park changes live and AUTO follows " + TIME.LABELS[preset])
            var day: bool = preset == TIME.Preset.DAY
            _check((race.race_environment._world.environment == original_weather) == day, "original DAY environment restored")
            var env = race.race_environment
            _check(env._day_light.visible == day and env._preset_sun.visible != day
                and env._sun == (env._day_light if day else env._preset_sun), "only the selected sun is active")
            _check(env._sun.shadow_enabled == (preset != TIME.Preset.NIGHT), "sun shadows follow preset")
            var expected_rotation: Vector3 = expected_rotations[preset]
            var expected_direction := Basis.from_euler(expected_rotation * PI / 180.0).z
            _check(env._sun.basis.z.is_equal_approx(expected_direction), TIME.LABELS[preset] + " sun direction")
            if day:
                # v0.1.63: the DAY angles are unchanged; the sun is only rolled about its own
                # axis (render_quality.gd root cause 1), which leaves its direction identical.
                var day_rot: Vector3 = env._day_light.rotation_degrees
                var day_dir: Vector3 = Basis.from_euler(env.DAY_SUN_ROTATION * PI / 180.0).z
                _check(env._day_light != env._preset_sun and is_equal_approx(day_rot.x, env.DAY_SUN_ROTATION.x)
                    and is_equal_approx(day_rot.y, env.DAY_SUN_ROTATION.y) and is_equal_approx(day_rot.z, env._roll())
                    and env._day_light.basis.z.is_equal_approx(day_dir)
                    and not env._preset_sun.shadow_enabled, "fresh afternoon DAY sun")
                _check(race.track.get_node("Nitro Wheelz Park paving").material_override is ShaderMaterial,
                    "DAY road receives shadows with AUTO headlights off")
            _check(race.model.position == original_pos and race.model.heading == original_yaw and race.camera_mode == 1,
                "preset keeps current pose and camera")
            _check(race.park.cones.positions[0] == original_cone and prop.position == original_prop and
                race.park.damage.mounts[0] == 1 and bumper.transform == bumper_pose,
                "preset keeps displaced cones, cardboard and bumper")
    var road := race.track.get_node("Nitro Wheelz Park paving") as MeshInstance3D
    _check(road.material_override is ShaderMaterial and race.track.find_child("Site asphalt", true, false).material_override is ShaderMaterial,
        "Park plaza and circuit pavement receive real lights")
    if modes != null:
        (modes.get_node("OFF") as Button).pressed.emit()
        _check(race.lamps.bits == 0, "manual OFF overrides NIGHT")
        (modes.get_node("ON") as Button).pressed.emit()
        _check(race.lamps.bits == LAMPS.POSITION, "manual ON works immediately in pause")
    race._toggle_pause()
    for preset in TIME.LABELS.size():
        race._request_park_time_of_day(preset)
        for mode in LAMPS.MODE_LABELS.size():
            race._set_lamp_mode(mode)
            var position := LAMPS.POSITION if mode == LAMPS.Mode.ON or (mode == LAMPS.Mode.AUTO and TIME.requires_headlights(preset)) else 0
            Input.action_press("brake")
            race._read_lamps()
            _check(race.lamps.bits == (position | LAMPS.BRAKING), "BRAKE works in all presets and modes")
            Input.action_press("handbrake")
            race._read_lamps()
            Input.action_release("brake")
            race._read_lamps()
            _check(race.lamps.bits == (position | LAMPS.BRAKING), "handbrake remains lit after brake release")
            Input.action_release("handbrake")
            race._read_lamps()
            _check(race.lamps.bits == position, "release restores normal lamp state")
    race.touch.show()
    race.touch.brake = 1.0
    race._read_lamps()
    _check((race.lamps.bits & LAMPS.BRAKING) != 0, "touch brake")
    race.touch.brake = 0.0
    race.touch.handbrake = 1.0
    race._read_lamps()
    _check((race.lamps.bits & LAMPS.BRAKING) != 0, "touch handbrake")
    race.touch.release_all()
    race._read_lamps()
    race.model.heading = 1.2
    race.model.velocity = Vector2(0, 12)
    race._set_lamp_mode(LAMPS.Mode.ON)
    race._update_visuals()
    var beam: SpotLight3D = race.lamps.spots[0]
    var other_beam: SpotLight3D = race.lamps.spots[1]
    var forward := -(beam.global_basis.z.normalized() + other_beam.global_basis.z.normalized())
    _check(Vector2(forward.x,forward.z).normalized().dot(race.model.forward()) > 0.99,
        "beam follows body instead of sideways velocity")
    _check(is_equal_approx(beam.spot_range, LAMPS.RANGE) and is_equal_approx(beam.light_energy, LAMPS.LAB_ENERGY * 8.0) and not beam.shadow_enabled,
        "light calibration and no per-lamp shadow")
    race.queue_free()
    await process_frame
    var menu = BOOT.instantiate()
    root.add_child(menu)
    menu.navigate_enabled = false
    menu.show_page("setup")
    var setup_picker: HBoxContainer = menu.find_child("Time of day", true, false)
    _check(setup_picker != null and setup_picker.get_child_count() == 4, "setup has four options")
    if setup_picker != null:
        (setup_picker.get_node("GOLDEN HOUR") as Button).pressed.emit()
    menu.queue_free()
    ProjectSettings.set_setting("nitro/selected_track", PROTOCOL.TRACKS[0])
    race = RACE.instantiate()
    root.add_child(race)
    _check(race.time_of_day == TIME.Preset.GOLDEN_HOUR and race.park == null, "ordinary circuit uses setup preset")
    race._toggle_pause()
    _check(race.pause_menu.find_child("TIME OF DAY", true, false) == null, "competitive time remains locked")
    _check(race.pause_menu.find_child("VEHICLE LIGHTS", true, false) != null, "competitive light override available")
    _check_shadow_fit(race)
    if load("res://scripts/dev_settings.gd").get_value("developer", "shadow_quality", "unset") is String:
        # v0.1.63: AUTO is the default; on Android it keeps the owner's v0.1.59 A/B choice
        # (SOFT filter + 4096 atlas). Option 2 is still the unchanged v0.1.62 SOFT + 4096.
        var env = race.race_environment
        var rq = load("res://scripts/lighting/render_quality.gd")
        var android: Dictionary = rq.settings(rq.Profile.AUTO, "mobile")
        _check(env.shadow_quality() == env.SHADOW_QUALITY_DEFAULT and env.SHADOW_QUALITY_NAMES[env.shadow_quality()] == "AUTO"
            and env.SHADOW_QUALITY_NAMES[2] == "SOFT + 4096" and android.filter == RenderingServer.SHADOW_QUALITY_SOFT_LOW
            and android.atlas == 4096, "AUTO is the default sun shadow quality and keeps SOFT + 4096 on Android")
    race.queue_free()
    _check(PROTOCOL.validate_control({"t":PROTOCOL.Msg.PARK_TIME,"round":2,"tod":TIME.Preset.NIGHT}) == "", "valid shared preset")
    _check(PROTOCOL.validate_control({"t":PROTOCOL.Msg.PARK_TIME,"round":2,"tod":-1}) != "", "out-of-range shared preset rejected")
    _check(PROTOCOL.validate_control({"t":PROTOCOL.Msg.PARK_TIME,"round":2,"tod":3.0}) != "", "non-integer shared preset rejected")
    await process_frame
    if failures.is_empty():
        print("PASS: time of day, real Park road materials, lamp modes, hardware/touch brake inputs, Park state and race setup, constant sun cascades while the lens zooms")
        quit(0)
    else:
        printerr("FAIL: " + "; ".join(failures))
        quit(1)

## Issue #48: Godot fits each sun cascade to the sphere around a camera-frustum slice
## (endpoints -> centroid -> farthest endpoint). While the chase FOV or the top-down
## size zooms with speed, that radius (the shadow texel size and snap grid) must stay put.
func _cascade_radius(camera: Camera3D, aspect: float, a: float, b: float) -> float:
    var p: Projection
    if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
        p = Projection.create_orthogonal_aspect(camera.size, aspect, a, b, false)
    else:
        p = Projection.create_perspective(camera.get_camera_projection().get_fov(), aspect, a, b, true)
    var inv := p.inverse()
    var corners: Array[Vector3] = []
    var centre := Vector3.ZERO
    for x in [-1.0, 1.0]:
        for y in [-1.0, 1.0]:
            for z in [-1.0, 1.0]:
                var v: Vector4 = inv * Vector4(x, y, z, 1.0)
                corners.append(Vector3(v.x, v.y, v.z) / v.w)
                centre += corners.back() / 8.0
    var r := 0.0
    for c in corners:
        r = maxf(r, centre.distance_to(c))
    return r

func _check_shadow_fit(race) -> void:
    var sun: DirectionalLight3D = race.race_environment._sun
    var view: Vector2 = race.get_viewport().get_visible_rect().size
    var aspect: float = view.x / view.y
    var radii := {}
    race.set_camera_mode(1,false)
    for fov in [75.5, 78.0, 80.5, 83.5]:
        race.chase.fov = fov
        race._update_camera_view(0.0)
        var near: float = race.chase.near
        var far: float = sun.directional_shadow_max_distance
        var split: float = near + sun.directional_shadow_split_1 * (far - near)
        # Task 01R: an unblended second cascade starts at the split, a blended one at the lens.
        var start: float = near if sun.directional_shadow_blend_splits else split
        radii[fov] = Vector2(_cascade_radius(race.chase, aspect, near, split), _cascade_radius(race.chase, aspect, start, far))
    var cfg: Dictionary = race.race_environment._cfg
    var want_blend: bool = cfg.is_empty() or load("res://scripts/lighting/render_quality.gd").split_blend(cfg, false)
    _check(sun.directional_shadow_blend_splits == want_blend and absf(radii[83.5].y - radii[75.5].y) < 0.002 * radii[83.5].y
        and absf(radii[83.5].x - radii[75.5].x) < 0.002 * radii[83.5].x and absf(radii[80.5].x - radii[78.0].x) < 0.002 * radii[83.5].x,
        "chase sun cascades keep their size while the FOV zooms %s" % radii)
    _check(is_equal_approx(sun.directional_shadow_max_distance, race.race_environment.chase_range()) or race.chase.fov != 83.5,
        "widest chase lens keeps the option's shadow range (%.1f m)" % race.race_environment.chase_range())
    race.set_camera_mode(2,false)
    for fov in [69.0,77.0]:
        race.chase.fov = fov
        race._update_camera_view(0.0)
        var near: float = race.chase.near
        var far: float = sun.directional_shadow_max_distance
        var split: float = near+sun.directional_shadow_split_1*(far-near)
        var start: float = near if sun.directional_shadow_blend_splits else split
        var close_radii := Vector2(_cascade_radius(race.chase,aspect,near,split),_cascade_radius(race.chase,aspect,start,far))
        _check(race.get_viewport().get_camera_3d() == race.chase and close_radii.distance_to(radii[83.5]) < 0.4,
            "CHASE CLOSE keeps the calibrated chase cascade sizes at %.1f degrees" % fov)
    race.set_camera_mode(0,false)
    var top := []
    for size in [62.0, 75.1, 86.4, 120.0]:
        race.overhead.size = size
        race.race_environment.fit_shadows(race.overhead, aspect, race.OVERHEAD_BASE_LANDSCAPE / race._zoom_factor_for_speed(INF),
            Vector2(race.OVERHEAD_BACK, race.OVERHEAD_UP).dot(Vector2(race.OVERHEAD_BACK + race.OVERHEAD_LOOK_AHEAD, race.OVERHEAD_UP).normalized()))
        var near: float = race.overhead.near
        top.append(_cascade_radius(race.overhead, aspect, near, near + sun.directional_shadow_split_1 * (race.overhead.far - near)))
    _check(absf(top.max() - top.min()) < 0.002 * top.max() and top.max() < 400.0,
        "top-down sun cascade keeps its size while the view zooms %s" % [top])
