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

## Issue #109 (Synth 2.0): the low-rpm voicing only acts below low_voice_end_rpm (3600 rpm). These cases hold the
## revs at or above it (render only, no set_state). Up to v6 they reproduced the v0.1.66 synth bit for bit (digests
## recorded from it with NW_SYNTH_PATH). Synth 2.0 v7 changes them on purpose: the owner asked (2026-12-06) to apply
## the same principles to the revs. Two changes reach above 3600 rpm and nothing else does:
##   - the speed and the level glide sample by sample instead of stepping once per block (the block steps put
##     zipper sidebands around every harmonic in a rev);
##   - the turbo whistle has flow-driven pitch / level wobble, breath and a whoosh instead of a pure tone.
## Checked: with the glide disabled, the five non-turbo cases give their v0.1.66 digests again, bit for bit.
## name, profile, rpm, load, squeal, boost
const PINNED_HIGH: Array = [
    ["i4 3600 part", {}, 3600.0, 0.5, 0.0, 0.0],
    ["i4 5200 full + squeal", {}, 5200.0, 1.0, 0.5, 0.0],
    ["i4 7000 overrun", {}, 7000.0, 0.0, 0.0, 0.0],
    ["v8 3800 full", V8, 3800.0, 1.0, 0.0, 0.0],
    ["v8 6500 overrun", V8, 6500.0, 0.0, 0.0, 0.0],
    ["i4 turbo 5500 full", TURBO, 5500.0, 1.0, 0.0, 0.8],
]

func _pinned(script: GDScript) -> Dictionary:
    var out: Dictionary = {}
    for c in PINNED_HIGH:
        var s = script.new()
        s.apply_profile(c[1])
        s.rpm = c[2]
        s.target_rpm = c[2]
        s.load = c[3]
        s.squeal = c[4]
        s.boost = c[5]
        var h: int = 0
        for b in range(60):
            h = (h*131+_digest(s.render(368))) & 0x7fffffff
        out[c[0]] = h
    return out

func _expected_pinned() -> Dictionary:
    return {
        # Synth 2.0 v7 (see PINNED_HIGH), v0.1.66 -> v7: i4 3600 part 458451148 -> 926010172, i4 5200 full + squeal
        # 1723910902 -> 819710694, i4 7000 overrun 1646863791 -> 1305751511, v8 3800 full 180458544 -> 708928246,
        # v8 6500 overrun 774761624 -> 21170390, i4 turbo 5500 full 889491 -> 1816447409.
        "i4 3600 part": 926010172,
        "i4 5200 full + squeal": 819710694,
        "i4 7000 overrun": 1305751511,
        "v8 3800 full": 708928246,
        "v8 6500 overrun": 21170390,
        "i4 turbo 5500 full": 1816447409,
    }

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
    var pinned: Dictionary = _pinned(script)
    var exp_pinned: Dictionary = _expected_pinned()
    for k in pinned.keys():
        if print_only:
            print("PINNED \"%s\": %d," % [k,pinned[k]])
        elif int(exp_pinned.get(k,-1)) != int(pinned[k]):
            bad.append("high-rpm %s digest %d != approved %d" % [k,pinned[k],int(exp_pinned.get(k,-1))])
    if print_only:
        quit(0)
        return
    if not bad.is_empty():
        _fail("The synth no longer renders the approved sound: "+"; ".join(bad))
        return
    print("PASS: engine synth renders the approved samples (Synth 2.0 v8; above 3600 rpm: v0.1.66 plus the v7 glide and turbo: I4, V8, turbo)")
    print("NOT RUN: listening test (identical samples do not replace an owner listening approval)")
    quit(0)

func _expected() -> Dictionary:
    return {
        # Issue #109 Synth 2.0 (low-rpm voicing, intentional, owner listening pending): i4 idle 82074938 ->
        # 1797475808, i4 cruise 716808750 -> 322778523, v8 idle 1781152754 -> 1952802737. Every case that stays above
        # 3600 rpm and every PINNED_HIGH case keeps its v0.1.62 / v0.1.66 digest.
        # Synth 2.0 low voice v3 (owner: idle / low revs / start still unnatural; tuned against real idle
        # recordings: muffler chambers, tail-pipe radiation, flow noise, slow-burn cycles): i4 idle 1797475808 ->
        # 960550718, i4 cruise 322778523 -> 156892668, v8 idle 1952802737 -> 96758984. The high-rpm cases and
        # every PINNED_HIGH case are unchanged.
        # Synth 2.0 low voice v4 (owner: the start-up is the most synthetic, idle / low revs lack bass and the
        # mechanics of a real engine; measured against the owner's reference start and the real idle clips): crank
        # speed answering each combustion, muffler boom and pipe body, cam-synchronous valve ticks, a longer
        # blow-down pulse, an output trim for idle headroom: i4 idle 960550718 -> 85551604, i4 cruise 156892668 ->
        # 1422498511, v8 idle 96758984 -> 1682210954. The high-rpm cases and every PINNED_HIGH case are unchanged.
        # Synth 2.0 v6 (owner: the samples are too noisy to judge the engine; the start sounds like an Atari): the
        # tail-pipe flow noise at low revs stops at 650 Hz instead of 1.9 kHz (it was the steady hiss), the valve
        # ticks ring their metallic head mode at half the level, the starter whine rides on a broadband whirr:
        # i4 idle 85551604 -> 1398300583, i4 cruise 1422498511 -> 682036907, v8 idle 1682210954 -> 1213992329.
        # The high-rpm cases and every PINNED_HIGH case are unchanged.
        # Synth 2.0 v7 (owner: still "an 8-bit game engine", the start unacceptable; the same principles for the
        # revs): speed and level glide within each block (no zipper), the turbo whistle breathes, valve ticks land as
        # short clusters, starter v5 (one ring-gear mesh with the measured stroke shape). Every case changes:
        # i4 idle 1398300583 -> 1862874449, i4 cruise 682036907 -> 1331702709, i4 full + squeal 1951997213 ->
        # 1609907287, i4 full + squeal + scrape 378491507 -> 1811856716, v8 full 1456579553 -> 58617687, v8 idle
        # 1213992329 -> 364454837, i4 turbo full 255636126 -> 513810540. With the glide disabled, i4 full + squeal,
        # i4 full + squeal + scrape and v8 full give their v6 digests again.
        # Synth 2.0 v8 (owner, 2026-12-06: idle better but still an artificial tone, the start not acceptable): a
        # shorter, rounder low-voice pulse with more pipe body and tail ring (the v7 pulse put 69-78 % of the idle
        # under 100 Hz, real idles 1-38 %), the muffler and tail-pipe lengths drift with the gas temperature (their
        # narrow modes stood 14-17 dB over the floor, real idles 7-12 dB), starter v6 (cranking breath through the
        # exhaust). Only the low-rpm cases change: i4 idle 1862874449 -> 804899668, i4 cruise 1331702709 ->
        # 862125749, v8 idle 364454837 -> 757078466. The 4500 rpm cases and every PINNED_HIGH case are unchanged.
        "i4 idle": 804899668,
        "i4 cruise": 862125749,
        "i4 full + squeal": 1609907287,
        "i4 full + squeal + scrape": 1811856716,
        "v8 full": 58617687,
        "v8 idle": 757078466,
        "i4 turbo full": 513810540,
    }
