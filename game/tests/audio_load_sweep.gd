extends Node
## Developer probe (not part of the automated suite): the car audio on its own
## (no 3D scene, no rendering) while the main thread is kept busy for a fixed
## number of milliseconds every frame. It isolates what the audio does when
## frames get long, which is what makes the Web build stutter: on the
## single-threaded Web export the audio driver is mixed on the main thread, so
## a long frame is a gap in the output no matter how large the generator ring is.
## Per load level it prints the frame time, how much audio the driver consumed
## (22050 per second = real time), generator underruns and, on Web, the silent
## quanta counted at the browser's real audio output (see web_probe.js).
##   godot --path game res://tests/audio_load_sweep.tscn -- levels=0,25,50 secs=5
## Web: index.html?levels=0,15,30,60&secs=5
const AUDIO = preload("res://scripts/audio/drive_audio.gd")
const SYNTH = preload("res://scripts/audio/engine_synth.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")

var sound: Node
var levels: Array = [0.0,15.0,30.0,60.0,100.0]   # extra main-thread milliseconds per frame
var level_secs: float = 6.0
var warmup_secs: float = 2.5
var idx: int = -1
var t_start: int = 0
var level_t0: int = 0
var last_us: int = 0
var frames: int = 0
var frame_sum: float = 0.0
var frame_max: float = 0.0
var consumed: int = 0
var consumed_base: int = 0
var skips0: int = 0
var tap0: Dictionary = {}
var clock: float = 0.0
var done: bool = false
var do_bench: bool = false

func _ready() -> void:
    var args: PackedStringArray = OS.get_cmdline_user_args()
    if OS.has_feature("web"):
        for pair in str(JavaScriptBridge.eval("window.location.search.replace('?','')")).split("&"):
            args.append(pair)
    for a in args:
        var kv: PackedStringArray = a.split("=")
        if kv.size() != 2:
            continue
        if kv[0] == "levels":
            levels = []
            for v in kv[1].split(","):
                levels.append(float(v))
        elif kv[0] == "secs":
            level_secs = float(kv[1])
        elif kv[0] == "bench":
            do_bench = kv[1] == "1"
    sound = AUDIO.new()
    add_child(sound)
    # After the Task 04 lifecycle change the audio is created silent and started
    # explicitly; before it, it started itself. Same probe for both.
    if sound.has_method("activate"):
        sound.call("activate")
    t_start = Time.get_ticks_msec()
    print("NW_PROBE sweep start platform=%s web=%s levels=%s secs=%.1f" % [OS.get_name(),str(OS.has_feature("web")),str(levels),level_secs])

func _tap() -> Dictionary:
    if not OS.has_feature("web"):
        return {}
    var raw: Variant = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.__det || {})")))
    return raw if raw is Dictionary else {}

func _begin_level() -> void:
    frames = 0
    frame_sum = 0.0
    frame_max = 0.0
    consumed = 0
    consumed_base = int(sound.get("perf").get("consumed_total")) if sound.get("perf") != null else 0
    level_t0 = Time.get_ticks_msec()
    var pb: Variant = sound.get("synth_playback")
    skips0 = (pb as AudioStreamGeneratorPlayback).get_skips() if pb != null else 0
    tap0 = _tap()

func _end_level() -> void:
    var secs: float = float(Time.get_ticks_msec()-level_t0)/1000.0
    var pb: Variant = sound.get("synth_playback")
    var skips: int = (pb as AudioStreamGeneratorPlayback).get_skips()-skips0 if pb != null else 0
    var line: String = "NW_PROBE sweep load_ms=%.0f frames=%d frame_ms_avg=%.1f frame_ms_max=%.0f consumed_per_s=%.0f (%.0f%% of real time) generator_underruns=%d" % [
        float(levels[idx]),frames,frame_sum/maxf(float(frames),1.0)*1000.0,frame_max*1000.0,
        float(consumed)/maxf(secs,0.001),100.0*float(consumed)/maxf(secs,0.001)/22050.0,skips]
    var t1: Dictionary = _tap()
    if not t1.is_empty():
        var q: int = int(t1.get("q",0))-int(tap0.get("q",0))
        var sil: int = int(t1.get("sil",0))-int(tap0.get("sil",0))
        line += " | OUTPUT silent_quanta=%d/%d (%.1f%%) silent_runs=%d longest_silence_ms=%.0f" % [sil,q,100.0*float(sil)/maxf(float(q),1.0),
            int(t1.get("runs",0))-int(tap0.get("runs",0)),float(int(t1.get("maxrun",0)))*128.0/44100.0*1000.0]
    print(line)
    if sound.has_method("perf_report"):
        print("NW_PROBE sweep perf %s" % str(sound.call("perf_report")))

func _process(_d: float) -> void:
    if done:
        return
    var now_us: int = Time.get_ticks_usec()
    var dt: float = float(now_us-last_us)/1000000.0 if last_us > 0 else 0.016
    last_us = now_us
    clock += minf(dt,0.1)
    var elapsed: float = float(Time.get_ticks_msec()-t_start)/1000.0
    if idx < 0 and elapsed >= warmup_secs:
        idx = 0
        _begin_level()
    elif idx >= 0 and float(Time.get_ticks_msec()-level_t0)/1000.0 >= level_secs:
        _end_level()
        idx += 1
        if idx >= levels.size():
            done = true
            if do_bench:
                # CPU cost of one second of audio on this platform (wasm on Web), engine profile by profile.
                for c in ["red","blue","white"]:
                    print("NW_PROBE bench car=%s ms_per_audio_second=%.1f" % [c,SYNTH.benchmark(CARS.engine(c),1.0)])
            print("NW_PROBE_DONE")
            if OS.has_feature("web"):
                JavaScriptBridge.eval("window.__nw_probe_done = true;")
            else:
                get_tree().quit(0)
            return
        _begin_level()
    if idx >= 0:
        frames += 1
        frame_sum += dt
        frame_max = maxf(frame_max,dt)
        var pb: Variant = sound.get("synth_playback")
        if sound.get("perf") != null:
            consumed = int(sound.get("perf").get("consumed_total"))-consumed_base
        elif pb != null:
            consumed += (pb as AudioStreamGeneratorPlayback).get_frames_available()   # legacy: ring topped up to full each frame
    # A car accelerating through the gears with the tyres slipping, so the whole synth is in use.
    var speed: float = 20.0+90.0*absf(sin(clock*0.45))
    sound.drive_tick(speed,22.0*sin(clock*1.3),1.0,0.0,false,clampf(dt,0.001,0.05))
    if idx >= 0 and float(levels[idx]) > 0.0:
        var end_us: int = Time.get_ticks_usec()+int(float(levels[idx])*1000.0)
        while Time.get_ticks_usec() < end_us:
            pass
