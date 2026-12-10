extends RefCounted
## OPUS 2.1 profiles: the OPUS 2.0 acoustic patches unchanged + per-car powertrain data.
## The comparison applies PATCHES[car] to the engine block it hands the voice (as for OPUS 2.0);
## "opus21_car" tells the voice which car JSON holds the torque table, mass and handling.
const Opus20 = preload("res://scripts/audio/variants/opus/profiles.gd")

static func patches() -> Dictionary:
    var out: Dictionary = Opus20.PATCHES.duplicate(true)
    for car in POWERTRAIN:
        var p: Dictionary = out.get(car,{})
        p["opus21_car"] = car
        out[car] = p
    return out

static func settings_for(profile: Dictionary, car_key: String) -> Dictionary:
    var settings: Dictionary = profile.duplicate(true)
    var patch: Dictionary = patches().get(car_key,{"opus21_car":car_key})
    for key in patch:
        if patch[key] == null:
            settings.erase(key)
        else:
            settings[key] = patch[key]
    if not settings.has("opus21_car"):
        settings["opus21_car"] = car_key
    return settings

## Per-car powertrain data (see opus21_params.gd for the sections). Values marked "est." are
## sound-design / engineering estimates, not measured car data. Car facts (torque table, ratios,
## limiter, boost, spool) come from the car JSONs and are not repeated here.
const POWERTRAIN := {
    "a86_kaiju": {
        "_why": "1UZ-FE turbo V8: heavy crank and a street flywheel (est. 0.08 + 0.13 kg m2); twin-plate clutch; spark-cut limiter (crackle build); fast drift-box shifts (est.).",
        "engine": {"displacement_cc": 3969.0, "crank_inertia_kgm2": 0.08},
        "flywheel": {"inertia_kgm2": 0.13},
        "cams": {"overlap": 0.35},
        "turbo": {"onset_rpm": 2400.0, "full_rpm": 4000.0},
        "gearbox": {"shift_s": 0.20},
        "clutch": {"capacity_x_peak": 1.5, "launch_rpm": 3800.0},
        "differential": {"lock": 0.75},
        "driveline": {"shuffle_hz_2nd": 3.6, "backlash_deg": 1.2},
        "limiter": {"strategy": "spark_hard", "hysteresis_rpm": 160.0},
    },
    "a86_kitsune": {
        "_why": "3S-GE turbo I4: light crank + lightened flywheel (est. 0.05 + 0.07); revs freely; fuel-cut limiter; quick shifts (est.).",
        "engine": {"displacement_cc": 1998.0, "crank_inertia_kgm2": 0.05},
        "flywheel": {"inertia_kgm2": 0.07},
        "cams": {"overlap": 0.45},
        "turbo": {"onset_rpm": 2600.0, "full_rpm": 4300.0},
        "gearbox": {"shift_s": 0.18},
        "clutch": {"capacity_x_peak": 1.5, "launch_rpm": 4200.0},
        "differential": {"lock": 0.7},
        "driveline": {"shuffle_hz_2nd": 4.4, "backlash_deg": 1.0},
        "limiter": {"strategy": "fuel_hard", "hysteresis_rpm": 180.0},
    },
    "e30_blessed": {
        "_why": "M52 I6 NA: smooth six, dual-mass-like flywheel (est. 0.06 + 0.11); BMW soft limiter and overrun fuel cut; slower H-pattern shifts (est.).",
        "engine": {"displacement_cc": 2793.0, "crank_inertia_kgm2": 0.06, "dfco": true},
        "flywheel": {"inertia_kgm2": 0.11},
        "cams": {"overlap": 0.25},
        "gearbox": {"shift_s": 0.30},
        "clutch": {"launch_rpm": 3000.0},
        "differential": {"lock": 0.5},
        "driveline": {"shuffle_hz_2nd": 3.8, "backlash_deg": 1.4},
        "limiter": {"strategy": "soft", "soft_band_rpm": 220.0},
    },
    "lada_13b": {
        "_why": "13B rotary (equivalent 2 x 1308 cc four-stroke): light eccentric shaft + flywheel (est. 0.03 + 0.06), revs very fast; spark-cut limiter pops; ITB intake fills at once (est.).",
        "engine": {"displacement_cc": 2616.0, "crank_inertia_kgm2": 0.03, "friction_bar": [0.5,0.12,0.04]},
        "flywheel": {"inertia_kgm2": 0.06},
        "cams": {"overlap": 0.6},
        "intake": {"itb": true},
        "gearbox": {"shift_s": 0.22},
        "clutch": {"launch_rpm": 4500.0},
        "driveline": {"shuffle_hz_2nd": 4.2},
        "limiter": {"strategy": "spark_hard", "hysteresis_rpm": 200.0},
    },
    "lada_n20": {
        "_why": "N20 turbo I4: twin-scroll turbo on boost from ~1250 rpm (the table: 340 Nm at 1250); modern soft limiter and overrun fuel cut (est.).",
        "engine": {"displacement_cc": 1997.0, "crank_inertia_kgm2": 0.05, "dfco": true},
        "flywheel": {"inertia_kgm2": 0.08},
        "turbo": {"onset_rpm": 1000.0, "full_rpm": 1600.0},
        "gearbox": {"shift_s": 0.28},
        "clutch": {"launch_rpm": 2800.0},
        "differential": {"lock": 0.4},
        "limiter": {"strategy": "soft", "soft_band_rpm": 200.0},
    },
    "ryu32_v8": {
        "_why": "4.0 V8 with individual throttle bodies: light race flywheel (est. 0.07 + 0.07), instant intake response; fuel-cut limiter (est.).",
        "engine": {"displacement_cc": 4000.0, "crank_inertia_kgm2": 0.07},
        "flywheel": {"inertia_kgm2": 0.07},
        "cams": {"overlap": 0.55},
        "intake": {"itb": true},
        "gearbox": {"shift_s": 0.25},
        "clutch": {"capacity_x_peak": 1.5, "launch_rpm": 3600.0},
        "differential": {"lock": 0.8},
        "driveline": {"shuffle_hz_2nd": 3.8, "backlash_deg": 1.2},
        "limiter": {"strategy": "fuel_hard", "hysteresis_rpm": 150.0},
    },
    "lada_baseline": {
        "_why": "Lada I4 with ITB (the approved baseline car): ordinary flywheel (est. 0.05 + 0.08).",
        "engine": {"displacement_cc": 1600.0},
        "flywheel": {"inertia_kgm2": 0.08},
        "intake": {"itb": true},
        "gearbox": {"shift_s": 0.30},
    },
}
