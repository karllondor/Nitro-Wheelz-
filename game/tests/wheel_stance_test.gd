extends SceneTree
## Wheel stance and steering kits (owner brief 2026-12-09):
##  * every factory car has a drift camber (front <= -3 deg, rear between -2 and -4 deg, gentler than the front) and wheel_out_m data;
##  * the hub pivots sit outwards by exactly wheel_out_m on both sides (left = -X, right = +X of the hub) and the
##    camber leans the TOP of the tyre towards the car on both sides;
##  * STANDARD steering = the old behaviour (drawn angle == drive model angle, no kingpin camber);
##  * the player's stance (camber / spacers per axle, saved in user://nitro_stance.cfg) is drawn live and clamped;
##  * kits draw the REAL lock (gain 1, capped) and lean the OUTSIDE wheel further negative, the inside towards zero;
##  * STANDARD changes no steering number; ODESSA CNC / WISEFAB ANGLE widen the drive model's lock (configure_model),
##    in tiers; camber, spacers and the car profile never touch handling.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const STANCE = preload("res://scripts/vehicles/car_stance.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const IDS: Array[String] = ["e30", "red", "white", "blue", "flame", "a86_kitsune", "a86_kaiju"]

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var backup := ConfigFile.new()
    var had: bool = backup.load(COSMETICS.GARAGE_PATH) == OK
    var stance_backup := ConfigFile.new()
    var had_stance: bool = stance_backup.load(STANCE.PATH) == OK
    DirAccess.remove_absolute(ProjectSettings.globalize_path(STANCE.PATH))
    var was_models: bool = CARS.factory_test_models()
    CARS.set_factory_test_models(true)
    var err: String = await _checks()
    CARS.set_factory_test_models(was_models)
    if had_stance:
        stance_backup.save(STANCE.PATH)
    else:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(STANCE.PATH))
    if had:
        backup.save(COSMETICS.GARAGE_PATH)
    else:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(COSMETICS.GARAGE_PATH))
    if not err.is_empty():
        printerr("FAIL: " + err)
        quit(1)
        return
    print("PASS: wheel stance + steering kits: drift camber (rear gentler) and wheel_out_m on %d cars, hubs out on both sides, top of the tyre leans in, saved player stance (camber / spacers per axle) drawn and clamped, STANDARD = old steering, kits draw the real lock with kingpin camber and widen the drive model lock in tiers, replay shows the kit" % IDS.size())
    print("NOT RUN: owner visual acceptance on a phone; the garage UI is covered by creative_tools_test")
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
    var sport: Dictionary = STANCE.kit_lock_add("odessa_cnc")
    var pro: Dictionary = STANCE.kit_lock_add("wisefab_angle")
    var none: Dictionary = STANCE.kit_lock_add("standard")
    if none.rest != 0.0 or none.mid != 0.0 or none.high != 0.0:
        return "STANDARD must not widen the lock"
    if not (sport.rest > 0.0 and pro.rest > sport.rest and pro.mid > sport.mid and sport.mid > 0.0 and pro.high > sport.high):
        return "the kit tiers must widen the lock one after the other"
    for kit_id in kits.keys():
        if float(kits[kit_id]["visual_gain"]) != 1.0:
            return "%s: kits draw the real lock (visual_gain 1)" % kit_id
    for id in IDS:
        var car: NitroGlbCar = CARS.make(id) as NitroGlbCar
        if car == null:
            return "%s is not a factory GLB car" % id
        root.add_child(car)
        await process_frame
        var model: Dictionary = car.profile.get("model", {})
        var cam: Dictionary = model.get("camber_deg", {})
        var out: Dictionary = model.get("wheel_out_m", {})
        if float(cam.get("front", 0.0)) > -3.0 or float(cam.get("rear", 0.0)) > -2.0 or float(cam.get("rear", 0.0)) < -4.0 or float(cam.get("rear", 0.0)) <= float(cam.get("front", 0.0)):
            return "%s camber %s: drift stance wants front <= -3 and a gentler rear between -2 and -4" % [id, str(cam)]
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
            car.set_motion(deg_to_rad(36.0), 5.0, 0.016)      # lock to the right
            var shown: float = -(car.front_wheels[0] as Node3D).rotation.y
            if absf(shown - deg_to_rad(36.0)) > 1e-6:
                return "%s %s draws %.2f deg, wanted the real 36" % [id, kit_id, rad_to_deg(shown)]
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
    return await _player_stance()

func _player_stance() -> String:
    var id := "a86_kaiju"
    var model: Dictionary = CARS.stance_model(id)
    var def: Dictionary = STANCE.defaults(model)
    if float(def.camber_front) != -5.0 or float(def.camber_rear) != -3.5:
        return "KAIJU default stance %s" % str(def)
    # clamping and snapping
    var clamp_s: Dictionary = STANCE.sanitize({"camber_front": -20.0, "camber_rear": 4.0, "spacer_mm_front": 99, "spacer_mm_rear": -3, "steering_kit": "nope"}, model)
    if clamp_s.camber_front != -9.0 or clamp_s.camber_rear != 0.0 or clamp_s.spacer_mm_front != 40 or clamp_s.spacer_mm_rear != 0 or clamp_s.steering_kit != "standard":
        return "stance clamp %s" % str(clamp_s)
    # wheel colour: only "#rrggbb" survives, "" = the design's own colour
    if STANCE.sanitize({"wheel_color": "#C6A04A"}, model).wheel_color != "#c6a04a" or STANCE.sanitize({"wheel_color": "gold"}, model).wheel_color != "" \
            or STANCE.sanitize({}, model).wheel_color != "" or STANCE.sanitize({"wheel_color": "#12345"}, model).wheel_color != "":
        return "wheel colour sanitising"
    # a saved stance is drawn on the player's car (and not on a remote one)
    STANCE.save(id, {"camber_front": -7.0, "camber_rear": -1.5, "spacer_mm_front": 10, "spacer_mm_rear": 25, "steering_kit": "wisefab_angle"}, model)
    var car: NitroGlbCar = CARS.make(id) as NitroGlbCar
    root.add_child(car)
    await process_frame
    var out: Dictionary = model.get("wheel_out_m", {})
    for front in [true, false]:
        for left in [true, false]:
            var tilt := _camber(car, front, left)
            var pivot := tilt.get_parent() as Node3D
            var want_out: float = (float(out["front" if front else "rear"]) + (0.010 if front else 0.025)) * (-1.0 if left else 1.0)
            if absf(pivot.position.x - want_out) > 1e-6:
                return "saved spacer: hub x %.4f, wanted %.4f" % [pivot.position.x, want_out]
            if absf(rad_to_deg(absf(tilt.rotation.z)) - (7.0 if front else 1.5)) > 0.01:
                return "saved camber %s drawn %.2f" % ["front" if front else "rear", rad_to_deg(absf(tilt.rotation.z))]
    if car.steering_kit_id != "wisefab_angle":
        return "the saved steering kit is not fitted"
    # live change (garage preview)
    car.apply_stance({"camber_front": -2.0, "camber_rear": -2.0, "spacer_mm_front": 0, "spacer_mm_rear": 0, "steering_kit": "standard"})
    if absf(rad_to_deg(absf(_camber(car, true, true).rotation.z)) - 2.0) > 0.01:
        return "apply_stance did not update the camber live"
    # replay: show_steer draws a recorded angle with the kit's kingpin camber
    car.set_steering_kit("wisefab_angle")
    car.show_steer(deg_to_rad(52.0))
    if absf(-(car.front_wheels[0] as Node3D).rotation.y - deg_to_rad(52.0)) > 1e-6:
        return "show_steer did not draw the recorded angle"
    var remote: NitroGlbCar = CARS.make(id, {}) as NitroGlbCar
    if remote != null:
        if remote.steering_kit_id != "standard":
            return "a remote car must not wear the local player's kit"
        remote.free()
    car.queue_free()
    # physics: STANDARD adds nothing, the kits widen the lock in tiers, the player's car only
    var base := DRIVE.new()
    base.apply_profile(CARS.handling(id))
    var tiers: Array = []
    for kit_id in ["standard", "odessa_cnc", "wisefab_angle"]:
        STANCE.save(id, {"steering_kit": kit_id}, model)
        var m := DRIVE.new()
        CARS.configure_model(m, id)
        tiers.append(m)
        var add: Dictionary = STANCE.kit_lock_add(kit_id)
        if absf(m.steer_lock_rest_deg - base.steer_lock_rest_deg - float(add.rest)) > 1e-6 or absf(m._max_steer_for_speed(20.0) - deg_to_rad(base.steer_lock_mid_deg + float(add.mid))) > 1e-6:
            return "%s: configure_model lock rest %.2f / mid %.2f" % [kit_id, m.steer_lock_rest_deg, rad_to_deg(m._max_steer_for_speed(20.0))]
        if m.front_grip != base.front_grip or m.rear_grip != base.rear_grip or m.drive_accel != base.drive_accel:
            return "%s: a kit may only change the steering lock" % kit_id
    if not (tiers[1].steer_lock_rest_deg > tiers[0].steer_lock_rest_deg and tiers[2].steer_lock_rest_deg > tiers[1].steer_lock_rest_deg):
        return "kit tiers do not widen the lock"
    # grip: the car's own stance = exactly 1.0; too much camber costs, a little spacer helps, front/rear apart
    if STANCE.grip_factor("front", STANCE.defaults(model), model) != 1.0 or STANCE.grip_factor("rear", STANCE.defaults(model), model) != 1.0:
        return "the default stance must be grip 1.0"
    var wild: Dictionary = STANCE.sanitize({"camber_front": -9.0}, model)
    var tame: Dictionary = STANCE.sanitize({"camber_front": -3.0, "spacer_mm_front": 15}, model)
    if not (STANCE.grip_factor("front", wild, model) < 0.95 and STANCE.grip_factor("front", tame, model) > 1.0):
        return "camber -9 must cost grip, -3 with a spacer must gain: %.3f / %.3f" % [STANCE.grip_factor("front", wild, model), STANCE.grip_factor("front", tame, model)]
    if STANCE.grip_factor("rear", wild, model) != 1.0:
        return "front camber must not change the rear grip"
    STANCE.save(id, {"camber_front": -9.0, "steering_kit": "standard"}, model)
    var gm := DRIVE.new()
    CARS.configure_model(gm, id)
    if absf(gm.front_grip - base.front_grip * STANCE.grip_factor("front", wild, model)) > 1e-9 or gm.rear_grip != base.rear_grip:
        return "configure_model must scale the front grip only (%.4f vs %.4f)" % [gm.front_grip, base.front_grip]
    STANCE.reset(id)
    var after := DRIVE.new()
    CARS.configure_model(after, id)
    if after.steer_lock_rest_deg != base.steer_lock_rest_deg:
        return "reset must give back the STANDARD lock"
    return ""
