extends RefCounted
## OPUS gear mesh, whirr, tooth hits and housing. The only input phase is
## the HYBRID shaft angle. Compression and ignition go through its exhaust.
const Opus = preload("res://scripts/audio/variants/opus/engine_synth.gd")
const Rate = Opus.SAMPLE_RATE
const WHIRR_R := exp(-PI * Opus.STARTER_WHIRR_BW / Rate)
const WHIRR_W := TAU * Opus.STARTER_WHIRR_HZ / Rate
const WHIRR_G := (1.0 - WHIRR_R * WHIRR_R) * sin(WHIRR_W)
const WHIRR_HP := 1.0 - exp(-TAU * Opus.STARTER_WHIRR_HP / Rate)
const JITTER_K := 1.0 - exp(-TAU * Opus.MESH_JIT_HZ / Rate)
const TOOTH_DECAY := exp(-1.0 / (0.0006 * Rate))
const CLICK_DECAY := exp(-1.0 / (0.004 * Rate))

static var _mesh := PackedFloat32Array()
var crank_rpm := 200.0
var breath := 1.0
var _starter_hz := 52.0
var _ring_teeth := 120.0
var _mesh_inc := 0.0
var _compression := 0.0
var _level := 0.0
var _whine := 0.0
var _stroke_count := 4
var _mesh_phase := 0.0
var _tooth_phase := 0.0
var _hum_phase := 0.0
var _mesh_jitter := 0.0
var _tooth_gain := 0.0
var _click := 1.0
var _click_lp := 0.0
var _pinion := true
var _brush_lp := 0.0
var _whirr_hp := 0.0
var _whirr_state := Vector2.ZERO
var _housing_low := Vector2.ZERO
var _housing_high := Vector2.ZERO
var _low_coeff := Opus._reso(1150.0,520.0)
var _high_coeff := Opus._reso(2700.0,1100.0)
var release := false
var _disengagement := 0.0

func configure(settings: Dictionary, cylinders: int, rotary: bool, master: float) -> void:
    if _mesh.is_empty():
        _mesh = Opus._build_mesh()
    crank_rpm = float(settings.get("crank_rpm",180.0 if cylinders >= 8 else 200.0))
    breath = float(settings.get("breath",1.0))
    _starter_hz = float(settings.get("starter_hz",52.0))
    _ring_teeth = float(settings.get("ring_teeth",120.0))
    _mesh_inc = float(settings.get("whine_hz",2400.0)) * 0.5 / Opus.MESH_TEETH / Rate
    _compression = minf(12.4 * float(settings.get("compression_dip",0.16)) / cylinders,0.26)
    _compression *= 0.65 if rotary else 1.0
    _stroke_count = cylinders
    _level = master * float(settings.get("starter_level",1.0))
    _whine = Opus.START_WHINE * float(settings.get("whine",1.0))

func disengaged() -> bool:
    return _disengagement >= 1.0

func sample(cycle: float, rpm: float, noise: float, grain: float) -> float:
    if release:
        _disengagement = minf(_disengagement + 1.0 / (0.045 * Rate),1.0)
    var disengagement := smoothstep(0.0,1.0,_disengagement)
    var stroke := fposmod(cycle * _stroke_count,1.0)
    var compression := smoothstep(0.04,0.2,stroke) * (1.0 - 0.8 * smoothstep(0.6,1.0,stroke))
    var ratio := lerpf(rpm / crank_rpm,1.35,disengagement)
    var swing := 1.0 + _compression * (2.0 * compression - 1.0) * (1.0 - disengagement)
    var motor_speed := clampf(ratio * swing,0.0,1.6)
    if _pinion and rpm >= crank_rpm * 0.65:
        _pinion = false
        _click = maxf(_click,0.7)
    _mesh_jitter = lerpf(_mesh_jitter,grain,JITTER_K)
    _mesh_phase = fposmod(_mesh_phase + _mesh_inc * motor_speed * (1.0 + Opus.MESH_JIT * _mesh_jitter),1.0)
    var x := _mesh_phase * Opus.MESH_N
    var i := int(x)
    var mesh := lerpf(_mesh[i],_mesh[i+1],x-i)
    _tooth_phase += crank_rpm * _ring_teeth * motor_speed / (60.0 * Rate)
    var tooth := 0.0
    if _tooth_phase >= 1.0:
        _tooth_phase -= 1.0
        tooth = 0.65 + 0.35 * noise
        _tooth_gain = tooth
    _hum_phase = fposmod(_hum_phase + _starter_hz * motor_speed / Rate,1.0)
    var low := tooth * _low_coeff.z + _low_coeff.x * _housing_low.x - _low_coeff.y * _housing_low.y
    var high := tooth * _high_coeff.z + _high_coeff.x * _housing_high.x - _high_coeff.y * _housing_high.y
    _housing_low = Vector2(low,_housing_low.x)
    _housing_high = Vector2(high,_housing_high.x)
    var whirr := WHIRR_G * grain * (1.0 - Opus.STARTER_GRIT + Opus.STARTER_GRIT * _tooth_gain)
    whirr += 2.0 * WHIRR_R * cos(WHIRR_W * motor_speed) * _whirr_state.x - WHIRR_R * WHIRR_R * _whirr_state.y
    _whirr_state = Vector2(whirr,_whirr_state.x)
    _tooth_gain *= TOOTH_DECAY
    _whirr_hp = lerpf(_whirr_hp,whirr,WHIRR_HP)
    _brush_lp = lerpf(_brush_lp,grain,0.5)
    _click_lp = lerpf(_click_lp,noise * _click,0.55)
    _click *= CLICK_DECAY
    var body := mesh * Opus.STARTER_MESH * 0.7 + (whirr - _whirr_hp) * Opus.STARTER_WHIRR * 1.3
    body = (body + (0.9 * low + 0.75 * high) * 0.3) * _whine
    body += (grain - _brush_lp) * 0.03 + sin(TAU * _hum_phase) * 0.02
    var strain := lerpf(0.25 + 0.75 * compression,1.0,disengagement)
    var engaged := 1.0 - disengagement
    return _level * (body * 0.255 * strain * engaged + _click_lp * 0.7) * engaged
