extends SceneTree
## Wheel stance and steering kits (owner brief 2026-12-09), all cosmetic:
##  * every factory car has a drift camber (front <= -3 deg, rear steeper than the front) and wheel_out_m data;
##  * the hub pivots sit outwards by exactly wheel_out_m on both sides (left = -X, right = +X of the hub) and the
##    camber leans the TOP of the tyre towards the car on both sides;
##  * STANDARD steering = the old behaviour (drawn angle == drive model angle, no kingpin camber);
##  * SPORT (Odessa CNC) / PRO (WiseFab angle kit) draw a larger lock, capped, and lean the OUTSIDE wheel further
##    negative and the inside wheel towards zero;
##  * the steering kit never touches the drive model: handling and the profile are read-only here.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const IDS: Array[String] = ["e30", "red", "white", "blue", "flame", "a86_kitsune", "a86_kaiju"]

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var backup := ConfigFile.new()
    var had: bool = backup.load(COSMETICS.GARAGE_PATH) == OK
    var was_models: bool = CARS.factory_test_models()
    CARS.set_factory_test_models(true)
    var err: String = await _checks()
    CARS.set_factory_test_models(was_models)
    if had:
        backup.save(COSMETICS.GARAGE_PATH)
    else:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(COSMETICS.GARAGE_PATH))
    if not err.is_empty():
        printerr("FAIL: " + err)
        quit(1)
        return
    print("PASS: wheel stance + steering kits: drift camber and wheel_out_m on %d cars, hubs out on both sides, top of the tyre leans in, STANDARD = old steering, Odessa CNC / WiseFab angle kit draw a capped larger lock with kingpin camber (outside more negative, inside less), drive model untouched" % IDS.size())
    print("NOT RUN: owner visual acceptance on a phone; the kits are not wired to the tuning UI or the saves")
    for _f in range(3):
        await process_frame
    quit(0)

func _camber(car: NitroGlbCar, front: bool, left: bool) -> Node3D:
    for w in car.wheel_mounts:
        if bool(w.get_meta("front")) == front and bool(w.get_meta("left")) == left:
            return (w.get_parent() as Node3D)
    return null

func _checks() -> String:
    var kits: Dictionary = NitroGlbCar.steering_kits()
    for id in ["standard", "odessa_cnc", "wisefab_angle"]:
        if not kits.has(id):
            return "steering kit %s missing from steering_kits.json" % id
    if float(kits["standard"]["visual_gain"]) != 1.0 or float(kits["standard"]["caster_deg"]) != 0.0:
        return "STANDARD must be the old steering (gain 1, no kingpin camber)"
    if not (float(kits["odessa_cnc"]["visual_gain"]) > 1.0 and float(kits["wisefab_angle"]["visual_gain"]) > float(kits["odessa_cnc"]["visual_gain"])):
        return "the kit tiers must draw a larger lock one after the other"
    for id in IDS:
        var car: NitroGlbCar = CARS.make(id) as NitroGlbCar
        if car == null:
            return "%s is not a factory GLB car" % id
        root.add_child(car)
        await process_frame
        var model: Dictionary = car.profile.get("model", {})
        var cam: Dictionary = model.get("camber_deg", {})
        var out: Dictionary = model.get("wheel_out_m", {})
        if float(cam.get("front", 0.0)) > -3.0 or float(cam.get("rear", 0.0)) >= float(cam.get("front", 0.0)):
            return "%s camber %s: drift stance wants front <= -3 and rear steeper" % [id, str(cam)]
        if float(out.get("front", 0.0)) < 0.01 or float(out.get("rear", 0.0)) < 0.01 or float(out.get("front", 0.0)) > 0.06:
            return "%s wheel_out_m %s outside 0.01..0.06 m" % [id, str(out)]
        for front in [true, false]:
            for left in [true, false]:
                var tilt := _camber(car, front, left)
                if tilt == null:
                    return "%s: missing %s %s wheel" % [id, "front" if front else "rear", "left" if left else "right"]
                var pivot := tilt.get_parent() as Node3D
                var want: float = float(out["front" if front else "rear"]) * (-1.0 if left else 1.0)
                if absf(pivot.position.x - want) > 1e-6:
                    return "%s hub out %.4f, wanted %.4f" % [id, pivot.position.x, want]
                var tilt_deg: float = rad_to_deg(absf(tilt.rotation.z))
                var base: float = absf(float(cam["front" if front else "rear"]))
                if absf(tilt_deg - base) > 0.01:
                    return "%s %s camber %.2f deg, data %.2f" % [id, "front" if front else "rear", tilt_deg, base]
                # the top of the tyre (local +Y) must lean towards the car's centre line
                var lean: float = (tilt.global_transform.basis * Vector3.UP).x
                var side_out: float = signf(pivot.global_position.x - car.global_position.x)
                if lean * side_out >= 0.0:
                    return "%s %s %s: the tyre top leans OUT (negative camber must lean in)" % [id, "front" if front else "rear", "left" if left else "right"]
        # steering kits
        var drive_before: Dictionary = car.profile.duplicate(true)
        car.set_steering_kit("standard")
        car.set_motion(0.5, 5.0, 0.016)
        for w in car.front_wheels:
            if absf(w.rotation.y + 0.5) > 1e-6:
                return "%s STANDARD must draw the drive model's angle" % id
        for kit_id in ["odessa_cnc", "wisefab_angle"]:
            car.set_steering_kit(kit_id)
            var kit: Dictionary = kits[kit_id]
            var cap: float = deg_to_rad(float(kit["max_deg"]))
            car.set_motion(deg_to_rad(36.0), 5.0, 0.016)      # full lock to the right
            var shown: float = -(car.front_wheels[0] as Node3D).rotation.y
            var expect: float = minf(deg_to_rad(36.0) * float(kit["visual_gain"]), cap)
            if absf(shown - expect) > 1e-6 or shown <= deg_to_rad(36.0):
                return "%s %s draws %.2f deg, wanted %.2f (> 36)" % [id, kit_id, rad_to_deg(shown), rad_to_deg(expect)]
            car.set_motion(deg_to_rad(80.0), 5.0, 0.016)      # way past the lock: capped
            if absf(-(car.front_wheels[0] as Node3D).rotation.y - cap) > 1e-6:
                return "%s %s must cap the drawn lock at %.0f deg" % [id, kit_id, float(kit["max_deg"])]
            car.set_motion(deg_to_rad(36.0), 5.0, 0.016)
            var l_tilt := _camber(car, true, true)
            var r_tilt := _camber(car, true, false)
            var base_l: float = float((l_tilt.get_parent() as Node3D).get_meta("camber_rad"))
            var base_r: float = float((r_tilt.get_parent() as Node3D).get_meta("camber_rad"))
            # right turn: the LEFT wheel is outside: more negative camber (|z| grows); the right wheel loses it
            if absf(l_tilt.rotation.z) <= absf(base_l) + 1e-6 or absf(r_tilt.rotation.z) >= absf(base_r) - 1e-6:
                return "%s %s: the outside wheel must gain negative camber and the inside wheel lose it" % [id, kit_id]
            var gain: float = rad_to_deg(absf(l_tilt.rotation.z) - absf(base_l))
            var want_gain: float = float(kit["caster_deg"]) * sin(shown)
            if absf(gain - want_gain) > 0.01:
                return "%s %s kingpin camber %.3f deg, wanted %.3f" % [id, kit_id, gain, want_gain]
            car.set_motion(0.0, 5.0, 0.016)
            if absf(l_tilt.rotation.z - base_l) > 1e-6 or absf(r_tilt.rotation.z - base_r) > 1e-6:
                return "%s %s: straight ahead must restore the static camber" % [id, kit_id]
        if car.profile != drive_before:
            return "%s: a steering kit must not change the car profile / handling" % id
        car.queue_free()
        await process_frame
    return ""
