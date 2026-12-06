extends SceneTree
## Issue #109 stage 3 developer tool (NOT in run_godot_checks.sh): renders deterministic engine traces
## through NitroEngineSynth (or another synth script, for before/after) into 16-bit stereo WAVs.
##   OUT_DIR=/abs/dir [SYNTH=/abs/or/res/path/engine_synth.gd] [CARS=a86_kitsune,a86_kaiju,...] \
##     godot --headless --audio-driver Dummy --path game --script res://tests/engine_wav_demo.gd
## Every trace drives the synth's REAL control path once per 512-sample block, as drive_audio.gd does:
## set_state(speed, gas, slip, dt) -> render(512). Steady / sweep traces then pin rpm to the trace,
## so old and new synths hear exactly the same rpm / throttle history. Same seed every run.
## Also writes metrics.json: peak, RMS, DC offset and clipped samples per WAV.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const BLOCK: int = 512

var out_dir := ""
var failures: Array[String] = []
var synth_path := "res://scripts/audio/engine_synth.gd"

func _initialize() -> void:
    call_deferred("_run")

## A trace: Array of segments [seconds, speed_kmh_from, speed_kmh_to, gas_from, gas_to, rpm_from, rpm_to(, slip)]
## (rpm < 0 = free: the synth's own drive model sets the revs from speed / gas / slip).
## Two kinds (issue #109 audit): DSP traces PIN the rpm after set_state() (same rpm / throttle history for old and new
## synths: a fixed-rpm sound comparison, NOT the game's control path), and CONTROL-PATH traces (CONTROL_PATH below)
## never touch rpm: set_state() alone drives revs, gears, cuts and the limiter, exactly as drive_audio.gd does.
## The first "09_limiter" was a pinned DSP trace and never fired the limiter (limiter_hits 0); it is kept as
## "09_dsp_high_rpm_pinned" and the limiter is now "11_limiter_control_path" (wheelspin at the end of 1st gear, the
## way the limiter is reached in the game), which must report limiter_hits > 0 (checked here: the run fails otherwise).
const CONTROL_PATH: Array[String] = ["08_gear_changes", "11_limiter_control_path", "12_lift_off_control_path", "13_startup_tap", "14_startup_held"]
const START = preload("res://scripts/driving/engine_start.gd")
## Start-up demos (synths with set_engine_phase only), driven by the game's NitroEngineStart at 120 Hz:
## [seconds, gas] segments. 13: the driver taps the throttle (released while cranking): it starts and idles, then
## two blips. 14: the throttle is held through the start: it catches and goes straight on to the held revs.
const REVS_LOAD_HEAD: Array = [[1.0, 0.0, 0.0, 0.0, 0.0, -1.0, -1.0], [0.3, 0.0, 0.0, 0.7, 0.7, -1.0, -1.0],
    [1.0, 0.0, 0.0, 0.0, 0.0, -1.0, -1.0], [0.45, 0.0, 0.0, 1.0, 1.0, -1.0, -1.0], [1.3, 0.0, 0.0, 0.0, 0.0, -1.0, -1.0]]
## "16_full_cycle": the real start-up (13_startup_tap: crank, catch, idle, two blips), then 15_revs_load on the same
## synth (one continuous run: start -> idle -> throttle -> load -> high revs -> lift-off).
const FULL_CYCLE_START: Array = [[0.5, 0.0], [0.25, 1.0], [2.25, 0.0], [0.35, 0.7], [0.9, 0.0], [0.35, 1.0], [1.4, 0.0]]
const START_TRACES: Dictionary = {
    "13_startup_tap": [[0.5, 0.0], [0.25, 1.0], [2.25, 0.0], [0.35, 0.7], [0.9, 0.0], [0.35, 1.0], [1.4, 0.0]],
    "14_startup_held": [[0.5, 0.0], [3.0, 1.0], [2.0, 0.0]],
}

func _traces(idle: float, limit: float, first_gear_top: float) -> Dictionary:
    var top: float = limit - 150.0
    var v1: float = first_gear_top * 0.95
    return {
        "01_idle": [[6.0, 0.0, 0.0, 0.0, 0.0, idle, idle]],
        "02_steady_1200_load": [[1.0, 0.0, 0.0, 0.0, 0.5, idle, 1200.0], [4.0, 0.0, 0.0, 0.5, 0.5, 1200.0, 1200.0]],
        "03_steady_1800_load": [[1.0, 0.0, 0.0, 0.0, 0.6, idle, 1800.0], [4.0, 0.0, 0.0, 0.6, 0.6, 1800.0, 1800.0]],
        "04_steady_2500_load": [[1.0, 0.0, 0.0, 0.0, 0.7, idle, 2500.0], [4.0, 0.0, 0.0, 0.7, 0.7, 2500.0, 2500.0]],
        "05_sweep_gradual": [[1.0, 0.0, 0.0, 0.0, 1.0, idle, idle + 200.0], [9.0, 0.0, 0.0, 1.0, 1.0, idle + 200.0, top], [1.0, 0.0, 0.0, 0.0, 0.0, top, top - 1500.0]],
        "06_sweep_fast": [[0.5, 0.0, 0.0, 0.0, 0.0, idle, idle], [1.6, 0.0, 0.0, 1.0, 1.0, idle, top], [0.4, 0.0, 0.0, 1.0, 1.0, top, top], [2.5, 0.0, 0.0, 0.0, 0.0, top, idle]],
        "07_throttle_off": [[2.0, 0.0, 0.0, 1.0, 1.0, 3500.0, 6000.0], [5.0, 0.0, 0.0, 0.0, 0.0, 6000.0, 1300.0]],
        "08_gear_changes": [[1.0, 0.0, 0.0, 0.0, 0.0, -1.0, -1.0], [13.0, 0.0, 190.0, 1.0, 1.0, -1.0, -1.0], [3.0, 190.0, 120.0, 0.0, 0.0, -1.0, -1.0]],
        "09_dsp_high_rpm_pinned": [[1.5, 0.0, 0.0, 1.0, 1.0, 3000.0, limit + 400.0], [2.5, 0.0, 0.0, 1.0, 1.0, limit + 400.0, limit + 400.0], [1.0, 0.0, 0.0, 0.0, 0.0, limit - 500.0, 2500.0]],
        "10_boost_blowoff": [[1.0, 0.0, 0.0, 0.3, 0.3, 2000.0, 2000.0], [3.0, 0.0, 0.0, 1.0, 1.0, 2000.0, 6000.0], [0.3, 0.0, 0.0, 1.0, 1.0, 6000.0, 6000.0], [2.7, 0.0, 0.0, 0.0, 0.0, 6000.0, 2200.0]],
        # control path: idle, pull away in 1st, wheelspin at the end of 1st (limiter bounces), lift off and coast
        "11_limiter_control_path": [[1.0, 0.0, 0.0, 0.0, 0.0, -1.0, -1.0], [2.0, 0.0, v1, 1.0, 1.0, -1.0, -1.0],
            [2.5, v1, v1, 1.0, 1.0, -1.0, -1.0, 1.0], [2.0, v1, v1 * 0.7, 0.0, 0.0, -1.0, -1.0]],
        # control path: full throttle through two gears, then a long lift (overrun, afterfire, blow-off) to a stop
        "12_lift_off_control_path": [[0.5, 0.0, 0.0, 0.0, 0.0, -1.0, -1.0], [6.0, 0.0, first_gear_top * 1.8, 1.0, 1.0, -1.0, -1.0],
            [5.0, first_gear_top * 1.8, 8.0, 0.0, 0.0, -1.0, -1.0], [1.5, 8.0, 0.0, 0.0, 0.0, -1.0, -1.0]],
        # Synth 2.0 part 8 (owner's listening list): the whole drive in one run. Idle, two free-revving blips (the
        # real throttle path at a standstill), a smooth climb to high revs under load (pinned, as 05), lift-off,
        # then a full-throttle pull through the gears and a lift-off coast (real control path).
        "15_revs_load": REVS_LOAD_HEAD + [[5.0, 0.0, 0.0, 1.0, 1.0, idle + 200.0, limit - 300.0],
            [2.0, 0.0, 0.0, 0.0, 0.0, limit - 300.0, idle + 600.0], [1.0, 0.0, 0.0, 0.0, 0.0, -1.0, -1.0],
            [9.0, 0.0, first_gear_top * 1.55, 1.0, 1.0, -1.0, -1.0], [4.0, first_gear_top * 1.55, first_gear_top * 1.1, 0.0, 0.0, -1.0, -1.0]],
    }

func _run() -> void:
    out_dir = OS.get_environment("OUT_DIR")
    if out_dir == "":
        out_dir = ProjectSettings.globalize_path("user://engine_wav/")
    if OS.get_environment("SYNTH") != "":
        synth_path = OS.get_environment("SYNTH")
    DirAccess.make_dir_recursive_absolute(out_dir)
    var ids: Array = ["a86_kitsune", "a86_kaiju", "white", "blue"]   # + I4 (N20 turbo) and V8 (4.0 ITB) regression
    if OS.get_environment("CARS") != "":
        ids = Array(OS.get_environment("CARS").split(","))
    var synth_script: GDScript = load(synth_path)
    if synth_script == null or not synth_script.can_instantiate():
        push_error("engine_wav_demo: cannot load synth "+synth_path)
        quit(1)
        return
    var metrics := {"synth": synth_path, "sample_rate": 0, "cars": {}}
    for id in ids:
        var prof: Dictionary = CARS.profile(str(id))
        if prof.is_empty():
            print("SKIP ", id, " (no profile)")
            continue
        var engine: Dictionary = (prof.get("engine", {}) as Dictionary).duplicate(true)
        # Tuning / part previews: ENGINE_OVERRIDE='{"low_voice": {"muffle": 0.3}}' merges into the profile's engine
        # block (dictionaries one level deep), e.g. to render the same car with another exhaust.
        var override_json := OS.get_environment("ENGINE_OVERRIDE")
        if override_json != "":
            var ov = JSON.parse_string(override_json)
            if ov is Dictionary:
                for k in ov.keys():
                    if ov[k] is Dictionary and engine.get(k) is Dictionary:
                        (engine[k] as Dictionary).merge(ov[k], true)
                    else:
                        engine[k] = ov[k]
        var idle: float = float(engine.get("idle_rpm", 950.0))
        var limit: float = float(engine.get("limit_rpm", 7400.0))
        metrics["cars"][id] = {"layout": engine.get("layout", ""), "idle_rpm": idle, "limit_rpm": limit, "wavs": {}}
        var gear_top: Array = engine.get("gear_top_kmh", [60.0])
        var traces: Dictionary = _traces(idle, limit, float(gear_top[0]))
        for k in START_TRACES.keys():
            traces[k] = START_TRACES[k]
        traces["16_full_cycle"] = []
        var only := OS.get_environment("TRACES")
        for name in traces.keys():
            if only != "" and not (only.split(",") as Array).has(name):
                continue
            var s = synth_script.new()
            s.apply_profile(engine)
            if s.has_method("reset_state"):
                s.reset_state()
            var sr: float = float(s.SAMPLE_RATE)
            metrics["sample_rate"] = int(sr)
            if (START_TRACES.has(name) or name == "16_full_cycle") and not s.has_method("set_engine_phase"):
                continue   # the v0.1.66 synth has no start-up
            var pcm: PackedVector2Array
            if name == "16_full_cycle":
                pcm = _play_start(s, FULL_CYCLE_START, sr)
                pcm.append_array(_play(s, traces["15_revs_load"], sr))
            else:
                pcm = _play_start(s, traces[name], sr) if START_TRACES.has(name) else _play(s, traces[name], sr)
            var path: String = out_dir.path_join("%s_%s.wav" % [id, name])
            var m: Dictionary = _write_wav(path, pcm, int(sr))
            m["mode"] = "control_path" if CONTROL_PATH.has(name) else "dsp_rpm_pinned"
            if name == "15_revs_load" or name == "16_full_cycle":
                m["mode"] = "mixed: control path, one pinned climb under load"
            for counter in ["limiter_hits", "shifts", "misfires"]:
                if counter in s:
                    m[counter] = int(s.get(counter))
            metrics["cars"][id]["wavs"][name] = m
            print("WAV ", path, " ", m["mode"], " limiter_hits ", m.get("limiter_hits", "?"), " shifts ", m.get("shifts", "?"))
            if name == "11_limiter_control_path" and int(m.get("limiter_hits", 0)) <= 0:
                failures.append("%s: the control-path limiter trace never hit the limiter" % id)
    var f := FileAccess.open(out_dir.path_join("metrics.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify(metrics, "  ", true))
    f.close()
    if not failures.is_empty():
        printerr("FAIL: ", failures)
        quit(1)
        return
    print("PASS: engine WAV demos written to ", out_dir)
    quit(0)

func _play(s, trace: Array, sr: float) -> PackedVector2Array:
    var pcm := PackedVector2Array()
    var dt: float = float(BLOCK) / sr
    for seg in trace:
        var n: int = maxi(1, int(round(float(seg[0]) / dt)))
        for i in range(n):
            var t: float = (float(i) + 0.5) / float(n)
            var speed: float = lerpf(seg[1], seg[2], t)
            var gas: float = lerpf(seg[3], seg[4], t)
            s.set_state(speed, gas, float(seg[7]) if seg.size() > 7 else 0.0, dt)
            if float(seg[5]) >= 0.0:
                var r: float = lerpf(seg[5], seg[6], t)
                if not (s.has_method("on_limiter") and s.on_limiter()):
                    s.rpm = minf(r, s.limit_rpm)
                    s.target_rpm = r
            pcm.append_array(s.render(BLOCK))
    return pcm

## The real start-up state machine at the 120 Hz physics tick feeds the synth, as race.gd does (standstill).
func _play_start(s, trace: Array, sr: float) -> PackedVector2Array:
    var pcm := PackedVector2Array()
    var es = START.new()
    var tick: float = 1.0 / 120.0
    var acc: float = 0.0
    var dt: float = float(BLOCK) / sr
    s.set_engine_phase(es.phase, es.progress())
    for seg in trace:
        var n: int = maxi(1, int(round(float(seg[0]) / dt)))
        for i in range(n):
            acc += dt
            while acc >= tick:
                acc -= tick
                es.tick(float(seg[1]), true, tick)
            s.set_engine_phase(es.phase, es.progress())
            s.set_state(0.0, float(seg[1]) * es.torque_gate(), 0.0, dt)
            pcm.append_array(s.render(BLOCK))
    return pcm

func _write_wav(path: String, pcm: PackedVector2Array, sr: int) -> Dictionary:
    var data := PackedByteArray()
    data.resize(pcm.size() * 4)
    var peak: float = 0.0
    var sq: float = 0.0
    var dc: float = 0.0
    var clipped: int = 0
    for i in range(pcm.size()):
        var v: Vector2 = pcm[i]
        peak = maxf(peak, maxf(absf(v.x), absf(v.y)))
        sq += v.x * v.x + v.y * v.y
        dc += v.x + v.y
        if absf(v.x) >= 1.0 or absf(v.y) >= 1.0:
            clipped += 1
        data.encode_s16(i * 4, int(clampf(v.x, -1.0, 1.0) * 32767.0))
        data.encode_s16(i * 4 + 2, int(clampf(v.y, -1.0, 1.0) * 32767.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.stereo = true
    wav.mix_rate = sr
    wav.data = data
    wav.save_to_wav(path)
    var n: float = maxf(1.0, float(pcm.size()) * 2.0)
    return {"seconds": snappedf(float(pcm.size()) / float(sr), 0.001), "peak": snappedf(peak, 0.0001),
        "rms_dbfs": snappedf(20.0 * log(sqrt(sq / n) + 1e-9) / log(10.0), 0.01), "dc": snappedf(dc / n, 0.00001), "clipped_samples": clipped}
