extends SceneTree
## Garage tuning: STANCE (camber / spacers per axle) and STEERING KITS are installed from the garage, saved per
## car in user://nitro_stance.cfg, drawn live on the preview car, the camera goes to the axle being changed, and a
## kit really widens the steering lock of the player's drive model. The garage / cosmetics saves are untouched.
const GARAGE = preload("res://scenes/garage.tscn")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const STANCE = preload("res://scripts/vehicles/car_stance.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, what: String) -> void:
    if not ok:
        failures.append(what)

func _frames(n := 3) -> void:
    for i in range(n):
        await process_frame

func _run() -> void:
    var backup := ConfigFile.new()
    var had: bool = backup.load(STANCE.PATH) == OK
    DirAccess.remove_absolute(ProjectSettings.globalize_path(STANCE.PATH))
    var garage_cfg := ConfigFile.new()
    var had_garage: bool = garage_cfg.load(COSMETICS.GARAGE_PATH) == OK
    var garage_bytes: String = FileAccess.get_file_as_string(COSMETICS.GARAGE_PATH) if had_garage else ""
    var cosmetics_before: Dictionary = _cosmetic_sections()
    var was_models: bool = CARS.factory_test_models()
    CARS.set_factory_test_models(true)
    await _scenario()
    CARS.set_factory_test_models(was_models)
    if had:
        backup.save(STANCE.PATH)
    else:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(STANCE.PATH))
    if _cosmetic_sections() != cosmetics_before:
        failures.append("the cosmetics save changed")
    if had_garage:
        var restore := FileAccess.open(COSMETICS.GARAGE_PATH, FileAccess.WRITE)
        restore.store_string(garage_bytes)       # the garage scene also saves the selected car
    else:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(COSMETICS.GARAGE_PATH))
    if not failures.is_empty():
        printerr("FAIL: " + "; ".join(failures))
        quit(1)
        return
    print("PASS: garage STANCE + STEERING tabs: camber / spacer steps per axle save and draw live, the camera moves to the axle (front turned for a kit), RESET, kit install widens the real lock in tiers, other cars and the garage save untouched")
    print("NOT RUN: owner look at the zoomed wheel on a phone")
    quit(0)

func _cosmetic_sections() -> Dictionary:
    var out: Dictionary = {}
    var cfg := ConfigFile.new()
    if cfg.load(COSMETICS.GARAGE_PATH) == OK:
        for section in cfg.get_sections():
            if section.begins_with("cosmetics_"):
                for key in cfg.get_section_keys(section):
                    out[section + "/" + key] = cfg.get_value(section, key)
    return out

func _button(garage: Node, name: String) -> Button:
    var b: Button = garage.find_child(name, true, false) as Button
    _check(b != null, "missing button " + name)
    return b

func _scenario() -> void:
    CARS.select("a86_kaiju")
    var garage = GARAGE.instantiate()
    garage.navigate_enabled = false
    root.add_child(garage)
    await _frames()
    var id := "a86_kaiju"
    var model: Dictionary = CARS.stance_model(id)
    var home_fov: float = garage.camera.fov
    _button(garage, "TUNING & UPGRADES").pressed.emit()
    await _frames()
    _button(garage, "STANCE").pressed.emit()
    await create_timer(0.6).timeout
    var car: NitroGlbCar = garage.car as NitroGlbCar
    var wheel_pos: Vector3 = car.wheel_node(true, true).global_position
    _check(garage._focus_t > 0.99 and garage.camera.global_position.distance_to(wheel_pos) < 2.5 and absf(garage.camera.fov - 30.0) < 0.01,
        "the camera must move to the wheel on the STANCE tab (%.2f m away)" % garage.camera.global_position.distance_to(wheel_pos))
    _check(car != null, "no preview car")
    var def_front: float = float(STANCE.defaults(model).camber_front)
    # camber: MORE x2 = 1 deg more negative on the front axle only
    _button(garage, "Stance camber_front more").pressed.emit()
    await _frames()
    _button(garage, "Stance camber_front more").pressed.emit()
    await _frames()
    var saved: Dictionary = STANCE.current(id, model)
    _check(saved.camber_front == def_front - 1.0 and saved.camber_rear == float(STANCE.defaults(model).camber_rear), "camber steps not saved per axle: %s" % str(saved))
    var lf: Node3D = car.wheel_node(true, true)
    var camber_node: Node3D = lf.get_parent() as Node3D
    _check(absf(rad_to_deg(absf(camber_node.rotation.z)) - absf(def_front - 1.0)) < 0.01, "the preview car did not take the new front camber")
    # spacer: rear +10 mm moves the rear hubs out only
    _button(garage, "Stance spacer_mm_rear more").pressed.emit()
    await _frames()
    _button(garage, "Stance spacer_mm_rear more").pressed.emit()
    await _frames()
    _check(garage._focus_axle == "rear", "the camera must follow the axle being changed")
    var rl: Node3D = (car.wheel_node(false, true).get_parent() as Node3D).get_parent() as Node3D
    var out_rear: float = float(model.wheel_out_m.rear)
    _check(absf(rl.position.x + out_rear + 0.010) < 1e-6, "rear spacer not drawn: hub x %.4f" % rl.position.x)
    _check(int(STANCE.current(id, model).spacer_mm_rear) == 10 and int(STANCE.current(id, model).spacer_mm_front) == 0, "spacers not saved per axle")
    # limits
    for i in range(12):
        _button(garage, "Stance spacer_mm_rear more").pressed.emit()
    await _frames()
    _check(int(STANCE.current(id, model).spacer_mm_rear) == STANCE.SPACER_MAX_MM, "spacer not capped")
    # reset
    _button(garage, "Stance reset").pressed.emit()
    await _frames()
    _check(STANCE.current(id, model) == STANCE.defaults(model), "RESET did not restore the car's own stance")
    # steering kits: the front wheel is turned to the kit's lock and the real lock grows
    var base := DRIVE.new()
    CARS.configure_model(base, id)
    _button(garage, "STEERING").pressed.emit()
    await create_timer(0.6).timeout
    _check(garage._focus_axle == "front" and absf(garage._focus_steer_deg - base.steer_lock_rest_deg) < 0.01, "STANDARD must show the standing lock %.1f" % base.steer_lock_rest_deg)
    _check(absf((car.front_wheels[0] as Node3D).rotation.y - deg_to_rad(base.steer_lock_rest_deg)) < 1e-4, "the preview wheel is not turned to the lock")
    var last_rest: float = base.steer_lock_rest_deg
    for kit_id in ["odessa_cnc", "wisefab_angle"]:
        _button(garage, "Steering kit " + kit_id).pressed.emit()
        await create_timer(0.3).timeout
        _check(str(STANCE.current(id, model).steering_kit) == kit_id, "%s not saved" % kit_id)
        var m := DRIVE.new()
        CARS.configure_model(m, id)
        _check(m.steer_lock_rest_deg > last_rest, "%s must widen the lock (%.1f -> %.1f)" % [kit_id, last_rest, m.steer_lock_rest_deg])
        last_rest = m.steer_lock_rest_deg
        _check(absf((car.front_wheels[0] as Node3D).rotation.y - deg_to_rad(m.steer_lock_rest_deg)) < 1e-4, "%s: the preview wheel is not at the new lock" % kit_id)
    # wheel colour: the painted texels are re-tinted on this car only, saved per car
    _button(garage, "WHEEL COLOUR").pressed.emit()
    await create_timer(0.5).timeout
    _check(garage._focus_axle == "front", "the wheel colour tab must look at a wheel")
    _button(garage, "Wheel colour GOLD").pressed.emit()
    await _frames()
    _check(str(STANCE.current(id, model).wheel_color) == "#c6a04a", "wheel colour not saved")
    var mat: ShaderMaterial = car.car_wheel_material()
    _check(_paint_on(mat) and mat.get_shader_parameter("paint_mask") != null, "wheel colour not applied to the car's wheel material")
    _check(mat != NitroGlbCar.wheel_material() and not _paint_on(NitroGlbCar.wheel_material()), "the colour leaked into the shared wheel material")
    _button(garage, "Wheel colour STOCK").pressed.emit()
    await _frames()
    _check(not _paint_on(car.car_wheel_material()) and str(STANCE.current(id, model).wheel_color) == "", "STOCK must return the design's colour")
    # another car is untouched
    var other := DRIVE.new()
    CARS.configure_model(other, "e30")
    var e30_base := DRIVE.new()
    e30_base.apply_profile(CARS.handling("e30"))
    _check(other.steer_lock_rest_deg == e30_base.steer_lock_rest_deg, "a kit on KAIJU changed the E30's lock")
    # leaving the tab brings the whole car back
    _button(garage, "DIFFERENTIAL").pressed.emit()
    await create_timer(0.6).timeout
    _check(garage._focus_t < 0.01 and absf(garage.camera.fov - home_fov) < 0.01, "the camera did not return to the whole car")
    _check(absf((car.front_wheels[0] as Node3D).rotation.y) < 1e-6, "the preview wheels stayed turned")
    garage.queue_free()
    await _frames()

func _paint_on(mat: ShaderMaterial) -> bool:
    var v: Variant = mat.get_shader_parameter("paint_on")
    return v != null and float(v) > 0.5
