extends "res://tests/engine_wav_demo.gd"
## Controlled A/B/C comparison through the live host. The telemetry describes
## a repeatable road-speed sweep, not a claimed stint driven on a real device.
const Comparison = preload("res://scripts/audio/engine_comparison.gd")
const Telemetry = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")
const IDS := ["a86_kaiju","a86_kitsune","red","blue","e30"]
var failures := PackedStringArray()

func _make_host(car: String) -> Comparison:
    var settings: Dictionary = CARS.engine(car)
    var stock := Comparison.Stock.new()
    stock.apply_profile(settings)
    stock.tyre_gain = 0.0
    stock.fx_gain = 0.0
    return Comparison.new(stock,settings,str(CARS.info(car).profile).get_file().get_basename())

func _write_pcm(file: String, pcm: PackedVector2Array) -> void:
    for sample_value in pcm:
        if not sample_value.is_finite() or maxf(absf(sample_value.x),absf(sample_value.y)) >= 1.0:
            failures.append(file+" non-finite or clipped")
            break
    var report := _write_wav(out_dir.path_join(file+".wav"),pcm,Comparison.RATE)
    if report.peak < 0.001:
        failures.append(file+" silent")

func _run() -> void:
    out_dir = OS.get_environment("OUT_DIR")
    DirAccess.make_dir_recursive_absolute(out_dir)
    var args := OS.get_cmdline_user_args()
    if args.size() == 3 and args[0] == "race":
        await _race_start(args[1],Comparison.Mode.DYNAMICS if args[2] == "dynamics" else Comparison.Mode.ACOUSTIC)
        return
    for car in IDS:
        var start_pcm: PackedVector2Array
        var before_pcm: PackedVector2Array
        var shared := PackedVector3Array()
        for mode in ["A","B","C"]:
            var host := _make_host(car)
            if mode != "A":
                host.set_mode(Comparison.Mode.DYNAMICS)
            if mode == "C":
                host.select("HYBRID")
            host.render(Comparison.RAMP*2)
            var pcm := PackedVector2Array()
            var gear_changes := 0
            var previous_gear := host.audio_gear()
            var log_file := FileAccess.open(out_dir.path_join(car+"_"+mode+".csv"),FileAccess.WRITE)
            log_file.store_line("time,speed_kmh,pedal,rpm,gear,load,clutch,shift,limiter,render_us")
            var pos := 0
            for tick in 912:
                var t := tick/120.0
                var pedal := 0.0 if t < 0.85 or t >= 5.95 else 0.92
                var peak_speed: float = host.stock.gear_top[-1]*1.04
                var speed := peak_speed*smoothstep(0.85,5.60,t)*(1.0-0.19*smoothstep(5.95,7.6,t))
                var frame := Telemetry.degraded(speed,pedal,0.0)
                frame[Telemetry.VALID] = 1.0
                host.telemetry(frame,0,false)
                var frames := roundi((tick+1)*Comparison.RATE/120.0)-pos
                var dt := 1.0/120.0
                host.stock.set_state(speed,pedal,0,dt)
                host.tick(speed,pedal,0,dt)
                var begin := Time.get_ticks_usec()
                pcm.append_array(host.render(frames))
                var block_us := Time.get_ticks_usec()-begin
                var gear := host.audio_gear()
                if gear != previous_gear:
                    gear_changes += 1
                previous_gear = gear
                if mode == "B":
                    shared.append(host._audible)
                elif mode == "C" and shared[tick] != host._audible:
                    failures.append(car+" different dynamics at tick %s" % tick)
                pos += frames
                log_file.store_csv_line(PackedStringArray([t,speed,pedal,host._audible.x,gear,
                    host._audible.z,host._clutch,int(host._shift),int(host._limiter),block_us]))
            if gear_changes == 0:
                failures.append(car+" no gear transition "+mode)
            if mode == "B" and pcm == before_pcm:
                failures.append(car+" DYNAMICS didn't change STOCK")
            elif mode == "A":
                before_pcm = pcm
            _write_pcm(car+"_"+mode+"_run",pcm)
            host.listen(Comparison.Source.STARTUP)
            host.render(Comparison.RAMP)
            var starter := host.render(Comparison.START_FRAMES)
            if mode == "A":
                start_pcm = starter
            elif mode == "B" and start_pcm != starter:
                failures.append(car+" stock ignition depends on drive state")
            _write_pcm(car+"_"+mode+"_start",starter)
        for mode in [Comparison.Mode.ACOUSTIC,Comparison.Mode.DYNAMICS]:
            _continuous_start(car,mode)
        _write_pcm(car+"_OPUS_start",_start_reference(car))
    for failure in failures:
        printerr("FAIL: ",failure)
    if failures.is_empty():
        print("PASS: five cars, shared telemetry, shifts and continuous HYBRID startup in both modes")
    quit(0 if failures.is_empty() else 1)

func _start_reference(car: String) -> PackedVector2Array:
    var host := _make_host(car)
    host.select("OPUS")
    host.render(Comparison.RAMP*2)
    host.listen(Comparison.Source.STARTUP)
    host.render(Comparison.RAMP)
    return host.render(Comparison.START_FRAMES)

func _continuous_start(car: String, mode: int) -> void:
    var host := _make_host(car)
    var name := car+("_dynamics" if mode == Comparison.Mode.DYNAMICS else "_acoustic")
    host.track_throttle(0.0,0.0)
    host.set_mode(mode)
    host.select("HYBRID")
    var silence: PackedVector2Array = host.render(Comparison.RAMP*2)
    if silence[-1] != Vector2.ZERO or host._audible.x != 0.0:
        failures.append(name+" HYBRID wasn't silent before ignition")
    var log_file := FileAccess.open(out_dir.path_join(name+"_startup.csv"),FileAccess.WRITE)
    log_file.store_line("time,phase,pedal,speed,rpm,hud_rpm,load,gear,cycle,firing_hz,peak,rms,render_us")
    var pcm := PackedVector2Array()
    var voice = host._voice
    var idle := host.stock.idle_rpm
    var peak_rpm := 0.0
    var settling_rpm := 0.0
    var boundary_rpm := 0.0
    var biggest_boundary := 0.0
    var peak_start := 0.0
    var crank_rpm := 0.0
    var last_phase := 0
    var last_rpm := 0.0
    var lift_tail := 0.0
    var pos := 0
    for tick in 1440:
        var t := tick/120.0
        # A short press starts the engine. Accelerate after listening to idle.
        var pedal := 1.0 if t >= 2.4 and t < 6.0 else (0.12 if tick == 24 else 0.0)
        var speed := 0.96 * host.stock.gear_top[-1] * smoothstep(2.5,5.91,t) * (1.0-smoothstep(6.0,9.40,t))
        var frames := roundi((tick+1)*Comparison.RATE/120.0)-pos
        var dt := 1.0/120.0
        var frame := Telemetry.degraded(speed,pedal,0.0)
        frame[Telemetry.VALID] = 1.0
        frame[Telemetry.BRAKE] = smoothstep(6.6,8.0,t)
        # Open the clutch before stopping to keep this a lift-to-idle test.
        frame[Telemetry.HANDBRAKE] = 0.45 if t > 8.7 and t < 9.6 else 0.0
        host.track_throttle(pedal,dt)
        host.telemetry(frame,host.stock.gear,false)
        host.stock.set_state(speed,pedal,0,dt)
        host.tick(speed,pedal,0,dt)
        var before: float = host._voice._cycle
        var begin := Time.get_ticks_usec()
        var block := host.render(frames)
        var render_us := Time.get_ticks_usec()-begin
        pcm.append_array(block)
        var phase: int = host._voice._phase
        var revs := host._audible.x
        var after: float = host._voice._cycle
        var advance := fposmod(after-before,1.0)
        var wander_mix := lerpf(1.0,0.25,clampf((revs-idle)/2500.0,0.0,1.0))
        var expected: float = revs*(1.0+voice._wander*voice.wander*wander_mix)*frames/(120.0*Comparison.RATE)
        if host._voice != voice or absf(advance-expected) > 0.00001:
            failures.append(name+" shaft clock was reset or diverged from the displayed speed")
            break
        var power := 0.0
        var peak := 0.0
        for stereo in block:
            power += stereo.length_squared()*0.5
            peak = maxf(peak,maxf(absf(stereo.x),absf(stereo.y)))
        if phase == 1:
            peak_start = maxf(peak_start,peak)
            crank_rpm = revs
        if phase == 3 and last_phase == 2:
            biggest_boundary = absf(revs-last_rpm)
            boundary_rpm = revs
        last_phase = phase
        last_rpm = revs
        if t > 2.2 and t < 2.39:
            settling_rpm = revs
        if tick == 1392:
            lift_tail = revs
        peak_rpm = maxf(peak_rpm,revs)
        log_file.store_csv_line(PackedStringArray([t,phase,pedal,speed,revs,roundi(revs),host._voice.load,
            host.audio_gear(),after,host._voice.firing_hz(),peak,sqrt(power/frames),render_us]))
        pos += frames
    if crank_rpm < 95.0 or peak_start < 0.015 or biggest_boundary > 220.0 or boundary_rpm < 0.67*idle:
        failures.append("%s crank or RUN boundary: %.0f rpm, %.3f peak, %.0f RPM step, %.0f RPM at RUN" %
            [name,crank_rpm,peak_start,biggest_boundary,boundary_rpm])
    # The existing provider can hold a fast idle after rapid deceleration.
    # Check that the fall reaches a stable plateau; the rig reports exact RPM.
    if absf(settling_rpm-idle) > idle*0.25 or peak_rpm < 3.0*idle or last_rpm > 1.55*idle or absf(last_rpm-lift_tail) > 0.10*idle:
        failures.append("%s idle/pull/lift: %.0f, %.0f, %.0f RPM (idle %.0f)" % [name,settling_rpm,peak_rpm,last_rpm,idle])
    _write_pcm(name+"_continuous",pcm)
    # STARTUP has a separate clock. Its output must remain stationary even
    # with a moving road trace and return to the real current operating point.
    host.listen(Comparison.Source.STARTUP)
    host.render(Comparison.RAMP)
    var preview := PackedVector2Array()
    var provider_confirmed := false
    while preview.size() < Comparison.START_FRAMES:
        var frame := Telemetry.degraded(80.0,0.7,0.0)
        host.telemetry(frame,2,false)
        host.stock.set_state(80.0,0.7,0.0,1.0/120.0)
        host.tick(80.0,0.7,0.0,1.0/120.0)
        preview.append_array(host.render(mini(184,Comparison.START_FRAMES-preview.size())))
        if host._source == Comparison.Source.STARTUP and host._audible.x >= idle*0.7:
            provider_confirmed = host._audible.x < idle*1.55 and host.audio_gear() == 1
    _write_pcm(name+"_button",preview)
    host.render(Comparison.RAMP*2)
    if not provider_confirmed or host._source != Comparison.Source.LIVE or host._audible.x <= 1.4*idle:
        failures.append(name+" preview didn't isolate and restore LIVE")

func _race_start(car: String, mode: int) -> void:
    var music = root.get_node("Music").player
    if music != null:
        music.stop()
        music.stream = null
    CARS.select(car)
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    change_scene_to_file("res://scenes/race.tscn")
    await scene_changed
    var race = current_scene
    var host: Comparison = race.sfx.comparison
    host.set_mode(mode)
    host.select("HYBRID")
    while host.active_variant() != "HYBRID":
        await process_frame
    var before := host._audible.x
    var start := Time.get_ticks_msec()
    var skips_before: int = race.sfx.synth_playback.get_skips()
    var phases := []
    var rows := []
    var throttle_rpm := 0.0
    Input.action_press("throttle",0.12)
    while Time.get_ticks_msec()-start < 2200:
        await process_frame
        var ms := Time.get_ticks_msec()-start
        if ms > 75 and ms < 965:
            Input.action_release("throttle")
        elif ms >= 965:
            Input.action_press("throttle",0.9)
            throttle_rpm = maxf(throttle_rpm,host._audible.x)
        if not host._voice._phase in phases:
            phases.append(host._voice._phase)
        rows.append([ms,host._audible.x,host.audio_gear(),host._voice._phase,race.model.speed_kmh()])
    Input.action_release("throttle")
    var skips: int = race.sfx.synth_playback.get_skips()-skips_before
    var perf: Dictionary = race.sfx.perf.snapshot()
    var name := car+("_dynamics" if mode == Comparison.Mode.DYNAMICS else "_acoustic")
    FileAccess.open(out_dir.path_join(name+"_race.json"),FileAccess.WRITE).store_string(JSON.stringify({
        "idle":host.stock.idle_rpm,"rpm_before":before,"rpm_throttle_peak":throttle_rpm,"phases":phases,
        "skips":skips,"perf":perf,"fields":["ms","rpm","gear","phase","kmh"],"trace":rows
    }))
    var passed := before < 1.0 and phases.has(1) and phases.has(2) and phases.has(3) and throttle_rpm > host.stock.idle_rpm*1.4
    race.queue_free()
    await process_frame
    print("PASS: race HYBRID startup and post-catch throttle " if passed else "FAIL: race HYBRID ",name)
    quit(0 if passed else 1)
