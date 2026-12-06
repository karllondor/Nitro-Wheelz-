extends SceneTree
## Issue #109 Synth 2.0: installed parts change the engine sound the way real ones do (engine "build" in the car
## profile, NitroEngineSynth.BUILD_PARTS). For KITSUNE (I4 turbo), the RYU-32 V8 and the E30 I6:
## 1. no build and an all-stock build render the identical samples (the approved car sound is untouched);
##    applying a profile again never compounds a build or keeps it on a profile without one;
## 2. exhaust: stock < sport < straight pipe in loudness at idle and at 2500 rpm under load, and less muffled
##    (more of the 1-4 kHz band); the straight pipe crackles more on a lift-off;
## 3. cams: fast / race cams idle higher and lumpier (per-firing energy scatter up);
## 4. intake: a pod filter / individual throttle bodies make the induction band (around the intake resonance)
##    louder under load;
## 5. no NaN, no sample at or over full scale.
## Headless: proves the direction and size of each change, not the feel (owner listening: build demo WAVs).
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const SYNTH = preload("res://scripts/audio/engine_synth.gd")
var failures: Array[String] = []

## Counts the overrun pops (afterfire / misfire bangs) the synth decides on.
class PopCounter extends "res://scripts/audio/engine_synth.gd":
    var pops: int = 0
    func _fire() -> float:
        var before: float = _pop
        var st: float = super._fire()
        if _pop > before + 0.05:
            pops += 1
        return st

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, msg: String) -> void:
    if not ok:
        failures.append(msg)
        printerr("  FAIL ", msg)

func _synth(id: String, build: Dictionary, counter: bool = false) -> NitroEngineSynth:
    var e: Dictionary = CARS.engine(id).duplicate(true)
    if not build.is_empty():
        e["build"] = build
    var s: NitroEngineSynth = PopCounter.new() if counter else SYNTH.new()
    s.apply_profile(e)
    s.reset_state()
    return s

## Steady state: rpm / load held, render `frames` after a settle. Returns the left channel.
func _steady(s: NitroEngineSynth, rpm: float, load: float, frames: int) -> PackedFloat32Array:
    s.rpm = rpm
    s.target_rpm = rpm
    s.load = load
    s.render(8192)
    var buf: PackedVector2Array = s.render(frames)
    var out := PackedFloat32Array()
    out.resize(buf.size())
    for i in range(buf.size()):
        out[i] = buf[i].x
    return out

func _rms(x: PackedFloat32Array) -> float:
    var a := 0.0
    for v in x:
        a += v * v
    return sqrt(a / float(maxi(x.size(), 1)))

func _peak_ok(x: PackedFloat32Array) -> bool:
    for v in x:
        if is_nan(v) or absf(v) >= 1.0:
            return false
    return true

## One-pole band (lo..hi) of x.
func _band(x: PackedFloat32Array, lo: float, hi: float) -> PackedFloat32Array:
    var kh: float = 1.0 - exp(-TAU * lo / SYNTH.SAMPLE_RATE)
    var kl: float = 1.0 - exp(-TAU * hi / SYNTH.SAMPLE_RATE)
    var y := PackedFloat32Array()
    y.resize(x.size())
    var l1 := 0.0
    var l2 := 0.0
    var h1 := 0.0
    var h2 := 0.0
    for i in range(x.size()):
        l1 += (x[i] - l1) * kl
        l2 += (l1 - l2) * kl
        h1 += (l2 - h1) * kh
        h2 += (l2 - h1 - h2) * kh
        y[i] = l2 - h1 - h2
    return y

## Per-firing energy scatter at idle (coefficient of variation of the RMS of each firing interval).
func _fire_cv(x: PackedFloat32Array, firing_hz: float) -> float:
    var y: PackedFloat32Array = _band(x, 60.0, 3000.0)
    var per: float = SYNTH.SAMPLE_RATE / firing_hz
    var e: Array[float] = []
    var t := 0.0
    while t + per < float(y.size()):
        var acc := 0.0
        for i in range(int(t), int(t + per)):
            acc += y[i] * y[i]
        e.append(sqrt(acc / per))
        t += per
    var mean := 0.0
    for v in e:
        mean += v
    mean /= float(maxi(e.size(), 1))
    var vr := 0.0
    for v in e:
        vr += (v - mean) * (v - mean)
    return sqrt(vr / float(maxi(e.size(), 1))) / maxf(mean, 1e-12)

func _db(a: float, b: float) -> float:
    return 20.0 * log(maxf(a, 1e-12) / maxf(b, 1e-12)) / log(10.0)

func _run() -> void:
    for id in ["a86_kitsune", "blue", "e30"]:
        # 1) stock == no build, sample for sample
        var plain: NitroEngineSynth = _synth(id, {})
        var stock: NitroEngineSynth = _synth(id, {"exhaust": "stock", "cam": "stock", "intake": "airbox"})
        var same := true
        for b in range(30):
            plain.set_state(20.0 + float(b) * 3.0, 1.0 if b < 22 else 0.0, 0.0, 1.0 / 60.0)
            stock.set_state(20.0 + float(b) * 3.0, 1.0 if b < 22 else 0.0, 0.0, 1.0 / 60.0)
            if plain.render(368) != stock.render(368):
                same = false
                break
        check(same, id + ": an all-stock build must render the car's own sound sample for sample")
        # 1b) applying a profile again (a garage re-using the synth) never compounds a build, and a later profile
        #     without a build does not keep the parts
        var full: Dictionary = CARS.engine(id).duplicate(true)
        full["build"] = {"exhaust": "straight", "cam": "race", "intake": "itb"}
        var once: NitroEngineSynth = SYNTH.new()
        once.apply_profile(full)
        once.reset_state()
        var twice: NitroEngineSynth = SYNTH.new()
        twice.apply_profile(full)
        twice.apply_profile(full)
        twice.reset_state()
        var back: NitroEngineSynth = SYNTH.new()
        back.apply_profile(full)
        back.apply_profile(CARS.engine(id))
        back.reset_state()
        var fresh: NitroEngineSynth = SYNTH.new()
        fresh.apply_profile(CARS.engine(id))
        fresh.reset_state()
        var no_compound := true
        var no_carry := true
        for b in range(30):
            for s in [once, twice, back, fresh]:
                s.set_state(20.0 + float(b) * 3.0, 1.0 if b < 22 else 0.0, 0.0, 1.0 / 60.0)
            if once.render(368) != twice.render(368):
                no_compound = false
            if back.render(368) != fresh.render(368):
                no_carry = false
        check(no_compound, id + ": applying a profile with a build twice compounds the parts")
        check(no_carry, id + ": a profile without a build keeps the parts of the previous one")
        # 2) exhaust
        var lvl_idle: Array[float] = []
        var lvl_load: Array[float] = []
        var hf_share: Array[float] = []
        for ex in ["stock", "sport", "straight"]:
            var s: NitroEngineSynth = _synth(id, {"exhaust": ex})
            var idle: PackedFloat32Array = _steady(s, s.idle_rpm, 0.0, 22050)
            var pull: PackedFloat32Array = _steady(s, 2500.0, 0.8, 22050)
            check(_peak_ok(idle) and _peak_ok(pull), "%s %s exhaust: NaN or full-scale sample" % [id, ex])
            lvl_idle.append(_rms(idle))
            lvl_load.append(_rms(pull))
            hf_share.append(_rms(_band(pull, 1000.0, 4000.0)) / maxf(_rms(pull), 1e-12))
        var d_sport: float = _db(lvl_idle[1], lvl_idle[0])
        var d_straight: float = _db(lvl_idle[2], lvl_idle[0])
        check(d_sport > 1.0 and d_straight > d_sport + 1.0 and d_straight < 12.0,
            "%s: idle level stock / sport / straight %+.1f / %+.1f dB (expected rising, under +12 dB)" % [id, d_sport, d_straight])
        var l_sport: float = _db(lvl_load[1], lvl_load[0])
        var l_straight: float = _db(lvl_load[2], lvl_load[0])
        check(l_sport > 0.5 and l_straight > l_sport + 0.5,
            "%s: 2500 rpm level stock / sport / straight %+.1f / %+.1f dB (expected rising)" % [id, l_sport, l_straight])
        check(hf_share[2] > hf_share[0] * 1.15,
            "%s: the straight pipe is not less muffled (1-4 kHz share %.3f vs stock %.3f)" % [id, hf_share[2], hf_share[0]])
        # crackle on a lift-off from high revs; the straight pipe stays under full scale at the limiter
        var pops: Array[int] = []
        for ex in ["stock", "straight"]:
            var s = _synth(id, {"exhaust": ex}, true)
            for rep in range(4):
                for b in range(40):
                    s.set_state(150.0, 1.0, 0.0, 1.0 / 60.0)
                    s.render(368)
                s.pops = 0 if rep == 0 else s.pops
                for b in range(40):
                    s.set_state(150.0, 0.0, 0.0, 1.0 / 60.0)
                    s.render(368)
            pops.append(s.pops)
            var loud: PackedFloat32Array = _steady(s, s.limit_rpm - 300.0, 1.0, 22050)
            check(_peak_ok(loud), "%s %s exhaust: NaN or full-scale sample near the limiter" % [id, ex])
        check(pops[1] > pops[0], "%s: the straight pipe does not crackle more on a lift-off (%d vs stock %d)" % [id, pops[1], pops[0]])
        # 3) cams
        var cvs: Array[float] = []
        var idles: Array[float] = []
        for cam in ["stock", "race"]:
            var s: NitroEngineSynth = _synth(id, {"cam": cam})
            idles.append(s.idle_rpm)
            cvs.append(_fire_cv(_steady(s, s.idle_rpm, 0.0, 44100), s.firing_hz()))
        check(idles[1] >= idles[0] + 200.0, "%s: race cams do not raise the idle (%.0f vs %.0f rpm)" % [id, idles[1], idles[0]])
        check(cvs[1] > cvs[0] * 1.3, "%s: race cams do not idle lumpier (per-firing CV %.3f vs %.3f)" % [id, cvs[1], cvs[0]])
        # 4) intake: the induction share = the same engine with its intake muted, subtracted (same random sequence)
        var ind: Array[float] = []
        for intake in ["airbox", "itb"]:
            var s: NitroEngineSynth = _synth(id, {"intake": intake})
            var mute: NitroEngineSynth = _synth(id, {"intake": intake})
            mute.intake_gain = 0.0
            var x: PackedFloat32Array = _steady(s, 5000.0, 1.0, 22050)
            var y: PackedFloat32Array = _steady(mute, 5000.0, 1.0, 22050)
            for i in range(x.size()):
                x[i] -= y[i]
            ind.append(_rms(x))
        check(ind[1] > ind[0] * 1.1, "%s: ITB do not raise the induction band (%.4f vs %.4f)" % [id, ind[1], ind[0]])
        print("  %s: exhaust idle +%.1f / +%.1f dB, 2500 rpm +%.1f / +%.1f dB, 1-4 kHz share %.3f -> %.3f, lift-off pops %d -> %d; race cam idle %.0f -> %.0f rpm, CV %.3f -> %.3f; ITB induction x%.2f" % [
            id, d_sport, d_straight, l_sport, l_straight, hf_share[0], hf_share[2], pops[0], pops[1], idles[0], idles[1], cvs[0], cvs[1], ind[1] / maxf(ind[0], 1e-12)])
    if failures.is_empty():
        print("PASS: engine builds (KITSUNE, RYU-32 V8, E30): all-stock = the approved sound sample for sample, re-applied profiles never compound or keep parts; sport / straight exhaust louder and less muffled step by step, straight pipe crackles more; race cams idle higher and lumpier; ITB louder induction; no NaN, no clipping")
        print("NOT RUN: owner listening of the build demos; physical phone")
        quit(0)
    else:
        printerr("FAIL: %d engine build check(s)" % failures.size())
        quit(1)
