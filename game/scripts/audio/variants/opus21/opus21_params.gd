extends RefCounted
## OPUS Engine System 2.1 - per-car powertrain data and the build into NitroPowertrain parameters.
##
## Data architecture (ready for future tuning; no tuning UI in this task). Each car may override any
## field of DEFAULTS in opus21_profiles.gd POWERTRAIN[car]. Sections:
##   engine       displacement, crank inertia, friction (FMEP), combustion scatter, idle control,
##                start air, overrun fuel cut
##   flywheel     inertia (added to the crank)
##   cams         overlap 0..1 (residual gas: more idle scatter)
##   turbo        boost onset / full-boost revs (boost and spool come from the car's engine block)
##   intake       manifold filling (crank revolutions), throttle actuator, individual throttle bodies
##   exhaust      back pressure (pumping); the acoustic exhaust stays in the synth profile
##   gearbox      shift time, rev matching, shift points, input / output inertia
##   clutch       capacity (x peak torque), engage / release time, launch revs
##   differential lock 0..1 (open diff: the unloaded inner wheel limits the drive in a slide)
##   driveline    shuffle frequency in 2nd gear, damping ratio, backlash, wheel inertia, tyre radius
##   limiter      strategy (fuel_hard, spark_hard, soft), hysteresis, soft band
##   tyre         sliding / peak force, capacity margin on a straight, peak longitudinal slip (linear tyre)
##   starter      compression speed swing while cranking
## Car facts used as they are: cylinders, idle / limit / gear-end revs, gear_top_kmh, turbo boost and
## spool (engine block), WOT torque table and mass (real_power), drive / brake acceleration (handling).
## The gear ratios are the car's own: overall ratio = gear-end revs / wheel speed at gear_top_kmh.

const RAD_PER_RPM: float = TAU/60.0

const DEFAULTS := {
    "engine": {"displacement_cc": 2000.0, "crank_inertia_kgm2": 0.05, "friction_bar": [0.6,0.15,0.05],
        "cov_idle": 0.025, "cov_load": 0.006, "idle_kp": 3.0, "idle_ki": 6.0, "start_air": 1.6, "start_air_s": 1.2,
        "dfco": false, "dfco_on_x_idle": 1.8, "dfco_off_x_idle": 1.3},
    "flywheel": {"inertia_kgm2": 0.07},
    "cams": {"overlap": 0.3},
    "turbo": {"onset_rpm": 2200.0, "full_rpm": 4200.0},
    "intake": {"manifold_revs": 1.5, "throttle_tau_s": 0.03, "itb": false},
    "exhaust": {"backpressure_bar": 0.0},
    "gearbox": {"shift_s": 0.25, "rev_match": true, "flat_shift": false, "light_upshift": 0.45,
        "down_light": 0.30, "down_full": 0.50, "limiter_upshift_s": 0.45,
        "input_inertia_kgm2": 0.015, "output_inertia_kgm2": 0.05},
    "clutch": {"capacity_x_peak": 1.4, "engage_s": 0.12, "release_s": 0.05, "launch_rpm": 3500.0},
    "differential": {"lock": 0.6},
    "driveline": {"shuffle_hz_2nd": 4.0, "damping_ratio": 0.12, "backlash_deg": 1.0,
        "wheel_inertia_kgm2": 2.2, "tyre_radius_m": 0.31},
    "limiter": {"strategy": "fuel_hard", "hysteresis_rpm": 150.0, "soft_band_rpm": 250.0},
    "tyre": {"slide_ratio": 0.8, "margin": 1.15, "peak_slip": 0.08},
    "starter": {"compression_swing": 0.25},
}

## Deep merge: override wins; dictionaries merge, everything else replaces.
static func merged(base: Dictionary, over: Dictionary) -> Dictionary:
    var out: Dictionary = base.duplicate(true)
    for k in over:
        if str(k).begins_with("_"):
            continue
        if out.has(k) and out[k] is Dictionary and over[k] is Dictionary:
            out[k] = merged(out[k],over[k])
        else:
            out[k] = over[k]
    return out

static func car_json(car_key: String) -> Dictionary:
    var path: String = "res://cars/%s.json" % car_key
    if car_key == "" or not FileAccess.file_exists(path):
        return {}
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return raw if raw is Dictionary else {}

## Flat NitroPowertrain parameters for a car: engine block (as the synth received it), the car's
## JSON (torque table, mass, handling) and the per-car powertrain data.
static func build(engine: Dictionary, car: Dictionary, data: Dictionary) -> Dictionary:
    var d: Dictionary = merged(DEFAULTS,data)
    var rp: Dictionary = car.get("real_power",{})
    var hd: Dictionary = car.get("handling",{})
    var p := {}
    var cyl: int = int(engine.get("cylinders",4))
    var idle: float = float(engine.get("idle_rpm",900.0))
    var limit: float = float(engine.get("limit_rpm",7000.0))
    var gear_end: float = float(engine.get("gear_end_rpm",limit-300.0))
    p["n_cyl"] = cyl
    p["vd_m3"] = float(d.engine.displacement_cc)*1e-6
    p["j_e"] = float(d.engine.crank_inertia_kgm2)+float(d.flywheel.inertia_kgm2)
    p["j_in"] = float(d.gearbox.input_inertia_kgm2)
    p["j_out"] = float(d.gearbox.output_inertia_kgm2)
    p["j_w"] = float(d.driveline.wheel_inertia_kgm2)
    var r_w: float = float(d.driveline.tyre_radius_m)
    p["r_w"] = r_w
    # Overall ratios from the car's own gear table.
    var tops: Array = engine.get("gear_top_kmh",[48.0,82.0,116.0,150.0,195.0])
    var ratios := PackedFloat32Array()
    for top in tops:
        ratios.append(gear_end*RAD_PER_RPM/(float(top)/3.6/r_w))
    p["ratios"] = ratios
    # WOT torque table (brake torque).
    var tr := PackedFloat32Array()
    var tn := PackedFloat32Array()
    var tmax: float = 1.0
    for pt in rp.get("torque_table",[]):
        tr.append(float(pt[0]))
        tn.append(float(pt[1]))
        tmax = maxf(tmax,float(pt[1]))
    if tr.is_empty():
        tr = PackedFloat32Array([idle,limit])
        tn = PackedFloat32Array([120.0,120.0])
        tmax = 120.0
    p["t_rpm"] = tr
    p["t_nm"] = tn
    p["w_idle"] = idle*RAD_PER_RPM
    p["w_lim"] = limit*RAD_PER_RPM
    p["w_lim_hyst"] = float(d.limiter.hysteresis_rpm)*RAD_PER_RPM
    p["lim_soft_band"] = float(d.limiter.soft_band_rpm)*RAD_PER_RPM
    p["lim_strategy"] = {"fuel_hard":0,"spark_hard":1,"soft":2}.get(str(d.limiter.strategy),0)
    var fr: Array = d.engine.friction_bar
    p["fmep"] = Vector3(float(fr[0])+float(d.exhaust.backpressure_bar),float(fr[1]),float(fr[2]))
    var turbo: Dictionary = engine.get("turbo",{})
    p["boost_bar"] = float(turbo.get("boost_bar",1.0 if turbo.has("spool_seconds") else 0.0)) if not turbo.is_empty() else 0.0
    p["spool_s"] = float(turbo.get("spool_seconds",0.6))
    p["w_spool_on"] = float(d.turbo.onset_rpm)*RAD_PER_RPM
    p["w_spool_full"] = float(d.turbo.full_rpm)*RAD_PER_RPM
    p["man_revs"] = float(d.intake.manifold_revs)*(0.4 if bool(d.intake.itb) else 1.0)
    p["etc_tau"] = float(d.intake.throttle_tau_s)
    p["idle_kp"] = float(d.engine.idle_kp)
    p["idle_ki"] = float(d.engine.idle_ki)
    p["start_air"] = float(d.engine.start_air)
    p["start_air_s"] = float(d.engine.start_air_s)
    p["cov_idle"] = float(d.engine.cov_idle)*lerpf(0.7,1.6,clampf(float(d.cams.overlap),0.0,1.0))
    p["cov_load"] = float(d.engine.cov_load)
    p["dfco"] = bool(d.engine.dfco)
    p["w_dfco_on"] = idle*float(d.engine.dfco_on_x_idle)*RAD_PER_RPM
    p["w_dfco_off"] = idle*float(d.engine.dfco_off_x_idle)*RAD_PER_RPM
    p["clutch_cap"] = tmax*float(d.clutch.capacity_x_peak)
    p["clutch_engage_s"] = float(d.clutch.engage_s)
    p["clutch_release_s"] = float(d.clutch.release_s)
    p["w_launch_lo"] = idle*1.3*RAD_PER_RPM
    p["w_launch_hi"] = maxf(float(d.clutch.launch_rpm),idle*2.0)*RAD_PER_RPM
    p["w_shift_up"] = gear_end*RAD_PER_RPM
    p["shift_light"] = float(d.gearbox.light_upshift)
    p["down_light"] = float(d.gearbox.down_light)
    p["down_full"] = float(d.gearbox.down_full)
    p["shift_s"] = float(d.gearbox.shift_s)
    p["rev_match"] = bool(d.gearbox.rev_match)
    p["flat_shift"] = bool(d.gearbox.flat_shift)
    p["limiter_upshift_s"] = float(d.gearbox.limiter_upshift_s)
    p["slide_ratio"] = float(d.tyre.slide_ratio)
    p["peak_slip"] = float(d.tyre.peak_slip)
    p["tyre_margin"] = float(d.tyre.margin)*lerpf(0.75,1.0,clampf(float(d.differential.lock),0.0,1.0))
    p["mass_kg"] = float(rp.get("mass_kg",1150.0))
    p["drive_accel"] = float(hd.get("drive_accel",11.8))
    p["brake_accel"] = float(hd.get("brake_accel",17.0))
    # Driveline stiffness / damping from the shuffle frequency in 2nd gear (engine inertia on the shaft).
    var i2: float = ratios[mini(1,ratios.size()-1)]
    var j_c2: float = p.j_e*i2*i2+p.j_in*i2*i2+p.j_out
    var wn: float = TAU*float(d.driveline.shuffle_hz_2nd)
    p["k_shaft"] = j_c2*wn*wn
    p["c_shaft"] = 2.0*float(d.driveline.damping_ratio)*sqrt(p.k_shaft*j_c2)
    p["lash"] = deg_to_rad(float(d.driveline.backlash_deg))*0.5
    # Starter: free speed 1.8 x cranking speed, stall torque that holds the car's cranking speed
    # against friction, pumping and compression losses (+30 %).
    var crank_rpm: float = float(engine.get("start",{}).get("crank_rpm",engine.get("crank_rpm",200.0)))
    var w_c: float = crank_rpm*RAD_PER_RPM
    p["w_crank"] = w_c
    p["w_st_free"] = w_c*1.8
    var k_v: float = p.vd_m3/(4.0*PI)*100000.0
    var kk: float = crank_rpm/1000.0
    var t_need: float = ((p.fmep.x+p.fmep.y*kk+p.fmep.z*kk*kk)*k_v+0.5*k_v)*1.3
    p["t_st0"] = t_need/(1.0-1.0/1.8)
    # Compression strokes: the torque amplitude that swings the crank speed by the given share.
    var interval: float = 4.0*PI/float(maxi(cyl,1))
    p["comp_a"] = float(d.starter.compression_swing)*PI*p.j_e*w_c*w_c/interval
    return p
