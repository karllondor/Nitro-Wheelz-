extends RefCounted
## OPUS Engine System 2.1 - adapter for the Developer Quick Panel comparison (engine_comparison.gd).
##
## The comparison creates and drives the voice only through this file, so the shared panel files need one
## small, generic hook per concern (docs/dev/integration/OPUS21_INTEGRATION.md):
##   create(profile, car_key)  the voice for the race's car, with the OPUS 2.1 per-car patch applied
##   drive(voice, dynamics, telemetry, speed, gas, slip, dt)
##                             one physics tick. Returns true when the voice computed its own drive state
##                             (DYNAMICS): the comparison must then NOT copy the QA synth's revs / load / gear.
##   trace_row(telemetry) / telemetry_from_row(row, at)
##                             the telemetry appended to a recorded trace row (compatible: old rows are shorter)
## Any voice with set_dynamics() and set_telemetry() (ASTRA 2.1 may provide the same pair) can use the same hooks.
const Voice = preload("res://scripts/audio/variants/opus21/opus21_engine_synth.gd")
const Profiles = preload("res://scripts/audio/variants/opus21/profiles.gd")
const Tel = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")

const ID := "OPUS21"
const LABEL := "OPUS 2.1"
## Telemetry fields appended to engine_comparison.Field, in this order, after its last legacy field.
const TRACE_FIELDS: PackedStringArray = ["TEL_V_FWD","TEL_SPEED","TEL_GAS","TEL_BRAKE","TEL_HANDBRAKE",
    "TEL_REAR_TRACTION","TEL_REAR_LAT_USE","TEL_SLIDING","TEL_OFFROAD","TEL_VALID"]

static func create(profile: Dictionary, car_key: String):
    var settings: Dictionary = profile.duplicate(true)
    var patch: Dictionary = Profiles.patches().get(car_key,{"opus21_car":car_key})
    for key in patch:
        if patch[key] == null:
            settings.erase(key)
        else:
            settings[key] = patch[key]
    if not settings.has("opus21_car"):
        settings["opus21_car"] = car_key
    var v := Voice.new()
    v.apply_profile(settings)
    return v

static func drive(voice, dynamics: bool, telemetry: PackedFloat32Array, speed: float, gas: float, slip: float, dt: float) -> bool:
    voice.set_dynamics(dynamics)
    if dynamics:
        voice.set_telemetry(telemetry)
    voice.set_state(speed,gas,slip,dt)
    return dynamics

static func trace_row(telemetry: PackedFloat32Array) -> PackedFloat64Array:
    var out := PackedFloat64Array()
    out.resize(Tel.SIZE)
    for i in range(mini(Tel.SIZE,telemetry.size())):
        out[i] = telemetry[i]
    return out

## Telemetry stored in a trace row from index `at` on; an empty frame (VALID = 0) for legacy rows.
static func telemetry_from_row(row: PackedFloat64Array, at: int) -> PackedFloat32Array:
    if row.size() < at+Tel.SIZE:
        return PackedFloat32Array()
    var tel := PackedFloat32Array()
    tel.resize(Tel.SIZE)
    for i in range(Tel.SIZE):
        tel[i] = row[at+i]
    return tel
