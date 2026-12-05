extends SceneTree
## Issue #109 integration: each A86 car through the REAL race scene with the real input actions, as the owner will
## test it on the phone: select the car, the race loads its RACE body, gas, steer + handbrake into a drift, brake
## to a stop, keep braking into reverse (reverse lamps lit), NIGHT lights (KITSUNE pop-ups open), then back to
## the garage which shows the same car with its garage body. Headless: proves the control path, not the feel.
const RACE = preload("res://scenes/race.tscn")
const GARAGE = preload("res://scenes/garage.tscn")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const IDS: Array[String] = ["a86_kitsune", "a86_kaiju"]
const DT := 1.0 / 120.0
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, msg: String) -> void:
    if not ok:
        failures.append(msg)
        printerr("  FAIL ", msg)

func _steps(race: Node, n: int) -> void:
    for i in range(n):
        race._physics_process(DT)

func _release_all() -> void:
    for a in ["throttle", "brake", "handbrake", "steer_left", "steer_right"]:
        Input.action_release(a)

func _run() -> void:
    var previous: String = CARS.selected()
    for id in IDS:
        CARS.select(id)
        var race = RACE.instantiate()
        root.add_child(race)
        race.set_physics_process(false)
        await process_frame
        var car = race.car_root
        var m = race.model
        check(car is NitroGlbCar and (car as NitroGlbCar).variant == id, id + ": race did not build the A86 GLB car")
        if not (car is NitroGlbCar):
            race.free()
            continue
        var glb: NitroGlbCar = car
        check(glb.loaded_glb == str(CARS.profile(id)["model"]["glb"]), id + ": race must load the race body, got " + glb.loaded_glb)
        # gas
        Input.action_press("throttle")
        _steps(race, 360)
        var v_gas: float = m.signed_forward_speed_mps()
        check(v_gas > 12.0, "%s: 3 s full gas reached only %.1f m/s" % [id, v_gas])
        # steer + handbrake: drift
        var drifted := false
        var max_angle := 0.0
        Input.action_press("steer_left")
        Input.action_press("handbrake")
        for i in range(90):
            race._physics_process(DT)
            if i == 20:
                Input.action_release("handbrake")
            max_angle = maxf(max_angle, absf(m.drift_angle))
            drifted = drifted or m.is_drifting()
        Input.action_release("steer_left")
        check(drifted, "%s: steer + handbrake at %.1f m/s never drifted (max angle %.1f deg)" % [id, v_gas, max_angle])
        Input.action_release("throttle")
        # brake to a stop, keep braking: reverse
        Input.action_press("brake")
        var stopped := false
        var v_min := 99.0
        for i in range(1800):
            race._physics_process(DT)
            var v: float = m.signed_forward_speed_mps()
            v_min = minf(v_min, v)
            stopped = stopped or absf(v) < 0.3
            if v < -2.0:
                break
        check(stopped, id + ": brake never stopped the car")
        check(v_min < -2.0, "%s: holding brake after the stop did not reverse (min %.2f m/s)" % [id, v_min])
        _steps(race, 2)
        check(float(glb.paint_material.get_shader_parameter("lamp_reverse_level")) == 1.0, id + ": reverse lamps not lit while reversing")
        Input.action_release("brake")
        _steps(race, 240)
        # night lights (pop-ups on KITSUNE)
        race._apply_time_of_day(TIME.Preset.NIGHT)
        for i in range(60):
            race._physics_process(DT)
            await process_frame
        var lv: Vector4 = glb.paint_material.get_shader_parameter("lamp_tag_levels")
        check(lv.x == 1.0, "%s: main beams not lit at NIGHT (levels %s)" % [id, str(lv)])
        if glb.has_popups():
            check(glb.popup_open == 1.0, "%s: pop-ups not open at NIGHT (%.2f)" % [id, glb.popup_open])
        print("%s: gas %.1f m/s after 3 s, drift max %.1f deg, reverse %.2f m/s, night lamps %s, pop-ups %.2f" % [id, v_gas, max_angle, v_min, str(lv), glb.popup_open])
        _release_all()
        race.free()
        await process_frame
        # back to the garage: same car, garage body
        var garage: Control = GARAGE.instantiate()
        root.add_child(garage)
        await process_frame
        var preview = garage.get("car")
        check(preview is NitroGlbCar and (preview as NitroGlbCar).variant == id, id + ": garage after the race does not show the driven car")
        if preview is NitroGlbCar:
            var want := str(CARS.profile(id)["model"]["glb_showroom"]) if NitroGlbCar.showroom_hq_allowed() else str(CARS.profile(id)["model"]["glb"])
            check((preview as NitroGlbCar).loaded_glb == want, "%s: garage loaded %s, want %s" % [id, (preview as NitroGlbCar).loaded_glb, want])
        garage.free()
        await process_frame
    CARS.select(previous)
    if failures.is_empty():
        print("PASS: A86 KITSUNE + KAIJU drive the real race scene (race body, gas, drift, brake, reverse + lamps, night lights / pop-ups) and return to the garage with the garage body")
        print("NOT RUN: a real phone (touch feel, frame time)")
    else:
        printerr("FAIL: ", failures)
    quit(0 if failures.is_empty() else 1)
