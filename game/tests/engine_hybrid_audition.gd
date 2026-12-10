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
        var host := _make_host(car)
        var opus = host._new_voice("OPUS")
        var hybrid = host._new_voice("HYBRID")
        var position := 0
        var last := Vector2.ZERO
        var previous_phase := 0
        for i in 130:
            var t := position/float(Comparison.RATE)
            var phase := 1 if t < 0.60 else (2 if t < 0.95 else 3)
            var progress := clampf(t/0.60 if phase == 1 else (t-0.60)/0.35,0,1)
            for v in [opus,hybrid]:
                v.set_engine_phase(phase,progress)
                v.set_state(0,0,0,184.0/Comparison.RATE)
            var reference: PackedVector2Array = opus.render(184)
            var got: PackedVector2Array = hybrid.render(184)
            if phase < 3 and got != reference:
                failures.append(car+" Hybrid CRANK/CATCH differs from OPUS")
            if phase == 3 and previous_phase != 3:
                if got[0].distance_to(last)>0.00001 or hybrid._starter != null:
                    failures.append(car+" discontinuous starter handoff")
            last = got[-1]
            previous_phase = phase
            position += 184
        _write_pcm(car+"_OPUS_start",_start_reference(car))
    for failure in failures:
        printerr("FAIL: ",failure)
    if failures.is_empty():
        print("PASS: five cars, shared telemetry, shifts, unclipped audio and byte-identical OPUS crank/catch")
    quit(0 if failures.is_empty() else 1)

func _start_reference(car: String) -> PackedVector2Array:
    var host := _make_host(car)
    host.select("OPUS")
    host.render(Comparison.RAMP*2)
    host.listen(Comparison.Source.STARTUP)
    host.render(Comparison.RAMP)
    return host.render(Comparison.START_FRAMES)
