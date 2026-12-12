extends SceneTree
## #164 existing setup integration: real drive-model trace parity and physical lock.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const SETUP = preload("res://scripts/track_intel/reference/nti_vehicle_setup.gd")
const STANCE = preload("res://scripts/track_intel/reference/nti_ref_stance.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
var checks := 0
var fails := 0

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        fails += 1
        print("CHECK FAILED: ", note)

func _model(v: String):
    var m := DRIVE.new()
    CARS.configure_model(m, v, CARS.MODE_ARCADE_PLUS)
    m.reset(Vector2.ZERO, 0.0)
    return m

func _trace(m) -> Array:
    var out: Array = []
    for i in range(960):
        var steer: float = 0.0 if i < 240 else (0.85 if i < 600 else -0.65)
        var gas: float = 1.0 if i < 720 else 0.4
        var hand: float = 1.0 if i >= 250 and i < 280 else 0.0
        m.step(1.0/240.0, steer, gas, 0.0, hand)
        out.append([m.position, m.velocity, m.heading, m.yaw_rate, m.drift_angle, m.rear_traction, m.steering_angle])
    return out

func _run() -> void:
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/reference/v11/ref01_ferropolis_v11.json")
    for v in CARS.ORDER:
        STANCE.reset(v)
        SETUP.set_handling(v, "original")
        ProjectSettings.set_setting(SETUP.ACTIVE, false)
        var old = _model(v)
        ProjectSettings.set_setting(SETUP.ACTIVE, true)
        var stock = _model(v)
        check(_trace(old) == _trace(stock), v + ": stock trace parity")
        var data: Dictionary = CARS.ref_stance_model(v)
        var initial: Dictionary = STANCE.defaults(data)
        STANCE.save(v, {"steering_kit":"wisefab_angle"}, data)
        var wide = _model(v)
        check(is_equal_approx(wide.steer_lock_rest_deg, stock.steer_lock_rest_deg + 16.5), v + ": real rest lock")
        check(is_equal_approx(wide.steer_lock_mid_deg, stock.steer_lock_mid_deg + 9.0), v + ": real 72 km/h lock")
        check(is_equal_approx(wide.steer_lock_high_deg, stock.steer_lock_high_deg + 3.5), v + ": real 162 km/h lock")
        check(wide.front_grip == stock.front_grip and wide.rear_grip == stock.rear_grip and wide.drive_accel == stock.drive_accel, v + ": kit-only parity")
        check(STANCE.current(v,data)["steering_kit"] == "wisefab_angle", v + ": saved kit")
        initial["camber_front"] = -9.0
        initial["spacer_mm_rear"] = 20
        STANCE.save(v, initial, data)
        var tuned = _model(v)
        check(is_equal_approx(tuned.front_grip, stock.front_grip * STANCE.grip_factor("front", STANCE.current(v,data), data)), v + ": front grip factor")
        check(is_equal_approx(tuned.rear_slide_grip, stock.rear_slide_grip * STANCE.grip_factor("rear", STANCE.current(v,data), data)), v + ": rear slide grip factor")
        STANCE.reset(v)
    var data: Dictionary = CARS.ref_stance_model("a86_kaiju")
    STANCE.save("a86_kaiju", {"steering_kit":"wisefab_angle"}, data)
    SETUP.set_handling("a86_kaiju", "revised")
    var revised = _model("a86_kaiju")
    check(is_equal_approx(revised.slide_drive_accel_limit, 4.6) and is_equal_approx(revised.powered_handbrake_grip, 0.45) and is_equal_approx(revised.slide_yaw_damping, 2.35), "KAIJU #149")
    check(is_equal_approx(revised.steer_lock_rest_deg, 52.5) and is_equal_approx(revised.steer_lock_mid_deg,31.0), "KAIJU WiseFab")
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/benchmark_sweepers.json")
    var production = _model("a86_kaiju")
    check(production.slide_drive_accel_limit == 0.0 and is_equal_approx(production.steer_lock_rest_deg,36.0), "ordinary track isolation")
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/reference/v11/ref01_ferropolis_v11.json")
    SETUP.set_handling("a86_kaiju", "original")
    check(_model("a86_kaiju").slide_drive_accel_limit == 0.0, "A/B reset")
    var hub = load("res://scenes/labs/nti_ref_lab_hub.tscn").instantiate()
    root.add_child(hub)
    await process_frame
    hub.cfg["car"] = "a86_kaiju"
    hub.show_setup()
    await process_frame
    check(hub.content.get_node_or_null("RefKitRow") != null, "kit selector")
    check(hub.content.get_node_or_null("KaijuHandlingRow") != null, "handling selector")
    check(hub.content.get_node_or_null("camber_front") != null, "camber UI")
    check(hub.content.get_node_or_null("spacer_mm_rear") != null, "spacer UI")
    hub.queue_free()
    STANCE.reset("a86_kaiju")
    SETUP.set_handling("a86_kaiju", "original")
    ProjectSettings.set_setting(SETUP.ACTIVE, false)
    print("REF SETUP checks ", checks, " failures ", fails)
    if fails == 0:
        print("PASS: nti_ref_vehicle_setup")
    quit(0 if fails == 0 else 1)
