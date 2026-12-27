extends RefCounted
## Audio estimates. The catalogue supplies torque curves, wheel radius and the
## speed at the top of each gear; overrides can be stored in engine.system21.
const Frozen = preload("res://scripts/audio/variants/astra/profiles.gd")
const TUNES := {
    "a86_kaiju":[0.28,0.074,0.14,180.0,4300.0,17.0,980.0],
    "a86_kitsune":[0.17,0.055,0.15,245.0,3000.0,12.0,635.0],
    "lada_13b":[0.13,0.044,0.23,310.0,2400.0,9.0,340.0],
    "lada_n20":[0.21,0.080,0.24,165.0,2900.0,14.0,565.0],
    "ryu32_v8":[0.26,0.052,0.21,185.0,3800.0,16.0,610.0],
    "e30_blessed":[0.22,0.076,0.25,175.0,2850.0,13.0,410.0],
}
static func tuning(car: Dictionary, key: String) -> Dictionary:
    var p: Array = TUNES.get(key,TUNES.e30_blessed)
    var tune := {"inertia":p[0],"fill_seconds":p[1],"shift_seconds":p[2],
        "release_band":p[3],"stiffness":p[4],"damping":p[5],"clutch_capacity":p[6],
        "radius":car.get("model",{}).get("wheel_radius_rear_m",0.31)}
    if key.begins_with("a86_"):
        tune.ratios = [2.92,2.11,1.67,1.38,1.17,1.0]
    tune.merge(car.engine.get("system21",{}),true)
    return tune

static func acoustic_profile(engine: Dictionary, key: String) -> Dictionary:
    var settings := engine.duplicate(true)
    var patch: Dictionary = Frozen.PATCHES.get(key,{})
    for field in patch:
        if patch[field] == null:
            settings.erase(field)
        else:
            settings[field] = patch[field]
    return settings
