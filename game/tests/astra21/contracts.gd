extends SceneTree
const Host = preload("res://scripts/audio/variants/astra21/comparison.gd")
const Voice = preload("res://scripts/audio/variants/astra21/voice.gd")
const Stock = preload("res://scripts/audio/engine_synth.gd")
const Profiles = preload("res://scripts/audio/variants/astra21/profiles.gd")
var failures := PackedStringArray()

func expect(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)

func _initialize() -> void:
    var bank_report := {}
    for key in Profiles.TUNES:
        var car: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/"+key+".json"))
        var v := Voice.new()
        v.configure_car(car,key)
        v.dynamics = false
        v.rpm = 1800
        var banks := []
        var previous := 0
        for chunk in 1700:
            v.render(12)
            if v._blowdown.openings != previous:
                banks.append(v._blowdown.last_bank)
                previous = v._blowdown.openings
        var expected_order := float(v.cylinders)*1800/120.0
        var measured := float(banks.size())/(1700*12.0/22050.0)
        expect(absf(measured-expected_order)<2.5,"event rate "+key)
        for i in range(banks.size()):
            expect(banks[i] == (v.cyl_bank[i%v.cylinders] if v._banks > 1 else 0),"bank order "+key)
        bank_report[key] = {"events_per_s":measured,"expected":expected_order,"banks_first_cycle":banks.slice(0,v.cylinders)}
        var exercises := []
        for rng_seed in [2106,4107,8128]:
            var live := Voice.new()
            live.configure_car(car,key)
            live._rng.seed = rng_seed
            live._rng_lv.seed = rng_seed ^ 1906
            var max_gear := 1
            var peak_rpm := 0.0
            var lowest_driven_torque := 0.0
            for tick in 720:
                var t := tick/120.0
                var speed := float(live.gear_top[-1])/3.6*smoothstep(0.0,3.2,t)*(1.0-0.88*smoothstep(3.3,5.3,t))
                var gas := 0.98 if t < 3.3 or t > 5.1 else 0.0
                live.telemetry(speed,1,0,0)
                live.set_state(speed*3.6,gas,0,1.0/120)
                var buf := live.render(roundi((tick+1)*22050/120.0)-roundi(tick*22050/120.0))
                expect(buf[-1].is_finite() and is_finite(live.rpm),"finite sweep "+key)
                max_gear = maxi(max_gear,live.gear)
                peak_rpm = maxf(peak_rpm,live.rpm)
                lowest_driven_torque = minf(lowest_driven_torque,live.motor.drive.transmitted)
            expect(max_gear >= 4 and live.gear < max_gear and lowest_driven_torque < -5,"shift/lift/downshift "+key)
            exercises.append({"seed":rng_seed,"max_gear":max_gear,"final_gear":live.gear,
                "peak_rpm":peak_rpm,"minimum_signed_torque":lowest_driven_torque})
        bank_report[key].sweeps = exercises
    var car: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/a86_kaiju.json"))
    var stock := Stock.new()
    stock.apply_profile(car.engine)
    var host := Host.new(stock,car.engine,"a86_kaiju")
    host.select(Host.ID)
    host.render(Host.RAMP*2)
    # Old 13-field traces have a documented road and gear fallback.
    for i in 60:
        host.trace.append(PackedFloat64Array([184,69,0.6,0.3,1500,1500,0.2,1,0,0,0,0,0]))
    host.listen(Host.Source.TRACE)
    host.render(Host.RAMP)
    host.render(100)
    expect(absf(host._voice.rpm-1500)>20,"independent legacy trace")
    host.set_comparison_mode(false)
    host.render(ceili(host._gain*Host.RAMP))
    host.render(100)
    expect(absf(host._voice.rpm-1500)<0.01,"common-state legacy trace")
    host.listen(Host.Source.LIVE)
    host.render(Host.RAMP*2)
    var released: Array[WeakRef] = []
    for i in 100:
        if host._voice != stock:
            released.append(weakref(host._voice))
        host.select(["ASTRA","OPUS",Host.ID,"STOCK"][i%4])
        var mixed := host.render(Host.RAMP*2+1)
        expect(mixed[Host.RAMP-1].length() < 0.0001 and mixed[Host.RAMP].length() < 0.005,"fade seam")
    for witness in released:
        expect(witness.get_ref()==null,"detached voice retained")
    FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE).store_string(JSON.stringify({"events":bank_report,"errors":Array(failures)}, "  "))
    print("ASTRA21 contracts ", "PASS" if failures.is_empty() else failures)
    quit(0 if failures.is_empty() else 1)
