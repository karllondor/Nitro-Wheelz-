extends SceneTree
## Run with --max-fps 60 and real wall time (no --fixed-fps). The final argument is an output JSON path.
## Both engines drive the same AudioStreamGeneratorPlayback and normal race refill policy.
const AUDIO = preload("res://scripts/audio/drive_audio.gd")
const BASE = preload("res://scripts/audio/engine_synth.gd")
const ASTRA = preload("res://scripts/audio/astra_engine_synth.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const START = preload("res://scripts/driving/engine_start.gd")
const PROFILES = ["a86_kitsune", "a86_kaiju"]
const BLOCK = AUDIO.BLOCK_FRAMES

func _initialize() -> void:
    call_deferred("_run")

func _cost(script: Script, car: String, high: bool) -> Dictionary:
    var synth: NitroEngineSynth = script.new()
    synth.apply_profile(CARS.engine(car))
    synth.rpm = 0.90 * synth.limit_rpm if high else synth.idle_rpm
    synth.target_rpm = synth.rpm
    synth.load = 0.85 if high else 0.0
    synth.boost = synth.load if synth.turbo_level > 0.0 else 0.0
    for warmup in range(30):
        synth.render(BLOCK)
    var durations := PackedInt64Array()
    var per_second := PackedFloat64Array()
    for trial in range(3):
        var us := 0
        for block in range(120):
            var t0 := Time.get_ticks_usec()
            synth.render(BLOCK)
            var elapsed := Time.get_ticks_usec() - t0
            durations.append(elapsed)
            us += elapsed
        per_second.append(float(us) * BASE.SAMPLE_RATE / (1000.0 * 120 * BLOCK))
    durations.sort()
    return {"rpm": synth.rpm, "load": synth.load, "trials_ms_per_audio_s": Array(per_second),
        "block_p95_ms": durations[ceili(0.95 * durations.size()) - 1] * 0.001,
        "block_max_ms": durations[-1] * 0.001}

func _playback(script: Script, car: String) -> Dictionary:
    var sound := AUDIO.new()
    sound.auto_activate = false
    root.add_child(sound)
    sound.synth = script.new()
    sound.configure_engine(CARS.engine(car))
    sound.set_engine_start(START.Phase.OFF, 0.0)
    if not sound.activate():
        sound.free()
        return {"error": "could not activate real generator playback"}
    var start := START.new()
    var skips0 := sound.synth_playback.get_skips()
    var consumed0: int = sound.perf.consumed_total
    var t0 := Time.get_ticks_usec()
    var last := t0
    var n := 0
    var elapsed_s := 0.0
    while elapsed_s < 5.0:
        await process_frame
        var now := Time.get_ticks_usec()
        var dt := (now - last) * 1e-6
        elapsed_s = (now - t0) * 1e-6
        last = now
        start.tick(1.0, true, dt)
        sound.set_engine_start(start.phase, start.progress())
        sound.drive_tick(clampf((elapsed_s - 1.0) * 30.0, 0.0, 120.0), 24.0, 1.0, 0.0, false, dt)
        n += 1
    var skips := sound.synth_playback.get_skips()
    var snapshot := sound.perf.snapshot()
    var result := {"duration_s": elapsed_s, "process_fps": n / elapsed_s, "skipped_mixes": skips - skips0,
        "consumed_frames": sound.perf.consumed_total - consumed0, "synth": snapshot.synth,
        "frame": snapshot.frame, "ring_frames": snapshot.ring_frames,
        "target_fill_frames": snapshot.target_fill_frames, "refills_over_budget": snapshot.refills_over_budget}
    # Keep the audio mix thread running while feed is stopped. Its skip counter must detect starvation.
    sound.set_process(false)
    var starve_t0 := Time.get_ticks_usec()
    while Time.get_ticks_usec() - starve_t0 < 600000:
        await process_frame
    result["positive_control_stall_s"] = (Time.get_ticks_usec() - starve_t0) * 1e-6
    result["positive_control_skipped_mixes"] = sound.synth_playback.get_skips() - skips
    sound.free()
    return result

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() != 1:
        printerr("Usage: godot --headless --max-fps 60 --path game --script res://tests/astra_audio_perf.gd -- /absolute/performance.json")
        quit(2)
        return
    var report := {"platform": OS.get_name(), "version": OS.get_version(), "architecture": Engine.get_architecture_name(),
        "cpu": OS.get_processor_name(), "godot": Engine.get_version_info().string,
        "audio_driver": AudioServer.get_driver_name(), "device_mix_hz": AudioServer.get_mix_rate(),
        "synth_hz": BASE.SAMPLE_RATE, "block_frames": BLOCK, "max_fps": Engine.max_fps,
        "method": "Isolated DriveAudio, wall-clock, no 3D scene. Live trace holds throttle through start then ramps road speed to 120 km/h with 24 deg slip; queue counters begin at activation. Offline cost uses 30 warmup blocks then three 120-block trials per point.",
        "android_device": "NOT RUN" if OS.get_name() != "Android" else OS.get_model_name(),
        "script_sha256": {}, "offline": {}, "live": {}}
    for path in ["res://scripts/audio/engine_synth.gd", "res://scripts/audio/astra_engine_synth.gd",
            "res://scripts/audio/astra_blowdown.gd", "res://scripts/audio/astra_starter.gd",
            "res://scripts/audio/drive_audio.gd", "res://tests/astra_audio_perf.gd"]:
        report.script_sha256[path] = FileAccess.get_sha256(path)
    var ok := true
    for car in PROFILES:
        for name in ["baseline", "astra"]:
            var script: Script = BASE if name == "baseline" else ASTRA
            var key: String = name + "/" + car
            report.offline[key] = {"idle": _cost(script, car, false), "high": _cost(script, car, true)}
            var live := await _playback(script, car)
            report.live[key] = live
            ok = ok and live.get("skipped_mixes", -1) == 0 and live.get("consumed_frames", 0) > BASE.SAMPLE_RATE * 4.0 and live.get("positive_control_skipped_mixes", 0) > 0
            print(key, " ", JSON.stringify(live))
    var file := FileAccess.open(args[0], FileAccess.WRITE)
    if file == null:
        printerr("Failed to open output ", args[0], ": ", FileAccess.get_open_error())
        quit(1)
        return
    file.store_line(JSON.stringify(report, "  "))
    file.close()
    print("PASS: desktop generator playback consumed frames, zero skips in the trace, positive starvation controls" if ok else "FAIL: see driver counters in the report")
    quit(0 if ok else 1)
