extends SceneTree
## OPUS Engine System 2.1 research probe: the 2.0 limiter, measured rather than assumed.
## The QA synth (engine_synth.gd, the revs every 2.0 voice hears in ACOUSTIC mode) and OPUS 2.0's own set_state()
## are driven at full throttle with full wheelspin near the end of 2nd gear, where their speed map reaches
## limit_rpm. Prints one LIMITER20 line per car and voice: cycle rate, the band, and the cut / recovery split.
## Read-only research: nothing in the game changes. Run with a fresh XDG_DATA_HOME:
##   godot --headless --audio-driver Dummy --path game --script res://tests/opus21_limiter20_probe.gd
const Lab = preload("res://tests/opus21_lab.gd")
const SC = preload("res://tests/opus21_scenarios.gd")
const DT: float = 1.0 / 120.0

func _initialize() -> void:
    for car in SC.VARIANT_OF.keys():
        var rig: Dictionary = Lab.make("A", car, 1)
        for who in ["QA synth", "OPUS 2.0 own"]:
            var s = rig.stock if who == "QA synth" else rig.voice
            var kmh: float = float(s.gear_top[1]) * 0.98 if "gear_top" in s else 90.0
            var rpm := PackedFloat32Array()
            var hits0: int = 0
            for i in int(6.0 / DT):
                s.set_state(kmh, 1.0, 1.0, DT)
                if i == int(2.0 / DT):
                    hits0 = s.limiter_hits
                if i >= int(2.0 / DT):
                    rpm.append(s.rpm)
            var hits: int = s.limiter_hits - hits0
            var lo: float = rpm[0]
            var hi: float = rpm[0]
            for r in rpm:
                lo = minf(lo, r)
                hi = maxf(hi, r)
            print("LIMITER20 %s | %s | limit %.0f rpm | %.2f Hz (%d cuts in 4 s) | band %.0f..%.0f rpm | target %.0f" % [
                car, who, s.limit_rpm, float(hits) / 4.0, hits, lo, hi, s.target_rpm])
    quit()
