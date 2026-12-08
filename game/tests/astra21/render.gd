extends SceneTree
const Voice = preload("res://scripts/audio/variants/astra21/voice.gd")
const Old = preload("res://scripts/audio/variants/astra/astra_engine_synth.gd")
const Profiles = preload("res://scripts/audio/variants/astra21/profiles.gd")
const RATE := 22050
var output := ""
var failed := false
var live_trace: Array = []

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    output = args[0]
    DirAccess.make_dir_recursive_absolute(output)
    var cars := ["a86_kitsune","a86_kaiju","e30_blessed","lada_13b","lada_n20","ryu32_v8"]
    if args.size() > 1:
        cars = [args[1]]
    for car_id in cars:
        var car: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/"+car_id+".json"))
        if args.size() > 2:
            live_trace = JSON.parse_string(FileAccess.get_file_as_string(args[2])).real_trace
            for rng_seed in [2106,4107,8128]:
                for version in ["A","B","C"]:
                    _capture(car,car_id,"race",version,rng_seed)
            continue
        var primary: bool = car_id.begins_with("a86_")
        for rng_seed in ([2106,4107,8128] if primary else [2106]):
            for scene in (["start_tap","start_hold","free","gears","lift","limiter","drift","regrip","no_regrip","open","open_flat","rigid","acoustic"] if primary else ["start_tap","gears","limiter"]):
                for version in (["A","B","C"] if primary and scene not in ["open_flat","no_regrip","rigid"] else ["C"]):
                    _capture(car,car_id,scene,version,rng_seed)
    print("ASTRA21 render ","FAIL" if failed else "PASS")
    quit(1 if failed else 0)

func _capture(car: Dictionary, key: String, scene: String, version: String, rng_seed: int) -> void:
    var v
    if version == "A":
        v = Old.new()
        v.apply_profile(Profiles.acoustic_profile(car.engine,key))
    else:
        v = Voice.new()
        v.configure_car(car,key,version == "C")
        v.dynamics = scene != "acoustic"
        v.motor.drive.torsion = scene != "rigid"
    v._rng.seed = rng_seed
    v._rng_lv.seed = rng_seed ^ 1906
    v._seed = rng_seed
    v._seed2 = rng_seed ^ 6012
    v.tyre_gain = 0
    v.fx_gain = 0
    var stem := output.path_join("%s_%d_%s_%s"%[key,rng_seed,scene,version])
    var log_file := FileAccess.open(stem+".csv",FileAccess.WRITE)
    log_file.store_line("time,gas,signed_mps,grip,slip,open,rpm,load,gear,cut,clutch,shaft_Nm,twist_rad,wheel_rad_s,work_J,phase,render_us,left_peak,right_peak,combustion_Nm")
    var ticks := live_trace.size() if scene == "race" else (960 if scene == "gears" else 480)
    var pcm := PackedByteArray()
    pcm.resize(roundi(ticks*RATE/120.0)*4)
    var pos := 0
    for tick in ticks:
        var t := tick/120.0
        var speed := 0.0
        var gas := 0.0
        var grip := 1.0
        var slip := 0.0
        var open := false
        var fixed := 0
        var phase := 3
        var brake := 0.0
        var handbrake := 0.0
        var real_gear := 0
        var real_cut := false
        match scene:
            "start_tap","start_hold":
                gas = 1.0 if t < (0.08 if scene == "start_tap" else 1.65) else 0.0
                phase = 1 if t < 0.6 else (2 if t < 0.95 else 3)
                v.set_engine_phase(phase,clampf(t/0.6 if phase == 1 else (t-0.6)/0.35,0,1))
            "race":
                var row: Array = live_trace[tick]
                speed = row[13]
                grip = row[14]
                brake = row[15]
                handbrake = row[16]
                real_gear = int(row[17])
                real_cut = bool(row[18])
                phase = int(row[19])
                gas = row[2]
                slip = row[3]
                v.set_engine_phase(phase,row[20])
            "limiter":
                var tops: Array = car.engine.gear_top_kmh
                speed = float(tops.back())/3.6
                gas = 1.0
                grip = 0.55
                slip = 0.75
            "free":
                gas = 1.0 if t > 0.30 and t < 1.95 else 0.0
                open = true
            "gears":
                var tops: Array = car.engine.gear_top_kmh
                speed = lerpf(0.0,float(tops.back())/3.6,smoothstep(0.0,7.0,t))
                gas = 0.96 if t < 7.3 else 0.08
            "lift":
                speed = 23.0-1.4*clampf(t-1.2,0,1)
                gas = 0.72 if t < 1.2 or t >= 2.6 else 0.0
            "drift":
                speed = 17.0+0.7*sin(t*2.0)
                gas = 0.76
                var angle := 28.0*cos(2.1*t)
                slip = clampf((absf(angle)-8.0)/30.0,0,1)
                grip = 1.0-0.75*smoothstep(2.0,20.0,absf(angle))
            "acoustic":
                speed = 18.0
                gas = 0.65
            _:
                speed = 17.5
                gas = 0.64
                fixed = 2
                slip = 0.5
                grip = 0.32 if t < 2.0 or scene in ["open_flat","no_regrip"] else lerpf(0.32,1.0,smoothstep(2.0,2.22,t))
                open = scene in ["open","open_flat"]
        if version != "A":
            v.motor.drive.fixed_gear = fixed
            v.telemetry(speed,grip,brake,handbrake,real_gear,real_cut,open)
        v.set_state(live_trace[tick][1] if scene == "race" else speed*3.6,gas,slip,1.0/120)
        if scene == "acoustic":
            v.rpm = 1800.0+4000.0*smoothstep(1.0,3.0,t)
            v.load = gas
        var frames := roundi((tick+1)*RATE/120.0)-pos
        var begin := Time.get_ticks_usec()
        var sound: PackedVector2Array = v.render(frames)
        var cost := Time.get_ticks_usec()-begin
        var peak := Vector2.ZERO
        for i in frames:
            var sample_value := sound[i]
            if not sample_value.is_finite() or sample_value.abs().length_squared() > 2.0001 or maxf(absf(sample_value.x),absf(sample_value.y)) >= 1.0:
                failed = true
            peak = peak.max(sample_value.abs())
            pcm.encode_s16((pos+i)*4,roundi(sample_value.x*32767))
            pcm.encode_s16((pos+i)*4+2,roundi(sample_value.y*32767))
        pos += frames
        var m = v.motor if version != "A" else null
        log_file.store_csv_line(PackedStringArray([t,gas,speed,grip,slip,int(open),v.rpm,v.load,v.gear,
            int(m.cutting) if m else int(v._cut_timer > 0),m.drive.clutch if m else 0,
            m.drive.transmitted if m else 0,m.drive.twist if m else 0,m.drive.wheel if m else 0,
            m.last_work_j if m else 0,phase,cost,peak.x,peak.y,m.combustion_nm if m else 0]))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.stereo = true
    wav.mix_rate = RATE
    wav.data = pcm
    if wav.save_to_wav(stem+".wav") != OK:
        failed = true
