extends SceneTree
const Voice = preload("res://scripts/audio/variants/astra21/voice.gd")
const RATE := 22050

func _initialize() -> void:
    var report := {}
    var failed := false
    for key in ["a86_kitsune","a86_kaiju"]:
        var car: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/"+key+".json"))
        var v := Voice.new()
        var control := Voice.new()
        for src in [v,control]:
            src.configure_car(car,key)
            src.telemetry(0,1,0,0,0,false,true)
            src.set_state(0,0,0,1.0/60)
            for i in 60:
                src.render(368)
        var first := -1
        var noticeable := -1
        var costs := PackedFloat64Array()
        for block in 240:
            var gas := 1.0 if block >= 15 else 0.0
            v.set_state(0,gas,0,368.0/RATE)
            control.set_state(0,0,0,368.0/RATE)
            var begin := Time.get_ticks_usec()
            var audio := v.render(368)
            costs.append((Time.get_ticks_usec()-begin)/1000.0)
            var ref := control.render(368)
            for i in audio.size():
                var delta := absf(audio[i].x-ref[i].x)
                if block < 15 and delta > 0:
                    failed = true
                if delta > 1.0/32767.0 and first < 0:
                    first = (block-15)*368+i
                if delta > 0.010 and noticeable < 0:
                    noticeable = (block-15)*368+i
        var cpu := 0.0
        for cost in costs:
            cpu += cost
        costs.sort()
        failed = failed or first < 0 or noticeable < first
        report[key] = {"first_pcm16_delta_ms":first*1000.0/RATE,"first_0.01fs_delta_ms":noticeable*1000.0/RATE,
            "block_p95_ms":costs[int(costs.size()*0.95)],"block_p99_ms":costs[int(costs.size()*0.99)],
            "cpu_ms_per_audio_second":cpu/(costs.size()*368.0/RATE)}
    FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
    print("ASTRA21 response ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)
