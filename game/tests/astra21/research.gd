extends SceneTree
const Old = preload("res://scripts/audio/variants/astra/astra_engine_synth.gd")
const Profiles = preload("res://scripts/audio/variants/astra21/profiles.gd")
const Drive = preload("res://scripts/audio/variants/astra21/drivetrain.gd")

func _initialize() -> void:
    var report := {}
    var failed := false
    for key in Profiles.TUNES:
        var car: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/"+key+".json"))
        var v := Old.new()
        v.apply_profile(Profiles.acoustic_profile(car.engine,key))
        var d := Drive.new()
        d.configure(car,Profiles.tuning(car,key))
        var timings := PackedFloat64Array()
        for tick in 120*8:
            var before := v.limiter_hits
            v.set_state(float(v.gear_top[-1])+10,1,1,1.0/120)
            if v.limiter_hits != before:
                timings.append(tick/120.0)
        var cut_period := (timings[-1]-timings[1])/(timings.size()-2) if timings.size()>2 else 0.0
        var measured := []
        for i in range(1,d.ratios.size()):
            var initial := v.gear_end_rpm
            v.rpm = initial
            v.gear = i
            v._cut_timer = 0
            var t90 := -1.0
            for tick in 240:
                v.set_state(v.gear_top[i-1]+0.001,1,0,1.0/120.0)
                if v.rpm < lerpf(initial,v.shift_floor_rpm,0.90):
                    t90 = (tick+1)/120.0
                    break
            measured.append({"into":i+1,"ratio_rpm":initial*d.ratios[i]/d.ratios[i-1],"legacy_target":v.shift_floor_rpm,"legacy_step_t90_s":t90})
        # With no tyre reaction, engine work or brakes, the only available
        # energy is the original spin and twist. Measure its maximum and decay.
        d.wheel = 38
        d.signed_mps = 24
        d.clutch = 1
        d.tire_capacity = 0
        var w := d.wheel*d.ratio()+12
        var inertia := 0.2
        var initial_energy := 0.5*(inertia*w*w+d.wheel_inertia*d.wheel*d.wheel)
        var max_energy := initial_energy
        for i in 4000:
            w -= d.step(8.0/22050,w,inertia,90.0)*8.0/22050/inertia
            var strain := maxf(absf(d.twist)-d.backlash,0)
            max_energy = maxf(max_energy,0.5*(inertia*w*w+d.wheel_inertia*d.wheel*d.wheel+d.stiffness*strain*strain))
        var residual := absf(w-d.wheel*d.ratio())
        failed = failed or max_energy > initial_energy*1.0001 or residual > 0.02
        report[key] = {"legacy_limiter_Hz":1.0/cut_period if cut_period > 0 else 0.0,"legacy_shifts":measured,
            "isolated_max_energy_ratio":max_energy/initial_energy,"final_relative_rad_s":residual}
    FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
    print("ASTRA21 research ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)
