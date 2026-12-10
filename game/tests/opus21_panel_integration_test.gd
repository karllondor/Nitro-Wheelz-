extends SceneTree
## Combined Developer Quick Panel integration check with a fresh XDG_DATA_HOME.
##   godot --headless --audio-driver Dummy --path game --script res://tests/opus21_panel_integration_test.gd
## Real race scene, real panel buttons, real comparison refill path. Prints one PASS: line.
const Race = preload("res://scenes/race.tscn")
const C = preload("res://scripts/audio/engine_comparison.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", message)

func _finite(block: PackedVector2Array) -> float:
    var pk := 0.0
    for v in block:
        if not (is_finite(v.x) and is_finite(v.y)):
            return INF
        pk = maxf(pk, maxf(absf(v.x), absf(v.y)))
    return pk

func _drive(race, ticks: int, gas: float, steer: float = 0.0) -> float:
    # The race's own physics tick (input actions), the mixer's render calls in between.
    var pk := 0.0
    if gas > 0.0:
        Input.action_press("throttle", gas)
    else:
        Input.action_release("throttle")
    for i in ticks:
        race._physics_process(1.0 / 120.0)
        pk = maxf(pk, _finite(race.sfx.comparison.render(184)))
    Input.action_release("throttle")
    return pk

func _run() -> void:
    CARS.select("a86_kaiju")
    var race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    for i in 3:
        await process_frame
    var a: C = race.sfx.comparison
    var p = race.quick_panel
    check(a.car_key == "a86_kaiju", "car key from the profile (%s)" % a.car_key)
    check(a.selected == "STOCK" and a.active_variant() == "STOCK" and a._voice == a.stock,
        "normal race starts with the original STOCK voice")
    p.open()
    p._page("AUDIO")
    await process_frame
    for id: String in C.VOICES:
        var button := p.sheet.find_child(id, true, false) as Button
        check(button != null and not button.disabled and C.available(id), "visible enabled generator " + id)
        if button != null and not button.disabled:
            button.pressed.emit()
            a.render(C.RAMP * 2)
            check(a.active_variant() == id, "panel routes live generator " + id)
    check(C.VOICES.size() == 5, "exactly five generator choices")
    # ACOUSTIC (default): the 2.1 voice plays on the QA synth's revs.
    a.select("OPUS21")
    a.render(C.RAMP * 2)
    check(a.active_variant() == "OPUS21", "OPUS 2.1 selected")
    var pk := _drive(race, 120, 1.0)
    var v = a._voice
    check(not v.dynamics and v.rpm == race.sfx.synth.rpm and v.gear == race.sfx.synth.gear, "ACOUSTIC: common revs and gear")
    # The common provider owns the real operating point for each of the
    # five renderers, including an isolated instance of STOCK.
    a.set_mode(C.Mode.DYNAMICS)
    var shared = null
    for id: String in C.VOICES:
        a.select(id)
        a.render(C.RAMP * 2)
        pk = maxf(pk, _drive(race, 16, 0.9))
        if shared == null:
            shared = a._shared
        check(a._shared == shared and a._voice != a.stock, "only one shared dynamics clock " + id)
        check(absf(a._voice.rpm-a._shared.rpm_audio()) < 0.01 and a.audio_gear() == a._shared.gear
            and absf(a._voice.load-a._shared.load_acoustic()) < 0.01, "audible common operating point " + id)
        check(a.diagnostics().contains("OPUS 2.1 · COMMON"), "common provider clearly named " + id)
    a.select("OPUS21")
    a.render(C.RAMP * 2)
    v = a._voice
    a.set_native(true)
    # DYNAMICS while driving: no restart, the voice keeps its object and runs its own powertrain.
    a.set_mode(C.Mode.DYNAMICS)
    pk = maxf(pk, _drive(race, 240, 1.0))
    check(a._voice == v and v.dynamics, "DYNAMICS without restarting the voice")
    check(v.pt.v_road > 5.0 and v.pt.gear >= 1 and v.rpm == v.pt.rpm_audio(), "DYNAMICS: own revs from the telemetry (%.0f rpm, gear %d, %.1f m/s)" % [v.rpm, v.pt.gear, v.pt.v_road])
    check(v.rpm != race.sfx.synth.rpm, "DYNAMICS: not overwritten by the QA synth")
    # Lift: engine braking on the voice's own powertrain.
    pk = maxf(pk, _drive(race, 120, 0.0))
    # Trace: recorded with the telemetry, replayed in both modes.
    a.record(true)
    pk = maxf(pk, _drive(race, 300, 1.0, 0.0))
    a.record(false)
    check(a.trace.size() > 200 and a.trace[100].size() == C.Field.TEL_VALID + 5, "trace rows carry the telemetry (%d fields)" % a.trace[100].size())
    for m in [C.Mode.ACOUSTIC, C.Mode.DYNAMICS]:
        a.set_mode(m)
        a.listen(C.Source.TRACE)
        var out := PackedVector2Array()
        while out.size() < C.RATE * 2:
            out.append_array(a.render(368))
        pk = maxf(pk, _finite(out))
        if m == C.Mode.DYNAMICS:
            check(a._voice.dynamics and a._voice.pt.v_road > 5.0, "PLAY TRACE in DYNAMICS drives the powertrain from the recorded telemetry")
    a.select("ASTRA21")
    a.render(C.RAMP * 2)
    a.listen(C.Source.LIVE)
    pk = maxf(pk, _drive(race, 180, 0.95))
    var astra = a._voice
    check(astra.dynamics and absf(astra.motor.drive.signed_mps) > 2.0 and astra.rpm != a.stock.rpm,
        "ASTRA 2.1 dynamics receives road telemetry and owns RPM")
    a.set_mode(C.Mode.ACOUSTIC)
    pk = maxf(pk, _drive(race, 30, 0.95))
    check(astra == a._voice and not astra.dynamics and astra.rpm == a.stock.rpm,
        "ASTRA 2.1 acoustic mode shares STOCK's operating point")
    a.listen(C.Source.STARTUP)
    var st := PackedVector2Array()
    while st.size() < C.RATE * 2:
        st.append_array(a.render(368))
    pk = maxf(pk, _finite(st))
    a.listen(C.Source.LIVE)
    a.render(C.RAMP * 2)
    # Only one generator alive; switching does not leak.
    var refs := int(Performance.get_monitor(Performance.OBJECT_COUNT))
    for i in 60:
        a.select(C.VOICES[i % C.VOICES.size()])
        a.set_mode(i % 2)
        race._physics_process(1.0 / 120.0)
        pk = maxf(pk, _finite(a.render(2 * C.RAMP)))
    a.select("OPUS21")
    a.render(2 * C.RAMP)
    var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - refs
    check(objects < 16, "bounded objects after 60 switches (%d)" % objects)
    check(a._next_voice == null, "one generator active")
    check(is_finite(pk) and pk <= 1.0 and pk > 0.001, "audible, finite, bounded (peak %.3f)" % pk)
    check(p.sheet != null and not race.paused, "five-voice panel keeps the race live")
    p.close()
    race.free()
    race = Race.instantiate()
    root.add_child(race)
    await process_frame
    check(race.sfx.comparison.selected == "STOCK", "next race starts with STOCK again")
    race.free()
    await process_frame
    if failures == 0:
        print("PASS: all five voices in the Developer Quick Panel (ACOUSTIC / DYNAMICS, LIVE / TRACE / STARTUP, switching)")
    quit(1 if failures > 0 else 0)
