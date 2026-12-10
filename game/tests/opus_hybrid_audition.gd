extends "res://tests/engine_wav_demo.gd"
## OPUS HYBRID audition (#135 follow-up). Renders, through the real comparison host and the same telemetry:
##   A = STOCK + DYNAMICS, B = NITRO HYBRID + DYNAMICS, C = OPUS HYBRID + DYNAMICS,
##   R = original OPUS 2.0 + DYNAMICS (full_range_acoustics = false: the #123 path the owner preferred), the
##       reference for the starter comparison and the metallic / bass measurements; not a listening candidate.
## Per car: a 14 s drive (idle, part-throttle pull through low and mid revs, full throttle to high revs with
## upshifts, lift-off), the STARTUP preview of every voice in ACOUSTIC (the OPUS 2.0 start the owner preferred is
## the reference) and in DYNAMICS, and one continuous live sequence for B and C: OFF, a tap of the throttle, crank,
## catch, idle, pull, lift - one recording, one generator. The telemetry is a scripted road-speed trace, not a
## recorded drive on a device.
##   OUT_DIR=/abs/dir godot --headless --path game --script res://tests/opus_hybrid_audition.gd
##   OUT_DIR=/abs/dir godot --headless --path game --script res://tests/opus_hybrid_audition.gd -- race a86_kaiju dynamics
const Comparison = preload("res://scripts/audio/engine_comparison.gd")
const Telemetry = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")
const IDS := ["a86_kaiju","a86_kitsune","blue","e30","red"]
const VARIANTS := {"A":"STOCK", "B":"HYBRID", "C":"OPUS_HYBRID", "R":"OPUS"}
const DRIVE_TICKS := 1680   # 14 s at the race physics rate
var failures := PackedStringArray()

func _make_host(car: String, key := "") -> Comparison:
    var settings: Dictionary = CARS.engine(car)
    var stock := Comparison.Stock.new()
    stock.apply_profile(settings)
    stock.tyre_gain = 0.0
    stock.fx_gain = 0.0
    var host := Comparison.new(stock,settings,str(CARS.info(car).profile).get_file().get_basename())
    host.full_range_acoustics = key != "R"
    return host

func _write_pcm(file: String, pcm: PackedVector2Array) -> void:
    for sample_value in pcm:
        if not sample_value.is_finite() or maxf(absf(sample_value.x),absf(sample_value.y)) >= 1.0:
            failures.append(file+" non-finite or clipped")
            break
    var report := _write_wav(out_dir.path_join(file+".wav"),pcm,Comparison.RATE)
    if report.peak < 0.001:
        failures.append(file+" silent")

## The scripted drive: pedal and road speed per physics tick. Speed integrates a simple acceleration that falls
## with speed, so the shared powertrain sees a plausible road trace (part throttle, then full, then a lift).
static func _pedal(t: float) -> float:
    if t < 1.6:
        return 0.0
    if t < 6.6:
        return 0.38
    if t < 10.6:
        return 1.0
    return 0.0

func _run() -> void:
    out_dir = OS.get_environment("OUT_DIR")
    DirAccess.make_dir_recursive_absolute(out_dir)
    var args := OS.get_cmdline_user_args()
    if args.size() == 3 and args[0] == "race":
        await _race_start(args[1],Comparison.Mode.DYNAMICS if args[2] == "dynamics" else Comparison.Mode.ACOUSTIC)
        return
    # ONLY=start: just the STARTUP previews (quick tuning loop).
    var quick := OS.get_environment("ONLY") == "start"
    for car in IDS:
        var shared := PackedVector3Array()
        for key in ["A","B","C","R"]:
            if not quick:
                _drive(car,key,shared)
            for mode in [Comparison.Mode.ACOUSTIC,Comparison.Mode.DYNAMICS]:
                var host := _make_host(car,key)
                host.set_mode(mode)
                host.select(VARIANTS[key])
                host.render(Comparison.RAMP*2)
                host.listen(Comparison.Source.STARTUP)
                host.render(Comparison.RAMP)
                var tag := "acoustic" if mode == Comparison.Mode.ACOUSTIC else "dynamics"
                _write_pcm("%s_%s_start_%s" % [car,key,tag],host.render(Comparison.START_FRAMES))
        for key in ["B","C"]:
            if not quick:
                _continuous(car,key)
    for failure in failures:
        printerr("FAIL: ",failure)
    if failures.is_empty():
        print("PASS: OPUS HYBRID audition, five cars, A/B/C/R on one telemetry, startups and continuous sequences")
    quit(0 if failures.is_empty() else 1)

func _drive(car: String, key: String, shared: PackedVector3Array) -> void:
    var host := _make_host(car,key)
    host.set_mode(Comparison.Mode.DYNAMICS)
    host.select(VARIANTS[key])
    host.render(Comparison.RAMP*2)
    var pcm := PackedVector2Array()
    var log_file := FileAccess.open(out_dir.path_join("%s_%s.csv" % [car,key]),FileAccess.WRITE)
    log_file.store_line("time,speed_kmh,pedal,rpm,gear,load,clutch,shift,limiter,render_us")
    var top: float = host.stock.gear_top[-1]
    var speed := 0.0
    var pos := 0
    var gear_changes := 0
    var previous_gear := host.audio_gear()
    for tick in DRIVE_TICKS:
        var t := tick/120.0
        var pedal := _pedal(t)
        var dt := 1.0/120.0
        var accel: float = pedal*top/6.5*(1.0-0.75*speed/top)-(5.0 if pedal == 0.0 else 1.0)*clampf(speed/20.0,0.0,1.0)
        speed = clampf(speed+accel*dt,0.0,top)
        var frame := Telemetry.degraded(speed,pedal,0.0)
        frame[Telemetry.VALID] = 1.0
        host.telemetry(frame,0,false)
        host.stock.set_state(speed,pedal,0,dt)
        host.tick(speed,pedal,0,dt)
        var frames := roundi((tick+1)*Comparison.RATE/120.0)-pos
        var begin := Time.get_ticks_usec()
        pcm.append_array(host.render(frames))
        var block_us := Time.get_ticks_usec()-begin
        var gear := host.audio_gear()
        if gear != previous_gear:
            gear_changes += 1
        previous_gear = gear
        if key == "A":
            shared.append(host._audible)
        elif shared[tick] != host._audible:
            failures.append("%s %s different dynamics at tick %d" % [car,key,tick])
            return
        pos += frames
        log_file.store_csv_line(PackedStringArray([t,speed,pedal,host._audible.x,gear,host._audible.z,
            host._clutch,int(host._shift),int(host._limiter),block_us]))
    if gear_changes == 0:
        failures.append(car+" no gear change "+key)
    _write_pcm("%s_%s_drive" % [car,key],pcm)

## One continuous live recording: OFF, a short throttle tap starts the engine, idle, a pull and a lift.
func _continuous(car: String, key: String) -> void:
    var host := _make_host(car)
    host.track_throttle(0.0,0.0)
    host.set_mode(Comparison.Mode.DYNAMICS)
    host.select(VARIANTS[key])
    var silence: PackedVector2Array = host.render(Comparison.RAMP*2)
    if silence[-1] != Vector2.ZERO:
        failures.append(car+" "+key+" not silent before the start")
    var log_file := FileAccess.open(out_dir.path_join("%s_%s_cycle.csv" % [car,key]),FileAccess.WRITE)
    log_file.store_line("time,pedal,speed,rpm,load,gear,phase")
    var pcm := PackedVector2Array()
    var voice = host._voice
    var top: float = host.stock.gear_top[-1]
    var speed := 0.0
    var pos := 0
    var crank_seen := false
    for tick in 1680:
        var t := tick/120.0
        var pedal := 0.12 if tick == 24 else (0.38 if t >= 3.4 and t < 6.4 else (1.0 if t >= 6.4 and t < 9.6 else 0.0))
        var dt := 1.0/120.0
        var accel: float = pedal*top/6.5*(1.0-0.75*speed/top)-(5.0 if pedal == 0.0 else 1.0)*clampf(speed/20.0,0.0,1.0)
        if t < 3.4:
            accel = 0.0
        speed = clampf(speed+accel*dt,0.0,top)
        var frame := Telemetry.degraded(speed,pedal,0.0)
        frame[Telemetry.VALID] = 1.0
        host.track_throttle(pedal,dt)
        host.telemetry(frame,host.stock.gear,false)
        host.stock.set_state(speed,pedal,0,dt)
        host.tick(speed,pedal,0,dt)
        var frames := roundi((tick+1)*Comparison.RATE/120.0)-pos
        pcm.append_array(host.render(frames))
        pos += frames
        if host._voice != voice:
            failures.append(car+" "+key+" voice replaced during the sequence")
            return
        var phase: int = voice.start_phase if key == "C" else voice._phase
        crank_seen = crank_seen or phase == 1
        log_file.store_csv_line(PackedStringArray([t,pedal,speed,host._audible.x,host._audible.z,host.audio_gear(),phase]))
    if not crank_seen:
        failures.append(car+" "+key+" never cranked")
    _write_pcm("%s_%s_cycle" % [car,key],pcm)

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
    host.select("OPUS_HYBRID")
    while host.active_variant() != "OPUS_HYBRID":
        await process_frame
    var before := host._audible.x
    var start := Time.get_ticks_msec()
    var skips_before: int = race.sfx.synth_playback.get_skips()
    var phases := []
    var rows := []
    var throttle_rpm := 0.0
    Input.action_press("throttle",0.12)
    while Time.get_ticks_msec()-start < 2600:
        await process_frame
        var ms := Time.get_ticks_msec()-start
        if ms > 75 and ms < 1400:
            Input.action_release("throttle")
        elif ms >= 1400:
            Input.action_press("throttle",0.9)
            throttle_rpm = maxf(throttle_rpm,host._audible.x)
        if not host._voice.start_phase in phases:
            phases.append(host._voice.start_phase)
        rows.append([ms,host._audible.x,host.audio_gear(),host._voice.start_phase,race.model.speed_kmh()])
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
    print("PASS: race OPUS HYBRID startup and throttle " if passed else "FAIL: race OPUS HYBRID ",name," skips=",skips)
    quit(0 if passed else 1)
