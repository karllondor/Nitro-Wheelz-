extends "res://scripts/audio/engine_synth.gd"
## STOCK pipe and bank clock. A temporary OPUS voice owns only CRANK/CATCH,
## and transfers the firing cursor to this renderer before RUN.
const Opus = preload("res://scripts/audio/variants/opus/engine_synth.gd")
const OpusProfiles = preload("res://scripts/audio/variants/opus/profiles.gd")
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
const START_HANDOFF_FRAMES := 132 # 6 ms, one renderer at a time

var _starter: Opus
var _starter_profile: Dictionary
var _last_start_sample := Vector2.ZERO
var _handoff := Vector2.ZERO
var _handoff_frames := 0
var _needs_handoff := false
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
    _starter_profile = profile.duplicate(true)
    var patch: Dictionary = OpusProfiles.PATCHES.get(car_key,{})
    for key in patch:
        if patch[key] == null:
            _starter_profile.erase(key)
        else:
            _starter_profile[key] = patch[key]

func reset_state() -> void:
    super.reset_state()
    _starter = null
    _handoff_frames = 0
    _needs_handoff = false
    _hybrid_overrun = 0.0
    _hybrid_cycles = 0
    if _hybrid_port != null:
        _hybrid_port.reset()

func set_engine_phase(phase: int, progress: float) -> void:
    if phase < Opus.PH_RUN:
        if _starter == null:
            _starter = Opus.new()
            _starter.apply_profile(_starter_profile)
            _starter.full_range_acoustics = true
        _starter.set_engine_phase(phase,progress)
    elif _starter != null:
        # Both voices use four pi radians per cycle and the same firing slots.
        _cycle = _starter._cycle
        _next_fire = _starter._next_fire
        _slot = _starter._slot
        _jit_prev = _starter._jit_prev
        rpm = _starter.rpm
        target_rpm = rpm
        load = _starter.load
        _starter = null
        _needs_handoff = true

func set_state(speed_kmh: float, gas: float, slip: float, dt: float) -> void:
    if _starter == null:
        super.set_state(speed_kmh,gas,slip,dt)
    else:
        _starter.set_state(speed_kmh,gas,slip,dt)
        rpm = _starter.rpm
        target_rpm = _starter.target_rpm
        load = _starter.load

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
    return energy

func render(frames: int) -> PackedVector2Array:
    if _starter != null:
        _starter.engine_gain = engine_gain
        _starter.tyre_gain = tyre_gain
        _starter.fx_gain = fx_gain
        var start_audio := _starter.render(frames)
        if not start_audio.is_empty():
            _last_start_sample = start_audio[-1]
        return start_audio
    var pcm := super.render(frames)
    if _needs_handoff and not pcm.is_empty():
        # Remove the initial sample discontinuity with a short residual.
        # No preceding voice is active under the first running impulses.
        _handoff = _last_start_sample-pcm[0]
        _handoff_frames = START_HANDOFF_FRAMES
        _needs_handoff = false
    var n := mini(_handoff_frames,frames)
    for i in n:
        pcm[i] = (pcm[i]+_handoff*float(_handoff_frames)/START_HANDOFF_FRAMES).clamp(Vector2(-0.99,-0.99),Vector2(0.99,0.99))
        _handoff_frames -= 1
    return pcm
