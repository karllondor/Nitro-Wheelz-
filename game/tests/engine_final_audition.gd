extends "res://tests/engine_wav_demo.gd"
## Reuses the engine WAV demo channel encoder and the actual five-voice factory.
const Compare = preload("res://scripts/audio/engine_comparison.gd")
const FRAME_COUNT := 368
var failed := false

func _run() -> void:
    out_dir = OS.get_environment("OUT_DIR")
    DirAccess.make_dir_recursive_absolute(out_dir)
    var args := OS.get_cmdline_user_args()
    if not args.is_empty() and args[0] == "race":
        await _race_probe(args[1], args[2] if args.size() > 2 else "ASTRA21")
        return
    var report := {}
    for variant in ["blue","a86_kaiju","red","a86_kitsune"]:
        var engine: Dictionary = CARS.engine(variant)
        var stock := Compare.Stock.new()
        stock.apply_profile(engine)
        var comparison := Compare.new(stock,engine,str(CARS.info(variant).profile).get_file().get_basename())
        report[variant] = {}
        if variant == "a86_kaiju":
            var original := _stock_mode_clip(comparison,false)
            var coupled := _stock_mode_clip(comparison,true)
            failed = failed or original == coupled
            _write_wav(out_dir.path_join("STOCK_MAP.wav"),original,Compare.RATE)
            _write_wav(out_dir.path_join("STOCK_DYNAMICS.wav"),coupled,Compare.RATE)
        for id in ["STOCK","OPUS","ASTRA","OPUS21","ASTRA21"]:
            if variant == "a86_kitsune" and id not in ["OPUS","ASTRA"]:
                continue
            for correction: bool in [false,true]:
                if id == "STOCK" and correction:
                    continue
                comparison.full_range_acoustics = correction
                var s = comparison._new_voice(id)
                if id == "OPUS21":
                    s.set_dynamics(false)
                elif id == "ASTRA21":
                    s.dynamics = false
                if id == "OPUS" and variant != "a86_kitsune":
                    _starter_sample(comparison,s,stem_name(variant,id,correction))
                    s = comparison._new_voice(id)
                s.fx_gain = 0
                s.tyre_gain = 0
                var idle: float = s.idle_rpm
                var limit: float = s.limit_rpm
                var stages := [[0.7,idle,idle,0.0],[0.6,3200,3200,0.6],[0.6,3600,3600,0.6],[0.6,4000,4000,0.6],
                    [0.55,limit-100,limit-100,0.75],[0.65,idle,idle,0.0],[3.4,idle,limit,0.76],
                    [0.55,limit,limit,0.76],[1.4,limit,idle,0.0]]
                var stem := stem_name(variant,id,correction)
                var whole := PackedVector2Array()
                var log := FileAccess.open(out_dir.path_join(stem+".csv"),FileAccess.WRITE)
                log.store_line("time,rpm,load,stage,us,peak,delta")
                var pos := 0
                var prev := Vector2.ZERO
                for n in stages.size():
                    var stage: Array = stages[n]
                    var blocks := roundi(stage[0]*Compare.RATE/FRAME_COUNT)
                    for i in blocks:
                        s.set_state(0.0,stage[3],0.0,float(FRAME_COUNT)/Compare.RATE)
                        s.rpm = lerpf(stage[1],stage[2],i/float(maxi(blocks-1,1)))
                        s.target_rpm = s.rpm
                        s.load = stage[3]
                        s._cut_timer = 0.01 if n == 7 and i % 6 < 2 else 0.0
                        var t := Time.get_ticks_usec()
                        var pcm: PackedVector2Array = s.render(FRAME_COUNT)
                        var cost := Time.get_ticks_usec()-t
                        var peak := 0.0
                        var delta := 0.0
                        for val in pcm:
                            if not val.is_finite():
                                failed = true
                            peak = maxf(peak,maxf(absf(val.x),absf(val.y)))
                            delta = maxf(delta,maxf(absf(val.x-prev.x),absf(val.y-prev.y)))
                            prev = val
                        log.store_csv_line(PackedStringArray([pos/float(Compare.RATE),s.rpm,s.load,n,cost,peak,delta]))
                        pos += pcm.size()
                        whole.append_array(pcm)
                var metrics := _write_wav(out_dir.path_join(stem+".wav"),whole,Compare.RATE)
                report[variant][stem] = metrics
                failed = failed or metrics.clipped_samples > 0 or metrics.peak < 0.001
    var f := FileAccess.open(out_dir.path_join("metrics.json"),FileAccess.WRITE)
    f.store_string(JSON.stringify(report,"  "))
    for variant in ["blue","a86_kaiju"]:
        var a := FileAccess.get_file_as_bytes(out_dir.path_join(variant+"_OPUS_before_start.wav"))
        var b := FileAccess.get_file_as_bytes(out_dir.path_join(variant+"_OPUS_after_start.wav"))
        failed = failed or a.is_empty() or a != b
    print("FAIL: engine final audition" if failed else "PASS: engine final audition, finite and no clipping")
    quit(1 if failed else 0)


func stem_name(variant: String, id: String, correction: bool) -> String:
    return "%s_%s_%s" % [variant,id,"after" if correction else "before"]

func _starter_sample(comparison: Compare, voice, stem: String) -> void:
    voice.fx_gain = 0.0
    voice.tyre_gain = 0.0
    var clip := PackedVector2Array()
    var span := 0.95 if comparison.car_key != "lada_13b" else 1.65
    var pos := 0
    var length := roundi(span*Compare.RATE)
    while pos < length:
        var t := pos/float(Compare.RATE)
        var phase := 1 if t < 0.60 else (2 if t < 0.95 else 3)
        var progress := clampf(t/0.60 if phase == 1 else (t-0.60)/0.35,0,1)
        var count := mini(184,length-pos)
        voice.set_engine_phase(phase,progress)
        voice.set_state(0,0,0,float(count)/Compare.RATE)
        clip.append_array(voice.render(count))
        pos += count
    _write_wav(out_dir.path_join(stem+"_start.wav"),clip,Compare.RATE)

func _race_probe(key: String, voice_id: String) -> void:
    var music = root.get_node("Music").player
    if music != null:
        music.stop()
        music.stream = null
    CARS.select(key)
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    change_scene_to_file("res://scenes/race.tscn")
    await scene_changed
    var race = current_scene
    var audio: Compare = race.sfx.comparison
    var check_driver := Compare.Stock.new()
    var gold := Compare.Stock.new()
    check_driver.apply_profile(audio.profile)
    gold.apply_profile(audio.profile)
    var reference := Compare.new(check_driver,audio.profile,audio.car_key)
    for tick in 90:
        var speed := tick*1.6
        var gas := 0.85 if tick < 68 else 0.0
        check_driver.set_state(speed,gas,0,1.0/120)
        gold.set_state(speed,gas,0,1.0/120)
        reference.tick(speed,gas,0,1.0/120)
        failed = failed or reference.render(184) != gold.render(184)
    var identical := not failed
    var trace := []
    var shifts := []
    audio.set_mode(Compare.Mode.DYNAMICS)
    audio.select(voice_id)
    Input.action_press("throttle",1.0)
    for i in 35:
        await process_frame
    var last: int = audio.audio_gear()
    var skip_start: int = race.sfx.synth_playback.get_skips()
    var end := Time.get_ticks_msec()+5500
    var start := Time.get_ticks_msec()
    var lifted := false
    while Time.get_ticks_msec() < end:
        await process_frame
        var now := Time.get_ticks_msec()
        if not lifted and now-start > 4200:
            Input.action_release("throttle")
            lifted = true
        var gear := audio.audio_gear()
        var row := [now-start, audio._audible.x, gear, audio._audible.z, audio._clutch,
            audio._shift, audio._limiter, race.model.speed_kmh(),audio.game_gear]
        trace.append(row)
        if gear != last:
            shifts.append(row)
        last = gear
    Input.action_release("throttle")
    var perf: Dictionary = race.sfx.perf.snapshot()
    var skips: int = race.sfx.synth_playback.get_skips()-skip_start
    failed = failed or shifts.is_empty() or audio.active_variant() != voice_id or not audio._shared_active
    var result := {"car":key,"voice":voice_id,"stock_pcm_identical":identical,"skips_measurement_window":skips,"perf":perf,
        "shift_events":shifts,"fields":["ms","rpm","audio_gear","load","clutch","shift","limiter","kmh","game_gear"],
        "trace":trace}
    FileAccess.open(out_dir.path_join(key+"_race.json"),FileAccess.WRITE).store_string(JSON.stringify(result))
    race.queue_free()
    await process_frame
    print("FAIL: race witness" if failed else "PASS: STOCK PCM identical and audible shift witnessed ",key," ",shifts.size())
    quit(1 if failed else 0)

func _stock_mode_clip(comparison: Compare, dynamics: bool) -> PackedVector2Array:
    var stock := Compare.Stock.new()
    stock.apply_profile(comparison.profile)
    var host := Compare.new(stock,comparison.profile,comparison.car_key)
    host.set_mode(Compare.Mode.DYNAMICS if dynamics else Compare.Mode.ACOUSTIC)
    host.render(Compare.RAMP*2)
    var clip := PackedVector2Array()
    for tick in 300:
        var gas := 0.89 if tick < 245 else 0.0
        var speed := 155.0*smoothstep(0.0,230.0,tick)
        stock.set_state(speed,gas,0.0,184.0/Compare.RATE)
        host.tick(speed,gas,0.0,184.0/Compare.RATE)
        clip.append_array(host.render(184))
    return clip
