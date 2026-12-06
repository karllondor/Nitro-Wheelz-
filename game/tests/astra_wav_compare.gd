extends SceneTree
## Offline A/B renderer. Run from the repository root (use a fresh OUT_DIR).
## OUT_DIR=/tmp/raw VARIANT=baseline godot --headless --audio-driver Dummy \
##   --path game --script res://tests/astra_wav_compare.gd
## VARIANT: baseline, source (Astra pulses, original starter), candidate.
## Optional: SEEDS=2106,4107,8128 CARS=a86_kitsune,a86_kaiju TRACES=idle,rpm1200,...
## Each case starts with a fresh synth, with no normalization, fades or trimming.
const START = preload("res://scripts/driving/engine_start.gd")
const BASELINE = "res://scripts/audio/engine_synth.gd"
const CANDIDATE = "res://scripts/audio/astra_engine_synth.gd"
const BASE_SHA = "f6e2c46458d776f8ccf4948e7adb5857ec16a31c"
const BASE_DIGEST = "ad7d4c2d2154c4503bd1067c3c713a1ac71fe444c21224b63ec118235491d27a"
const BLOCK = 368 # drive_audio.gd's normal render size
const RATE = 22050
const DT = 1.0 / 120.0 # race physics tick
const SCENARIOS = ["idle", "rpm1200", "rpm1800", "rpm2500", "sweep_high", "lift_shift", "start_tap", "start_held"]
const PROFILES = ["a86_kitsune", "a86_kaiju"]
const RENDERER = "astra-wav-2"
var error := ""

func _initialize() -> void:
    call_deferred("_run")

func _env(key: String, fallback: String) -> String:
    return OS.get_environment(key) if OS.has_environment(key) else fallback

# Each segment ends at 'end_s'. Gas and speed/RPM interpolate linearly from the
# start to the end of that segment. -1 RPM uses the live gearbox and flywheel.
func _segment(end_s: float, gas: Vector2, speed: Vector2, rpm: Vector2) -> Dictionary:
    return {"end_s": end_s, "gas": [gas.x, gas.y], "speed_kmh": [speed.x, speed.y], "rpm": [rpm.x, rpm.y]}

func _trace(name_: String, synth) -> Array:
    var idle: float = synth.idle_rpm
    var high := roundf(0.90 * synth.limit_rpm / 100.0) * 100.0
    var v: float = synth.gear_top[0] * 1.42
    if name_.begins_with("start_"):
        return [_segment(0.5, Vector2.ZERO, Vector2.ZERO, -Vector2.ONE),
            _segment(0.65, Vector2.ONE, Vector2.ZERO, -Vector2.ONE),
            _segment(2.65, Vector2.ONE if name_ == "start_held" else Vector2.ZERO, Vector2.ZERO, -Vector2.ONE)]
    if name_ == "lift_shift":
        return [_segment(0.4, Vector2.ZERO, Vector2.ZERO, -Vector2.ONE),
            _segment(2.8, Vector2.ONE, Vector2(0, v), -Vector2.ONE),
            _segment(3.2, Vector2.ONE, Vector2(v, v), -Vector2.ONE),
            _segment(4.5, Vector2.ZERO, Vector2(v, v * 0.55), -Vector2.ONE)]
    if name_ == "sweep_high":
        return [_segment(0.5, Vector2(0.0, 1.0), Vector2.ZERO, Vector2(idle, idle)),
            _segment(3.5, Vector2.ONE, Vector2.ZERO, Vector2(idle, high)),
            _segment(5.5, Vector2.ONE, Vector2.ZERO, Vector2(high, high))]
    if name_ == "idle":
        return [_segment(6.0, Vector2.ZERO, Vector2.ZERO, Vector2(idle, idle))]
    var rpm_target := float(name_.trim_prefix("rpm"))
    return [_segment(3.0, Vector2(0.6, 0.6), Vector2.ZERO, Vector2(rpm_target, rpm_target))]

func _manifest(variant: String, script: GDScript, seed_value: int) -> Dictionary:
    var output: Array = []
    var project := ProjectSettings.globalize_path("res://")
    var sha := ""
    if OS.execute("git", ["-C", project, "rev-parse", "HEAD"], output) == 0:
        sha = str(output[0]).strip_edges()
    var sources := [BASELINE, "res://scripts/driving/engine_start.gd"]
    var switches := {}
    if variant != "baseline":
        sources.append_array([CANDIDATE, "res://scripts/audio/astra_blowdown.gd", "res://scripts/audio/astra_starter.gd"])
        switches = {"mechanical_start": variant == "candidate", "bandlimit_turbo": variant == "candidate"}
    var source_digests := {}
    for source in sources:
        source_digests[source] = FileAccess.get_sha256(source)
    return {
        "sources_sha256": source_digests, "switches": switches,
        "renderer": RENDERER, "renderer_sha256": FileAccess.get_sha256(get_script().resource_path),
        "godot": Engine.get_version_info().string, "baseline_commit": BASE_SHA,
        "checkout_commit": sha, "variant": variant, "seed": seed_value,
        "synth_script": script.resource_path, "synth_sha256": FileAccess.get_sha256(script.resource_path),
        "block_frames": BLOCK, "sample_rate": RATE, "channels": 2, "encoding": "signed little-endian PCM16",
        "physics_hz": 120, "slip": 0.0, "gain_db": 0.0, "initial_state": "fresh instance per WAV",
        "rng_seeds": {"_rng": seed_value, "_rng_lv": seed_value - 200, "_seed": seed_value,
            "_seed2": seed_value + 3906},
        "profiles": {}, "records": [],
    }

func _render(synth, name_: String, trace: Array, record: Dictionary) -> PackedVector2Array:
    var pcm := PackedVector2Array()
    var final_frame := roundi(float(trace[-1].end_s) * RATE)
    var segment := 0
    var tick := 0
    var seen_phase := -1
    var start_path := name_.begins_with("start_")
    var engine_start := START.new()
    var next_block := 0
    while next_block < final_frame:
        # Sample the game controls at 120 Hz. The mixer observes the most
        # recent state at the start of each normal-sized audio block.
        while tick * RATE <= next_block * 120:
            var t := tick * DT
            while segment + 1 < trace.size() and t >= float(trace[segment].end_s):
                segment += 1
            var seg: Dictionary = trace[segment]
            var begin := 0.0 if segment == 0 else float(trace[segment - 1].end_s)
            var a := clampf((t - begin) / (float(seg.end_s) - begin), 0.0, 1.0)
            var gas := lerpf(seg.gas[0], seg.gas[1], a)
            var speed := lerpf(seg.speed_kmh[0], seg.speed_kmh[1], a)
            if start_path:
                engine_start.tick(gas, true, DT)
                synth.set_engine_phase(engine_start.phase, engine_start.progress())
                gas *= engine_start.torque_gate() # race.gd gates gas before drive_tick
            synth.set_state(speed, gas, 0.0, DT)
            if float(seg.rpm[0]) >= 0.0:
                synth.rpm = lerpf(seg.rpm[0], seg.rpm[1], a)
                synth.target_rpm = synth.rpm
            tick += 1
        if start_path and seen_phase != engine_start.phase:
            seen_phase = engine_start.phase
            record.phase_frames[START.phase_name(seen_phase)] = next_block
        var count := mini(BLOCK, final_frame - next_block)
        var block: PackedVector2Array = synth.render(count)
        if block.size() != count:
            error = "Short render on %s at frame %d" % [name_, next_block]
            return pcm
        pcm.append_array(block)
        next_block += count
    record.frames = pcm.size()
    record.seconds = float(pcm.size()) / RATE
    record.shifts = synth.shifts
    record.limiter_hits = synth.limiter_hits
    record.misfires = synth.misfires
    if name_ == "lift_shift" and synth.shifts < 1:
        error = "Lift/shift control trace did not shift"
    return pcm

func _save_wav(path: String, pcm: PackedVector2Array, record: Dictionary) -> void:
    var bytes := PackedByteArray()
    bytes.resize(pcm.size() * 4)
    var peak := 0.0
    var sum_sq := 0.0
    var max_step := 0.0
    var prev := Vector2.ZERO
    for i in pcm.size():
        var v := pcm[i]
        if not v.is_finite():
            error = "%s: non-finite frame %d" % [path, i]
            return
        var mag := v.abs()
        peak = maxf(peak, maxf(mag.x, mag.y))
        sum_sq += v.length_squared()
        var step := (v - prev).abs()
        max_step = maxf(max_step, maxf(step.x, step.y))
        prev = v
        if peak >= 1.0:
            error = "%s: full scale at frame %d" % [path, i]
            return
        bytes.encode_s16(i * 4, roundi(v.x * 32767.0))
        bytes.encode_s16(i * 4 + 2, roundi(v.y * 32767.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.stereo = true
    wav.mix_rate = RATE
    wav.data = bytes
    if wav.save_to_wav(path) != OK:
        error = "Cannot write " + path
        return
    record.sha256 = FileAccess.get_sha256(path)
    record.peak = peak
    record.rms = sqrt(sum_sq / (2.0 * pcm.size()))
    record.max_adjacent_step = max_step

func _batch(root_dir: String, variant: String, seed_value: int, ids: PackedStringArray,
        traces: PackedStringArray, script: GDScript) -> void:
    var manifest := _manifest(variant, script, seed_value)
    var manifest_path := root_dir.path_join("%s/manifest_%d.json" % [variant, seed_value])
    if FileAccess.file_exists(manifest_path):
        error = "Output run already exists: " + manifest_path
        return
    for id in ids:
        var path := "res://cars/%s.json" % id
        var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
        var engine: Dictionary = profile.engine
        manifest.profiles[id] = {"path": path, "sha256": FileAccess.get_sha256(path), "engine": engine,
            "idle_rpm": engine.idle_rpm, "limit_rpm": engine.limit_rpm, "cylinders": engine.cylinders}
        var relative_dir := "%s/%s/%d" % [variant, id, seed_value]
        if DirAccess.make_dir_recursive_absolute(root_dir.path_join(relative_dir)) != OK:
            error = "Cannot create " + relative_dir
            return
        for name_ in traces:
            var relative := relative_dir.path_join(name_ + ".wav")
            if FileAccess.file_exists(root_dir.path_join(relative)):
                error = "Existing WAV from a prior or incomplete run: " + relative
                return
            var synth = script.new()
            if variant == "source":
                synth.mechanical_start = false
                synth.bandlimit_turbo = false
            synth.apply_profile(engine)
            synth.reset_state()
            synth._rng.seed = seed_value
            synth._rng_lv.seed = seed_value - 200
            synth._seed = seed_value
            synth._seed2 = seed_value + 3906
            var trace := _trace(name_, synth)
            var record := {"path": relative, "profile_id": id, "seed": seed_value, "scenario": name_,
                "control": "drive" if trace[0].rpm[0] < 0.0 else "pinned_rpm", "segments": trace, "phase_frames": {}}
            var pcm := _render(synth, name_, trace, record)
            if error != "":
                return
            _save_wav(root_dir.path_join(relative), pcm, record)
            if error != "":
                return
            manifest.records.append(record)
        print("Rendered ", relative_dir)
    var file := FileAccess.open(manifest_path, FileAccess.WRITE)
    if file == null:
        error = "Cannot create " + manifest_path
        return
    file.store_string(JSON.stringify(manifest, "  ", true, true) + "\n")

# Dir creation is exclusive, unlike opening a file for WRITE. Two processes
# selecting a seed cannot race each other's manifest check or truncate a WAV.
func _locked_batch(root_dir: String, variant: String, seed_value: int, ids: PackedStringArray,
        traces: PackedStringArray, script: GDScript) -> void:
    var variant_dir := root_dir.path_join(variant)
    if DirAccess.make_dir_recursive_absolute(variant_dir) != OK:
        error = "Cannot create " + variant_dir
        return
    var lock := variant_dir.path_join(".rendering_%d" % seed_value)
    if DirAccess.make_dir_absolute(lock) != OK:
        error = "Output run is active or interrupted: " + lock
        return
    _batch(root_dir, variant, seed_value, ids, traces, script)
    var manifest_path := variant_dir.path_join("manifest_%d.json" % seed_value)
    if error == "" and not FileAccess.file_exists(manifest_path):
        error = "Incomplete run: " + manifest_path
    DirAccess.remove_absolute(lock)

func _run() -> void:
    var variant := _env("VARIANT", "candidate")
    var root_dir := _env("OUT_DIR", ProjectSettings.globalize_path("user://astra-comparison/raw"))
    var ids := _env("CARS", ",".join(PROFILES)).split(",")
    var traces := _env("TRACES", ",".join(SCENARIOS)).split(",")
    if variant not in ["baseline", "source", "candidate"] or not root_dir.is_absolute_path():
        error = "Use VARIANT=baseline|source|candidate and an absolute OUT_DIR."
    if FileAccess.get_sha256(BASELINE) != BASE_DIGEST:
        error = "Frozen baseline differs from " + BASE_SHA
    for id in ids:
        if id not in PROFILES:
            error = "Unknown profile: " + id
    for name_ in traces:
        if name_ not in SCENARIOS:
            error = "Unknown trace: " + name_
    if error == "":
        var script: GDScript = load(BASELINE if variant == "baseline" else CANDIDATE)
        if script == null or not script.can_instantiate():
            error = "Cannot load synth for " + variant
        for seed_text in _env("SEEDS", "2106,4107,8128").split(","):
            if not seed_text.is_valid_int() or seed_text.to_int() <= 200 or seed_text.to_int() > 0x7fffffff - 3906:
                error = "Invalid seed: " + seed_text
            if error != "":
                break
            _locked_batch(root_dir, variant, seed_text.to_int(), ids, traces, script)
    if error != "":
        printerr("FAIL: ", error)
        quit(1)
        return
    print("PASS: rendered ", variant, " to ", root_dir)
    quit()
