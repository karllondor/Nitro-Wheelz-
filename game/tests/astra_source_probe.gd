extends SceneTree
## Run from the repo root with OUT_JSON=/absolute/path.json godot --headless
## --path game --script res://tests/astra_source_probe.gd.
const Base := preload("res://scripts/audio/engine_synth.gd")
const Astra := preload("res://scripts/audio/astra_engine_synth.gd")
const RATE := 22050
const BLOCK := 368
const SEEDS := [2106, 4107, 8128]

func _initialize() -> void:
    var rows := []
    var timing := []
    for id in ["a86_kitsune", "a86_kaiju"]:
        var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/%s.json" % id)).engine
        var high := int(roundf(0.9*float(profile.limit_rpm)/100.0))*100
        for rpm in [int(profile.idle_rpm), 1200, 1800, 2500, high]:
            var at_load := 0.0 if rpm == int(profile.idle_rpm) else (1.0 if rpm == high else 0.6)
            for seed_value in SEEDS:
                var base := _energy(Base, profile, rpm, at_load, seed_value)
                var candidate := _energy(Astra, profile, rpm, at_load, seed_value)
                rows.append({"profile": id, "rpm": rpm, "load": at_load, "seed": seed_value,
                        "base_rms": base, "candidate_rms": candidate, "delta_db": linear_to_db(candidate/base)})
            timing.append(_timing(id, profile, rpm))
    var result := {"sample_rate": RATE, "godot": Engine.get_version_info().string,
            "source": "Pre-header RMS sqrt(mean(a0^2+a1^2)), includes overlapping firings per bank. Normal 368-frame blocks, pinned RPM/load, including wander and roughness. 1 s warm-up, then 2 s measured. Only header reflection zeroed for both diagnostic taps. Divide each forward header sample by its known per-sample rasp factor; the RNG and all layer gains remain identical.",
            "timing": "Constant-RPM 0.6 s isolated fixture with crank speed modulation zero. Preserve real cylinder timing/jitter. Compare (write position + 1 - sub-sample age) to engine-cycle opening angle converted independently to exact frames. Integer quantization is the delay if interpolation were omitted.",
            "source_rms": rows, "timing_samples": timing}
    var out := FileAccess.open(OS.get_environment("OUT_JSON"), FileAccess.WRITE)
    if out == null:
        printerr("Set OUT_JSON to a writable absolute path.")
        quit(1)
        return
    out.store_string(JSON.stringify(result, "  ", true, true)+"\n")
    quit()

func _energy(script: GDScript, profile: Dictionary, rpm: int, at_load: float, seed_value: int) -> float:
    var synth: NitroEngineSynth = script.new()
    synth.apply_profile(profile)
    synth.reset_state()
    synth.rpm = rpm
    synth.load = at_load
    synth.header_reflect = 0.0
    synth._rng.seed = seed_value
    synth._rng_lv.seed = seed_value-200
    synth._seed = seed_value
    synth._seed2 = seed_value+3906
    var energy := 0.0
    var n := 0
    var elapsed := 0
    while elapsed < RATE*3:
        var count := mini(BLOCK, RATE*3-elapsed)
        var w := synth._w
        var noise_a := synth._seed
        var noise_b := synth._seed2
        synth.render(count)
        var rasp := lerpf(0.12, 0.55, at_load)*lerpf(1.0, synth.low_rasp, synth._lw)
        for i in count:
            noise_a = (noise_a*1103515245+12345) & 0x7fffffff
            noise_b = (noise_b*1664525+1013904223) & 0x7fffffff
            if elapsed+i < RATE:
                continue
            var pos := (w+i) & 511
            var a := synth._hb0[pos]/(1.0+(float(noise_a)/1073741823.5-1.0)*rasp)
            var b := synth._hb1[pos]/(1.0+(float(noise_b)/1073741823.5-1.0)*rasp)
            energy += a*a+b*b
            n += 1
        elapsed += count
    return sqrt(energy/n)

func _timing(id: String, profile: Dictionary, rpm: int) -> Dictionary:
    var synth := Astra.new()
    synth.apply_profile(profile)
    synth.rpm = rpm
    synth.wander = 0.0
    synth.lv_rough = 0.0
    synth.lv_wander = 0.0
    var last := 0
    var max_residual := 0.0
    var max_integer_delay := 0.0
    var sum_integer_delay := 0.0
    var source := synth._blowdown
    for step in range(0, roundi(0.6*RATE), 20):
        synth.render(20)  # Shorter than a firing interval at either profile's redline.
        if source.openings == last:
            continue
        last = source.openings
        var exact := source.last_open_cycle*120.0*RATE/rpm
        var integer_delay := absf(float(source.last_open_write_pos+1)-exact)
        max_integer_delay = maxf(max_integer_delay, integer_delay)
        sum_integer_delay += integer_delay
        var residual := absf(float(source.last_open_write_pos+1)-source.last_open_lateness_samples-exact)
        max_residual = maxf(max_residual, residual)
    return {"profile": id, "rpm": rpm, "openings": last,
            "integer_max": max_integer_delay, "integer_mean": sum_integer_delay/maxi(last,1),
            "fractional_max_error": max_residual}
