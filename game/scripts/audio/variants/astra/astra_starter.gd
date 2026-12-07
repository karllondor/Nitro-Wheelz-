extends RefCounted
## Audio-only flywheel, geared starter and overrunning clutch. Angles are shaft
## radians, torques Nm and energy J. Dimensions are design estimates.

const BRUSH_BARS := 18.0

var omega := 0.0
var pending_work_j := 0.0
var engaged := true
var _dt := 1.0 / 22050.0
var _order := 2.0             # compression events / shaft revolution
var _inertia := 0.14
var _expansion_angle := 0.55
var _nominal := 21.0          # rad/s at loaded cranking speed
var _stall_torque := 32.0
var _compress_nm := 17.0
var _ring_teeth := 120.0
var _gear_ratio := 15.0       # 120 ring teeth, eight-tooth pinion at default rating
var _motor_speed := 0.0       # crank-equivalent rad/s, coasts after separation
var _mesh_phase := 0.0
var _brush_phase := 0.0
var _compression := 0.0
var _last_tooth := 0.0
var _last_brush := 0.0
var _release := 1.0
var _clack := 0.0
var _age := 0.0
var _pinion_hit := false
var _lower := Vector3.ZERO
var _upper := Vector3.ZERO
var _lower_y := Vector2.ZERO
var _upper_y := Vector2.ZERO
var _brush_lp := 0.0

func configure(rate: float, cylinders: int, rotary: bool, cranking_rpm: float,
        compression_dip: float, teeth: float, armature_hz: float, housing_hz: float) -> void:
    _dt = 1.0 / rate
    # The two-rotor 13B compresses two chambers per eccentric-shaft turn.
    _order = 2.0 if rotary else maxf(0.5 * cylinders, 1.0)
    # Lower equivalent inertia and a longer expansion in eccentric-shaft degrees.
    _inertia = 0.095 if rotary else 0.12 + 0.015 * _order
    _expansion_angle = 0.90 if rotary else 0.55
    _nominal = maxf(cranking_rpm, 50.0) * TAU / 60.0
    _compress_nm = compression_dip * 2.0 * _inertia * _nominal * _nominal
    if rotary:
        _compress_nm *= 0.65
    _stall_torque = 5.0 * (4.0 + 0.10 * _nominal)
    _ring_teeth = clampf(teeth, 40.0, 200.0)
    # Infer motor-to-shaft reduction from profile armature frequency at its
    # rated crank speed; use an integral pinion tooth count and commutator.
    var pinion := clampf(roundf(_ring_teeth * _nominal / (TAU * maxf(armature_hz, 1.0))), 7.0, 18.0)
    _gear_ratio = _ring_teeth / pinion
    _lower = _mode(housing_hz * 0.54, 430.0)
    _upper = _mode(housing_hz, 820.0)
    omega = 0.0
    pending_work_j = 0.0
    engaged = true
    _motor_speed = 0.0
    _mesh_phase = 0.0
    _brush_phase = 0.0
    _last_tooth = 0.0
    _last_brush = 0.0
    _release = 1.0
    _clack = 1.0
    _age = 0.0
    _pinion_hit = false
    _lower_y = Vector2.ZERO
    _upper_y = Vector2.ZERO
    _brush_lp = 0.0

func _mode(frequency: float, bandwidth: float) -> Vector3:
    var r := exp(-PI * bandwidth * _dt)
    var w := TAU * clampf(frequency * _dt, 0.002, 0.42)
    return Vector3(2.0 * r * cos(w), r * r, (1.0 - r * r) * sin(w))

## The pressure event and this work packet share one draw for charge strength.
## Air-pumping strokes never call this function. The angular power stroke spends
## work over tens of shaft degrees, retaining any preceding packet's tail.
func fire(strength: float, target_rpm: float, catching: bool) -> void:
    var charge := maxf(strength, 0.0)
    if catching:
        var target := maxf(target_rpm, 1.0) * TAU / 60.0
        var deficit := 0.5 * _inertia * (target * target - omega * omega) - pending_work_j
        var drag_work := (4.0 + 0.1 * omega) * TAU / _order
        # Governor meters the next cylinder against flywheel energy error.
        # The cap is an assumed available expansion work per charge (the
        # share per cylinder falls as event count rises at equal shaft torque).
        var metered := clampf(0.55 * deficit + drag_work, 0.0, 520.0 / _order)
        pending_work_j += metered * charge / 0.48
    else:
        pending_work_j += 0.32 * _inertia * _nominal * _nominal * charge

## Returns advance in the synth's native two-revolution cycle. Compression
## resists before TDC and returns part of that work on expansion. Net losses
## are represented by a dry and a viscous friction term.
func step(cycle: float, catching: bool) -> float:
    _age += _dt
    if _age < 0.023:       # solenoid pulls the pinion into mesh
        return 0.0
    var phase := 2.0 * TAU * _order * cycle
    _compression = sin(phase) + 0.22 * sin(2.0 * phase)
    var motor := 0.0
    if engaged:
        if catching and omega > 1.22 * _nominal:
            engaged = false
        else:
            # Linear DC motor torque-speed curve at fixed supply; a sprag
            # transmits positive torque only while the crank is driven.
            motor = _stall_torque * maxf(1.0 - omega / (1.25 * _nominal), 0.0)
            _motor_speed = omega
    if not engaged:
        _motor_speed -= _motor_speed * (9.0 * _dt)
        _release -= _release * (54.0 * _dt)
    var gas_torque := pending_work_j / _expansion_angle
    pending_work_j = maxf(0.0, pending_work_j - gas_torque * omega * _dt)
    var net := motor + gas_torque + _compress_nm * _compression - 4.0 - 0.10 * omega
    omega = maxf(0.0, omega + net / _inertia * _dt)
    return omega * _dt / (2.0 * TAU)

## Ring mesh and brush contacts follow the rotor. Their noisy, rounded
## contacts feed two broad, stationary housing modes (no swept resonators).
func sound(noise: float, brush_noise: float) -> float:
    if _release < 0.0001:
        return 0.0
    if not _pinion_hit and _age >= 0.023:
        _pinion_hit = true
        _clack += 0.62
    var motor_turns := _motor_speed * _dt / TAU
    _mesh_phase = fposmod(_mesh_phase + motor_turns * _ring_teeth, 1.0)
    _brush_phase = fposmod(_brush_phase + motor_turns * _gear_ratio * BRUSH_BARS, 1.0)
    var tooth := 0.5 - 0.5 * cos(TAU * _mesh_phase)
    var brush := 0.5 - 0.5 * cos(TAU * _brush_phase)
    # Finite contact widths: powers of a raised cosine contain at most eight
    # gear-mesh orders and four brush orders. Both phases and previous forces
    # start at zero, so first differences have no artificial leading edge.
    tooth *= tooth
    tooth *= tooth
    tooth *= tooth
    brush *= brush
    brush *= brush
    var pressure := clampf(0.63 + 0.36 * _compression, 0.20, 1.08)
    var speed := clampf(_motor_speed / _nominal, 0.0, 1.5)
    # Loading and unloading the contact throws opposite pulses into the housing.
    var excitation := (0.55 * noise * (0.48 + tooth) + 0.58 * brush_noise * (0.58 + brush)
            + 3.0 * (tooth - _last_tooth) + 1.3 * (brush - _last_brush)) * pressure * speed * _release
    _last_tooth = tooth
    _last_brush = brush
    excitation += _clack * noise * 2.5
    _clack -= _clack * (300.0 * _dt)
    var y1 := _lower.z * excitation + _lower.x * _lower_y.x - _lower.y * _lower_y.y
    var y2 := _upper.z * excitation + _upper.x * _upper_y.x - _upper.y * _upper_y.y
    _lower_y = Vector2(y1, _lower_y.x)
    _upper_y = Vector2(y2, _upper_y.x)
    _brush_lp += (excitation - _brush_lp) * 0.48
    return (0.75 * y1 + 1.20 * y2 + 0.12 * (excitation - _brush_lp)) * 0.95
