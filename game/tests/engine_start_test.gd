extends SceneTree
## Issue #109 Synth 2.0: engine start-up OFF -> CRANKING -> CATCH -> RUNNING.
## 1. State machine (NitroEngineStart):
##    - it ignites only on throttle while the car may move, and the timing holds at 120 / 60 / 30 Hz ticks;
##    - releasing the throttle while cranking still starts the engine;
##    - a repeat press never restarts it, a frozen car (countdown / pause) does not advance, reset gives OFF.
## 2. The REAL race scene with the start-up on, for KITSUNE, KAIJU and the 13B Lada:
##    - no movement and no run clock before RUNNING; torque after it;
##    - the synth follows each phase, and pause during cranking freezes it;
##    - restart gives OFF; a released throttle does not launch;
##    - BRAKE cannot power reverse while OFF / CRANKING / CATCH, but still stops passive rolling;
##    - held throttle reaches the synth during CATCH in the real scene.
## 3. The synth for every car in the catalog: OFF is silent, CRANKING is audible at cranking revs and clearly
##    quieter than the running engine (three real starts measured: about 7, 9 and 26 dB louder once it runs),
##    RUNNING idles.
##    Owner rule: with the throttle released the engine settles at idle after it catches, no rev flare; with the
##    throttle held it goes straight to the revs the throttle asks for. No NaN and no sample at or over full scale.
## Headless: proves the control path and the signal, not the feel (owner listening: startup demo WAVs).
const RACE = preload("res://scenes/race.tscn")
const RACE_SCRIPT = preload("res://scripts/race/race.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const START = preload("res://scripts/driving/engine_start.gd")
const SYNTH = preload("res://scripts/audio/engine_synth.gd")
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, msg: String) -> void:
    if not ok:
        failures.append(msg)
        printerr("  FAIL ", msg)

func _rms_peak(buf: PackedVector2Array) -> Vector2:
    var acc := 0.0
    var peak := 0.0
    for v in buf:
        acc += v.x * v.x
        peak = maxf(peak, maxf(absf(v.x), absf(v.y)))
        if is_nan(v.x) or is_nan(v.y):
            return Vector2(-1.0, -1.0)
    return Vector2(sqrt(acc / float(maxi(buf.size(), 1))), peak)

func _state_machine() -> void:
    for hz in [120.0, 60.0, 30.0]:
        var dt: float = 1.0 / hz
        var es = START.new()
        for i in range(int(hz)):
            es.tick(0.0, true, dt)
        check(es.phase == START.Phase.OFF, "%d Hz: the engine started without throttle" % int(hz))
        es.tick(1.0, false, dt)
        check(es.phase == START.Phase.OFF, "%d Hz: a frozen car (countdown) ignited" % int(hz))
        var t := 0.0
        es.tick(1.0, true, dt)
        check(es.phase == START.Phase.CRANKING, "%d Hz: throttle did not crank" % int(hz))
        while es.phase != START.Phase.RUNNING and t < 3.0:
            es.tick(0.0 if t > 0.2 else 1.0, true, dt)   # throttle released while cranking
            t += dt
        var total: float = START.CRANK_S + START.CATCH_S
        check(es.phase == START.Phase.RUNNING and absf(t - total) <= dt + 1e-6,
            "%d Hz: RUNNING after %.3f s, expected %.3f s (released throttle must still start it)" % [int(hz), t, total])
        for i in range(30):
            es.tick(1.0, true, dt)
        check(es.phase == START.Phase.RUNNING and es.ignitions == 1, "%d Hz: a repeat press restarted the engine" % int(hz))
        es.reset()
        check(es.phase == START.Phase.OFF and es.torque_gate() == 0.0, "%d Hz: reset is not OFF / torque not gated" % int(hz))

func _race(id: String) -> void:
    CARS.select(id)
    var race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    await process_frame
    var m = race.model
    var synth = race.sfx.synth
    var dt := 1.0 / 120.0
    check(race.engine_start.phase == START.Phase.OFF, id + ": a run must start with the engine OFF")
    check(synth.start_phase == synth.PH_OFF, id + ": the synth must be OFF before the first throttle")
    Input.action_press("throttle")
    var ticks := 0
    var seen: Dictionary = {}
    var max_speed_before := 0.0
    var held_catch_rpm := 0.0
    var paused_once := false
    var clock_before := false
    while race.engine_start.phase != START.Phase.RUNNING and ticks < 400:
        if race.engine_start.phase == START.Phase.CRANKING and not paused_once and race.engine_start.t > 0.2:
            # pause while cranking: nothing advances
            var before: float = race.engine_start.t
            race.paused = true
            for i in range(60):
                race._physics_process(dt)
            race.paused = false
            paused_once = true
            check(is_equal_approx(race.engine_start.t, before), id + ": the start-up advanced during pause")
        race._physics_process(dt)
        ticks += 1
        seen[race.engine_start.phase] = true
        check(synth.start_phase == race.engine_start.phase, id + ": synth phase out of step with the race")
        if race.engine_start.phase != START.Phase.RUNNING:
            # (the tick that reaches RUNNING already drives: only ticks that ended before it count)
            max_speed_before = maxf(max_speed_before, absf(m.signed_forward_speed_mps()))
            clock_before = clock_before or race.race_started or race.time_elapsed > 0.0
        if race.engine_start.phase == START.Phase.CATCH:
            held_catch_rpm = maxf(held_catch_rpm,synth.rpm)
            check(synth._start_gas > 0.99,id + ": raw held throttle must reach the synth during CATCH")
    var expect_ticks: int = int(ceil((START.CRANK_S + START.CATCH_S) * 120.0 - 1e-6))
    check(absi(ticks - expect_ticks) <= 1, "%s: RUNNING after %d ticks, expected %d" % [id, ticks, expect_ticks])
    check(seen.has(START.Phase.CRANKING) and seen.has(START.Phase.CATCH), id + ": CRANKING / CATCH not reached")
    check(max_speed_before < 0.05, "%s: the car moved %.2f m/s before the engine ran" % [id, max_speed_before])
    check(not clock_before, id + ": the run clock started before the engine ran")
    check(held_catch_rpm > synth.idle_rpm*1.5,id + ": held throttle did not rev the real scene during CATCH")
    for i in range(240):
        race._physics_process(dt)
    check(m.signed_forward_speed_mps() > 5.0, "%s: no drive after RUNNING (%.1f m/s)" % [id, m.signed_forward_speed_mps()])
    check(race.race_started and race.time_elapsed > 1.5, id + ": the run clock did not start with the running engine")
    check(synth.rpm > synth.idle_rpm * 1.5, id + ": the revs did not follow the held throttle after the start")
    # restart: OFF again; a throttle tap released while cranking must not launch the car
    Input.action_release("throttle")
    race._reset_run()
    check(race.engine_start.phase == START.Phase.OFF and synth.start_phase == synth.PH_OFF, id + ": restart is not OFF")
    Input.action_press("throttle")
    for i in range(6):
        race._physics_process(dt)
    Input.action_release("throttle")
    for i in range(240):
        race._physics_process(dt)
    check(race.engine_start.phase == START.Phase.RUNNING, id + ": a released throttle while cranking must still start it")
    check(absf(m.signed_forward_speed_mps()) < 0.05, id + ": the car launched although the throttle was released")
    check(race.engine_start.ignitions == 2, id + ": expected one start per run")
    race.free()
    await process_frame

func _brake_without_engine(id: String) -> void:
    CARS.select(id)
    var race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    var dt := 1.0/120.0
    var origin: Vector2 = race.model.position
    Input.action_press("brake")
    for i in 240:
        race._physics_process(dt)
    check(race.engine_start.phase == START.Phase.OFF and race.engine_start.ignitions == 0,
        id + ": BRAKE alone must preserve the first-GAS ignition contract")
    check(race.model.position.distance_to(origin) < 0.001 and race.model.speed_mps() < 0.001,
        id + ": BRAKE must not power reverse while the engine is OFF")
    check(not race.race_started and race.time_elapsed == 0.0 and not race.model.reverse_lamps_on(),
        id + ": no unclocked powered reverse or reverse lamp while OFF")
    # A torque gate must not remove the physical brake in either rolling direction.
    for direction in [1.0,-1.0]:
        race.model.velocity = race.model.forward()*3.0*direction
        for i in 120:
            race._physics_process(dt)
        check(race.model.speed_mps() < 0.05,id + ": service braking must stop passive rolling with ignition OFF")
    race._reset_run()
    Input.action_release("brake")
    Input.action_press("throttle")
    race._physics_process(dt)
    Input.action_release("throttle")
    Input.action_press("brake")
    var max_before_running := 0.0
    for i in 400:
        race._physics_process(dt)
        if race.engine_start.phase != START.Phase.RUNNING:
            max_before_running = maxf(max_before_running,race.model.speed_mps())
    check(max_before_running < 0.05,id + ": BRAKE must not power reverse during CRANKING or CATCH")
    check(race.engine_start.running() and race.model.signed_forward_speed_mps() < -0.5,
        id + ": holding BRAKE must still reverse once the engine is RUNNING")
    Input.action_release("brake")
    race.free()
    await process_frame

## One start-up through the synth with the throttle `gas` held all the way (0 = released). Returns
## [cranking rms, cranking rpm, highest rpm in CATCH, rpm at the end of CATCH, idle rms after, worst peak, NaN].
func _start_once(id: String, gas: float) -> Array:
    var s = SYNTH.new()
    s.apply_profile(CARS.engine(id))
    s.reset_state()
    var dt: float = 368.0 / float(s.SAMPLE_RATE)
    s.set_engine_phase(s.PH_OFF, 0.0)
    s.set_state(0.0, gas, 0.0, dt)
    var off: Vector2 = _rms_peak(s.render(4096))
    check(off.x >= 0.0 and off.x < 1e-6, "%s: OFF must be silent (rms %.6f)" % [id, off.x])
    var crank_acc := 0.0
    var crank_n := 0
    var crank_rpm := 0.0
    var catch_peak_rpm := 0.0
    var catch_end_rpm := 0.0
    var worst := 0.0
    var nan := false
    var t := 0.0
    var total: float = START.CRANK_S + START.CATCH_S
    while t < total:
        var ph: int = s.PH_CRANK if t < START.CRANK_S else s.PH_CATCH
        var prog: float = clampf(t / START.CRANK_S, 0.0, 1.0) if ph == s.PH_CRANK else clampf((t - START.CRANK_S) / START.CATCH_S, 0.0, 1.0)
        s.set_engine_phase(ph, prog)
        s.set_state(0.0, gas, 0.0, dt)
        var r: Vector2 = _rms_peak(s.render(368))
        nan = nan or r.x < 0.0
        worst = maxf(worst, r.y)
        if ph == s.PH_CRANK and prog > 0.25:
            crank_acc += r.x * r.x
            crank_n += 1
            crank_rpm = s.rpm
        if ph == s.PH_CATCH:
            catch_peak_rpm = maxf(catch_peak_rpm, s.rpm)
            catch_end_rpm = s.rpm
        t += dt
    # RUNNING, throttle released: settle and measure the idle level.
    var idle_acc := 0.0
    var idle_n := 0
    for i in range(int(1.5 / dt)):
        s.set_engine_phase(s.PH_RUN, 1.0)
        s.set_state(0.0, 0.0, 0.0, dt)
        var r: Vector2 = _rms_peak(s.render(368))
        nan = nan or r.x < 0.0
        worst = maxf(worst, r.y)
        if i * dt > 0.8:
            idle_acc += r.x * r.x
            idle_n += 1
    return [sqrt(crank_acc / float(maxi(crank_n, 1))), crank_rpm, catch_peak_rpm, catch_end_rpm,
        sqrt(idle_acc / float(maxi(idle_n, 1))), worst, nan, s.rpm, s.idle_rpm]

func _synth_all() -> void:
    for id in CARS.ORDER:
        var tap: Array = _start_once(id, 0.0)
        var held: Array = _start_once(id, 1.0)
        var idle_rpm: float = tap[8]
        check(not tap[6] and not held[6], id + ": NaN in the start-up sound")
        check(tap[0] > 0.004, "%s: cranking is not audible (rms %.4f)" % [id, tap[0]])
        check(tap[1] > 150.0 and tap[1] < 400.0, "%s: cranking revs %.0f rpm" % [id, tap[1]])
        var gap_db: float = 20.0 * log(maxf(tap[4], 1e-9) / maxf(tap[0], 1e-9)) / log(10.0)
        check(gap_db > 6.0 and gap_db < 28.0, "%s: running vs cranking level %.1f dB (real starts: about 7-26 dB)" % [id, gap_db])
        check(tap[2] < idle_rpm * 1.08, "%s: the revs flare after the start with the throttle released (%.0f rpm, idle %.0f)" % [id, tap[2], idle_rpm])
        check(held[3] > idle_rpm * 1.5, "%s: a held throttle does not rev it as it catches (%.0f rpm, idle %.0f)" % [id, held[3], idle_rpm])
        check(absf(float(tap[7]) - idle_rpm) < 60.0, "%s: not idling after the start (%.0f rpm)" % [id, tap[7]])
        check(tap[5] < 1.0 and held[5] < 1.0, "%s: a start-up sample reached full scale (%.3f / %.3f)" % [id, tap[5], held[5]])
        print("  %s: cranking %.0f rpm rms %.4f, running %.1f dB louder; released: catch max %.0f rpm (idle %.0f); held: %.0f rpm at RUNNING; peak %.3f" % [
            id, tap[1], tap[0], gap_db, tap[2], idle_rpm, held[3], maxf(tap[5], held[5])])

func _run() -> void:
    var previous: String = CARS.selected()
    var was: bool = RACE_SCRIPT.engine_start_enabled
    _state_machine()
    RACE_SCRIPT.engine_start_enabled = true
    for id in ["a86_kitsune", "a86_kaiju", "red"]:
        await _race(id)
        await _brake_without_engine(id)
    Input.action_release("throttle")
    RACE_SCRIPT.engine_start_enabled = was
    _synth_all()
    CARS.select(previous)
    if failures.is_empty():
        print("PASS: engine start-up OFF -> CRANKING -> CATCH -> RUNNING (0.95 s at 120 / 60 / 30 Hz; no forward or reverse torque before RUNNING; service braking while OFF; held throttle reaches CATCH audio; released throttle starts without launching; repeat press, pause, restart) in the real race scene for KITSUNE, KAIJU and 13B; synth start sound for every car (OFF silent, cranking audible and 6-28 dB under the running engine, no rev flare with the throttle released, straight to the asked revs with it held, idle, no clipping)")
        print("NOT RUN: owner listening of the start-up sound; LAN round on two devices; physical phone")
        quit(0)
    else:
        printerr("FAIL: %d engine start-up check(s)" % failures.size())
        quit(1)
