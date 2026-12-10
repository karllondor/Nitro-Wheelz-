extends RefCounted
## Exhaust mass-flow approximation. Ignition events are queued in engine-cycle
## coordinates. A port opens later even when the shaft accelerates during CATCH.
## Same-bank events add in the ring and retain their original shape until silent.

const RING_SIZE := 2048
const RING_MASK := RING_SIZE - 1
# The longest port delay is 182 shaft degrees. Even the V8 has only
# three events in flight. Keep storage and allocation fixed during playback.
const QUEUE_SIZE := 8
const QUEUE_MASK := QUEUE_SIZE - 1
const SMOOTH_SQUARE_AREA := 13.0/35.0   # integral of smoothstep(0, 1, x)^2

var bank0 := PackedFloat32Array()
var bank1 := PackedFloat32Array()
var _angles := PackedFloat64Array()
var _events := PackedVector3Array()      # bank, strength and relative combustion strength
var _read := 0
var _write := 0
var _count := 0
var _shape_rng := RandomNumberGenerator.new()
var _main_seed := 0
var _seeded := false
var next_open := INF
var full_range := false

# Event diagnostics, updated at the event rate only.
var ignitions := 0
var openings := 0
var last_ignition_cycle := 0.0
var last_open_cycle := 0.0
var last_open_lateness_samples := 0.0
var last_open_write_pos := 0
var last_rise_samples := 0.0
var last_fall_samples := 0.0
var last_bank := 0
var last_strength := 0.0

func _init() -> void:
    bank0.resize(RING_SIZE)
    bank1.resize(RING_SIZE)
    _angles.resize(QUEUE_SIZE)
    _events.resize(QUEUE_SIZE)

func reset() -> void:
    bank0.fill(0.0)
    bank1.fill(0.0)
    _read = 0
    _write = 0
    _count = 0
    next_open = INF
    _seeded = false
    ignitions = 0
    openings = 0
    last_ignition_cycle = 0.0
    last_open_cycle = 0.0
    last_open_lateness_samples = 0.0
    last_open_write_pos = 0
    last_rise_samples = 0.0
    last_fall_samples = 0.0
    last_bank = 0
    last_strength = 0.0

func follow_seed(main_seed: int) -> void:
    if not _seeded or _main_seed != main_seed:
        _main_seed = main_seed
        _shape_rng.seed = main_seed ^ 0x51a79d2b
        _seeded = true

func schedule(ignition_cycle: float, bank: int, strength: float, deviation: float, rotary: bool) -> void:
    # Timing assumptions from the firing marker. A reciprocating engine begins
    # blow-down late in its power stroke. The rotary uses eccentric-shaft
    # degrees to port uncovering; the two-rotor profile fires twice per turn.
    var port_angle := 182.0 if rotary else 118.0
    if full_range and rotary:
        port_angle = 164.0+clampf(-deviation,-0.25,0.75)*9.0
    var opening := ignition_cycle+port_angle/720.0
    _angles[_write] = opening
    _events[_write] = Vector3(bank, strength, deviation)
    if _count == 0:
        next_open = opening
    _write = (_write + 1) & QUEUE_MASK
    _count += 1
    ignitions += 1
    last_ignition_cycle = ignition_cycle

## Exact sum of squares for the frozen unit pulse. Each input impulse is
## multiplied by d on its first sample, then smoothed by the pole q.
static func reference_energy(d: float, q: float) -> float:
    var coeff := d*(1.0-q)
    return coeff*coeff*(1.0+d*q)/((1.0-d*d)*(1.0-q*q)*(1.0-d*q))

func release(write_pos: int, age: float, shaft_rpm: float, idle: float, at_load: float,
        energy: float, sample_rate: float, rotary: bool) -> void:
    var event := _events[_read]
    last_open_cycle = next_open
    _read = (_read + 1) & QUEUE_MASK
    _count -= 1
    next_open = _angles[_read] if _count > 0 else INF
    last_open_lateness_samples = age
    last_open_write_pos = write_pos
    last_bank = int(event.x)
    last_strength = event.y
    openings += 1

    # Valve / port area grows, pressure unloads rapidly, then the remaining
    # charge is displaced more slowly. These angles and their scatter are
    # design assumptions. Weak combustions produce a later, wider pressure peak.
    # Below idle, gas can still discharge on a pressure-driven timescale.
    var samples_per_degree := sample_rate/(6.0*maxf(shaft_rpm, maxf(0.78*idle, 1.0)))
    var weakness := clampf(-event.z, -0.30, 0.90)
    # At idle the effective jet builds over a larger fraction of valve lift.
    # Higher residual pressure under load drives flow through a smaller opening.
    var high_speed := smoothstep(1400.0, 4000.0, shaft_rpm)
    var idle_rise_deg := lerpf(34.0, 19.0, at_load) if not rotary else 44.0
    var rise_deg := lerpf(idle_rise_deg, 4.4 if not rotary else 13.0, high_speed)
    var rise := maxf(2.5, samples_per_degree*rise_deg*(1.0+0.8*weakness)*_shape_rng.randf_range(0.70, 1.30))
    var unload_deg := lerpf(lerpf(77.0, 60.0, at_load), 34.0, high_speed)
    var unload := maxf(3.0, samples_per_degree*unload_deg
            *(1.0+0.28*weakness)*_shape_rng.randf_range(0.73, 1.27))
    var sweep := maxf(4.0, samples_per_degree*(112.0 if rotary else 94.0)*_shape_rng.randf_range(0.8, 1.2))
    var shoulder := clampf(0.22+0.09*weakness+_shape_rng.randf_range(-0.09, 0.09), 0.10, 0.41)
    if full_range:
        var pressure := smoothstep(0.05,0.90,at_load)
        if rotary:
            # A port window is uncovered by the rotor edge. A fast pressure
            # release is followed by displacement of residual chamber gas.
            rise = maxf(2.5,samples_per_degree*lerpf(31.0,8.0,high_speed)*(1.0+0.45*weakness))
            unload = maxf(3.0,samples_per_degree*lerpf(59.0,35.0,pressure)*(1.0+0.22*weakness))
            sweep = maxf(4.0,samples_per_degree*lerpf(139.0,111.0,high_speed))
            shoulder = lerpf(0.38,0.20,pressure)+0.11*weakness
        else:
            rise *= lerpf(1.0,1.32,high_speed*(1.0-pressure))
            unload *= lerpf(1.0,0.81,high_speed*pressure)
            shoulder += 0.07*high_speed*pressure
    var fit := minf(1.0, (RING_SIZE-2.0)/(rise+unload+sweep))
    rise *= fit
    unload *= fit
    sweep *= fit

    # Normalize the isolated event before it reaches any exhaust filter or
    # nonlinear stage. Output A/B files also measure overlap and pipe response.
    var area := SMOOTH_SQUARE_AREA*(rise+sweep*shoulder*shoulder)
    area += unload*(shoulder+SMOOTH_SQUARE_AREA*(1.0-shoulder)*(1.0-shoulder))
    var peak := event.y*sqrt(energy/area)
    var ring := bank0 if last_bank == 0 else bank1
    _add_segment(ring, write_pos, age, 0.0, rise, 0.0, peak)
    _add_segment(ring, write_pos, age, rise, unload, peak, peak*shoulder)
    _add_segment(ring, write_pos, age, rise+unload, sweep, peak*shoulder, 0.0)
    last_rise_samples = rise
    last_fall_samples = unload+sweep

## Sample a cubic with horizontal tangents at both ends. Fractional age
## is preserved at the opening and at every knot. No shape lookup or audio clip.
func _add_segment(ring: PackedFloat32Array, write_pos: int, age: float, start: float,
        length: float, from: float, to: float) -> void:
    var begin := maxi(0, ceili(start-age))
    var end := ceili(start+length-age)
    var step := 1.0/length
    var t := (begin+age-start)*step
    var gain := to-from
    for j in range(begin, end):
        var value := from+gain*t*t*(3.0-2.0*t)
        ring[(write_pos+j) & RING_MASK] += value
        t += step
