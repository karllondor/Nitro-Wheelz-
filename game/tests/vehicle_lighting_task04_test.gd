extends SceneTree

const LAMPS = preload("res://scripts/lighting/car_lamps.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const NET = preload("res://scripts/net/net_protocol.gd")
const RACE = preload("res://scenes/race.tscn")
var failures := PackedStringArray()

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    _check(LAMPS.POSITION == 1 and LAMPS.BRAKING == 2, "preserve local position and brake bits")
    _check(NET.LAMP_POSITION_BIT == 16 and NET.LAMP_BRAKE_BIT == 32, "preserve LAN position and brake bits")
    for variant in CARS.ORDER:
        _check_car(variant)
        await process_frame
    if OS.get_cmdline_user_args().has("integration-patch"):
        _check_race_reverse()
        await process_frame
    if failures.is_empty():
        print("PASS: beam calibration, five car mounts, AUTO/ON/OFF, STOP spill, replay restore and LAN state")
    else:
        printerr("FAIL: " + "; ".join(failures))
    quit(0 if failures.is_empty() else 1)

func _check_car(variant: String) -> void:
    var car := CARS.make(variant)
    car.scale = Vector3.ONE * 1.15
    root.add_child(car)
    var lamps := LAMPS.new()
    lamps.setup(car, variant)
    var spill := car.get_node("Rear lamp spill") as SpotLight3D
    _check(lamps.spots.size() == 2, variant + " has two distinct emitters")
    for beam in lamps.spots:
        _check(is_equal_approx(beam.spot_range, 64.8) and beam.spot_angle >= 22.0
            and beam.spot_angle <= 25.0 and not beam.shadow_enabled, variant + " beam range, angle and shadows")
        _check((-beam.transform.basis.z).x * beam.position.x > 0.0, variant + " beams aim outwards")
    _check(not spill.shadow_enabled and spill.spot_range <= 3.4, variant + " spill is short and shadowless")
    _check((-spill.transform.basis.z).y < 0.0 and (-spill.transform.basis.z).z > 0.0,
        variant + " spill points down and behind")
    for mode in LAMPS.MODE_LABELS.size():
        lamps.mode = mode
        for preset in TIME.LABELS.size():
            var driving := mode == LAMPS.Mode.ON or (mode == LAMPS.Mode.AUTO and TIME.requires_headlights(preset))
            var position := LAMPS.POSITION if driving else 0
            lamps.set_local(preset, false, false)
            _check(lamps.bits == position and spill.visible == driving, variant + " position state")
            lamps.set_local(preset, true, false)
            _check(lamps.bits == (position | LAMPS.BRAKING) and spill.visible
                and spill.light_energy > LAMPS.TAIL_ENERGY and not lamps.get_replay_state().reverse,
                variant + " same-tick STOP spill with brake only")
            lamps.set_local(preset, false, true, true)
            _check(lamps.bits == (position | LAMPS.BRAKING) and lamps.get_replay_state().reverse,
                variant + " reverse and handbrake coexist")
            lamps.set_local(preset, false, false, true)
            _check(lamps.bits == position and spill.visible == driving and lamps.get_replay_state().reverse,
                variant + " reverse without STOP")
    var snapshot := lamps.get_replay_state()
    snapshot.lamp_bits = LAMPS.BRAKING
    _check(lamps.bits == 0, variant + " snapshot is independent")
    lamps.set_remote(LAMPS.POSITION | 128)
    _check(lamps.bits == LAMPS.POSITION and not lamps.get_replay_state().reverse,
        variant + " legacy packets ignore unknown bits and clear reverse")
    lamps.set_replay_state(snapshot.lamp_bits, snapshot.reverse)
    _check(lamps.get_replay_state() == snapshot and not lamps.spots[0].visible and spill.visible,
        variant + " replay restore bypasses current mode")
    for lens in lamps._reverse_lenses:
        _check(lens.visible, variant + " reverse lens visible immediately after restore")
    lamps.set_rear_spill_enabled(false)
    _check(not spill.visible and lamps.bits == LAMPS.BRAKING, variant + " spill gate preserves state")
    lamps.set_rear_spill_enabled(true)
    _check(spill.visible, variant + " spill gate restores state")
    lamps.set_replay_state(0)
    for lens in lamps._reverse_lenses:
        _check(not lens.visible, variant + " seeking to older replay clears reverse")
    car.queue_free()

func _check_race_reverse() -> void:
    ProjectSettings.set_setting("nitro/car_variant", "white")
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting("nitro/selected_track", NET.PARK_PATH)
    var race := RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.touch.hide()
    race._set_lamp_mode(LAMPS.Mode.OFF)
    race.model.reset(Vector2(-5, 30), 0.0)
    race.model.velocity = race.model.forward() * 8.0
    Input.action_press("brake")
    race._physics_process(1.0 / 120.0)
    _check(race.lamps.bits == LAMPS.BRAKING and not race.lamps.get_replay_state().reverse,
        "ordinary forward braking only lights STOP")
    race.model.reset(Vector2(-5, 30), 0.0)
    for i in 12:
        race._physics_process(1.0 / 120.0)
    _check(race.model.is_reversing() and race.lamps.get_replay_state().reverse, "real reverse engages the white lenses")
    Input.action_release("brake")
    race._physics_process(1.0 / 120.0)
    _check(race.lamps.bits == 0 and race.lamps.get_replay_state().reverse, "reverse coasting keeps white and clears STOP")
    Input.action_press("throttle")
    race._physics_process(1.0 / 120.0)
    _check(not race.lamps.get_replay_state().reverse, "forward intent disengages reverse")
    Input.action_release("throttle")
    race.model.reset(Vector2(-5, 30), 0.0)
    race.model.velocity = race.model.forward() * -1.0
    race._physics_process(1.0 / 120.0)
    _check(not race.lamps.get_replay_state().reverse, "passive rollback in neutral keeps reverse off")
    race.queue_free()

func _check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)
