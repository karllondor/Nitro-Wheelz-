extends SceneTree
## Developer tool (not part of the automated suite): synthesis cost of the
## procedural car audio, per block and per second of audio, plus a golden
## checksum of the rendered samples so an optimisation can be proven not to
## change the approved sound:
##   godot --headless --audio-driver Dummy --path game --script res://tests/audio_perf_profile.gd
##   ... -- golden     only print the checksums (used by audio_perf_test.gd)
## Cost numbers are wall-clock on whatever machine runs it. Native desktop
## GDScript is NOT the Web build: the same script on the Web export is several
## times slower (see docs/dev/handoffs/v0163-task04-audio.md).
const SYNTH = preload("res://scripts/audio/engine_synth.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")

## name, car, rpm, load, squeal, scrape
const SCENARIOS: Array = [
    ["lada idle", "red", 950.0, 0.0, 0.0, 0.0],
    ["lada cruise 3500rpm load .5", "red", 3500.0, 0.5, 0.0, 0.0],
    ["lada full 4500rpm + squeal .5", "red", 4500.0, 1.0, 0.5, 0.0],
    ["lada full + squeal + scrape", "red", 4500.0, 1.0, 0.8, 1.0],
    ["v8 full 4500rpm", "blue", 4500.0, 1.0, 0.0, 0.0],
    ["v8 idle", "blue", 900.0, 0.0, 0.0, 0.0],
    ["white lada turbo full", "white", 4500.0, 1.0, 0.0, 0.0],
]
const BLOCKS: Array[int] = [128, 256, 368, 512, 1024, 2646]

func _make(car: String, rpm: float, load_v: float, squeal: float, scrape: float) -> NitroEngineSynth:
    var s: NitroEngineSynth = SYNTH.new()
    s.apply_profile(CARS.engine(car))
    s.rpm = rpm
    s.target_rpm = rpm
    s.load = load_v
    s.squeal = squeal
    s.scrape = scrape
    s.scrape_target = scrape
    s.boost = clampf((rpm-1800.0)/2600.0,0.0,1.0)*load_v if s.turbo_level > 0.0 else 0.0
    return s

## Checksum of rendered output: rounded sums are stable across platforms
## only to float precision, so the digest quantises every sample to 1e-6.
func _digest(buf: PackedVector2Array) -> int:
    var h: int = 1469598103
    for v in buf:
        h = (h*31+int(round(v.x*1000000.0))) & 0x7fffffff
        h = (h*31+int(round(v.y*1000000.0))) & 0x7fffffff
    return h

func _initialize() -> void:
    var golden_only: bool = OS.get_cmdline_user_args().has("golden")
    if golden_only:
        _golden()
        quit(0)
        return
    print("AUDIO PERF PROFILE  engine %s  %s  cpu %s x%d" % [Engine.get_version_info().string,OS.get_name(),
        OS.get_processor_name(),OS.get_processor_count()])
    print("sample rate %d Hz   60 fps block = %d frames = %.2f ms of audio" % [int(SYNTH.SAMPLE_RATE),368,368.0/SYNTH.SAMPLE_RATE*1000.0])
    print("%-32s %6s | %9s %9s %9s | %10s %9s" % ["scenario","block","avg ms","p95 ms","max ms","ms / audio s","RT x"])
    var per_second: Dictionary = {}
    for sc in SCENARIOS:
        for block in BLOCKS:
            var s: NitroEngineSynth = _make(sc[1],sc[2],sc[3],sc[4],sc[5])
            for w in range(4):                    # warm up (first calls allocate)
                s.render(block)
            var total_frames: int = int(SYNTH.SAMPLE_RATE*3.0)
            var n: int = maxi(8,total_frames/block)
            var times := PackedFloat64Array()
            var t_all: int = Time.get_ticks_usec()
            for b in range(n):
                var t0: int = Time.get_ticks_usec()
                s.render(block)
                times.append(float(Time.get_ticks_usec()-t0)/1000.0)
            var wall_ms: float = float(Time.get_ticks_usec()-t_all)/1000.0
            var audio_s: float = float(n*block)/SYNTH.SAMPLE_RATE
            times.sort()
            var avg: float = wall_ms/float(n)
            var p95: float = times[mini(n-1,int(float(n)*0.95))]
            var ms_per_s: float = wall_ms/audio_s
            per_second[sc[0]+"|"+str(block)] = ms_per_s
            print("%-32s %6d | %9.3f %9.3f %9.3f | %10.1f %8.1f%%" % [sc[0],block,avg,p95,times[n-1],ms_per_s,ms_per_s/10.0])
    print("(RT x = share of one CPU core needed to keep up in real time: ms per audio second / 1000 ms)")
    quit(0)

## One digest per scenario, rendered in the production block size, with a
## fixed gas / slip script so state transitions (shift, limiter, squeal) are
## covered. Same input => same digest; any change to the approved sound moves it.
func _golden() -> void:
    for sc in SCENARIOS:
        var s: NitroEngineSynth = _make(sc[1],sc[2],sc[3],sc[4],sc[5])
        var h: int = 0
        for b in range(120):
            s.set_state(20.0+float(b)*1.4,1.0 if b < 90 else 0.0,0.6 if (b%40) > 20 else 0.0,1.0/60.0)
            if b == 50:
                s.impact(0.8)
            h = (h*131+_digest(s.render(368))) & 0x7fffffff
        print("GOLDEN %s = %d" % [sc[0],h])
