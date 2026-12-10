extends "res://scripts/audio/engine_synth.gd"
## The same event clock and exhaust process compression, ignition and RUN.
const OpusProfiles = preload("res://scripts/audio/variants/opus/profiles.gd")
const StarterMotor = preload("res://scripts/audio/variants/hybrid/starter_motor.gd")
const FullRange = preload("res://scripts/audio/full_range_acoustics.gd")
const Pressure = preload("res://scripts/audio/variants/astra/astra_blowdown.gd")

# Foundation, upper exhaust, intake, compressor. The underlying layout,
# firing order, resonator frequencies and geometry come from the car.
const TONAL_BALANCE := {
    "a86_kaiju": Vector4(1.32,0.58,0.86,0.36),
    "a86_kitsune": Vector4(1.07,0.76,1.06,0.63),
    "ryu32_v8": Vector4(1.19,0.66,1.10,1.0),
    "e30_blessed": Vector4(1.12,0.68,0.96,1.0),
    "lada_13b": Vector4(1.10,0.78,1.23,1.0),
}
enum Phase { OFF, CRANK, CATCH, RUN }
var _starter_profile: Dictionary
var _phase := Phase.RUN
var _start_rpm := 0.0
var _catch_rpm := 0.0
var _charge := 1.0
var _breath := 1.0
var _rotary := false

func configure(profile: Dictionary, car_key: String) -> void:
    apply_profile(profile)
    _hybrid_balance = TONAL_BALANCE.get(car_key,Vector4(1.10,0.74,1.0,0.65))
    _rotary = layout.contains("ROTARY")
    if _rotary:
        _hybrid_port = Pressure.new()
        _hybrid_port.full_range = true
        # Keep the short asymmetry measured in the previous 13B audition.
        bank_lag_m = 0.08
        _compute_coefs()
    _starter_profile = profile.get("start",{}).duplicate()
    var patch: Dictionary = OpusProfiles.PATCHES.get(car_key,{})
    if patch.has("start"):
        _starter_profile = patch["start"].duplicate() if patch["start"] != null else {}

func reset_state() -> void:
    super.reset_state()
    _hybrid_motor = null
    _phase = Phase.RUN
    _charge = 1.0
    _hybrid_overrun = 0.0
    _hybrid_cycles = 0
    if _hybrid_port != null:
        _hybrid_port.reset()

## Called after the host has supplied the operating point. DYNAMICS uses
## the existing shared crank from zero speed through idle and beyond.
func drive_start(phase: int, progress: float, dt: float, dynamics: bool, ignited: bool) -> void:
    var crank := float(_starter_profile.get("crank_rpm",180.0 if cylinders >= 8 else 200.0))
    if phase == Phase.CRANK and _phase != Phase.CRANK:
        _hybrid_motor = StarterMotor.new()
        _hybrid_motor.configure(_starter_profile,cylinders,_rotary,master)
        _breath = _hybrid_motor.breath
        _start_rpm = 0.0
    if phase == Phase.CATCH and _phase != Phase.CATCH:
        _catch_rpm = _start_rpm if _phase == Phase.CRANK else crank
    _phase = phase
    _charge = 1.0
    match phase:
        Phase.OFF:
            rpm = 0.0
            load = 0.0
        Phase.CRANK:
            if not dynamics:
                _start_rpm = lerpf(_start_rpm,crank * lerpf(0.94,1.0,progress),1.0-exp(-26.0*dt))
                rpm = _start_rpm
            _charge = _breath * lerpf(0.11,0.22,smoothstep(0.68,1.0,progress))
            load = 0.0
        Phase.CATCH:
            if not dynamics:
                var spin_up := smoothstep(0.0,0.60,progress)
                var fast_idle := smoothstep(0.14,0.52,progress) * (1.0-smoothstep(0.56,1.0,progress))
                var flare := idle_rpm * (0.11 if _rotary else 0.14) * (1.0-load)
                rpm = lerpf(_catch_rpm,rpm,spin_up) + flare * fast_idle
            var catching := smoothstep(0.0,0.38,progress)
            _charge = lerpf(0.24*_breath,1.0,catching) if ignited else 0.22*_breath
            load *= smoothstep(0.0,0.72,progress)
            if _hybrid_motor != null:
                if ignited and (dynamics or progress > 0.04):
                    _hybrid_motor.release = true
                if _hybrid_motor.disengaged():
                    _hybrid_motor = null
        Phase.RUN:
            _hybrid_motor = null
            return
    target_rpm = rpm
    boost = 0.0
    afterfire = 0.0
    _cut_timer = 0.0

func _fire() -> float:
    var slot := _slot
    var energy := super._fire()
    if _rotary:
        energy *= FullRange.rotary_strength(slot,rpm,idle_rpm,load)
        _mech_kick = 0.0
    else:
        # A small, firing-locked case impulse as in ASTRA's mechanical path.
        # Air-only cut events barely excite the housing.
        _mech_kick *= lerpf(0.44,0.83,clampf(energy,0,1))
    return energy * _charge

func render(frames: int) -> PackedVector2Array:
    if _phase != Phase.OFF:
        return super.render(frames)
    var silence := PackedVector2Array()
    silence.resize(frames)
    clear_stems(frames)
    return silence
