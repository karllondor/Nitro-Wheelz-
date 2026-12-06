extends SceneTree
## Task 09: protect A86 tagged lenses and pop-ups when applying Vehicle Lighting 2.0.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const LAMPS = preload("res://scripts/lighting/car_lamps.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const NET_RACE = preload("res://scripts/net/net_race.gd")
const PROTOCOL = preload("res://scripts/net/net_protocol.gd")
var failures := PackedStringArray()

class LampHost extends Node3D:
    func refresh_road_lighting() -> void:
        pass

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    for variant in ["a86_kitsune", "a86_kaiju"]:
        await _check_car(variant)
    if failures.is_empty():
        print("PASS: A86 profile mounts, tagged body lamps, four-light controller, STOP/reverse, popup replay seek and LAN snapshot reverse")
    else:
        printerr("FAIL: " + "; ".join(failures))
    quit(0 if failures.is_empty() else 1)

func _check_car(variant: String) -> void:
    var car := CARS.make(variant) as NitroGlbCar
    root.add_child(car)
    await process_frame
    var lamps := LAMPS.new()
    lamps.setup(car, variant)
    var spec: Dictionary = CARS.profile(variant)["model"]["lamps"]
    var front: Array = spec["beam_mount"]
    var tail: Array = spec["tail_mount"]
    var rgb: Array = spec["main_rgb"]
    var colour := Color(float(rgb[0]), float(rgb[1]), float(rgb[2]))
    _check(car.lamp_controller == lamps, variant + " retains its mechanical lamp controller")
    _check(lamps.spots.size() == 2 and lamps.rear_spots.size() == 2,
        variant + " has two headlight beams and two rear spills")
    for i in lamps.spots.size():
        var side := -1.0 if i == 0 else 1.0
        var beam: SpotLight3D = lamps.spots[i]
        var rear: SpotLight3D = lamps.rear_spots[i]
        _check(beam.position.is_equal_approx(Vector3(side * float(front[0]), float(front[1]), float(front[2]) - 0.025)),
            variant + " front beam follows its own profile mount")
        _check(rear.position.is_equal_approx(Vector3(side * float(tail[0]), float(tail[1]), float(tail[2]) + 0.12)),
            variant + " rear spill follows its own profile mount")
        _check(beam.light_color.is_equal_approx(colour), variant + " keeps its profile headlight colour")
        _check(is_equal_approx(beam.spot_range, 64.8) and not beam.shadow_enabled and not rear.shadow_enabled,
            variant + " uses the calibrated range without additional shadow maps")
    _check(lamps._reverse_lenses.is_empty(), variant + " has no duplicate legacy reverse boxes")
    var material: ShaderMaterial = car.paint_material
    _check(material.get_shader_parameter("lamp_tags") == true,
        variant + " textured body remains in tagged-lamp mode")
    _check((material.get_shader_parameter("lamp_main_rgb") as Color).is_equal_approx(colour),
        variant + " body lens colour matches beam colour")
    lamps.set_reflection(0.31)
    lamps.set_local(TIME.Preset.NIGHT, false, false, false)
    var position: Vector4 = material.get_shader_parameter("lamp_tag_levels")
    _check(is_equal_approx(position.z, 1.18), variant + " tagged positions follow night calibration")
    _check(lamps.headlights_wanted(), variant + " requests headlights at night")
    if car.has_popups():
        _check(not lamps.spots[0].visible and position.x == 0.0,
            variant + " closed pop-ups block the main beam and main-lens emission")
        _check(position.y == 1.0, variant + " fixed fog lamps work while pop-ups open")
        car.set_popups(0.45)
        _check(is_equal_approx(float(lamps.get_replay_state().popup_open), 0.45),
            variant + " records the actual partial popup position")
    else:
        _check(lamps.spots[0].visible and position.x == 1.0,
            variant + " fixed main lamps light immediately")

    # Restoring a recorded state must move the actual hinge now, including on a
    # paused seek where no vehicle simulation or animation frame will run.
    lamps.set_replay_state(LAMPS.POSITION | LAMPS.BRAKING, true, 0.99)
    var stop: Vector4 = material.get_shader_parameter("lamp_tag_levels")
    _check(stop.z > position.z and is_equal_approx(stop.z, 2.0),
        variant + " STOP brightens the tagged body lamps")
    _check(lamps.spots.all(func(light: SpotLight3D) -> bool: return light.visible),
        variant + " open recorded lamps emit both headlight beams")
    _check(lamps._stop_halos.all(func(halo: MeshInstance3D) -> bool: return halo.visible),
        variant + " recorded STOP lights both halos")
    _check(float(material.get_shader_parameter("lamp_reverse_level")) == 1.0,
        variant + " recorded reverse lights the body's tagged lenses")
    _check(lamps.rear_spots.all(func(light: SpotLight3D) -> bool:
        return light.visible and is_equal_approx(light.light_energy, LAMPS.STOP_ENERGY)),
        variant + " recorded STOP restores both rear spills")
    if car.has_popups():
        _check(is_equal_approx(car.popup_open, 0.99), variant + " replay moves the real pop-up mechanism")
        var hinge := car.body.find_child("Popup_L_hinge", true, false) as Node3D
        var open_basis := hinge.basis
        lamps.set_replay_state(LAMPS.POSITION, false, 0.2)
        _check(is_equal_approx(car.popup_open, 0.2) and not hinge.basis.is_equal_approx(open_basis),
            variant + " backward seek restores the earlier hinge pose")
        _check(not lamps.spots[0].visible and (material.get_shader_parameter("lamp_tag_levels") as Vector4).x == 0.0,
            variant + " partial recorded lids block beams without a simulation tick")
    else:
        lamps.set_replay_state(LAMPS.POSITION, false)
    _check(float(material.get_shader_parameter("lamp_reverse_level")) == 0.0,
        variant + " leaving reverse clears the tagged reverse lamps")
    _check(lamps._stop_halos.all(func(halo: MeshInstance3D) -> bool: return not halo.visible),
        variant + " releasing STOP hides both halos")

    lamps.mode = LAMPS.Mode.OFF
    lamps.set_local(TIME.Preset.NIGHT, true, false, true)
    _check(not lamps.headlights_wanted() and lamps.bits == LAMPS.BRAKING,
        variant + " OFF keeps headlights off while braking")
    _check(float(material.get_shader_parameter("lamp_reverse_level")) == 1.0,
        variant + " OFF does not suppress independent reverse lamps")
    lamps.set_local(TIME.Preset.NIGHT, false, false, false)
    _check((material.get_shader_parameter("lamp_tag_levels") as Vector4) == Vector4.ZERO
        and float(material.get_shader_parameter("lamp_reverse_level")) == 0.0,
        variant + " clearing all state extinguishes the actual tagged lenses")
    _check_remote_adapter(lamps, material, variant)
    car.queue_free()
    await process_frame

func _check_remote_adapter(lamps, material: ShaderMaterial, variant: String) -> void:
    var remote := NET_RACE.new()
    var host := LampHost.new()
    remote.race = host
    remote.remote_lamps = lamps
    # At heading +90 degrees the forward axis is +X. Exercise the actual packet
    # adapter, including a side-slip that has speed but no backward component.
    var sample := {"flags":PROTOCOL.LAMP_POSITION_BIT | PROTOCOL.LAMP_BRAKE_BIT,
        "ms":1000,"recv_ms":1100,"x":0.0,"z":0.0,"heading":PI * 0.5,
        "vx":-2.0,"vz":0.0,"yaw":0.0,"steer":0.0,"score":0}
    remote._on_snapshot(sample.duplicate())
    _check(float(material.get_shader_parameter("lamp_reverse_level")) == 1.0
        and lamps.bits == (LAMPS.POSITION | LAMPS.BRAKING),
        variant + " reverse and STOP survive a real remote snapshot update")
    sample.ms += 50
    sample.recv_ms += 50
    remote._on_snapshot(sample.duplicate())
    _check(float(material.get_shader_parameter("lamp_reverse_level")) == 1.0,
        variant + " repeated remote packets do not extinguish reverse between visual frames")
    sample.ms += 50
    sample.recv_ms += 50
    sample.vx = 2.0
    remote._on_snapshot(sample.duplicate())
    _check(float(material.get_shader_parameter("lamp_reverse_level")) == 0.0,
        variant + " forward remote motion clears reverse")
    sample.ms += 50
    sample.recv_ms += 50
    sample.vx = 0.0
    sample.vz = 2.0
    remote._on_snapshot(sample.duplicate())
    _check(float(material.get_shader_parameter("lamp_reverse_level")) == 0.0,
        variant + " sideways remote motion is not mistaken for reverse")
    lamps.set_remote(LAMPS.POSITION, true)
    lamps.set_remote(0)
    _check(lamps.bits == 0 and float(material.get_shader_parameter("lamp_reverse_level")) == 0.0,
        variant + " legacy reset/lost-peer call clears reverse")
    remote.free()
    host.free()

func _check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)
