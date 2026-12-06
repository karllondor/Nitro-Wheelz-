extends SceneTree
## Audio-only complement to engine_start_test's race, pause, LAN gate and baseline checks.
const ASTRA = preload("res://scripts/audio/astra_engine_synth.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const START = preload("res://scripts/driving/engine_start.gd")
const BLOWDOWN = preload("res://scripts/audio/astra_blowdown.gd")
const STARTER = preload("res://scripts/audio/astra_starter.gd")
const SAMPLE_RATE = ASTRA.SAMPLE_RATE
const TICK_HZ = 120

var failures := PackedStringArray()
var completed_cases := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, msg: String) -> void:
    if not ok:
        failures.append(msg)

func _start(car: String, held: bool, seed_value := 2106) -> void:
    var synth := ASTRA.new()
    synth.apply_profile(CARS.engine(car))
    synth.reset_state()
    synth.set_engine_phase(synth.PH_OFF, 0.0)
    synth._rng.seed = seed_value
    synth._rng_lv.seed = seed_value - 200
    synth._seed = seed_value
    synth._seed2 = seed_value + 3906
    var state := START.new()
    var previous_sample := Vector2.ZERO
    var peak := 0.0
    var energy := 0.0
    var catch_peak_rpm := 0.0
    var end_rpm := 0.0
    var boundary_step := 0.0
    var prefix := "%s seed=%d %s " % [car, seed_value, "held" if held else "tap"]
    var cut_count := 0
    var previous_frame := 0
    for tick in range(240):
        # A 50 ms tap or a held pedal, following 0.1 s OFF. Keep the sample and control clocks aligned.
        var gas := 1.0 if tick >= 12 and (held or tick < 18) else 0.0
        var old_phase: int = state.phase
        state.tick(gas, true, 1.0 / TICK_HZ)
        var angle_before: float = synth._cycle
        synth.set_engine_phase(state.phase, state.progress())
        if old_phase != state.phase and old_phase != START.Phase.OFF:
            _check(angle_before == synth._cycle, prefix + "engine phase reset at CATCH or RUN")
            cut_count += 1
        synth.set_state(0.0, gas, 0.0, 1.0 / TICK_HZ)
        var next_frame := roundi(float(tick + 1) * SAMPLE_RATE / TICK_HZ)
        var buf := synth.render(next_frame - previous_frame)
        previous_frame = next_frame
        if old_phase != state.phase and old_phase != START.Phase.OFF:
            var step := (buf[0] - previous_sample).abs()
            boundary_step = maxf(boundary_step, maxf(step.x, step.y))
        if state.phase == START.Phase.CATCH:
            catch_peak_rpm = maxf(catch_peak_rpm, synth.rpm)
            end_rpm = synth.rpm
        for sample in buf:
            if not sample.is_finite():
                failures.append(prefix + "non-finite sample")
                return
            var p := maxf(absf(sample.x), absf(sample.y))
            if state.phase == START.Phase.OFF and p > 1e-6:
                failures.append(prefix + "OFF produced audio before ignition")
                return
            peak = maxf(peak, p)
            if state.phase == START.Phase.CRANKING:
                energy += sample.length_squared()
        previous_sample = buf[-1]
    _check(cut_count == 2 and state.running(), prefix + "missing CRANK/CATCH/RUN transition")
    _check(peak < 1.0 and energy > 0.1, prefix + "clipping or silent crank")
    # Existing startup evidence puts the instantaneous join below 0.14 FS. Allow different signals,
    # but detect a large (one-third of full scale) splice at either phase change.
    _check(boundary_step < 0.33, prefix + "large sample step at phase join %.4f" % boundary_step)
    if held:
        _check(end_rpm > 1.5 * synth.idle_rpm, prefix + "CATCH does not respond to held throttle %.1f" % end_rpm)
    else:
        _check(catch_peak_rpm < 1.08 * synth.idle_rpm, prefix + "unrequested CATCH flare %.1f" % catch_peak_rpm)
        _check(absf(synth.rpm - synth.idle_rpm) < 60.0, prefix + "did not settle to idle")
    synth.reset_state()
    synth.set_engine_phase(synth.PH_OFF, 0)
    synth.set_state(0, 0, 0, 1.0 / TICK_HZ)
    for sample in synth.render(600):
        if not sample.is_finite() or maxf(absf(sample.x), absf(sample.y)) > 1e-6:
            failures.append(prefix + "restart leaked a previous transient")
            return
    print(prefix, "peak=", snappedf(peak, 0.001), " CATCH max=", roundi(catch_peak_rpm),
        " end=", roundi(end_rpm), " join max=", snappedf(boundary_step, 0.0001))
    completed_cases += 1

## Keep the RNG sequence identical in three paths. The zero-strength stroke still consumes
## the same shape draws, so independent events can be compared to their physical sum.
func _two_pulses(first: float, second: float) -> PackedFloat32Array:
    var pulses := BLOWDOWN.new()
    pulses.follow_seed(2106)
    for i in range(2):
        pulses.schedule(0.125 * i, 1, first if i == 0 else second, -0.1, false)
        pulses.release(2030 + 8 * i, 0.41, 1800, 900, 0.45, 36.0, SAMPLE_RATE, false)
    _check(pulses.bank0.count(0.0) == pulses.bank0.size(), "source leaked across banks")
    return pulses.bank1

func _source() -> void:
    var first := _two_pulses(1.0, 0.0)
    var second := _two_pulses(0.0, 0.8)
    var both := _two_pulses(1.0, 0.8)
    var peak_error := 0.0
    var energy := 0.0
    var overlap := 0
    for i in both.size():
        peak_error = maxf(peak_error, absf(both[i] - first[i] - second[i]))
        energy += first[i] * first[i]
        if first[i] > 0.01 and second[i] > 0.01:
            overlap += 1
    _check(overlap > 10 and peak_error < 1e-5, "overlapping same-bank strokes must sum across ring wrap")
    _check(absf(energy / 36.0 - 1.0) < 0.01, "isolated stroke energy differs from reference")

    var synth := ASTRA.new()
    synth.apply_profile(CARS.engine("a86_kaiju"))
    synth.rpm = 1800
    synth.target_rpm = synth.rpm
    synth.load = 0.5
    var pulses = synth._blowdown
    var banks: Array[int] = []
    var openings: int = 0
    var min_rise := INF
    var max_rise := 0.0
    var latest := 0.0
    # The shortest V8 firing interval here is >100 samples. Resolving events every 31 frames
    # crosses both renderer block and engine-cycle boundaries.
    for block in range(800):
        synth.render(31)
        if pulses.openings > openings:
            _check(pulses.openings == openings + 1, "V8 opening count jumped")
            banks.append(pulses.last_bank)
            min_rise = minf(min_rise, pulses.last_rise_samples)
            max_rise = maxf(max_rise, pulses.last_rise_samples)
            latest = maxf(latest, pulses.last_open_lateness_samples)
            openings = pulses.openings
    _check(max_rise > 1.1 * min_rise, "per-firing rise shapes did not vary")
    _check(latest > 0.1 and latest <= 1.0001, "port crossing must retain fractional age within one sample")
    _check(banks.size() >= 40, "too few V8 banks observed")
    for i in range(banks.size()):
        if banks[i] != synth.cyl_bank[i % synth.cylinders]:
            failures.append("KAIJU port events lost cross-plane bank order")
            break
    # Even a fixed opening can lie between integer samples. Evaluate the start of
    # its smooth attack at that fractional age, including across a cycle boundary.
    var early := BLOWDOWN.new()
    var late := BLOWDOWN.new()
    for model in [early, late]:
        model.follow_seed(7)
        model.schedule(0.9, 0, 0.8, 0.0, false)
        _check(is_equal_approx(model.next_open, 0.9 + 118.0 / 720.0), "valve opened at ignition or lost cycle wrap")
    early.release(0, 0.0, 2400, 850, 0.4, 5.0, SAMPLE_RATE, false)
    late.release(0, 0.75, 2400, 850, 0.4, 5.0, SAMPLE_RATE, false)
    _check(early.bank0[0] == 0.0 and late.bank0[0] > 0.0 and late.bank0[0] < early.bank0[1],
        "port onset is quantized to an integer sample")

    var weak := BLOWDOWN.new()
    weak.follow_seed(7)
    weak.schedule(0.9, 0, 0.24, -0.7, false)
    weak.release(0, 0.0, 2400, 850, 0.4, 5.0, SAMPLE_RATE, false)
    _check(weak.last_rise_samples > early.last_rise_samples and weak.last_fall_samples > early.last_fall_samples,
        "same random draws: a weak combustion must change the timing of outflow")
    completed_cases += 1

func _full_load(car: String) -> void:
    var synth := ASTRA.new()
    synth.apply_profile(CARS.engine(car))
    synth.load = 1.0
    synth.squeal = 0.8
    synth.boost = 1.0 if synth.turbo_level > 0.0 else 0.0
    synth.impact(0.8)
    var energy := 0.0
    for block in range(90):
        synth.rpm = lerpf(synth.idle_rpm, synth.limit_rpm, block / 89.0)
        synth.target_rpm = synth.rpm
        for sample in synth.render(368):
            if not sample.is_finite() or maxf(absf(sample.x), absf(sample.y)) >= 1.0:
                failures.append(car + " non-finite or full-scale sample during full-load sweep")
                return
            energy += sample.length_squared()
    _check(energy > 1.0, car + " produced a silent sweep")
    completed_cases += 1

func _starter_work() -> void:
    var fired := STARTER.new()
    var motored := STARTER.new()
    for model in [fired, motored]:
        model.configure(SAMPLE_RATE, 4, false, 200, 0.16, 120, 52, 2400)
    var angle := 0.0
    for i in range(roundi(SAMPLE_RATE * 0.24)):
        motored.step(angle, false)
        angle += fired.step(angle, false)
    _check(is_equal_approx(fired.omega, motored.omega) and fired.omega > 0.0, "starter-only motion mismatch")
    var coast_angle := angle
    fired.fire(0.5, 900.0, true)
    var work: float = fired.pending_work_j
    for i in range(300):
        angle += fired.step(angle, true)
        coast_angle += motored.step(coast_angle, true)
    _check(work > 0.0 and fired.pending_work_j < work and fired.omega > motored.omega and angle > coast_angle,
        "first combustion failed to accelerate the shaft relative to air pumping")
    _check(not fired.engaged and motored.engaged, "overrunning clutch does not respond to shaft speed")
    completed_cases += 1

func _run() -> void:
    _source()
    _starter_work()
    for car in CARS.ORDER:
        _start(car, false)
        _start(car, true)
        _full_load(car)
    for car in ["a86_kitsune", "a86_kaiju"]:
        for seed_value in [4107, 8128]:
            _start(car, false, seed_value)
            _start(car, true, seed_value)
    _check(completed_cases == 10 + 3 * CARS.ORDER.size(), "incomplete candidate test cases")
    for problem in failures:
        printerr("FAIL: ", problem)
    if failures.is_empty():
        print("PASS: Astra per-event overlap, fractional valve timing, V8 bank order, starter work and clutch, phase continuity, tap/held and restart on every catalog profile")
    quit(0 if failures.is_empty() else 1)
