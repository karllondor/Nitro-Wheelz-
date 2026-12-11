extends SceneTree
## KAIJU handling on dry flat asphalt, with the race's two 240 Hz substeps.
## KAIJU_TRACE_DIR optionally writes matched A/B traces and measurements.
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
const Drive = preload("res://scripts/driving/drive_model.gd")
const Race = preload("res://scenes/race.tscn")
const Park = preload("res://scripts/park/park_layout.gd")
const Style = preload("res://scripts/ui/hud_style.gd")

const KAIJU := "a86_kaiju"
const MODES := ["ARCADE", Cars.MODE_ARCADE_PLUS, Cars.MODE_REAL_POWER]
const TICKS := 240
const DT := 1.0 / TICKS
var failures: Array[String] = []
var output := OS.get_environment("KAIJU_TRACE_DIR")
var measurements := {}


func _initialize() -> void:
    call_deferred("_run")


func _check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)
        printerr("FAIL: ", message)


func _model(mode: String, speed := 0.0, car := KAIJU) -> NitroDriveModel:
    var model := Drive.new()
    Cars.configure_model(model, car, mode)
    model.reset(Vector2.ZERO, 0.0)
    model.velocity = model.forward() * speed
    return model


func _trace(key: String) -> FileAccess:
    if output.is_empty():
        return null
    var file := FileAccess.open(output.path_join(key + ".csv"), FileAccess.WRITE)
    if file != null:
        file.store_line("t_s,x_m,z_m,heading_rad,slip_deg,speed_mps,yaw_rad_s,rear_traction,steer,gas,drift")
    return file


func _log(file: FileAccess, tick: int, model: NitroDriveModel, steer: float, gas: float, drift: float) -> void:
    if file != null and tick % 12 == 0:
        file.store_csv_line([str(tick * DT), str(model.position.x), str(model.position.y),
            str(model.heading), str(model.drift_angle), str(model.speed_mps()), str(model.yaw_rate),
            str(model.rear_traction), str(steer), str(gas), str(drift)])


func _entry(mode: String, turn: float, throttle_step: bool) -> void:
    var key := "%s-%s-%s" % [mode, "throttle" if throttle_step else "entry", "right" if turn > 0 else "left"]
    var model := _model(mode, 14.0 if throttle_step else 12.0)
    var trace := _trace(key)
    var best_run := 0.0
    var run := 0.0
    var entry_time := -1.0
    var pre_step_angle := 0.0
    var post_step_peak := 0.0
    var peak_speed := 0.0
    for tick in range(16 * TICKS):
        var gas := 0.50 if throttle_step and tick < 2 * TICKS else 1.0
        var drift := 1.0 if throttle_step and tick < 43 else 0.0
        model.step(DT, 0.8 * turn, gas, 0.0, drift)
        _log(trace, tick, model, 0.8 * turn, gas, drift)
        var angle := -turn * model.drift_angle
        peak_speed = maxf(peak_speed, model.speed_mps())
        if entry_time < 0.0 and angle >= 20.0 and model.is_drifting():
            entry_time = (tick + 1) * DT
        if tick == 2 * TICKS - 1:
            pre_step_angle = angle
        if tick >= 2 * TICKS and tick < 4 * TICKS:
            post_step_peak = maxf(post_step_peak, angle)
        if angle >= 15.0 and angle <= 55.0 and model.is_drifting() and model.speed_mps() < 24.0:
            run += DT
            best_run = maxf(run, best_run)
        else:
            run = 0.0
    _check(best_run >= 8.0, "%s sustained drift only %.2f s" % [key, best_run])
    if throttle_step:
        _check(pre_step_angle >= 9.0 and post_step_peak >= pre_step_angle + 6.0,
            "%s throttle response %.1f -> %.1f deg" % [key, pre_step_angle, post_step_peak])
    else:
        _check(entry_time > 0.0 and entry_time <= 1.65 and peak_speed < 24.0,
            "%s power entry 20 deg in %.2f s, peak %.2f m/s" % [key, entry_time, peak_speed])
    var recovery := -1.0
    for tick in range(3 * TICKS):
        model.step(DT, 0.0, 0.0, 0.0, 0.0)
        _log(trace, 16 * TICKS + tick, model, 0.0, 0.0, 0.0)
        if (recovery < 0.0 and absf(model.drift_angle) < 5.0 and
                model.rear_traction >= 0.99 and model.signed_forward_speed_mps() > 1.0):
            recovery = (tick + 1) * DT
    _check(recovery > 0.0 and recovery <= 2.5 and absf(model.yaw_rate) < 0.18,
        "%s lift-off recovery %.2f s, residual yaw %.3f" % [key, recovery, model.yaw_rate])
    measurements[key] = {"entry_s": entry_time, "held_s": best_run, "peak_kmh": peak_speed * 3.6,
        "step_from_deg": pre_step_angle, "step_peak_deg": post_step_peak, "recovery_s": recovery}


func _gas_reapplication(mode: String, turn: float) -> void:
    var key := "%s-reapply-%s" % [mode, "right" if turn > 0 else "left"]
    var model := _model(mode, 20.0)
    var trace := _trace(key)
    for tick in range(TICKS):
        var drift := 1.0 if tick < 132 else 0.0
        model.step(DT, turn * 0.8, 0.0, 0.0, drift)
        _log(trace, tick, model, turn * 0.8, 0.0, drift)
    var from_angle := -turn * model.drift_angle
    var angle_at_half_second := 0.0
    var min_angle := from_angle
    for tick in range(2 * TICKS):
        model.step(DT, turn * 0.8, 1.0, 0.0, 0.0)
        _log(trace, TICKS + tick, model, turn * 0.8, 1.0, 0.0)
        min_angle = minf(min_angle, -turn * model.drift_angle)
        if tick == TICKS / 2 - 1:
            angle_at_half_second = -turn * model.drift_angle
    _check(from_angle >= 20.0 and min_angle >= from_angle - 3.0 and
        angle_at_half_second >= from_angle - 2.0 and model.is_drifting(),
        "%s binary GAS straightened %.1f deg to %.1f deg (min %.1f)" %
        [key, from_angle, angle_at_half_second, min_angle])
    measurements[key] = {"pre_gas_deg": from_angle, "half_second_after_deg": angle_at_half_second,
        "minimum_deg": min_angle, "final_deg": -turn * model.drift_angle}


## Circumcentre of three widely spaced trajectory samples. All remaining samples
## have to agree with this one centre, and the lap count comes from position.
func _circle(points: PackedVector2Array) -> Vector2:
    var a := points[0]
    var b := points[points.size() / 3] - a
    var c := points[points.size() * 2 / 3] - a
    var area := 2.0 * b.cross(c)
    if absf(area) < 0.01:
        return Vector2.INF
    return a + Vector2(c.y * b.length_squared() - b.y * c.length_squared(),
        b.x * c.length_squared() - c.x * b.length_squared()) / area


func _orbit(points: PackedVector2Array, centre: Vector2, turn: float) -> Vector3:
    var radius := points[0].distance_to(centre)
    var max_error := 0.0
    var radians := 0.0
    for i in range(1, points.size()):
        var radial := points[i] - centre
        radians += (points[i - 1] - centre).angle_to(radial) * turn
        max_error = maxf(max_error, absf(radial.length() - radius))
    return Vector3(radians / TAU, radius, max_error)


func _donuts(mode: String, turn: float) -> void:
    var key := "%s-donuts-%s" % [mode, "right" if turn > 0 else "left"]
    var model := _model(mode)
    var trace := _trace(key)
    var points := PackedVector2Array()
    var min_angle := INF
    var max_angle := 0.0
    var min_speed := INF
    var max_speed := 0.0
    var heading_turns := 0.0
    for tick in range(27 * TICKS):
        model.step(DT, turn, 1.0, 0.0, 1.0)
        _log(trace, tick, model, turn, 1.0, 1.0)
        if tick >= 9 * TICKS:
            min_angle = minf(min_angle, -turn * model.drift_angle)
            max_angle = maxf(max_angle, -turn * model.drift_angle)
            min_speed = minf(min_speed, model.speed_mps())
            max_speed = maxf(max_speed, model.speed_mps())
            heading_turns += turn * model.yaw_rate * DT / TAU
            if tick % 12 == 0:
                points.append(model.position)
    var centre := _circle(points)
    var orbit := _orbit(points, centre, turn) if centre.is_finite() else Vector3.ZERO
    _check(orbit.x >= 3.0 and heading_turns >= 3.0 and orbit.y >= 2.0 and orbit.y <= 11.0 and orbit.z <= 1.25,
        "%s orbit %s (laps, radius m, error m), body turns %.2f" % [key, orbit, heading_turns])
    _check(min_angle >= 10.0 and max_angle <= 45.0 and min_speed > 4.0 and max_speed < 11.0,
        "%s slip %.1f–%.1f deg, speed %.1f–%.1f m/s" % [key, min_angle, max_angle, min_speed, max_speed])
    measurements[key] = {"laps": orbit.x, "radius_m": orbit.y, "radial_error_m": orbit.z,
        "heading_turns": heading_turns, "min_slip_deg": min_angle, "max_slip_deg": max_angle,
        "min_speed_kmh": min_speed * 3.6, "max_speed_kmh": max_speed * 3.6}


## Check the actual intersection of the two steering transitions on the ground.
func _crossover(a: PackedVector2Array, b: PackedVector2Array) -> Vector2:
    for i in range(1, mini(a.size(), 50)):
        for j in range(1, mini(b.size(), 50)):
            var point: Variant = Geometry2D.segment_intersects_segment(a[i - 1], a[i], b[j - 1], b[j])
            if point != null:
                return point
    return Vector2.INF


func _figure_eight(mode: String, first_turn: float) -> void:
    var key := "%s-eight-%s" % [mode, "right" if first_turn > 0 else "left"]
    var model := _model(mode)
    var trace := _trace(key)
    var paths: Array[PackedVector2Array] = []
    var slip_peaks: Array[float] = []
    var turns: Array[float] = []
    var ticks := 0
    for tick in range(9 * TICKS):
        model.step(DT, first_turn, 1.0, 0.0, 1.0)
        _log(trace, ticks, model, first_turn, 1.0, 1.0)
        ticks += 1
    # Two opposite lobes plus their approach and exit. Switching before a full
    # revolution gives the car room to cross between the lobes as yaw reverses.
    for arc in range(4):
        var steer := first_turn if arc % 2 == 0 else -first_turn
        var travel_turn := 0.0
        var peak_slip := 0.0
        var previous := model.velocity
        var points := PackedVector2Array()
        for tick in range(10 * TICKS):
            model.step(DT, steer, 1.0, 0.0, 1.0)
            _log(trace, ticks, model, steer, 1.0, 1.0)
            ticks += 1
            travel_turn += steer * previous.angle_to(model.velocity)
            previous = model.velocity
            peak_slip = maxf(peak_slip, -steer * model.drift_angle)
            if tick % 12 == 0:
                points.append(model.position)
            if travel_turn >= 0.78 * TAU:
                break
        paths.append(points)
        slip_peaks.append(peak_slip)
        turns.append(travel_turn / TAU)
    var first := _crossover(paths[1], paths[2])
    var second := _crossover(paths[2], paths[3])
    var gap := first.distance_to(second) if first.is_finite() and second.is_finite() else -1.0
    _check(gap >= 0.0 and gap <= 2.0 and turns[1] >= 0.78 and turns[2] >= 0.78 and
        slip_peaks[1] >= 10.0 and slip_peaks[1] <= 55.0 and slip_peaks[2] >= 10.0 and slip_peaks[2] <= 55.0,
        "%s figure-eight turns %s, slip %s, crossover %.2f m" % [key, turns, slip_peaks, gap])
    measurements[key] = {"crossover_gap_m": gap, "first_lobe_turns": turns[1],
        "second_lobe_turns": turns[2], "first_slip_deg": slip_peaks[1], "second_slip_deg": slip_peaks[2],
        "first_crossing": [first.x, first.y] if first.is_finite() else [],
        "second_crossing": [second.x, second.y] if second.is_finite() else []}


func _touch_event(id: int, at: Vector2, down: bool, canceled := false) -> void:
    var event := InputEventScreenTouch.new()
    event.index = id
    event.position = at
    event.pressed = down
    event.canceled = canceled
    root.push_input(event, true)


func _touch_and_wheels() -> void:
    Style.profile_override = "mobile"
    root.content_scale_size = Vector2i.ZERO
    root.size = Vector2i(450, 800)
    ProjectSettings.set_setting("nitro/selected_track", Park.TRACK_PATH)
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting("nitro/car_variant", KAIJU)
    Cars.set_physics_mode(Cars.MODE_ARCADE_PLUS)
    var race := Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    await process_frame
    var touch: NitroRaceTouch = race.touch
    var geo: Dictionary = touch._layout()
    var gas: Vector2 = geo.gas.get_center()
    var drift: Vector2 = geo.drift.get_center()
    var stick: Vector2 = geo.joystick_center
    var lock_pos := stick + Vector2(geo.joystick_radius, 0.0)
    _check(root.get_visible_rect().size.y > root.get_visible_rect().size.x and touch.visible,
        "portrait touch race must be live")
    _touch_event(7, gas, true)
    _touch_event(2, drift, true)
    _touch_event(9, stick, true)
    var drag := InputEventScreenDrag.new()
    drag.index = 9
    drag.position = lock_pos
    root.push_input(drag, true)
    _check(touch.throttle == 1.0 and touch.handbrake == 1.0 and touch.steer > 0.99,
        "GAS, DRIFT and joystick must be captured simultaneously")
    # Real race physics and endpoints under the same inputs, with different visible rims.
    var car: NitroGlbCar = race.car_root
    var axles := Vector2(car.wheel_radius_front, car.wheel_radius_rear)
    var first_trace := PackedVector2Array()
    var second_trace := PackedVector2Array()
    for attempt in range(2):
        race.model.reset(Park.START_POS, Park.START_HEADING)
        for tick in range(120 * 6):
            race._physics_process(1.0 / 120.0)
            if tick % 12 == 0:
                if attempt == 0:
                    first_trace.append(race.model.position)
                else:
                    second_trace.append(race.model.position)
        _check(race.model.rear_traction < 0.65 and absf(race.model.drift_angle) > 10.0,
            "the simultaneous inputs must reach the actual KAIJU model on the park")
        if attempt == 0:
            var alternate: Dictionary = car.cosmetic.duplicate()
            alternate["wheel_asset_id"] = "wheel_five05_silver"
            _check(car.cosmetic["wheel_asset_id"] != alternate["wheel_asset_id"], "distinct Factory wheels required")
            car.apply_wheels(alternate)
    _check(first_trace == second_trace and axles == Vector2(car.wheel_radius_front, car.wheel_radius_rear),
        "wheel design changed trajectory or per-axle hubs")
    race._physics_process(1.0 / 120.0)
    _touch_event(7, Vector2.ZERO, false, true)
    _check(touch.throttle == 0.0 and touch.handbrake == 1.0 and touch.steer > 0.99,
        "canceling GAS must leave DRIFT and steering held")
    _touch_event(2, Vector2.ZERO, false)
    _touch_event(9, Vector2.ZERO, false)
    _check(touch.contacts.is_empty() and touch.steer == 0.0 and touch.handbrake == 0.0,
        "each release clears its own contact")
    race.free()


func _low_speed_entry(mode: String) -> void:
    var model := _model(mode)
    var breakaway := -1.0
    var angle_entry := -1.0
    for tick in range(5 * TICKS):
        model.step(DT, 1.0, 1.0, 0.0, 0.0)
        if breakaway < 0.0 and model.rear_traction < 0.9:
            breakaway = (tick + 1) * DT
            _check(model.speed_mps() < 8.0, mode + " misses the low-speed powered_donut gate")
        if angle_entry < 0.0 and model.drift_angle <= -20.0 and model.is_drifting():
            angle_entry = (tick + 1) * DT
    _check(breakaway > 0.0 and angle_entry > 0.0 and angle_entry < 2.8,
        "%s stationary GAS + steer: rear breakaway %.2f s, slide %.2f s" % [mode, breakaway, angle_entry])
    measurements[mode + "-standing-entry"] = {"breakaway_s": breakaway, "entry_s": angle_entry}


func _fast_steering(mode: String) -> void:
    var model := _model(mode, 150.0 / 3.6)
    var locks := Vector3(model._max_steer_for_speed(0.0), model._max_steer_for_speed(20.0),
        model._max_steer_for_speed(45.0))
    _check(locks.is_equal_approx(Vector3(deg_to_rad(36.0), deg_to_rad(22.0), deg_to_rad(8.0))),
        mode + " steering lock curve changed")
    var peak_yaw := 0.0
    var peak_slip := 0.0
    for tick in range(2 * TICKS):
        var steer := 0.65 if tick < TICKS / 2 else 0.0
        model.step(DT, steer, 1.0, 0.0, 0.0)
        peak_yaw = maxf(peak_yaw, absf(model.yaw_rate))
        peak_slip = maxf(peak_slip, absf(model.drift_angle))
    _check(peak_yaw <= 0.5 and peak_slip <= 12.0 and model.speed_kmh() > 100.0,
        "%s 150 km/h correction: yaw %.2f, slip %.1f, final %.1f km/h" %
        [mode, peak_yaw, peak_slip, model.speed_kmh()])
    measurements[mode + "-fast-steering"] = {"peak_yaw_rad_s": peak_yaw, "peak_slip_deg": peak_slip,
        "final_kmh": model.speed_kmh()}


func _straight_and_reference_traces() -> void:
    var engine: Dictionary = Cars.profile(KAIJU)["performance"]
    _check(engine.power_ps == 650 and engine.torque_nm == 780, "KAIJU specification must be 650 PS / 780 Nm")
    for mode in MODES:
        for car in Cars.ORDER:
            var model := _model(mode, 0.0, car)
            var straight_time := -1.0
            var trace := _trace("%s-reference-%s" % [mode, car])
            for tick in range(12 * TICKS):
                var steer := 0.0 if tick < 6 * TICKS or car == KAIJU else 0.75
                var gas := 1.0 if tick < 10 * TICKS else 0.0
                var drift := 1.0 if car != KAIJU and tick >= 6 * TICKS and tick < 6 * TICKS + 43 else 0.0
                model.step(DT, steer, gas, 0.0, drift)
                _log(trace, tick, model, steer, gas, drift)
                if straight_time < 0.0 and model.speed_kmh() >= 100.0:
                    straight_time = (tick + 1) * DT
                if car == KAIJU and tick == 6 * TICKS - 1:
                    _check(model.rear_traction == 1.0 and model.yaw_rate == 0.0,
                        "GAS on a straight must retain grip and produce no yaw")
            if car == KAIJU:
                measurements["%s-0-100" % mode] = straight_time
                var expected := 1.175 if mode != Cars.MODE_REAL_POWER else 5.95
                _check(absf(straight_time - expected) <= (0.02 if mode != Cars.MODE_REAL_POWER else 0.5),
                    "%s KAIJU launch: 0–100 in %.3f s" % [mode, straight_time])


func _run() -> void:
    var prev_mode := Cars.physics_mode()
    var prev_baseline := Cars.baseline_physics_forced()
    Cars.set_baseline_physics_forced(false)
    for mode in MODES:
        _low_speed_entry(mode)
        _fast_steering(mode)
        for turn in [-1.0, 1.0]:
            _entry(mode, turn, false)
            _entry(mode, turn, true)
            _gas_reapplication(mode, turn)
            _donuts(mode, turn)
            _figure_eight(mode, turn)
    _straight_and_reference_traces()
    await _touch_and_wheels()
    Cars.set_physics_mode(prev_mode)
    Cars.set_baseline_physics_forced(prev_baseline)
    if not output.is_empty():
        var file := FileAccess.open(output.path_join("metrics.json"), FileAccess.WRITE)
        if file != null:
            file.store_string(JSON.stringify(measurements, "  ") + "\n")
    if failures.is_empty():
        print("PASS: KAIJU three-mode power entry, sustained drift, throttle step, lift-off, figure-eight, three orbits each way, portrait three-contact input and wheel parity")
    quit(0 if failures.is_empty() else 1)
