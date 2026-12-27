extends SceneTree
## OPUS Engine System 2.1 - powertrain checks (headless, no audio device needed).
## godot --headless --audio-driver Dummy --path game --script res://tests/opus21_powertrain_test.gd
## Prints one final PASS: line, or FAIL: lines.
const SC = preload("res://tests/opus21_scenarios.gd")
const PT = preload("res://scripts/audio/variants/opus21/nitro_powertrain.gd")
const PAR = preload("res://scripts/audio/variants/opus21/opus21_params.gd")
const PROF = preload("res://scripts/audio/variants/opus21/profiles.gd")
const Tel = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const RPM_PER_RAD: float = 60.0/TAU
var failures := 0
var notes := PackedStringArray()

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", message)

func note(s: String) -> void:
    notes.append(s)
    print("  ", s)

func make(car: String, seed_value: int = 1) -> PT:
    var eng: Dictionary = CARS.engine(str(SC.VARIANT_OF.get(car,"red")))
    var p := PT.new()
    p.configure(PAR.build(eng,PAR.car_json(car),PROF.POWERTRAIN.get(car,{})))
    p.set_seed(seed_value)
    return p

## Runs a scenario through the powertrain only. Returns per-tick rows: [t, rpm, gear, grip, t_clutch, twist,
## locked, rpm_road, w_wheel, shift_stage, lim, w_e, f_cap].
func run(car: String, scenario: String, seed_value: int = 1, torsion: bool = true, mutate: Callable = Callable()) -> Array:
    var p: PT = make(car,seed_value)
    p.torsion = torsion
    if scenario.begins_with("start"):
        p.reset(PT.Phase.OFF)
    var fl: Dictionary = SC.flags(scenario)
    var rows: Array = []
    SC.run(scenario,car,func(f: Dictionary) -> void:
        var ph: Vector2 = f.phase
        p.set_phase(int(ph.x),ph.y)
        if int(fl.get("hold_gear",0)) > 0:
            p.hold_gear = int(fl.hold_gear)
        if float(fl.get("clutch_open_at",-1.0)) >= 0.0 and f.t >= float(fl.clutch_open_at):
            p.force_clutch_open = true
        var tel: PackedFloat32Array = f.tel
        if mutate.is_valid():
            tel = mutate.call(f,tel)
        p.step(tel,f.dt)
        rows.append([f.t,p.rpm(),p.gear,p.tyre_grip,p.t_clutch,p.phi,p.clutch_locked,p.rpm_road(p.gear),p.w_w,
            p.shift_stage,p.on_limiter(),p.w_e,p.f_cap])
    )
    return rows

func finite_rows(rows: Array) -> bool:
    for r in rows:
        for x in r:
            if (x is float) and not is_finite(x):
                return false
    return true

func _initialize() -> void:
    _params()
    _shift_ratios()
    _torsion_decay()
    _stability()
    _clutch_open_control()
    _regrip()
    _limiter()
    _start()
    _blips()
    _determinism()
    _one_way()
    _cost()
    if failures == 0:
        print("PASS: opus21 powertrain (%d notes)" % notes.size())
    quit(1 if failures > 0 else 0)

func _params() -> void:
    for car in PROF.POWERTRAIN:
        var eng: Dictionary = CARS.engine(str(SC.VARIANT_OF.get(car,"red")))
        var p: Dictionary = PAR.build(eng,PAR.car_json(car),PROF.POWERTRAIN[car])
        var r: PackedFloat32Array = p.ratios
        var ok: bool = r.size() >= 4
        for k in range(1,r.size()):
            ok = ok and r[k] < r[k-1] and r[k] > 0.0
        check(ok,"%s: overall ratios fall gear by gear %s" % [car,r])
        check(p.k_shaft > 0.0 and p.c_shaft > 0.0 and p.j_e > 0.0 and p.t_st0 > 0.0,"%s: physical constants positive" % car)
        check(not PAR.car_json(car).is_empty() or car == "lada_baseline","%s: car JSON found" % car)

func _shift_ratios() -> void:
    for car in ["a86_kaiju","a86_kitsune"]:
        var rows: Array = run(car,"pull")
        check(finite_rows(rows),car+" pull finite")
        var eng: Dictionary = CARS.engine(car)
        var gear_end: float = float(eng.get("gear_end_rpm",7000.0))
        var tops: Array = eng.gear_top_kmh
        var shifts := 0
        for k in range(1,rows.size()):
            if rows[k][2] > rows[k-1][2]:
                var g: int = rows[k][2]
                # after the clutch has locked again the crank turns with the road (ratio-correct revs)
                var j: int = k
                while j < rows.size()-1 and not (rows[j][6] and rows[j][9] == 0):
                    j += 1
                var expect: float = gear_end*float(tops[g-2])/float(tops[g-1])
                var after: float = rows[j][1]
                var road: float = rows[j][7]
                check(absf(after-road) < 0.04*road+30.0,"%s: crank follows the road after the shift to %d (%.0f vs %.0f)" % [car,g,after,road])
                check(after > expect*0.85,"%s: revs after the shift to %d come from the ratios (%.0f, ratio step %.0f)" % [car,g,after,expect])
                if g == 2:
                    note("%s 1->2 upshift: revs after the clutch locks %.0f rpm (ratio step from %.0f rpm: %.0f)" % [car,after,gear_end,expect])
                shifts += 1
        check(shifts >= 3,car+" pull: shifts through the gears (%d)" % shifts)

## Synthetic run: constant road speed in 2nd, gas step: the shaft winds up to i*T/k and the shuffle decays.
func _torsion_decay() -> void:
    for car in ["a86_kaiju","a86_kitsune"]:
        var p: PT = make(car)
        p.hold_gear = 2
        p.gear = 2
        var eng: Dictionary = CARS.engine(car)
        var v: float = float(eng.gear_top_kmh[1])*0.5/3.6
        p.v_prev = v
        p.v_road = v
        p.w_w = v/p.r_w
        p.w_n = p.w_w
        p.w_e = p.w_n*p.gear_ratio(2)
        p.clutch_e = 1.0
        p.clutch_locked = true
        var tel: PackedFloat32Array = Tel.blank()
        tel[Tel.V_FWD] = v
        tel[Tel.SPEED] = v*3.6
        tel[Tel.REAR_TRACTION] = 1.0
        tel[Tel.VALID] = 1.0
        var tw := PackedFloat32Array()
        for k in range(480):
            tel[Tel.GAS] = 0.6 if k >= 60 else 0.0
            p.step(tel,1.0/120.0)
            tw.append(p.phi)
        var fin: float = tw[tw.size()-1]
        var peaks := PackedFloat32Array()
        for k in range(62,tw.size()-1):
            var d0: float = absf(tw[k]-fin)
            if d0 > absf(tw[k-1]-fin) and d0 >= absf(tw[k+1]-fin):
                peaks.append(d0)
        var first: float = peaks[0] if peaks.size() > 0 else 0.0
        var last: float = 0.0
        for k in range(tw.size()-60,tw.size()):
            last = maxf(last,absf(tw[k]-fin))
        check(first > 0.0 and last < 0.05*first,"%s: shuffle after a throttle step dies out (first %.4f, last 0.5 s %.5f rad)" % [car,first,last])
        var grows := false
        # (combustion scatter keeps a small residual: only peaks above 10 % of the first one count)
        for k in range(2,peaks.size()):
            if peaks[k] > peaks[k-2]*1.05 and peaks[k] > first*0.10:
                grows = true
        check(not grows,car+": no growing oscillation")
        note("%s torsion step: first overshoot %.4f rad, %d peaks, residual %.5f rad" % [car,first,peaks.size(),last])

func _stability() -> void:
    for car in PROF.POWERTRAIN:
        if not SC.VARIANT_OF.has(car):
            continue
        for sc in ["pull","lift","drift","regrip","limiter_free"]:
            var rows: Array = run(car,sc)
            var ok: bool = finite_rows(rows)
            var top: float = 0.0
            for r in rows:
                top = maxf(top,r[1])
            var lim: float = float(CARS.engine(SC.VARIANT_OF[car]).get("limit_rpm",7000.0))
            check(ok,"%s %s finite" % [car,sc])
            check(top < lim*1.04,"%s %s: revs stay under the limiter + 4 %% (%.0f / %.0f)" % [car,sc,top,lim])
    # Coarser control ticks (30 Hz frames) and a 4x stiffer shaft stay finite and bounded.
    var p: PT = make("a86_kitsune")
    p.k_shaft *= 4.0
    p.c_shaft *= 2.0
    var model := NitroDriveModel.new()
    CARS.configure_model(model,"a86_kitsune")
    model.reset(Vector2.ZERO,0.0)
    var ok2 := true
    for k in range(240):
        var gas: float = 1.0 if (k/40)%2 == 0 else 0.0
        model.step(1.0/60.0,0.0,gas,0.0,0.0)
        model.step(1.0/60.0,0.0,gas,0.0,0.0)
        p.step(Tel.capture(model,gas,0.0,0.0,false),1.0/30.0)
        ok2 = ok2 and is_finite(p.w_e) and is_finite(p.phi) and p.w_e < p.w_lim*1.05
    check(ok2,"30 Hz frames with a 4x stiffer shaft stay finite and bounded")

## The control: clutch held open, the same throttle: the crank cannot see the wheels. Same seed, one run with
## a power slide and regrip, one with the rear tyres never slipping: the crank revs must be identical.
func _clutch_open_control() -> void:
    for car in ["a86_kaiju","a86_kitsune"]:
        var a: Array = run(car,"regrip_clutch_open")
        var b: Array = run(car,"regrip_clutch_open",1,true,func(f: Dictionary, tel: PackedFloat32Array) -> PackedFloat32Array:
            var t2: PackedFloat32Array = tel.duplicate()
            t2[Tel.REAR_TRACTION] = 1.0
            t2[Tel.REAR_LAT_USE] = 0.0
            return t2)
        var same := true
        var tcl := 0.0
        var cap_diff := 0.0
        for k in range(a.size()):
            if a[k][0] >= 2.6:
                same = same and a[k][11] == b[k][11]
                tcl = maxf(tcl,absf(a[k][4]))
                cap_diff = maxf(cap_diff,absf(a[k][12]-b[k][12]))
        check(tcl == 0.0,car+": clutch open, no clutch torque (%.3f Nm)" % tcl)
        check(cap_diff > 5000.0,car+": the two control runs do differ at the rear tyres (%.0f N)" % cap_diff)
        check(same,car+": clutch open, the crank is identical with and without the slide / regrip")
        note("%s clutch-open control: crank identical while the rear tyre capacity differs by up to %.0f N, |T_clutch| max %.1f Nm" % [car,cap_diff,tcl])

## The regrip: the crank falls from the slide back towards the road revs while the rear tyres regain grip
## (the slip collapses as the drive model's traction returns). Grip is a linear tyre, so the crank settles a
## few % above the road revs (the driving slip). Measured against that settled level (mean of the crank
## 0.8-1.2 s after the regrip): the drop over [regrip - 0.6 s, regrip + 0.5 s], the undershoot below the
## settled level (the shaft reloading) and its crossings (15 rpm hysteresis) in the second after the regrip.
func _regrip_response(rows: Array) -> Dictionary:
    var at := -1
    for k in range(1,rows.size()):
        if rows[k][0] > 3.0 and rows[k][3] and not rows[k-1][3]:
            at = k
    if at < 0 or at+144 > rows.size():
        return {}
    var settled := 0.0
    var road := 0.0
    for k in range(at+96,at+144):
        settled += rows[k][1]/48.0
        road += rows[k][7]/48.0
    var pre := 0.0
    for k in range(maxi(0,at-72),at):
        pre = maxf(pre,rows[k][1])
    var lo: float = pre
    var lo_k := at
    var under := 0.0
    for k in range(maxi(0,at-72),at+60):
        if rows[k][1] < lo:
            lo = rows[k][1]
            lo_k = k
        if k >= at:
            under = maxf(under,settled-rows[k][1])
    var crossings := 0
    var last_sign := 0.0
    for k in range(at,at+120):
        var d1: float = rows[k][1]-settled
        if absf(d1) > 15.0:
            if last_sign != 0.0 and signf(d1) != last_sign:
                crossings += 1
            last_sign = signf(d1)
    return {"t":rows[at][0],"pre":pre,"drop":pre-lo,"drop_s":(lo_k-at)/120.0,"under":under,"crossings":crossings,
        "drive_slip":settled/maxf(road,1.0)-1.0}

func _regrip() -> void:
    for car in ["a86_kaiju","a86_kitsune"]:
        var r: Dictionary = _regrip_response(run(car,"regrip"))
        check(not r.is_empty(),car+": the power slide regrips at constant throttle and gear")
        if r.is_empty():
            continue
        check(r.drop > 300.0,car+": regrip pulls the crank down (%.0f rpm)" % r.drop)
        check(r.drive_slip > 0.0 and r.drive_slip < 0.08,car+": settles at a driving slip of a few %% (%.3f)" % r.drive_slip)
        check(r.under > 10.0 and r.crossings >= 1,car+": the compliant shaft reloads past the settled revs (%.0f rpm, %d crossings)" % [r.under,r.crossings])
        var rr: Dictionary = _regrip_response(run(car,"regrip",1,false))
        check(not rr.is_empty() and rr.drop > 300.0,car+": the rigid control also drops at regrip")
        check(not rr.is_empty() and rr.under < 0.5*r.under and rr.crossings == 0,car+": the rigid control reloads without the shaft's undershoot (%.0f vs %.0f rpm)" % [rr.get("under",0.0),r.under])
        note("%s regrip @%.2f s: %.0f rpm, -%.0f rpm, settles %.1f %% above the road revs, reload undershoot %.0f rpm, %d crossings/s; rigid: -%.0f rpm, undershoot %.0f rpm, %d crossings" % [car,r.t,r.pre,r.drop,100.0*r.drive_slip,r.under,r.crossings,rr.get("drop",0.0),rr.get("under",0.0),rr.get("crossings",0)])

func _limiter() -> void:
    for car in ["a86_kaiju","a86_kitsune","e30_blessed","lada_13b","lada_n20","ryu32_v8"]:
        var rows: Array = run(car,"limiter_free")
        var lim: float = float(CARS.engine(SC.VARIANT_OF[car]).get("limit_rpm",7000.0))
        var ups := 0
        var t0 := -1.0
        var t1 := 0.0
        var hi := 0.0
        var lo := 1e9
        for k in range(1,rows.size()):
            if rows[k][0] > 1.2 and rows[k][0] < 3.0:
                hi = maxf(hi,rows[k][1])
                lo = minf(lo,rows[k][1])
                if rows[k][10] and not rows[k-1][10]:
                    ups += 1
                    if t0 < 0.0:
                        t0 = rows[k][0]
                    t1 = rows[k][0]
        var hz: float = float(ups-1)/maxf(t1-t0,0.01) if ups > 1 else 0.0
        if CARS.engine(SC.VARIANT_OF[car]).has("limit_rpm") and PROF.POWERTRAIN[car].get("limiter",{}).get("strategy","") == "soft":
            hz = 0.0   # the soft limiter trims fuel continuously: no bounce to count
        check(hi < lim*1.04,"%s: limiter holds the revs (%.0f / %.0f)" % [car,hi,lim])
        check(hi > lim*0.96,"%s: free rev reaches the limiter (%.0f / %.0f)" % [car,hi,lim])
        note("%s limiter (free rev, %s): %.1f bounces/s in the 120 Hz trace, %.0f-%.0f rpm" % [car,PROF.POWERTRAIN[car].get("limiter",{}).get("strategy","fuel_hard"),hz,lo,hi])

func _start() -> void:
    for car in ["a86_kaiju","a86_kitsune","e30_blessed","lada_13b","lada_n20","ryu32_v8"]:
        var idle: float = float(CARS.engine(SC.VARIANT_OF[car]).get("idle_rpm",900.0))
        var rows: Array = run(car,"start_idle")
        var flare := 0.0
        var low := 1e9
        var settle := -1.0
        for k in range(rows.size()):
            var t: float = rows[k][0]
            if t >= 0.8:
                flare = maxf(flare,rows[k][1])
            if t >= 1.4:
                low = minf(low,rows[k][1])
            if settle < 0.0 and t >= 1.15:
                var ok := true
                for j in range(k,mini(k+60,rows.size())):
                    ok = ok and absf(rows[j][1]-idle) < idle*0.06
                if ok and k+60 <= rows.size():
                    settle = t
        check(flare > idle*1.1,"%s: start flare above idle (%.0f)" % [car,flare])
        check(low > idle*0.75,"%s: no stall dip after the flare (%.0f)" % [car,low])
        check(settle > 0.0 and settle < 4.0,"%s: settles to idle (at %.2f s)" % [car,settle])
        var g: Array = run(car,"start_gas")
        var run_low := 1e9
        var peak := 0.0
        for r in g:
            if r[0] > 1.2 and r[0] < 3.5:
                run_low = minf(run_low,r[1])
            peak = maxf(peak,r[1])
        check(run_low > idle*0.9,"%s: held-gas start catches and keeps running (min %.0f)" % [car,run_low])
        note("%s start: flare %.0f, settled at %.2f s, held-gas start min %.0f / peak %.0f rpm" % [car,flare,settle,run_low,peak])

func _blips() -> void:
    for car in ["a86_kaiju","a86_kitsune"]:
        var rows: Array = run(car,"blips")
        var peaks := []
        for w in [[0.6,1.5],[1.6,2.7],[2.8,4.3],[4.4,6.2]]:
            var pk := 0.0
            for r in rows:
                if r[0] >= w[0] and r[0] < w[1]:
                    pk = maxf(pk,r[1])
            peaks.append(pk)
        check(peaks[0] < peaks[1] and peaks[1] < peaks[2],car+": a longer blip revs higher %s" % [peaks])
        check(peaks[0] > 1500.0,car+": a 0.12 s blip moves the crank (%.0f)" % peaks[0])
        note("%s blips 0.12/0.3/0.6/1.8 s: peaks %s rpm" % [car,peaks.map(func(x): return roundi(x))])

func _determinism() -> void:
    var a: Array = run("a86_kaiju","start_idle",3)
    var b: Array = run("a86_kaiju","start_idle",3)
    var c: Array = run("a86_kaiju","start_idle",4)
    var same := true
    var diff := false
    for k in range(a.size()):
        same = same and a[k][11] == b[k][11]
        diff = diff or a[k][11] != c[k][11]
    check(same,"same seed, same run")
    check(diff,"another seed, another combustion scatter")

## One-way: capturing the telemetry never changes the drive model.
func _one_way() -> void:
    var model := NitroDriveModel.new()
    CARS.configure_model(model,"a86_kaiju")
    model.reset(Vector2.ZERO,0.0)
    for k in range(200):
        model.step(1.0/240.0,0.4,1.0,0.0,0.0)
    var before := [model.position,model.velocity,model.heading,model.yaw_rate,model.drift_angle]
    var p: PT = make("a86_kaiju")
    for k in range(10):
        p.step(Tel.capture(model,1.0,0.0,0.0,false),1.0/120.0)
    var after := [model.position,model.velocity,model.heading,model.yaw_rate,model.drift_angle]
    check(before == after,"the powertrain only reads the drive model")

func _cost() -> void:
    var p: PT = make("a86_kaiju")
    var tel: PackedFloat32Array = Tel.blank()
    tel[Tel.V_FWD] = 20.0
    tel[Tel.GAS] = 1.0
    tel[Tel.REAR_TRACTION] = 1.0
    tel[Tel.VALID] = 1.0
    var t0: int = Time.get_ticks_usec()
    for k in range(1200):
        p.step(tel,1.0/120.0)
        while p.queued() > 0:
            p.pop_firing()
    var us: float = float(Time.get_ticks_usec()-t0)/1200.0
    note("powertrain step (8 substeps) %.1f us per 120 Hz tick on this desktop" % us)
    check(us < 1500.0,"powertrain cost per tick %.0f us" % us)
