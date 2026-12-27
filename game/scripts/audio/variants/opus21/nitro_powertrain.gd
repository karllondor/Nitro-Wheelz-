extends RefCounted
## OPUS Engine System 2.1 - powertrain dynamics for the audio path.
##
## ONE-WAY: it reads the game's driving state (road speed, pedals, rear grip) and never writes it.
## The car still moves by the approved arcade physics; this model only decides what the engine
## and the driveline are doing at that road speed, so the sound can follow real mechanics.
##
## Engine (mean-value, per firing): crank + flywheel inertia; torque = the car's own WOT table x
## cylinder fill (manifold pressure / the WOT pressure the table assumes); friction + pumping
## (FMEP / PMEP); electronic throttle lag; manifold filling lag (a few crank revolutions); turbo
## spool; idle-speed PI control through the bypass air; rev limiter and overrun fuel cut as
## combustion strategies decided per firing; starter motor + compression strokes while cranking.
## Driveline: friction clutch with limited capacity, gearbox (the car's ratios), a compliant
## shaft with backlash between the gearbox and the rear wheels (twist angle, stiffness, damping),
## rear wheels in stick / slip contact with the road speed (the tyre capacity is an explicit
## estimate from the game's rear grip state, see opus21_telemetry.gd).
##
## Every firing the model decides (fired / cut / air) is queued for the acoustic synth, so each
## exhaust pulse is the same event whose work drives the crank here.

const RAD_PER_RPM: float = TAU/60.0
const PA_PER_BAR: float = 100000.0
const SUBSTEP_S: float = 1.0/960.0

enum Phase { OFF, CRANK, CATCH, RUN }
enum Shift { NONE, RELEASE, SELECT, ENGAGE }
enum Kind { FIRE, CUT, AIR }
enum Lim { FUEL_HARD, SPARK_HARD, SOFT }

const Tel = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")

# ---------------------------------------------------------------- configuration
var n_cyl: int = 4
var vd_m3: float = 0.002                 # swept volume
var j_e: float = 0.13                    # crank + flywheel + pressure plate (kg m2)
var j_in: float = 0.015                  # clutch disc + gearbox input (kg m2), seen x ratio^2 at the wheels
var j_out: float = 0.05                  # gearbox output + prop shaft at the wheel side (kg m2)
var j_w: float = 2.2                     # rear wheels, hubs, brakes, diff (kg m2)
var r_w: float = 0.31                    # rolling radius (m)
var ratios: PackedFloat32Array = PackedFloat32Array([12.0,8.0,6.0,4.8,4.0])   # overall (engine / wheel)
var t_rpm: PackedFloat32Array = PackedFloat32Array([1000.0,7000.0])
var t_nm: PackedFloat32Array = PackedFloat32Array([150.0,150.0])
var w_idle: float = 900.0*RAD_PER_RPM
var w_lim: float = 7000.0*RAD_PER_RPM
var w_lim_hyst: float = 150.0*RAD_PER_RPM
var lim_strategy: int = Lim.FUEL_HARD
var lim_soft_band: float = 250.0*RAD_PER_RPM
var fmep: Vector3 = Vector3(0.6,0.15,0.05)      # bar = x + y*krpm + z*krpm^2 (Heywood-type, pumping separate)
var boost_bar: float = 0.0
var spool_s: float = 0.6
var w_spool_on: float = 2200.0*RAD_PER_RPM
var w_spool_full: float = 4200.0*RAD_PER_RPM
var man_revs: float = 1.5                 # manifold filling time in crank revolutions
var etc_tau: float = 0.03                 # throttle actuator
var c_pump: float = 0.031                 # throttle area that equals the engine's pumping at the limiter
var idle_kp: float = 3.0
var idle_ki: float = 6.0
var start_air: float = 1.6                # extra idle air on start (x idle bypass), decays
var start_air_s: float = 1.2
var cov_idle: float = 0.025               # slow combustion scatter (x torque) at idle / full load
var cov_load: float = 0.006
var dfco: bool = false
var w_dfco_on: float = 1600.0*RAD_PER_RPM
var w_dfco_off: float = 1150.0*RAD_PER_RPM
var k_shaft: float = 6000.0               # Nm / rad at the wheel side
var c_shaft: float = 60.0                 # Nm s / rad
var lash: float = 0.0087                  # half the backlash gap at the wheel side (rad)
var clutch_cap: float = 1000.0            # Nm at full engagement
var clutch_engage_s: float = 0.12
var clutch_release_s: float = 0.05
var w_launch_lo: float = 1300.0*RAD_PER_RPM
var w_launch_hi: float = 3500.0*RAD_PER_RPM
var w_shift_up: float = 6500.0*RAD_PER_RPM
var shift_light: float = 0.45             # upshift point at light throttle (x w_shift_up)
var down_light: float = 0.30              # downshift at light / full throttle (x w_shift_up)
var down_full: float = 0.50
var shift_s: float = 0.25
var rev_match: bool = true
var flat_shift: bool = false
var lift_lead_s: float = 0.03             # on an upshift the driver lifts this long before the clutch
var limiter_upshift_s: float = 0.45       # bouncing the limiter in wheelspin this long -> next gear
var slide_ratio: float = 0.8              # sliding / peak tyre force
var peak_slip: float = 0.08               # longitudinal slip ratio at which the linear tyre force reaches its capacity
var drive_accel: float = 12.0             # arcade drive acceleration (m/s2): the grip the tyres show on a straight
var tyre_margin: float = 1.15
var mass_kg: float = 1150.0
var brake_accel: float = 17.0
var t_st0: float = 60.0                   # starter stall torque at the crank
var w_st_free: float = 400.0*RAD_PER_RPM
var comp_a: float = 30.0                  # compression torque amplitude while cranking
var w_crank: float = 200.0*RAD_PER_RPM
var torsion: bool = true                  # false = rigid shaft, no backlash (A/B control)
var force_clutch_open: bool = false       # control experiment: clutch held down
var hold_gear: int = 0                    # experiments: keep this gear (0 = the automatic box decides)
var seed_value: int = 1

# ---------------------------------------------------------------- state
var phase: int = Phase.RUN
var phase_t: float = 1.0
var w_e: float = 0.0                      # engine speed (rad/s)
var th_f: float = 0.0                     # crank angle inside the current firing interval
var w_n: float = 0.0                      # gearbox node (input / ratio) at the wheel side
var phi: float = 0.0                      # shaft twist at the wheel side
var w_w: float = 0.0                      # rear wheel speed
var gear: int = 1
var clutch_e: float = 0.0
var clutch_locked: bool = false
var tyre_grip: bool = true
var throttle: float = 0.0
var p_m: float = 0.3                      # manifold pressure (bar abs)
var turbo_b: float = 0.0                  # turbo state 0..1 (x boost_bar)
var idle_int: float = 0.0
var start_air_left: float = 0.0
var lim_on: bool = false
var lim_acc: float = 0.0
var dfco_on: bool = false
var fired: float = 1.0                    # combustion of the current firing interval (x full)
var n_slow: float = 0.0
var shift_stage: int = Shift.NONE
var shift_t: float = 0.0
var shift_to: int = 1
var shift_up: bool = true
var launching: bool = true
var at_limiter_t: float = 0.0
var v_prev: float = 0.0
var v_road: float = 0.0
var pedal: float = 0.0
var _cut_avg: float = 0.0
var _rng := RandomNumberGenerator.new()
# per-firing average speed (alias-free revs for the synth)
var _fi_t: float = 0.0
var _fi_th: float = 0.0
var w_fire: float = 0.0
# event queue for the synth: kind, energy (x full charge), unburnt fuel
const QN: int = 128
var _q_kind := PackedInt32Array()
var _q_e := PackedFloat32Array()
var _q_u := PackedFloat32Array()
var _q_l := PackedFloat32Array()
var _q_head: int = 0
var _q_len: int = 0
var unburnt: float = 0.0

# ---------------------------------------------------------------- outputs / telemetry
var t_ind: float = 0.0                    # combustion torque (Nm, crank)
var t_loss: float = 0.0
var t_clutch: float = 0.0                 # through the clutch (Nm, crank side)
var t_shaft: float = 0.0                  # shaft (Nm, wheel side)
var f_tyre: float = 0.0
var f_cap: float = 0.0
var wheel_slip: float = 0.0               # (wheel - road) / road
var shifts: int = 0
var shift_time_last: float = 0.0
var limiter_cuts: int = 0
var clunks: int = 0
var clunk_pending: float = 0.0            # strongest backlash impact since the synth last read it (rad/s)
var engage_pending: float = 0.0
var regrips: int = 0
var regrip_pending: float = 0.0           # slip speed taken out on the last regrip (m/s)
var _shift_clock: float = 0.0
var _in_gap: bool = false
var _caught: bool = false

func _init() -> void:
    _q_kind.resize(QN)
    _q_e.resize(QN)
    _q_u.resize(QN)
    _q_l.resize(QN)
    _rng.seed = seed_value

## Parameters from Opus21Params.build() (one flat Dictionary, SI units).
func configure(p: Dictionary) -> void:
    for key in p:
        if key.begins_with("_"):
            continue
        if key in self:
            set(key,p[key])
    _rng.seed = seed_value
    reset(Phase.RUN)

func set_seed(s: int) -> void:
    seed_value = s
    _rng.seed = s

func reset(start_phase: int = Phase.RUN) -> void:
    phase = start_phase
    phase_t = 1.0 if start_phase == Phase.RUN else 0.0
    w_e = w_idle if start_phase == Phase.RUN else 0.0
    w_fire = w_e
    th_f = 0.0
    w_n = 0.0
    phi = 0.0
    w_w = 0.0
    gear = 1
    clutch_e = 0.0
    clutch_locked = false
    tyre_grip = true
    throttle = 0.0
    p_m = _p_idle()
    turbo_b = 0.0
    idle_int = 0.0
    start_air_left = 0.0
    lim_on = false
    lim_acc = 0.0
    dfco_on = false
    fired = 1.0
    n_slow = 0.0
    shift_stage = Shift.NONE
    shift_t = 0.0
    launching = true
    at_limiter_t = 0.0
    v_prev = 0.0
    v_road = 0.0
    pedal = 0.0
    _cut_avg = 0.0
    _fi_t = 0.0
    _fi_th = 0.0
    _q_head = 0
    _q_len = 0
    unburnt = 0.0
    shifts = 0
    limiter_cuts = 0
    clunks = 0
    clunk_pending = 0.0
    engage_pending = 0.0
    regrips = 0
    regrip_pending = 0.0
    _in_gap = false
    _rng.seed = seed_value

## Joins a moving car (the panel switched to this voice, or to DYNAMICS, while driving): the gear a driver
## would hold at this road speed and pedal, the clutch engaged, the crank at the road revs, the manifold,
## turbo and shaft wind-up settled for that pedal. Below the first gear's useful speed it rolls with the
## clutch in and the launch logic takes over.
func sync_to_road(v: float, gas: float) -> void:
    v = absf(v)
    pedal = clampf(gas,0.0,1.0)
    v_prev = v
    v_road = v
    shift_stage = Shift.NONE
    _q_len = 0
    _q_head = 0
    var g: int = 1
    while g < ratios.size() and v/r_w*gear_ratio(g) > _upshift_rpm()*0.95:
        g += 1
    gear = g
    w_n = v/r_w
    w_w = w_n
    tyre_grip = true
    var w: float = w_n*gear_ratio(g)
    if w < w_idle*1.1:
        w_e = maxf(w_e,w_idle)
        clutch_e = 0.0
        clutch_locked = false
        launching = true
        phi = 0.0
    else:
        w_e = w
        clutch_e = 1.0
        clutch_locked = true
        launching = false
        throttle = pedal
        turbo_b = _spool(w_e)*clampf((pedal-0.3)/0.6,0.0,1.0) if boost_bar > 0.0 else 0.0
        var area: float = throttle*throttle+_a_idle()
        var p_up: float = 1.0+boost_bar*turbo_b
        p_m = p_up*area/(area+c_pump*w_e/w_lim)
        var te: float = _t_ind_full(w_e)*(p_m/_p_wot(w_e))-_t_fric(w_e)-_t_pump(p_m)
        phi = (signf(te)*lash+gear_ratio()*te/k_shaft) if torsion else 0.0
    w_fire = w_e

# ---------------------------------------------------------------- engine maps
func _interp_table(rpm: float) -> float:
    var n: int = t_rpm.size()
    if n == 0:
        return 0.0
    if rpm <= t_rpm[0]:
        return t_nm[0]
    for i in range(1,n):
        if rpm <= t_rpm[i]:
            var u: float = (rpm-t_rpm[i-1])/maxf(t_rpm[i]-t_rpm[i-1],1.0)
            return lerpf(t_nm[i-1],t_nm[i],u)
    return t_nm[n-1]

func _spool(w: float) -> float:
    return smoothstep(w_spool_on,w_spool_full,w) if boost_bar > 0.0 else 0.0

## Manifold pressure the WOT table assumes (bar): 1 + full boost where the turbo is on boost.
func _p_wot(w: float) -> float:
    return 1.0+boost_bar*_spool(w)

## Friction torque (Nm) without pumping.
func _t_fric(w: float) -> float:
    var k: float = w/RAD_PER_RPM/1000.0
    return (fmep.x+fmep.y*k+fmep.z*k*k)*vd_m3/(4.0*PI)*PA_PER_BAR

func _t_pump(p: float) -> float:
    return maxf(0.0,1.0-p)*vd_m3/(4.0*PI)*PA_PER_BAR

## Indicated torque at full charge (Nm): the brake table + the friction it already overcame.
func _t_ind_full(w: float) -> float:
    return _interp_table(w/RAD_PER_RPM)+_t_fric(w)

## Idle manifold pressure: indicated = friction + pumping at idle (solved for p).
func _p_idle() -> float:
    var k: float = vd_m3/(4.0*PI)*PA_PER_BAR
    var full: float = _t_ind_full(w_idle)/_p_wot(w_idle)
    return clampf((_t_fric(w_idle)+k)/(full+k),0.05,0.95)

## Bypass area that holds that pressure at idle speed (throttle closed).
func _a_idle() -> float:
    var p: float = _p_idle()
    var x: float = c_pump*w_idle/w_lim
    return p*x/(1.0-p)

func firing_interval() -> float:
    return 4.0*PI/float(maxi(n_cyl,1))

func gear_ratio(g: int = -1) -> float:
    var k: int = gear if g < 0 else g
    return ratios[clampi(k,1,ratios.size())-1]

func rpm() -> float:
    return w_e/RAD_PER_RPM

## Revs averaged over the last firing interval: the crank speed the exhaust pulses are spaced by
## (no firing-rate ripple aliased into the 60 Hz audio blocks).
func rpm_audio() -> float:
    return w_fire/RAD_PER_RPM

func rpm_road(g: int) -> float:
    return absf(v_road)/r_w*gear_ratio(g)/RAD_PER_RPM

## Acoustic load 0..1 = cylinder fill between the idle and the unboosted full charge.
func load_acoustic() -> float:
    var lo: float = _p_idle()
    return clampf((p_m-lo)/maxf(1.0-lo,0.05),0.0,1.0)

## Mean work of one combustion at the present charge (J): indicated torque x the firing interval.
func work_per_firing() -> float:
    return _t_ind_full(w_e)*(p_m/_p_wot(w_e))*firing_interval()

func fill() -> float:
    return p_m/_p_wot(w_e)

func boost() -> float:
    return turbo_b

func load_mech() -> float:
    var tmax: float = 1.0
    for v in t_nm:
        tmax = maxf(tmax,v)
    return t_clutch/tmax

func on_limiter() -> bool:
    return lim_on or (lim_strategy == Lim.SOFT and w_e > w_lim-lim_soft_band)

func cut_fraction() -> float:
    return _cut_avg

func shifting() -> bool:
    return shift_stage != Shift.NONE

# ---------------------------------------------------------------- start-up
## Start-up phase from the race / panel (OFF, CRANK, CATCH, RUN) and its progress 0..1.
func set_phase(p: int, t: float) -> void:
    if p == Phase.CRANK and phase != Phase.CRANK:
        w_e = maxf(w_e,0.0)
        th_f = 0.0
        fired = 0.0                    # nothing burns before the first firing the model decides
        p_m = 1.0                      # engine stopped: the manifold is at ambient
        start_air_left = 0.0
        _q_len = 0
    if p == Phase.CATCH and phase != Phase.CATCH:
        start_air_left = start_air_s
        idle_int = 0.0
        _caught = false
    if p == Phase.OFF:
        w_e = 0.0
        w_fire = 0.0
    phase = p
    phase_t = clampf(t,0.0,1.0)

# ---------------------------------------------------------------- firing events
func _push(kind: int, e: float, l: float, u: float) -> void:
    if _q_len >= QN:
        _q_head = (_q_head+1)%QN       # the synth fell behind: drop the oldest
        _q_len -= 1
    var at: int = (_q_head+_q_len)%QN
    _q_kind[at] = kind
    _q_e[at] = e
    _q_u[at] = u
    _q_l[at] = l
    _q_len += 1

func queued() -> int:
    return _q_len

## Next firing decided by the mechanics: Vector4(kind, combustion x full, acoustic load (fill) at that
## firing, unburnt fuel in the exhaust) or kind -1 when none is waiting.
func pop_firing() -> Vector4:
    if _q_len == 0:
        return Vector4(-1.0,0.0,0.0,0.0)
    var v := Vector4(float(_q_kind[_q_head]),_q_e[_q_head],_q_l[_q_head],_q_u[_q_head])
    _q_head = (_q_head+1)%QN
    _q_len -= 1
    # Keep at most ~2 audio blocks of firings waiting (bounded extra latency).
    var keep: int = maxi(4,int(firing_hz()*0.034))
    while _q_len > keep:
        _q_head = (_q_head+1)%QN
        _q_len -= 1
    return v

func firing_hz() -> float:
    return w_fire/TAU*float(n_cyl)*0.5

func _fire_event() -> void:
    var kind: int = Kind.FIRE
    var e: float = 1.0
    match phase:
        Phase.OFF:
            return
        Phase.CRANK:
            # Fuel and spark arrive late in the crank: sparse, uneven first combustions.
            var p_first: float = clampf((phase_t-0.62)/0.38,0.0,1.0)*0.45*4.0/float(maxi(n_cyl,4))
            if _rng.randf() < p_first:
                e = _rng.randf_range(0.5,0.9)
            else:
                kind = Kind.AIR
                e = 0.0
        Phase.CATCH:
            # It catches: the first combustion always burns; then a cylinder still misses now and then.
            if _caught and _rng.randf() < 0.3*(1.0-phase_t):
                kind = Kind.CUT           # still catching: a cylinder misses
                e = 0.0
            else:
                e = 1.0+0.35*(1.0-phase_t)   # rich start mixture
        _:
            pass
    if kind == Kind.FIRE and phase != Phase.CRANK:
        var cut: bool = false
        match lim_strategy:
            Lim.SOFT:
                var f: float = clampf((w_e-(w_lim-lim_soft_band))/lim_soft_band,0.0,1.0)
                if w_e >= w_lim:
                    f = 1.0
                lim_acc += f
                if lim_acc >= 0.5:
                    lim_acc -= 1.0
                    cut = true
            _:
                cut = lim_on
        if cut:
            kind = Kind.CUT
            e = 0.0
            limiter_cuts += 1
        elif dfco_on:
            kind = Kind.AIR
            e = 0.0
    # Spark cut leaves the charge unburnt in the exhaust; a fuel cut does not.
    var u: float = 0.0
    if kind == Kind.CUT and lim_strategy != Lim.FUEL_HARD:
        unburnt = minf(unburnt+fill(),6.0)
        u = unburnt
    elif kind == Kind.FIRE:
        u = unburnt
        unburnt *= 0.5
    else:
        unburnt *= 0.9
    fired = e if kind == Kind.FIRE else 0.0
    if kind == Kind.FIRE and phase == Phase.CATCH:
        _caught = true
    _push(kind,e,load_acoustic(),u)
    # per-firing mean speed
    if _fi_t > 0.0:
        w_fire = _fi_th/_fi_t
    _fi_t = 0.0
    _fi_th = 0.0

# ---------------------------------------------------------------- driver / ECU
func _upshift_rpm() -> float:
    return lerpf(w_shift_up*shift_light,w_shift_up,clampf(pedal,0.0,1.0))

func _downshift_rpm() -> float:
    return lerpf(w_shift_up*down_light,w_shift_up*down_full,clampf(pedal,0.0,1.0))

func _start_shift(to: int) -> void:
    shift_stage = Shift.RELEASE
    shift_t = 0.0
    shift_to = clampi(to,1,ratios.size())
    shift_up = shift_to > gear
    shifts += 1
    _shift_clock = 0.0

func _gearbox(tel: PackedFloat32Array, dt: float) -> void:
    if phase != Phase.RUN or shift_stage != Shift.NONE or force_clutch_open:
        return
    if not clutch_locked or clutch_e < 0.99:
        return
    if hold_gear > 0:
        if gear != hold_gear:
            _start_shift(hold_gear)
        return
    var slipping: bool = not tyre_grip and wheel_slip > 0.12
    var w_now: float = w_e
    # Time spent at the limiter (within its bounce band: the cut itself switches on and off every bounce).
    if w_e >= w_lim-maxf(2.0*w_lim_hyst,lim_soft_band):
        at_limiter_t += dt
    else:
        at_limiter_t = 0.0
    if gear < ratios.size():
        var w_next_road: float = absf(v_road)/r_w*gear_ratio(gear+1)
        var want_up: bool = w_now >= _upshift_rpm() and pedal > 0.05
        if slipping:
            # Holding a gear through wheelspin (a drift); bouncing the limiter long enough -> next gear.
            want_up = at_limiter_t >= limiter_upshift_s
        elif w_next_road < w_idle*1.3:
            want_up = false
        if want_up:
            _start_shift(gear+1)
            return
    if gear > 1 and not slipping:
        var w_road_now: float = absf(v_road)/r_w*gear_ratio()
        var w_prev_road: float = absf(v_road)/r_w*gear_ratio(gear-1)
        var kick: bool = pedal > 0.9 and w_road_now < w_shift_up*0.55 and w_prev_road < w_shift_up*0.9
        if (w_road_now < _downshift_rpm() or kick) and w_prev_road < w_shift_up*0.97:
            _start_shift(gear-1)

func _clutch_command(tel: PackedFloat32Array) -> float:
    if force_clutch_open or phase != Phase.RUN:
        return 0.0
    match shift_stage:
        Shift.RELEASE:
            return 1.0 if (shift_up and not flat_shift and shift_t < lift_lead_s) else 0.0
        Shift.SELECT:
            return 0.0
        Shift.ENGAGE:
            return 1.0
    var hb: float = tel[Tel.HANDBRAKE]
    var br: float = tel[Tel.BRAKE]
    if hb > 0.35:
        return 0.0                     # clutch in with the handbrake (drift entry)
    if absf(v_road) < 0.5 and br > 0.3:
        launching = true
        return 0.0                     # holding the car on the brake: free revs
    var w_road1: float = absf(v_road)/r_w*gear_ratio()
    if clutch_locked and pedal < 0.1 and (w_e < w_idle*0.92 or (gear == 1 and w_road1 < w_idle*1.15)):
        # Rolling to a stop: the driver declutches in 1st while the road revs are still above idle (the
        # clutch takes ~0.1 s to open; the arcade car can shed 40 km/h a second, so waiting for the crank
        # to sag below idle would lug it); the revs check stays as the fallback in any gear.
        launching = true
        return 0.0
    if launching:
        if clutch_locked and clutch_e > 0.6:
            launching = false
            return 1.0
        if pedal < 0.05:
            return 0.0 if w_road1 < w_idle*1.05 else 1.0
        # Slipping the clutch on a launch: its bite follows the revs, so the engine settles where its
        # torque meets the clutch's (a physical launch rpm). The driver's bite window moves with the pedal:
        # a gentle pull-away bites just above idle, a full-throttle launch around the car's launch revs.
        var pd: float = clampf(pedal,0.0,1.0)
        var lo: float = lerpf(w_launch_lo,w_launch_hi*0.7,pd)
        var hi: float = lerpf(w_launch_lo*1.6,w_launch_hi*1.05,pd)
        return smoothstep(lo,hi,w_e)
    return 1.0

func _throttle_command() -> float:
    match shift_stage:
        Shift.RELEASE:
            return pedal if (flat_shift or not shift_up) else 0.0
        Shift.SELECT:
            if shift_up:
                return pedal if flat_shift else 0.0
            if rev_match:
                var w_t: float = w_n*gear_ratio()
                return clampf(2.5*(w_t-w_e)/maxf(w_t,1.0)+0.1,0.0,1.0)
            return 0.0
    if phase == Phase.CRANK:
        return pedal*0.3
    return pedal

func _advance_shift(dt: float) -> void:
    if shift_stage == Shift.NONE:
        return
    shift_t += dt
    _shift_clock += dt
    var rel: float = clutch_release_s
    var eng: float = clutch_engage_s
    var sel: float = maxf(0.03,shift_s-rel-eng)
    match shift_stage:
        Shift.RELEASE:
            var lead: float = lift_lead_s if (shift_up and not flat_shift) else 0.0
            if (shift_t >= lead and clutch_e <= 0.02) or shift_t >= lead+rel*1.5:
                gear = shift_to           # synchro: the node keeps its wheel-side speed
                shift_stage = Shift.SELECT
                shift_t = 0.0
        Shift.SELECT:
            if shift_t >= sel:
                shift_stage = Shift.ENGAGE
                shift_t = 0.0
        Shift.ENGAGE:
            if (clutch_locked and clutch_e > 0.98) or shift_t >= eng*3.0:
                shift_stage = Shift.NONE
                shift_time_last = _shift_clock
                engage_pending = maxf(engage_pending,1.0)

# ---------------------------------------------------------------- main step
## One game tick: telemetry frame (see opus21_telemetry.gd) and its length.
func step(tel: PackedFloat32Array, dt: float) -> void:
    if dt <= 0.0:
        return
    pedal = clampf(tel[Tel.GAS],0.0,1.0)
    # Reverse turns the same engine through the reverse gear: the engine only sees the road speed.
    var v_new: float = absf(tel[Tel.V_FWD])
    var a_road: float = (v_new-v_prev)/dt
    _gearbox(tel,dt)
    f_cap = _tyre_capacity(tel)
    var n: int = maxi(1,ceili(dt/SUBSTEP_S-1e-6))
    var h: float = dt/float(n)
    for s in range(n):
        v_road = lerpf(v_prev,v_new,float(s+1)/float(n))
        _substep(tel,h,a_road)
    v_prev = v_new
    v_road = v_new
    _advance_shift(dt)

## Rear tyre force the driveline can use (N). Explicit estimate, see opus21_telemetry.gd.
func _tyre_capacity(tel: PackedFloat32Array) -> float:
    var g: float = clampf(tel[Tel.REAR_TRACTION],0.0,1.0)
    var lat: float = clampf(tel[Tel.REAR_LAT_USE],0.0,0.98)
    var brake_f: float = 1.0-0.30*clampf(tel[Tel.BRAKE],0.0,1.0) if v_road > 1.0 else 1.0
    var surface: float = 0.6 if tel[Tel.OFFROAD] > 0.5 else 1.0
    return mass_kg*maxf(drive_accel,4.0)*tyre_margin*g*sqrt(1.0-lat*lat)*brake_f*surface

func _substep(tel: PackedFloat32Array, h: float, a_road: float) -> void:
    # ---- engine air path
    var thr_cmd: float = _throttle_command()
    throttle += (thr_cmd-throttle)*(1.0-exp(-h/etc_tau))
    var a_byp: float = _a_idle()
    var running: bool = phase == Phase.CATCH or phase == Phase.RUN
    if running:
        var idle_active: bool = pedal < 0.02 and (w_e < w_idle*1.35 or clutch_e < 0.5)
        var err: float = (w_idle-w_e)/w_idle
        # Coasting in gear near idle the wheels hold the crank above idle: the governor holds its air
        # (the ECU's dashpot) instead of closing the bypass, or the manifold would be empty the moment the
        # clutch opens and the revs would sag far below idle.
        var road_held: bool = clutch_e >= 0.5 and err < 0.0
        # The integrator learns only in the idle zone: a free rev with the clutch open (a downshift off the
        # throttle, a blip) is far above idle and must not wind the bypass shut for the next return to idle.
        var near_idle: bool = w_e < w_idle*1.35
        # Open-loop start air first (the ECU's start enrichment): the integrator only catches a dip.
        if idle_active and near_idle and not road_held and (start_air_left <= 0.0 or err > 0.0):
            idle_int = clampf(idle_int+idle_ki*err*h,-0.6,2.5)
        var m: float = 1.0
        if idle_active:
            m = clampf(1.0+(0.0 if road_held else idle_kp*err)+idle_int,0.15,5.0)
        if start_air_left > 0.0:
            start_air_left = maxf(0.0,start_air_left-h)
            m += start_air*start_air_left/maxf(start_air_s,0.01)
        a_byp *= m
    var area: float = throttle*throttle+a_byp
    var p_up: float = 1.0+boost_bar*turbo_b
    var w_pump: float = maxf(w_e,20.0)
    var p_ss: float = p_up*area/(area+c_pump*w_pump/w_lim)
    if phase == Phase.OFF:
        p_ss = 1.0
    var tau_m: float = man_revs*TAU/maxf(w_e,25.0)
    p_m += (p_ss-p_m)*(1.0-exp(-h/tau_m))
    # turbo: exhaust energy ~ charge burned at these revs; the wastegate holds the table's boost
    if boost_bar > 0.0:
        var b_t: float = _spool(w_e)*clampf((p_m/p_up-0.3)/0.6,0.0,1.0)*(1.0-_cut_avg)
        var tau_t: float = spool_s if b_t > turbo_b else spool_s*0.45
        turbo_b += (b_t-turbo_b)*(1.0-exp(-h/tau_t))
    # overrun fuel cut
    if dfco and phase == Phase.RUN:
        if not dfco_on and throttle < 0.01 and pedal < 0.01 and w_e > w_dfco_on and clutch_e > 0.5:
            dfco_on = true
        elif dfco_on and (pedal > 0.02 or w_e < w_dfco_off or clutch_e < 0.5):
            dfco_on = false
    # limiter (hard strategies: hysteresis on the crank speed)
    if lim_strategy != Lim.SOFT:
        if not lim_on and w_e >= w_lim:
            lim_on = true
        elif lim_on and w_e <= w_lim-w_lim_hyst:
            lim_on = false
    # ---- engine torques
    var cov: float = lerpf(cov_idle,cov_load,load_acoustic())
    n_slow += -n_slow*h/0.35+sqrt(2.0*h/0.35)*_rng.randfn(0.0,1.0)
    t_ind = 0.0
    if running or phase == Phase.CRANK:
        t_ind = _t_ind_full(w_e)*(p_m/_p_wot(w_e))*fired*(1.0+cov*n_slow)
    t_loss = _t_fric(w_e)+_t_pump(p_m)
    if w_e < 1.0:
        t_loss = minf(t_loss,0.0)
    var t_st: float = 0.0
    var t_comp: float = 0.0
    if phase == Phase.CRANK or (phase == Phase.CATCH and w_e < w_crank*1.6):
        # The starter drives until the engine overruns its one-way clutch (~1.6 x cranking speed).
        if phase == Phase.CRANK or (phase == Phase.CATCH and not _caught):
            t_st = t_st0*maxf(0.0,1.0-w_e/w_st_free)
        t_comp = comp_a*sin(TAU*th_f/firing_interval())
        if phase == Phase.CATCH:
            t_comp *= 1.0-phase_t
    var t_eng: float = t_ind-t_loss+t_st+t_comp
    if not running and phase != Phase.CRANK and w_e <= 0.0:
        t_eng = 0.0
    # ---- clutch and driveline
    var ce_cmd: float = _clutch_command(tel)
    var rate: float = 1.0/(clutch_engage_s if ce_cmd > clutch_e else clutch_release_s)
    clutch_e = move_toward(clutch_e,ce_cmd,rate*h)
    var cap: float = clutch_cap*clutch_e
    if cap <= 0.0:
        clutch_locked = false
    var i: float = gear_ratio()
    var w_road: float = v_road/r_w
    var aw_road: float = a_road/r_w
    var t_brake: float = mass_kg*brake_accel*0.35*r_w*clampf(tel[Tel.BRAKE],0.0,1.0)
    t_brake += mass_kg*9.81*0.6*r_w*1.3*clampf(tel[Tel.HANDBRAKE]-0.1,0.0,1.0)
    if torsion:
        _drive_torsion(t_eng,cap,i,w_road,aw_road,t_brake,h)
    else:
        _drive_rigid(t_eng,cap,i,w_road,aw_road,t_brake,h)
    wheel_slip = (w_w*r_w-v_road)/maxf(absf(v_road),2.0)
    # ---- crank angle, firings, stall guard
    if w_e < 0.0:
        w_e = 0.0
    if phase == Phase.RUN and w_e < w_idle*0.45:
        # Never stall in the game: the clutch opens and the idle control catches it (documented guard).
        w_e = w_idle*0.45
        clutch_locked = false
    th_f += w_e*h
    _fi_t += h
    _fi_th += w_e*h
    if th_f >= firing_interval():
        th_f -= firing_interval()
        _fire_event()
    _cut_avg += ((1.0 if (fired <= 0.0 and phase == Phase.RUN) else 0.0)-_cut_avg)*(1.0-exp(-h/0.05))
    if w_fire <= 0.0 or phase == Phase.OFF:
        w_fire = w_e

## Brake torque on the wheels, opposing their rotation.
func _brake_on(w: float, t_brake: float) -> float:
    return t_brake*signf(w) if absf(w) > 0.1 else 0.0

## Linear tyre: force per m/s of slip velocity (N s/m). Stiffness / speed, the stiffness placing the present
## capacity at peak_slip; below 3 m/s the slip ratio is taken against 3 m/s (no singularity at a standstill).
func _tyre_damp() -> float:
    return f_cap/maxf(peak_slip,0.01)/maxf(absf(v_road),3.0)

## Sliding tyre force, opposing the wheel's slip against the road.
func _slide_on(w: float) -> float:
    var sl: float = w*r_w-v_road
    return f_cap*slide_ratio*signf(sl) if absf(sl) > 0.05 else 0.0

## Clutch slipping: kinetic torque; lock (momentum kept) when the speeds meet and it can hold the engine.
func _clutch_slip(t_eng: float, cap: float, i: float, j_n: float, t_node: float, h: float) -> void:
    var slip_w: float = w_e-w_n*i
    var t_cl: float = 0.0
    if cap > 0.0:
        t_cl = cap*signf(slip_w) if absf(slip_w) > 0.5 else clampf(t_eng,-cap,cap)
    t_clutch = t_cl
    w_e += (t_eng-t_cl)/j_e*h
    w_n += (i*t_cl-t_node)/j_n*h
    var slip2: float = w_e-w_n*i
    if cap > 0.0 and (signf(slip2) != signf(slip_w) or absf(slip2) < 0.5) and absf(t_eng) <= cap:
        var wn: float = (j_e*i*w_e+j_n*w_n)/(j_e*i*i+j_n)
        if not clutch_locked and engage_pending < 0.5 and absf(slip_w) > 20.0:
            engage_pending = 0.5
        clutch_locked = true
        w_n = wn
        w_e = wn*i

## Compliant driveline: engine / clutch / gearbox node -- shaft (stiffness, damping, backlash) -- wheels.
func _drive_torsion(t_eng: float, cap: float, i: float, w_road: float, aw_road: float, t_brake: float, h: float) -> void:
    var j_n: float = j_in*i*i+j_out
    var contact: bool = true
    var dz: float = 0.0
    if phi > lash:
        dz = phi-lash
    elif phi < -lash:
        dz = phi+lash
    else:
        contact = false
    t_shaft = k_shaft*dz+(c_shaft*(w_n-w_w) if contact else 0.0)
    if contact and _in_gap:
        # Backlash taken up: the two sides meet at their relative speed (the clunk).
        var imp: float = absf(w_n-w_w)
        if imp > 0.15:
            clunks += 1
            clunk_pending = maxf(clunk_pending,imp)
    _in_gap = not contact
    if cap > 0.0 and clutch_locked:
        var j_c: float = j_e*i*i+j_n
        var alpha: float = (i*t_eng-t_shaft)/j_c
        var t_cl: float = t_eng-j_e*i*alpha
        if absf(t_cl) > cap:
            clutch_locked = false
        else:
            t_clutch = t_cl
            w_n += alpha*h
            w_e = w_n*i
    if not (cap > 0.0 and clutch_locked):
        clutch_locked = false
        _clutch_slip(t_eng,cap,i,j_n,t_shaft,h)
    # Rear tyres. Grip: a linear longitudinal tyre, force = stiffness x slip ratio (the stiffness puts the
    # capacity at peak_slip), integrated implicitly in the wheel speed (stable at any road speed). Slide: the
    # sliding force; regrip when the linear force at the present slip fits in the capacity again.
    var tb: float = _brake_on(w_w,t_brake)
    var d: float = _tyre_damp()
    if tyre_grip:
        var w_new: float = (w_w+h/j_w*(t_shaft-tb+r_w*d*v_road))/(1.0+h*r_w*r_w*d/j_w)
        var f_lin: float = d*(w_new*r_w-v_road)
        if absf(f_lin) > f_cap:
            tyre_grip = false
        else:
            w_w = w_new
            f_tyre = f_lin
    if not tyre_grip:
        var f_s: float = _slide_on(w_w)
        f_tyre = f_s
        w_w += (t_shaft-tb-r_w*f_s)/j_w*h
        var sl2: float = w_w*r_w-v_road
        if absf(d*sl2) <= f_cap or (f_s != 0.0 and signf(sl2) != signf(f_s)):
            tyre_grip = true
            regrips += 1
            regrip_pending = maxf(regrip_pending,absf(sl2))
    phi += (w_n-w_w)*h

## Rigid driveline (torsion OFF control): node and wheels are one body, no twist, no backlash; the same
## clutch and the same tyre law as the compliant driveline.
func _drive_rigid(t_eng: float, cap: float, i: float, w_road: float, aw_road: float, t_brake: float, h: float) -> void:
    var j_b: float = j_in*i*i+j_out+j_w
    phi = 0.0
    var d: float = _tyre_damp()
    var tb: float = _brake_on(w_n,t_brake)
    var lin: bool = tyre_grip
    var f_s: float = 0.0 if lin else _slide_on(w_n)
    if cap > 0.0 and clutch_locked:
        var j_c: float = j_e*i*i+j_b
        var w_new: float
        if lin:
            w_new = (w_n+h/j_c*(i*t_eng-tb+r_w*d*v_road))/(1.0+h*r_w*r_w*d/j_c)
        else:
            w_new = w_n+(i*t_eng-tb-r_w*f_s)/j_c*h
        var t_cl: float = t_eng-j_e*i*(w_new-w_n)/h
        if absf(t_cl) > cap:
            clutch_locked = false
        else:
            t_clutch = t_cl
            w_n = w_new
            w_e = w_n*i
    if not (cap > 0.0 and clutch_locked):
        clutch_locked = false
        var slip_w: float = w_e-w_n*i
        var t_cl2: float = 0.0
        if cap > 0.0:
            t_cl2 = cap*signf(slip_w) if absf(slip_w) > 0.5 else clampf(t_eng,-cap,cap)
        t_clutch = t_cl2
        w_e += (t_eng-t_cl2)/j_e*h
        if lin:
            w_n = (w_n+h/j_b*(i*t_cl2-tb+r_w*d*v_road))/(1.0+h*r_w*r_w*d/j_b)
        else:
            w_n += (i*t_cl2-tb-r_w*f_s)/j_b*h
        var slip2: float = w_e-w_n*i
        if cap > 0.0 and (signf(slip2) != signf(slip_w) or absf(slip2) < 0.5) and absf(t_eng) <= cap:
            var wn: float = (j_e*i*w_e+j_b*w_n)/(j_e*i*i+j_b)
            if engage_pending < 0.5 and absf(slip_w) > 20.0:
                engage_pending = 0.5
            clutch_locked = true
            w_n = wn
            w_e = wn*i
    var sl: float = w_n*r_w-v_road
    if lin:
        f_tyre = d*sl
        if absf(f_tyre) > f_cap:
            tyre_grip = false
    else:
        f_tyre = f_s
        if absf(d*sl) <= f_cap or (f_s != 0.0 and signf(sl) != signf(f_s)):
            tyre_grip = true
            regrips += 1
            regrip_pending = maxf(regrip_pending,absf(sl))
    w_w = w_n
    t_shaft = i*t_clutch

## Snapshot for traces / tests / the HUD.
func snapshot() -> Dictionary:
    return {"rpm":rpm(),"rpm_audio":rpm_audio(),"gear":gear,"clutch":clutch_e,"locked":clutch_locked,
        "throttle":throttle,"p_m":p_m,"boost":turbo_b,"fill":fill(),"load":load_acoustic(),
        "t_ind":t_ind,"t_loss":t_loss,"t_clutch":t_clutch,"t_shaft":t_shaft,"twist":phi,
        "w_w":w_w,"v":v_road,"slip":wheel_slip,"grip":tyre_grip,"f_cap":f_cap,"f_tyre":f_tyre,
        "shift":shift_stage,"lim":on_limiter(),"cut":_cut_avg,"dfco":dfco_on,"phase":phase,
        "rpm_road":rpm_road(gear),"w_wheel":w_w}
