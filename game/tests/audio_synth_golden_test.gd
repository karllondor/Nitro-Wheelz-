extends SceneTree
## v0.1.63 (Task 04): locks the DSP of the approved engine sound. The synth is
## rendered through a scripted drive (idle, pull, shifts, limiter, lift-off,
## drift squeal, wall scrape, impact, turbo) and each result is reduced to a
## digest of the samples quantised to 1e-6. The expected digests were recorded
## from the v0.1.62 synth BEFORE the v0.1.63 optimisation, so a pass proves
## the faster synth renders the same samples (same sound character). Inline
## engine profiles are used on purpose: tuning a car's JSON must not trip this
## test, only a change of the synthesis code can.
## An intentional change to the sound must update the digests below in the same
## commit, with owner approval of the new sound (docs/ART_LOCK.md).
##   godot --headless --path game --script res://tests/audio_synth_golden_test.gd -- print
const SYNTH_PATH: String = "res://scripts/audio/engine_synth.gd"

## name, profile, rpm, load, squeal, scrape -> expected digest
const V8: Dictionary = {"layout":"V8 cross-plane","cylinders":8,"idle_rpm":820.0,"limit_rpm":7200.0,
    "bank":[0,1,1,0,1,0,0,1],"header_m":[0.9,1.1],"bank_lag_m":0.3,"tail_m":2.6,"loudness":1.1,"jet":1.2}
const TURBO: Dictionary = {"turbo":{"level":1.0,"whistle_hz":[2600.0,7200.0],"spool_seconds":0.45,"flutter":1.0}}
const CASES: Array = [
    ["i4 idle", {}, 950.0, 0.0, 0.0, 0.0, 0],
    ["i4 cruise", {}, 3500.0, 0.5, 0.0, 0.0, 0],
    ["i4 full + squeal", {}, 4500.0, 1.0, 0.5, 0.0, 0],
    ["i4 full + squeal + scrape", {}, 4500.0, 1.0, 0.8, 1.0, 0],
    ["v8 full", V8, 4500.0, 1.0, 0.0, 0.0, 0],
    ["v8 idle", V8, 900.0, 0.0, 0.0, 0.0, 0],
    ["i4 turbo full", TURBO, 4500.0, 1.0, 0.0, 0.0, 0],
]

func _initialize() -> void:
    call_deferred("_run")

func _fail(msg: String) -> void:
    printerr("FAIL: "+msg)
    quit(1)

func _digest(buf: PackedVector2Array) -> int:
    var h: int = 1469598103
    for v in buf:
        h = (h*31+int(round(v.x*1000000.0))) & 0x7fffffff
        h = (h*31+int(round(v.y*1000000.0))) & 0x7fffffff
    return h

func _run() -> void:
    var script: GDScript = load(OS.get_environment("NW_SYNTH_PATH") if OS.get_environment("NW_SYNTH_PATH") != "" else SYNTH_PATH)
    var print_only: bool = OS.get_cmdline_user_args().has("print")
    var expected: Dictionary = _expected()
    var bad: PackedStringArray = []
    for c in CASES:
        var s = script.new()
        s.apply_profile(c[1])
        s.rpm = c[2]
        s.target_rpm = c[2]
        s.load = c[3]
        s.squeal = c[4]
        s.scrape = c[5]
        s.scrape_target = c[5]
        if s.turbo_level > 0.0:
            s.boost = 0.8
        var h: int = 0
        for b in range(120):
            s.set_state(20.0+float(b)*1.4,1.0 if b < 90 else 0.0,0.6 if (b%40) > 20 else 0.0,1.0/60.0)
            if b == 50:
                s.impact(0.8)
            h = (h*131+_digest(s.render(368))) & 0x7fffffff
        if print_only:
            print("\"%s\": %d," % [c[0],h])
        elif int(expected.get(c[0],-1)) != h:
            bad.append("%s digest %d != approved %d" % [c[0],h,int(expected.get(c[0],-1))])
    if print_only:
        quit(0)
        return
    if not bad.is_empty():
        _fail("The synth no longer renders the approved sound: "+"; ".join(bad))
        return
    print("PASS: engine synth renders the approved v0.1.62 samples (I4 idle/cruise/squeal/scrape, V8, turbo) - DSP unchanged")
    print("NOT RUN: listening test (identical samples do not replace an owner listening approval)")
    quit(0)

func _expected() -> Dictionary:
    return {
        "i4 idle": 82074938,
        "i4 cruise": 716808750,
        "i4 full + squeal": 1951997213,
        "i4 full + squeal + scrape": 378491507,
        "v8 full": 1456579553,
        "v8 idle": 1781152754,
        "i4 turbo full": 255636126,
    }
