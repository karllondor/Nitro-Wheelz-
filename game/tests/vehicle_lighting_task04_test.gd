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
    var spills := lamps.rear_spots
    _check(lamps.spots.size() == 2, variant + " has two distinct emitters")
    for beam in lamps.spots:
        _check(is_equal_approx(beam.spot_range, 64.8) and beam.spot_angle >= 22.0
            and beam.spot_angle <= 25.0 and not beam.shadow_enabled, variant + " beam range, angle and shadows")
        _check((-beam.transform.basis.z).x * beam.position.x > 0.0, variant + " beams aim outwards")
    _check(spills.size() == 2 and spills[0].position.x < -0.35 and spills[1].position.x > 0.35,
        variant + " each rear lamp has its own spill")
    for spill in spills:
        var direction := -spill.transform.basis.z
        _check(not spill.shadow_enabled and spill.spot_range <= 2.65 + 0.001,
            variant + " spill is short and shadowless")
        _check(direction.y < 0.0 and direction.z > 0.0 and direction.x * spill.position.x > 0.0,
            variant + " spill points down and outwards behind its lens")
    for mode in LAMPS.MODE_LABELS.size():
        lamps.mode = mode
        for preset in TIME.LABELS.size():
            var driving := mode == LAMPS.Mode.ON or (mode == LAMPS.Mode.AUTO and TIME.requires_headlights(preset))
            var position := LAMPS.POSITION if driving else 0
            lamps.set_local(preset, false, false)
            _check(lamps.bits == position and _spill_visible(spills, driving), variant + " position state")
            var position_energy: float = spills[0].light_energy
            lamps.set_local(preset, true, false)
            _check(lamps.bits == (position | LAMPS.BRAKING) and _spill_visible(spills, true)
                and spills.all(func(light: SpotLight3D) -> bool: return light.light_energy > position_energy)
                and not lamps.get_replay_state().reverse,
                variant + " same-tick STOP spill with brake only")
            lamps.set_local(preset, false, true, true)
            _check(lamps.bits == (position | LAMPS.BRAKING) and lamps.get_replay_state().reverse,
                variant + " reverse and handbrake coexist")
            lamps.set_local(preset, false, false, true)
            _check(lamps.bits == position and _spill_visible(spills, driving) and lamps.get_replay_state().reverse,
                variant + " reverse without STOP")
    var snapshot := lamps.get_replay_state()
    snapshot.lamp_bits = LAMPS.BRAKING
    _check(lamps.bits == 0, variant + " snapshot is independent")
    lamps.set_remote(LAMPS.POSITION | 128)
    _check(lamps.bits == LAMPS.POSITION and not lamps.get_replay_state().reverse,
        variant + " legacy packets ignore unknown bits and clear reverse")
    lamps.set_replay_state(snapshot.lamp_bits, snapshot.reverse)
    _check(lamps.get_replay_state() == snapshot and not lamps.spots[0].visible and _spill_visible(spills, true),
        variant + " replay restore bypasses current mode")
    var day_energy: float = spills[0].light_energy
    var day_angle: float = spills[0].spot_angle
    lamps.set_reflection(0.31)
    _check(lamps.get_replay_state() == snapshot and _spill_visible(spills, true)
        and spills[0].light_energy > day_energy and spills[0].spot_angle > day_angle,
        variant + " night reflection level widens and brightens active rear spill")
    _check(lamps._stop_halos.size() == 2
        and lamps._stop_halos.all(func(halo: MeshInstance3D) -> bool: return halo.visible),
        variant + " each STOP lens has a night halo")
    lamps.set_replay_state(LAMPS.POSITION, true)
    _check(is_equal_approx(spills[0].light_energy, LAMPS.TAIL_ENERGY)
        and lamps._stop_halos.all(func(halo: MeshInstance3D) -> bool: return not halo.visible),
        variant + " night positions and reverse omit the STOP halo")
    lamps.set_replay_state(snapshot.lamp_bits, snapshot.reverse)
    lamps.set_reflection(1.0)
    _check(is_equal_approx(spills[0].light_energy, day_energy) and is_equal_approx(spills[0].spot_angle, day_angle)
        and lamps._stop_halos.all(func(halo: MeshInstance3D) -> bool: return not halo.visible),
        variant + " daylight restores short rear spill while STOP remains active")
    for lens in lamps._reverse_lenses:
        _check(lens.visible, variant + " reverse lens visible immediately after restore")
    lamps.set_rear_spill_enabled(false)
    _check(_spill_visible(spills, false) and lamps.bits == LAMPS.BRAKING, variant + " spill gate preserves state")
    lamps.set_rear_spill_enabled(true)
    _check(_spill_visible(spills, true), variant + " spill gate restores state")
    lamps.set_replay_state(0)
    for lens in lamps._reverse_lenses:
        _check(not lens.visible, variant + " seeking to older replay clears reverse")
    car.queue_free()

func _spill_visible(spills: Array[SpotLight3D], visible: bool) -> bool:
    return spills.all(func(light: SpotLight3D) -> bool: return light.visible == visible)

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
