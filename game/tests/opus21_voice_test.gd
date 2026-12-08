extends SceneTree
## OPUS Engine System 2.1 - voice checks (headless).
## godot --headless --audio-driver Dummy --path game --script res://tests/opus21_voice_test.gd
const LAB = preload("res://tests/opus21_lab.gd")
const SC = preload("res://tests/opus21_scenarios.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const Stock = preload("res://scripts/audio/engine_synth.gd")
const Opus20 = preload("res://scripts/audio/variants/opus/engine_synth.gd")
const Opus20Profiles = preload("res://scripts/audio/variants/opus/profiles.gd")
const Opus21 = preload("res://scripts/audio/variants/opus21/opus21_engine_synth.gd")
const Opus21Profiles = preload("res://scripts/audio/variants/opus21/profiles.gd")
const Tel = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")
const PT = preload("res://scripts/audio/variants/opus21/nitro_powertrain.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", message)

func finite_peak(pcm: PackedVector2Array) -> float:
    var pk := 0.0
    for v in pcm:
        if not (is_finite(v.x) and is_finite(v.y)):
            return INF
        pk = maxf(pk,maxf(absf(v.x),absf(v.y)))
    return pk

func _initialize() -> void:
    _b0_equals_opus20()
    _dynamics_independent_of_acoustics()
    _all_cars()
    _switching_and_reset()
    _cost()
    if failures == 0:
        print("PASS: opus21 voice")
    quit(1 if failures > 0 else 0)

## The 2.1 voice with dynamics and 2.1 acoustics off is OPUS 2.0, sample for sample, on the panel's ACOUSTIC path.
func _b0_equals_opus20() -> void:
    for car in ["a86_kaiju","a86_kitsune","lada_13b"]:
        for sc in ["pull","blips","drift"]:
            var a: Dictionary = LAB.drive(LAB.make("A",car,1),sc,car)
            var rig: Dictionary = LAB.make("B0",car,1)
            # the 2.1 voice on the same ACOUSTIC path as A: the QA synth's drive state copied every tick
            var engine: Dictionary = CARS.engine(str(SC.VARIANT_OF[car]))
            var st := Stock.new()
            st.apply_profile(engine)
            rig["stock"] = st
            rig.voice.acoustic21 = false
            rig.voice.dynamics = false
            var b: Dictionary = LAB.drive(rig,sc,car)
            var pa: PackedVector2Array = a.pcm
            var pb: PackedVector2Array = b.pcm
            check(pa.size() == pb.size() and pa == pb,"%s %s: B0 (2.1 voice, dynamics + 2.1 acoustics off) is OPUS 2.0 bit for bit" % [car,sc])

## B and C run the same mechanics: the acoustic changes do not move a single powertrain state.
func _dynamics_independent_of_acoustics() -> void:
    for car in ["a86_kaiju","a86_kitsune"]:
        for sc in ["start_gas","lift","regrip"]:
            var traces := []
            for vv in ["B","C"]:
                var rig: Dictionary = LAB.make(vv,car,2)
                var w := PackedFloat64Array()
                var v = rig.voice
                var fl: Dictionary = SC.flags(sc)
                if sc.begins_with("start"):
                    v.set_engine_phase(0,0.0)
                SC.run(sc,car,func(f: Dictionary) -> void:
                    if sc.begins_with("start"):
                        v.set_engine_phase(int(f.phase.x),f.phase.y)
                    if int(fl.get("hold_gear",0)) > 0:
                        v.pt.hold_gear = int(fl.hold_gear)
                    v.set_telemetry(f.tel)
                    v.set_state(f.speed_kmh,f.gas,f.slip,f.dt)
                    v.render(184)
                    w.append(v.pt.w_e)
                    w.append(v.rpm)
                )
                traces.append(w)
            check(traces[0] == traces[1],"%s %s: B and C share the mechanics exactly" % [car,sc])

func _all_cars() -> void:
    for car in SC.VARIANT_OF:
        for sc in ["start_gas","pull","lift","regrip"]:
            for vv in ["B","C"]:
                var res: Dictionary = LAB.drive(LAB.make(vv,car,1),sc,car)
                var pk: float = finite_peak(res.pcm)
                check(is_finite(pk) and pk < 1.0 and pk > 0.01,"%s %s %s: finite, audible, not clipping (peak %.3f)" % [car,sc,vv,pk])

func _switching_and_reset() -> void:
    var rig: Dictionary = LAB.make("C","a86_kaiju",1)
    var v = rig.voice
    var engine: Dictionary = CARS.engine("a86_kaiju")
    var st := Stock.new()
    st.apply_profile(engine)
    var pcm := PackedVector2Array()
    var k := [0]
    SC.run("pull","a86_kaiju",func(f: Dictionary) -> void:
        # DYNAMICS -> ACOUSTIC -> DYNAMICS while driving, acoustics 2.1 -> 2.0 -> 2.1
        var t: float = f.t
        v.set_dynamics(not (t >= 1.5 and t < 3.0))
        v.acoustic21 = not (t >= 4.0 and t < 5.0)
        st.set_state(f.speed_kmh,f.gas,f.slip,f.dt)
        v.set_telemetry(f.tel)
        v.set_state(f.speed_kmh,f.gas,f.slip,f.dt)
        if not v.dynamics:
            v.rpm = st.rpm
            v.target_rpm = st.target_rpm
            v.gear = st.gear
            v.load = st.load
            v.boost = st.boost
        pcm.append_array(v.render(184))
        k[0] += 1
    )
    var pk: float = finite_peak(pcm)
    check(is_finite(pk) and pk < 1.0,"switching DYNAMICS / ACOUSTIC and 2.1 / 2.0 acoustics while driving stays finite (%.3f)" % pk)
    v.reset_state()
    check(v.pt.phase == PT.Phase.RUN and absf(v.pt.rpm()-v.idle_rpm) < v.idle_rpm*0.1,"reset_state returns the powertrain to idle (%.0f)" % v.pt.rpm())
    check(v.pt.queued() == 0 and v.pt.gear == 1,"reset_state empties the firing queue and selects 1st")
    v.set_state(0.0,0.0,0.0,1.0/120.0)
    var after: float = finite_peak(v.render(2205))
    check(is_finite(after) and after < 1.0,"renders after reset")

## Render cost per second of sound at 4500 rpm, full load, in 2nd gear (desktop; the phone is not measured here).
func _cost() -> void:
    var costs := {}
    for vv in ["A","B","C"]:
        var rig: Dictionary = LAB.make(vv,"a86_kaiju",1)
        var v = rig.voice
        var tel: PackedFloat32Array = Tel.blank()
        tel[Tel.V_FWD] = 70.0/3.6
        tel[Tel.SPEED] = 70.0
        tel[Tel.GAS] = 1.0
        tel[Tel.REAR_TRACTION] = 1.0
        tel[Tel.VALID] = 1.0
        var best := INF
        for rep in range(3):
            var us := 0
            for k in range(120):
                if vv != "A":
                    v.pt.hold_gear = 2
                    v.set_telemetry(tel)
                v.set_state(70.0,1.0,0.0,1.0/120.0)
                var t0: int = Time.get_ticks_usec()
                v.render(184)
                us += Time.get_ticks_usec()-t0
            best = minf(best,float(us)/(120.0*184.0/22050.0))
        costs[vv] = best
        print("  render %s: %.0f us per second of sound (%.2f %% of one core)" % [vv,best,best/1e4])
    check(costs.C < costs.A*1.6,"2.1 acoustics cost at most 1.6x OPUS 2.0 (%.0f vs %.0f us/s)" % [costs.C,costs.A])
