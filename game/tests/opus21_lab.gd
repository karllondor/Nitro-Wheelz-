extends SceneTree
## OPUS Engine System 2.1 - offline A/B/C laboratory (not a test: writes WAV + telemetry CSV).
##
## godot --headless --audio-driver Dummy --path game --script res://tests/opus21_lab.gd -- \
##     out=<dir> cars=a86_kaiju,a86_kitsune scenarios=pull,regrip variants=A,B,C seeds=1,2,3 [torsion=0]
##
## Variants (same scenario, same seed, same car, same 120 Hz control rate as the race):
##   A   OPUS 2.0 as the panel plays it: the QA (STOCK) synth computes revs / load / gear / cut and the
##       comparison copies them into the OPUS 2.0 voice every tick (engine_comparison._copy_drive_state).
##   B   OPUS 2.1 dynamics, 2.0 acoustics: the powertrain decides revs, load, gear, clutch and every firing;
##       the DSP is OPUS 2.0's (acoustic21 = false).
##   C   OPUS 2.1 complete (dynamics + acoustics).
##   B0  the 2.1 voice in ACOUSTIC mode with 2.0 acoustics (dynamics = false): must equal A sample for sample
##       when driven like A (checked by opus21_voice_test.gd, rendered here for the record).
## Output per run: <car>__<scenario>__<variant>__s<seed>[__rigid].wav (16-bit stereo 22050 Hz, raw level:
## the analysis matches loudness) and .csv (one row per 120 Hz tick).
const SC = preload("res://tests/opus21_scenarios.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const Stock = preload("res://scripts/audio/engine_synth.gd")
const Opus20 = preload("res://scripts/audio/variants/opus/engine_synth.gd")
const Opus20Profiles = preload("res://scripts/audio/variants/opus/profiles.gd")
const Opus21 = preload("res://scripts/audio/variants/opus21/opus21_engine_synth.gd")
const Opus21Profiles = preload("res://scripts/audio/variants/opus21/profiles.gd")
const RATE: int = 22050

static func patched(engine: Dictionary, patch: Dictionary) -> Dictionary:
    var s: Dictionary = engine.duplicate(true)
    for key in patch:
        if patch[key] == null:
            s.erase(key)
        else:
            s[key] = patch[key]
    return s

## A voice set up as the panel builds it. Returns {"voice", "stock" (A only), "variant"}.
static func make(variant: String, car_key: String, seed_value: int, torsion: bool = true) -> Dictionary:
    var engine: Dictionary = CARS.engine(str(SC.VARIANT_OF.get(car_key,"red")))
    var out := {"variant":variant}
    match variant:
        "A":
            var st := Stock.new()
            st.apply_profile(engine)
            var v := Opus20.new()
            v.apply_profile(patched(engine,Opus20Profiles.PATCHES.get(car_key,{})))
            # the same random sequences the 2.1 voice takes from set_seed()
            v._rng.seed = 2106+seed_value*7919
            v._rng_lv.seed = 1906+seed_value*104729
            v._rng_st.seed = 4086+seed_value*1299709
            out["stock"] = st
            out["voice"] = v
        _:
            var v2 := Opus21.new()
            v2.apply_profile(patched(engine,Opus21Profiles.patches().get(car_key,{})))
            v2.set_seed(seed_value)
            v2.dynamics = variant != "B0"
            v2.acoustic21 = variant == "C"
            v2.set_experiment({"torsion":torsion})
            out["voice"] = v2
    return out

## Drives one voice through a scenario. tick_cb (optional) receives (frame, voice) after each tick.
## Returns {"pcm": PackedVector2Array, "rows": Array[PackedFloat32Array], "render_us": PackedFloat32Array}.
static func drive(rig: Dictionary, scenario: String, car_key: String, keep_pcm: bool = true) -> Dictionary:
    var v = rig.voice
    var st = rig.get("stock",null)
    var fl: Dictionary = SC.flags(scenario)
    var dyn: bool = rig.variant in ["B","C"]
    var starting: bool = scenario.begins_with("start")
    if starting:
        v.set_engine_phase(0,0.0)
    var pcm := PackedVector2Array()
    var rows: Array[PackedFloat32Array] = []
    var us := PackedFloat32Array()
    var acc := [0.0]
    var hold: int = int(fl.get("hold_gear",0))
    var copen: float = float(fl.get("clutch_open_at",-1.0))
    SC.run(scenario,car_key,func(f: Dictionary) -> void:
        var ph: Vector2 = f.phase
        if starting:
            v.set_engine_phase(int(ph.x),ph.y)
        if dyn:
            if hold > 0 and f.t >= float(fl.get("hold_from",0.0)):
                v.pt.hold_gear = hold
            if copen >= 0.0 and f.t >= copen:
                v.pt.force_clutch_open = true
            v.set_telemetry(f.tel)
        var speed: float = f.speed_kmh
        if st != null and ph.x < 3:
            # The QA synth has no start-up: during the start the 2.0 voice runs its own start (the panel's
            # STARTUP path); the drive state is copied from the QA synth once the engine runs (LIVE path).
            v.set_state(speed,f.gas,f.slip,f.dt)
        elif st != null:
            st.set_state(speed,f.gas,f.slip,f.dt)
            v.set_state(speed,f.gas,f.slip,f.dt)
            # engine_comparison._copy_drive_state (the panel's ACOUSTIC path for OPUS 2.0)
            v.rpm = st.rpm
            v.target_rpm = st.target_rpm
            v.gear = st.gear
            v.load = st.load
            v._prev_gas = st._prev_gas
            v._cut_timer = st._cut_timer
            v.boost = st.boost
            v.afterfire = st.afterfire
            v.squeal = st.squeal
            v.scrape_target = st.scrape_target
        else:
            v.set_state(speed,f.gas,f.slip,f.dt)
        var n: int = roundi(acc[0]+RATE*f.dt)-roundi(acc[0])
        acc[0] += RATE*f.dt
        var t0: int = Time.get_ticks_usec()
        var blk: PackedVector2Array = v.render(n)
        us.append(float(Time.get_ticks_usec()-t0))
        if keep_pcm:
            pcm.append_array(blk)
        rows.append(row(f,v,dyn))
    )
    return {"pcm":pcm,"rows":rows,"render_us":us}

const COLS: PackedStringArray = ["t","speed_kmh","gas","brake","handbrake","steer","drift_deg","rear_traction",
    "rear_lat_use","phase","rpm_audio","load","gear","boost","on_limiter",
    "pt_rpm","pt_rpm_road","pt_throttle","pt_pm","pt_fill","pt_t_ind","pt_t_loss","pt_t_clutch","pt_t_shaft",
    "pt_twist","pt_slip","pt_grip","pt_f_tyre","pt_f_cap","pt_clutch","pt_locked","pt_shift","pt_lim","pt_cut",
    "pt_clunks","pt_regrips","pt_shifts","pt_cuts","pt_w_wheel"]

static func row(f: Dictionary, v, dyn: bool) -> PackedFloat32Array:
    var tel: PackedFloat32Array = f.tel
    var r := PackedFloat32Array([f.t,f.speed_kmh,f.gas,f.brake,f.handbrake,f.steer,f.drift_angle,tel[5],tel[6],
        f.phase.x,v.rpm,v.load,v.gear,v.boost,1.0 if v.on_limiter() else 0.0])
    if dyn:
        var s: Dictionary = v.pt.snapshot()
        r.append_array(PackedFloat32Array([s.rpm,s.rpm_road,s.throttle,s.p_m,s.fill,s.t_ind,s.t_loss,s.t_clutch,
            s.t_shaft,s.twist,s.slip,float(s.grip),s.f_tyre,s.f_cap,s.clutch,float(s.locked),float(s.shift),
            float(s.lim),s.cut,float(v.pt.clunks),float(v.pt.regrips),float(v.pt.shifts),float(v.pt.limiter_cuts),
            s.w_wheel]))
    else:
        var pad := PackedFloat32Array()
        pad.resize(COLS.size()-r.size())
        pad.fill(NAN)
        r.append_array(pad)
    return r

static func write_wav(path: String, pcm: PackedVector2Array) -> void:
    var f := FileAccess.open(path,FileAccess.WRITE)
    var n: int = pcm.size()
    f.store_buffer("RIFF".to_ascii_buffer())
    f.store_32(36+n*4)
    f.store_buffer("WAVEfmt ".to_ascii_buffer())
    f.store_32(16)
    f.store_16(1)
    f.store_16(2)
    f.store_32(RATE)
    f.store_32(RATE*4)
    f.store_16(4)
    f.store_16(16)
    f.store_buffer("data".to_ascii_buffer())
    f.store_32(n*4)
    var b := PackedByteArray()
    b.resize(n*4)
    for i in range(n):
        b.encode_s16(i*4,clampi(roundi(pcm[i].x*32767.0),-32768,32767))
        b.encode_s16(i*4+2,clampi(roundi(pcm[i].y*32767.0),-32768,32767))
    f.store_buffer(b)
    f.close()

static func write_csv(path: String, rows: Array[PackedFloat32Array]) -> void:
    var f := FileAccess.open(path,FileAccess.WRITE)
    f.store_line(",".join(COLS))
    for r in rows:
        var parts := PackedStringArray()
        for x in r:
            parts.append("nan" if is_nan(x) else String.num(x,6))
        f.store_line(",".join(parts))
    f.close()

func _init() -> void:
    var a := {}
    for arg in OS.get_cmdline_user_args():
        var kv: PackedStringArray = arg.split("=",true,1)
        if kv.size() == 2:
            a[kv[0]] = kv[1]
    var out: String = str(a.get("out","user://opus21_lab"))
    DirAccess.make_dir_recursive_absolute(out)
    var cars: PackedStringArray = str(a.get("cars","a86_kaiju,a86_kitsune")).split(",")
    var scen: PackedStringArray = str(a.get("scenarios",",".join(SC.LIST))).split(",")
    var vars: PackedStringArray = str(a.get("variants","A,B,C")).split(",")
    var seeds: PackedStringArray = str(a.get("seeds","1")).split(",")
    var torsion: bool = str(a.get("torsion","1")) != "0"
    for car in cars:
        for sc in scen:
            for vv in vars:
                for sd in seeds:
                    var rig: Dictionary = make(vv,car,int(sd),torsion)
                    var res: Dictionary = drive(rig,sc,car)
                    var stem: String = "%s/%s__%s__%s__s%s%s" % [out,car,sc,vv,sd,"" if torsion else "__rigid"]
                    write_wav(stem+".wav",res.pcm)
                    write_csv(stem+".csv",res.rows)
                    var us: PackedFloat32Array = res.render_us
                    var tot: float = 0.0
                    for x in us:
                        tot += x
                    print("LAB %s %s %s s%s frames=%d render_ms=%.1f rt=%.3f" % [car,sc,vv,sd,res.pcm.size(),
                        tot/1000.0,(tot/1e6)/(float(res.pcm.size())/RATE)])
    print("LAB done")
    quit()
