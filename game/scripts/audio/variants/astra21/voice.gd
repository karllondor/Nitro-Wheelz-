extends "res://scripts/audio/variants/astra/astra_engine_synth.gd"
## Versioned fork of the 2.0 sample loop. Only the RUN clock and event source
## change. The frozen DSP remains loadable as a byte-identical comparison.
const Mechanics = preload("res://scripts/audio/variants/astra21/mechanics.gd")
const Profiles = preload("res://scripts/audio/variants/astra21/profiles.gd")
const Outflow = preload("res://scripts/audio/variants/astra21/outflow.gd")
const STRIDE := 8
var motor := Mechanics.new()
var dynamics := true
var _until_step := 0
var _step_inc := 0.0
var _inc_slope := 0.0
var _control_us := 0
var generation_wait_us := -1
var _car: Dictionary
var _tune: Dictionary
var _hot := false
var _event_volume_m3 := 0.0005

func configure_car(car: Dictionary, key: String, full := true) -> void:
    _car = car
    _tune = Profiles.tuning(car,key)
    var chambers: int = car.engine.get("cylinders",4)
    var displacement: float = car.engine.get("displacement_cc",500.0*chambers)
    _event_volume_m3 = maxf(displacement*0.000001/chambers,0.0001)
    _blowdown = Outflow.new() if full else Blowdown.new()
    if full:
        _blowdown.port_bias_deg = _tune.get("port_bias_deg",0.0)
    apply_profile(Profiles.acoustic_profile(car.engine,key))
    if full:
        _fd0.resize(128)
        _fd1.resize(128)
        _fd2.resize(128)
        _fd3.resize(128)
    reset_state()

func reset_state() -> void:
    super.reset_state()
    if not _car.is_empty():
        motor = Mechanics.new()
        motor.configure(_car,_tune)
    _until_step = 0
    _step_inc = 0
    _inc_slope = 0
    _hot = false
    _control_us = 0
    generation_wait_us = -1

func set_engine_phase(phase: int, progress: float) -> void:
    var was := start_phase
    super.set_engine_phase(phase,progress)
    if phase == PH_RUN and was != PH_RUN:
        motor.omega = maxf(rpm,1.0)*Mechanics.RAD
        _hot = true
        _until_step = 0

## Units: signed road m/s, grip fraction, pedals 0..1, optional actual gear
## (1-based; zero means estimate), and a forced disconnection for the control.
func telemetry(speed_mps: float, grip: float, brake: float, handbrake: float,
        physics_gear := 0, physics_cut := false, clutch_open := false) -> void:
    var d := motor.drive
    d.signed_mps = speed_mps
    d.grip = grip
    d.brake = brake
    d.handbrake = handbrake
    d.external_gear = physics_gear
    d.external_cut = physics_cut
    d.open = clutch_open

func set_state(speed_kmh: float, gas: float, slip: float, dt: float) -> void:
    if gas != motor.pedal and _control_us == 0:
        _control_us = Time.get_ticks_usec()
    motor.pedal = clampf(gas,0.0,1.0)
    if start_phase != PH_RUN or not dynamics:
        super.set_state(speed_kmh,gas,slip,dt)
        return
    if not _hot:
        var d := motor.drive
        d.gear = clampi(d.external_gear if d.external_gear > 0 else gear_of(speed_kmh),1,d.ratios.size())
        d.wheel = absf(d.signed_mps)/d.radius
        motor.omega = maxf(idle_rpm*Mechanics.RAD,d.wheel*d.ratio())
        _hot = true
    if _prev_gas > 0.55 and gas < 0.15:
        if rpm > 3200.0:
            afterfire = 1.0
        if boost > 0.35:
            _flutter = maxf(_flutter,boost)
    afterfire = 0.0 if gas > 0.4 else maxf(0.0,afterfire-dt*0.85)
    _prev_gas = gas
    var tyre := clampf(slip,0.0,1.0)*clampf(speed_kmh/60.0,0.0,1.0)
    squeal = lerpf(squeal,tyre,1.0-exp(-8.0*dt))
    motor.drive.select_gear(motor.omega/Mechanics.RAD,motor.shift_rpm,gas)
    rpm = motor.omega/Mechanics.RAD
    target_rpm = rpm
    gear = motor.drive.gear
    load = motor.charge
    boost = motor.boost if motor.boost_bar > 0.0 else 0.0
    shifts = motor.drive.shifts
    limiter_hits = motor.cuts
    _cut_timer = 0.0

func _fire() -> float:
    if _blowdown is Outflow:
        _blowdown.filling = load
    if start_phase != PH_RUN or not dynamics:
        return super._fire()
    var disabled := motor.cutting or motor.drive.external_cut or motor.drive.shift_left > motor.drive.shift_seconds*0.64
    _cut_timer = 0.001 if disabled else 0.0
    # Afterfire is an exhaust event. Exclude its additional acoustic energy
    # from positive flywheel work on closed throttle.
    var strength := super._fire()
    var efficiency := minf(1.0+_fire_dev,1.0) if afterfire > 0.0 else 1.0+_fire_dev
    motor.fire(efficiency)
    if _blowdown is Outflow and motor.last_work_j > 0.0:
        # Work per swept event volume estimates indicated mean effective
        # pressure (Pa). Blend gently: head/port acoustic efficiency is unknown.
        var pressure_pa := motor.last_work_j/_event_volume_m3
        strength *= lerpf(0.90,1.07,smoothstep(0.15e6,1.8e6,pressure_pa))
    return strength

func render(frames: int) -> PackedVector2Array:
    var out := PackedVector2Array()
    out.resize(frames)
    if _control_us > 0:
        generation_wait_us = Time.get_ticks_usec()-_control_us
        _control_us = 0
    var physical_run := dynamics and start_phase == PH_RUN
    var span: float = float(frames)/SAMPLE_RATE
    var rev_t: float = clampf((rpm-idle_rpm)/2500.0,0.0,1.0)
    # Crank speed wander: a slow random walk, strongest at idle.
    _wander_t -= span
    if _wander_t <= 0.0:
        _wander_target = _rng.randf_range(-1.0,1.0)
        _wander_t = _rng.randf_range(0.08,0.30)
    _wander += (_wander_target-_wander)*minf(1.0,span/0.15)
    var cyc_inc: float = rpm*(1.0+_wander*wander*lerpf(1.0,0.25,rev_t))/120.0/SAMPLE_RATE
    var lw_pre: float = 1.0-smoothstep(idle_rpm+300.0,maxf(low_voice_end_rpm,idle_rpm+400.0),rpm)
    # Reconstruct the frozen single-pulse energy for this operating point.
    var tau: float = lerpf(0.0019,0.0010,load)
    var att: float = lerpf(0.00010,0.00004,load)
    _lw = 1.0-smoothstep(idle_rpm+300.0,maxf(low_voice_end_rpm,idle_rpm+400.0),rpm)
    var lw: float = _lw
    var bridgeport := full_range_acoustics and layout.contains("ROTARY")
    var continuous := full_range_acoustics and (start_phase == PH_RUN or bridgeport)
    var acoustics := FullRange.weights(rpm,idle_rpm,limit_rpm,load,lw,bridgeport) if continuous else Vector4.ZERO
    var chamber_mix := acoustics.x if continuous else lw
    var voicing: bool = lw > 0.0 or continuous
    if voicing:
        var idle_fire_hz: float = idle_rpm/120.0*float(cylinders)
        tau = lerpf(tau,low_pulse/maxf(firing_hz(),maxf(idle_fire_hz,1.0)),lw*lw)
        att = lerpf(att,low_attack_s,lw*lw)
    var pulse_energy := Blowdown.reference_energy(exp(-1.0/(tau*SAMPLE_RATE)), exp(-1.0/(att*SAMPLE_RATE)))
    var rotary := layout.contains("ROTARY")
    _blowdown.full_range = continuous
    _blowdown.follow_seed(_rng.seed)
    var bank0 := _blowdown.bank0
    var bank1 := _blowdown.bank1
    var open_at := _blowdown.next_open-_completed_cycles
    var pop_decay: float = exp(-1.0/(0.009*SAMPLE_RATE))
    var mech_decay: float = exp(-1.0/(0.0006*SAMPLE_RATE))
    var rasp: float = lerpf(0.12,0.55,load)
    if lw_pre > 0.0:
        # Low voice: the pulse itself stays smooth; the hiss comes from the continuous tail-pipe flow instead
        # (real low-rev high band is steady noise, not a burst per firing).
        rasp *= lerpf(1.0,low_rasp,lw_pre)
    var body_k: float = lerpf(0.10,0.22,load)
    var rev: float = clampf(rpm/limit_rpm,0.0,1.0)
    var g_body: float = 0.55
    var g_boom: float = lerpf(1.0,0.55,rev)*boom_gain
    var g_pipe: float = lerpf(0.55,0.95,load)
    if voicing:
        g_boom *= lerpf(1.0,low_boom,lw)
        g_pipe *= lerpf(1.0,low_pipe,lw)
    var flow: float = _flow
    var k_flow: float = 1.0
    if voicing:
        k_flow = 1.0-exp(-1.0/(low_flow/maxf(firing_hz(),1.0)*SAMPLE_RATE))
    # Low voice: muffler chambers (FDN), tail-pipe radiation.
    var fd0: PackedFloat32Array = _fd0
    var fd1: PackedFloat32Array = _fd1
    var fd2: PackedFloat32Array = _fd2
    var fd3: PackedFloat32Array = _fd3
    _fd0 = PackedFloat32Array()
    _fd1 = PackedFloat32Array()
    _fd2 = PackedFloat32Array()
    _fd3 = PackedFloat32Array()
    var fdw: int = _fdw
    var fd_ph: int = _fd_ph
    var fd_x: float = _fd_x
    var fd_y0: float = _fd_y0
    var fd_y1: float = _fd_y1
    var fl0: float = _fl[0]
    var fl1: float = _fl[1]
    var fl2: float = _fl[2]
    var fl3: float = _fl[3]
    var fh0: float = _fl[4]
    var fh1: float = _fl[5]
    var fh2: float = _fl[6]
    var fh3: float = _fl[7]
    var full_chambers := _blowdown is Outflow
    var chamber_rate: float = SAMPLE_RATE if full_chambers else SAMPLE_RATE*0.5
    var line_scale := 2 if full_chambers else 1
    var chamber_mask := 127 if full_chambers else 63
    var k_fhp: float = 1.0-exp(-TAU*110.0/chamber_rate)
    var rad_x: float = _rad_x
    var rad_y: float = _rad_y
    var muf: float = muffle
    var k_fdn: float = 1.0-exp(-TAU*muffle_damp_hz/chamber_rate)
    var t60: float = maxf(muffle_t60_ms,1.0)*0.001*chamber_rate
    var n0: int = _fdn_len[0]*line_scale
    var n1: int = _fdn_len[1]*line_scale
    var n2: int = _fdn_len[2]*line_scale
    var n3: int = _fdn_len[3]*line_scale
    var g_f0: float = 0.5*pow(10.0,-3.0*float(n0)/t60)
    var g_f1: float = 0.5*pow(10.0,-3.0*float(n1)/t60)
    var g_f2: float = 0.5*pow(10.0,-3.0*float(n2)/t60)
    var g_f3: float = 0.5*pow(10.0,-3.0*float(n3)/t60)
    var g_lv: float = low_level*9.0
    if continuous:
        # Chamber pressure accumulates as successive pulses overlap. Taper
        # gain before the shared exhaust saturator as the event density grows.
        g_lv *= lerpf(0.24,1.0,lw*lw)
    # The unmuffled share (the crack of each pulse) belongs to idle and light revs; toward the hand-over the voice
    # is all chamber sound, so it meets the v0.1.66 timbre smoothly.
    var dry_w: float = (1.0-muf)*lw
    # Deep idle (lw = 1): the low voice replaces the v0.1.66 exhaust body completely, so its resonators are not
    # run at all (they resume as the revs rise; their weight then starts from zero, so no step is heard).
    var lv_only: bool = lw >= 1.0
    dry_w += acoustics.y
    var g_dry: float = dry_w*g_lv
    var g_wet: float = (1.0-dry_w)*g_lv*0.5   # x 1/2: the chamber outputs are unscaled Hadamard sums
    var rad_k: float = SAMPLE_RATE/(TAU*400.0)
    var k_rad: float = 1.0-exp(-TAU*lerpf(radiate_hz,radiate_load_hz,load)/SAMPLE_RATE)
    var rad_w: float = radiate*lw*lw+acoustics.z
    var air: float = _air
    # Entering the low voice (from high revs or after a reset): start the chambers and the radiation from rest,
    # otherwise stale chamber contents / an old derivative sample would come out as a burst or a click.
    var lv_prime: bool = voicing and not _lv_on
    _lv_on = voicing
    if lv_prime:
        fd0.fill(0.0)
        fd1.fill(0.0)
        fd2.fill(0.0)
        fd3.fill(0.0)
        fd_ph = 0
        fd_x = 0.0
        fd_y0 = 0.0
        fd_y1 = 0.0
        flow = _a0+_a1
        fl0 = 0.0
        fl1 = 0.0
        fl2 = 0.0
        fl3 = 0.0
        fh0 = 0.0
        fh1 = 0.0
        fh2 = 0.0
        fh3 = 0.0
        rad_y = 0.0
        rad_x = _t_last
        air = _t_last
        _bz1 = 0.0
        _bz2 = 0.0
        _by1 = 0.0
        _by2 = 0.0
        _mk1 = 0.0
        _mk2 = 0.0
        _spd_dev = 0.0
        _sync_ticks()
    # Low voice v4 (see lv_bass): slow idle hunting, the crank's response to each combustion, the bass boom and the
    # valvetrain ticks. All of it is weighted by lw (nothing of it above low_voice_end_rpm).
    if voicing:
        _lvw_t -= span
        if _lvw_t <= 0.0:
            _lvw_target = _rng_lv.randf_range(-1.0,1.0)
            _lvw_t = _rng_lv.randf_range(0.35,1.1)
        _lvw += (_lvw_target-_lvw)*minf(1.0,span/0.45)
    # Idle hunting is the idle-air control at work: closed throttle, near idle only.
    var lv_hunt: float = _lvw*lv_wander*(1.0-load)*(1.0-smoothstep(idle_rpm,idle_rpm+400.0,rpm))
    var spd_dev: float = _spd_dev
    # The same combustion scatter moves a faster crank less (flywheel energy ~ rpm^2), and with the throttle open
    # the combustion itself is steadier (a real engine's cycle-to-cycle scatter falls several-fold from idle to load).
    var irr: float = minf(idle_rpm/maxf(rpm,1.0),1.0)
    # Scale: a warm idle delivers ~25-50 J per firing into a crank and flywheel holding ~450-650 J, so a 5 % stronger
    # or weaker combustion moves the crank speed by ~0.1-0.3 %; the idle control takes a few hundred ms to pull it
    # back. (A larger answer smears the firing harmonics far beyond a real idle: engine_audio_test's cross-plane check.)
    var rough_k: float = 0.0125*lv_rough*irr*irr*lerpf(1.0,0.3,load)
    var run_dev: bool = start_phase == PH_RUN
    var kick_w: float = lerpf(1.0,lv_kick,lw)
    var tick_at: float = _tick_at
    var tick_i: int = _tick_i
    var n_ticks: int = 0 if bridgeport else _tick_ph.size()
    var g_tick: float = 2.6*mech_level*lv_ticks*lw   # (a rotary has no valvetrain: its mech level is low)
    var cz: Vector3 = _coef["bass"]
    var cz_x: float = cz.x
    var cz_y: float = cz.y
    var cz_z: float = cz.z
    # (under load the note itself grows: the boom and the body take a smaller share, as in real low-rev pulls)
    var g_bass: float = 2.4*lv_bass*lw*lw*lerpf(1.0,0.25,load)
    # v4 adds the boom, the pipe body and a longer pulse: the low voice is trimmed back so the idle keeps its headroom
    # (idle peaks under 0.5, audio_regression_test) and the low revs stay near the v3 level; no trim at the hand-over.
    var lv_out: float = lerpf(1.0,LV_OUT,lw)
    var cy: Vector3 = _coef["body"]
    var cy_x: float = cy.x
    var cy_y: float = cy.y
    var cy_z: float = cy.z
    var g_body_lv: float = 0.8*lv_body*lw*lw*lerpf(1.0,0.35,load)
    if start_phase == PH_CRANK:
        # Cranking: no combustion, only the air the pistons push out at starter speed, so the boom and the pipe body
        # barely ring (the real start: the low end sits ~15 dB under the starter whine).
        g_bass *= 0.25
        g_body_lv *= 0.25
    var by1: float = _by1
    var by2: float = _by2
    var bz1: float = _bz1
    var bz2: float = _bz2
    var cm2: Vector3 = _coef["mech2"]
    var cm2_x: float = cm2.x
    var cm2_y: float = cm2.y
    var cm2_z: float = cm2.z
    var mk1: float = _mk1
    var mk2: float = _mk2
    var k_air: float = 1.0-exp(-TAU*lerpf(3800.0,6100.0,acoustics.z)/SAMPLE_RATE)
    var g_rasp: float = lerpf(0.12,0.60,load)*lerpf(0.6,1.4,rev)
    var g_intake: float = lerpf(0.0,0.75,load)*rev*intake_gain
    var g_mech: float = MECH_GAIN*lerpf(1.0,0.55,load)*lerpf(0.8,1.6,rev)
    # Valvetrain at low revs: a real head has 8-32 valves, so between firings it ticks continuously (lifters,
    # rockers, injectors), not once per firing. tick_th: chance per sample of an extra tick (noise2 is uniform).
    var tick_th: float = 2.0
    var tick_amp: float = 0.0
    if voicing:
        g_mech *= lerpf(1.0,low_mech,lw)
        tick_th = 1.0-2.0*minf(0.25,6.0*firing_hz()/SAMPLE_RATE)
        # (v4: a faint bed under the cam-synchronous ticks: the distinct ones carry the mechanics)
        tick_amp = 0.22*mech_level*lw*lerpf(1.0,0.4,lw)
    if bridgeport:
        g_mech = 0.0
        tick_amp = 0.0
    var g_jet: float = JET_GAIN*jet*lerpf(0.12,1.0,load*load)*lerpf(0.55,1.25,rev)
    if voicing:
        # Idle / light load only: under load the flow noise is already up (load squared above).
        g_jet *= lerpf(1.0,low_jet,lw*(1.0-load))
    var jlp_hz: float = 2400.0
    var jhp_hz: float = 500.0
    if voicing:
        # Low revs: the tail-pipe jet is slow and wide, so its turbulence starts low (Strouhal ~0.2 U/D: a
        # few hundred Hz at idle) and keeps the low-mid "breath" going between pulses.
        # v6 (issue #109, owner: "the samples are too noisy"): with the old 1.9 kHz corner this flow noise was
        # 55-75 % of the idle's 0.4-5 kHz and the steady hiss over every car. Measured by muting each noise layer
        # at the same rpm / load: the engine's own pulses barely reach above 400 Hz at idle, so above ~650 Hz
        # the jet was pure hiss. At 650 Hz the 1-2.5 kHz idle hiss drops 72-89 %, the 150-400 Hz breath stays
        # (-3 to -6 %), 0-150 Hz is untouched, and from 3,600 rpm up nothing changes (lw = 0).
        jlp_hz = lerpf(2400.0,low_jet_hz.y,lw)
        jhp_hz = lerpf(500.0,low_jet_hz.x,lw)
    var k_jlp: float = 1.0-exp(-TAU*jlp_hz/SAMPLE_RATE)
    var k_jhp: float = 1.0-exp(-TAU*jhp_hz/SAMPLE_RATE)
    var amp: float = master*0.66*lerpf(0.85,1.0,load)*lerpf(0.85,1.35,rev)
    # Soft saturation of the exhaust note, harder under load.
    var drive: float = lerpf(0.35,0.9,load)
    var make_up: float = 1.0+drive*0.25
    # Resonator coefficients as plain floats: a Vector3 member read inside the
    # per-sample loop costs far more than a local (v0.1.63 profiling).
    var cb: Vector3 = _coef["boom"]
    var cp: Vector3 = _coef["pipe"]
    var cr: Vector3 = _coef["rasp"]
    var ci: Vector3 = _coef["intake"]
    var cm: Vector3 = _coef["mech"]
    var cb_x: float = cb.x
    var cb_y: float = cb.y
    var cb_z: float = cb.z
    var cp_x: float = cp.x
    var cp_y: float = cp.y
    var cp_z: float = cp.z
    var cr_x: float = cr.x
    var cr_y: float = cr.y
    var cr_z: float = cr.z
    var ci_x: float = ci.x
    var ci_y: float = ci.y
    var ci_z: float = ci.z
    var cm_x: float = cm.x
    var cm_y: float = cm.y
    var cm_z: float = cm.z
    var room_l1: int = ROOM_L.x
    var room_l2: int = ROOM_L.y
    var room_r1: int = ROOM_R.x
    var room_r2: int = ROOM_R.y
    var k_damp: float = 1.0-exp(-TAU*pipe_damp_hz/SAMPLE_RATE)
    var hr: float = header_reflect
    var tr: float = tail_reflect
    if voicing:
        hr = clampf(hr*lerpf(1.0,low_ring,lw),-0.7,0.7)
        tr = clampf(tr*lerpf(1.0,low_ring,lw),-0.7,0.7)
    var two_banks: bool = _banks > 1
    var room_g: float = room
    # Tyres: same level for every car (not scaled by engine loudness), kept
    # under the engine (v0.1.21: -2.5 dB, "no exaggerated tyre noise").
    var sq_amp: float = SQUEAL_GAIN*squeal
    # Squeal pitch wanders (random walk) and rises a little with slip.
    for k in range(3):
        _sq_drift[k] = clampf(_sq_drift[k]*0.94+_rng.randf_range(-0.035,0.035),-0.12,0.12)
    var f0: float = (860.0+340.0*squeal)*(1.0+_sq_drift[0])
    var q0: Vector3 = _reso(f0,38.0)
    var q1: Vector3 = _reso(f0*1.93*(1.0+_sq_drift[1]*0.5),70.0)
    var q2: Vector3 = _reso(520.0*(1.0+_sq_drift[2]),260.0)
    var q0_x: float = q0.x
    var q0_y: float = q0.y
    var q0_z: float = q0.z
    var q1_x: float = q1.x
    var q1_y: float = q1.y
    var q1_z: float = q1.z
    var q2_x: float = q2.x
    var q2_y: float = q2.y
    var q2_z: float = q2.z
    if _rng.randf() < 0.08:
        _sq_flutter_rate = _rng.randf_range(9.0,24.0)
        _sq_gain_target = _rng.randf_range(0.65,1.0)
    var fl_inc: float = _sq_flutter_rate/SAMPLE_RATE
    var fl_depth: float = 0.35
    scrape = lerpf(scrape,scrape_target,0.35)
    var sc_amp: float = master*scrape
    var s1: Vector3 = _reso(1900.0,1300.0)
    var s2: Vector3 = _reso(430.0,260.0)
    var s1_x: float = s1.x
    var s1_y: float = s1.y
    var s1_z: float = s1.z
    var s2_x: float = s2.x
    var s2_y: float = s2.y
    var s2_z: float = s2.z
    # Hot state in locals (much faster than member access in GDScript).
    # The delay-line arrays are taken out of the members while rendering so
    # writes do not trigger a copy-on-write of the whole buffer.
    var hb0: PackedFloat32Array = _hb0
    var hb1: PackedFloat32Array = _hb1
    var tb: PackedFloat32Array = _tb
    var rb: PackedFloat32Array = _rb
    _hb0 = PackedFloat32Array()
    _hb1 = PackedFloat32Array()
    _tb = PackedFloat32Array()
    _rb = PackedFloat32Array()
    var cyc: float = _cycle
    var next_fire: float = _next_fire
    var a0: float = _a0
    var a1: float = _a1
    var mech: float = _mech
    var pop: float = _pop
    var body: float = _body
    var b1: float = _b1
    var b2: float = _b2
    var p1: float = _p1
    var p2: float = _p2
    var r1: float = _r1
    var r2: float = _r2
    var i1: float = _i1
    var i2: float = _i2
    var m1: float = _m1
    var m2: float = _m2
    var jh: float = _jh
    var jh2: float = _jh2
    var jl: float = _jl
    var hl0: float = _hl0
    var hl1: float = _hl1
    var tl: float = _tl
    var rl: float = _rl
    var dc_x: float = _dc_x
    var dc_y: float = _dc_y
    var seed: int = _seed
    var seed2: int = _seed2
    var w: int = _w
    var hd0: int = _hd0
    var hd1: int = _hd1
    var td: int = _td
    var lag: int = _lag
    var squealing: bool = sq_amp > 0.002
    var sq_scale: float = sq_amp*tyre_gain
    var sq0: float = _sq_state[0]
    var sq1: float = _sq_state[1]
    var sq2: float = _sq_state[2]
    var sq3: float = _sq_state[3]
    var sq4: float = _sq_state[4]
    var sq5: float = _sq_state[5]
    var fl_ph: float = _sq_flutter_ph
    var turbo_on: bool = turbo_level > 0.0 and (boost > 0.02 or _flutter > 0.01)
    # Start-up: OFF = engine / exhaust / turbo silent; CRANKING / CATCH = starter motor + compression rhythm.
    var eng_g: float = 0.0 if start_phase == PH_OFF else 1.0
    if start_phase == PH_OFF:
        turbo_on = false
    var cranking: bool = start_phase == PH_CRANK
    # (starter v3: when it catches, the whine is gone within ~40 ms, as in the real start: 0.12 of the 0.35 s catch)
    var coupled_start := mechanical_start and (cranking or start_phase == PH_CATCH)
    var starting: bool = not mechanical_start and (cranking or (start_phase == PH_CATCH and start_t < 0.12))
    var st_ph: float = _st_ph
    var st_hum: float = _st_hum
    var st_lp: float = _st_lp
    var st_click: float = _st_click
    var st_cl: float = 0.0
    var st_mesh: float = 0.0
    var st_hinc: float = 0.0
    var st_amp: float = 0.0
    var cyl_f: float = float(cylinders)
    # Fewer cylinders: fewer, bigger compression strokes per turn, so the crank speed swings more (V8 +-8 % measured).
    var cdepth: float = comp_depth*4.0/maxf(cyl_f,1.0)
    var click_decay: float = exp(-1.0/(0.004*SAMPLE_RATE))
    var sb0: float = _st_b[0]
    var sb1: float = _st_b[1]
    var sb2: float = _st_b[2]
    var sb3: float = _st_b[3]
    var h1c: Vector3 = _reso(1150.0,520.0)
    var h2c: Vector3 = _reso(2700.0,1100.0)
    var wsp: float = 1.0          # starter motor speed (x its cranking speed)
    if starting:
        if _st_click2 and cranking and start_t >= 0.06:
            st_click = maxf(st_click,0.7)   # pinion meets the flywheel
            _st_click2 = false
        var sp: float = rpm/maxf(crank_rpm,1.0)
        if cranking:
            wsp = sp
            st_mesh = rpm/60.0*ring_teeth/SAMPLE_RATE
            st_hinc = starter_hz*sp/SAMPLE_RATE
            st_amp = master*starter_level*0.34   # (real start: the running engine ~12 dB over the cranking)
        else:
            # It caught: the engine runs away from the starter (a short overrun, pitch up) and the pinion lets go.
            var off: float = smoothstep(0.0,0.12,start_t)
            wsp = 1.0+0.35*off
            st_mesh = crank_rpm/60.0*ring_teeth*wsp/SAMPLE_RATE
            st_hinc = starter_hz*wsp/SAMPLE_RATE
            st_amp = master*starter_level*0.34*(1.0-off)*(1.0-off)
    # Starter whine: six narrow noise-driven resonances (gear mesh, armature) at the measured ratios; their centres
    # follow the motor speed (updated every 8 samples), so they swing with every compression stroke.
    var wsr: float = TAU*starter_whine_hz/SAMPLE_RATE
    var wr0: float = exp(-PI*WHINE_BW[0]/SAMPLE_RATE)
    var wr1: float = exp(-PI*WHINE_BW[1]/SAMPLE_RATE)
    var wr2: float = exp(-PI*WHINE_BW[2]/SAMPLE_RATE)
    var wr3: float = exp(-PI*WHINE_BW[3]/SAMPLE_RATE)
    var wr4: float = exp(-PI*WHINE_BW[4]/SAMPLE_RATE)
    var wr5: float = exp(-PI*WHINE_BW[5]/SAMPLE_RATE)
    var wf0: float = wsr*WHINE_RATIO[0]
    var wf1: float = wsr*WHINE_RATIO[1]
    var wf2: float = wsr*WHINE_RATIO[2]
    var wf3: float = wsr*WHINE_RATIO[3]
    var wf4: float = wsr*WHINE_RATIO[4]
    var wf5: float = wsr*WHINE_RATIO[5]
    var wg0: float = (1.0-wr0*wr0)*sin(wf0)*WHINE_AMP[0]
    var wg1: float = (1.0-wr1*wr1)*sin(wf1)*WHINE_AMP[1]
    var wg2: float = (1.0-wr2*wr2)*sin(wf2)*WHINE_AMP[2]
    var wg3: float = (1.0-wr3*wr3)*sin(wf3)*WHINE_AMP[3]
    var wg4: float = (1.0-wr4*wr4)*sin(wf4)*WHINE_AMP[4]
    var wg5: float = (1.0-wr5*wr5)*sin(wf5)*WHINE_AMP[5]
    var wq0: float = wr0*wr0
    var wq1: float = wr1*wr1
    var wq2: float = wr2*wr2
    var wq3: float = wr3*wr3
    var wq4: float = wr4*wr4
    var wq5: float = wr5*wr5
    var wzr: float = exp(-PI*STARTER_WHIRR_BW/SAMPLE_RATE)
    var wzf: float = TAU*STARTER_WHIRR_HZ/SAMPLE_RATE
    var wzg: float = (1.0-wzr*wzr)*sin(wzf)
    var wzq: float = wzr*wzr
    var wzc: float = 0.0
    var za: float = _wz[0]
    var zb: float = _wz[1]
    var tg: float = _wz[2]
    var zh: float = _wz[3]
    var k_zhp: float = 1.0-exp(-TAU*STARTER_WHIRR_HP/SAMPLE_RATE)
    var tg_decay: float = exp(-1.0/(0.0006*SAMPLE_RATE))
    var wc0: float = 0.0
    var wc1: float = 0.0
    var wc2: float = 0.0
    var wc3: float = 0.0
    var wc4: float = 0.0
    var wc5: float = 0.0
    var wa0: float = _wh[0]
    var wb0: float = _wh[1]
    var wa1: float = _wh[2]
    var wb1: float = _wh[3]
    var wa2: float = _wh[4]
    var wb2: float = _wh[5]
    var wa3: float = _wh[6]
    var wb3: float = _wh[7]
    var wa4: float = _wh[8]
    var wb4: float = _wh[9]
    var wa5: float = _wh[10]
    var wb5: float = _wh[11]
    var h1x: float = h1c.x
    var h1y: float = h1c.y
    var h1z: float = h1c.z
    var h2x: float = h2c.x
    var h2y: float = h2c.y
    var h2z: float = h2c.z
    var t_inc: float = lerpf(turbo_hz.x,turbo_hz.y,boost)/SAMPLE_RATE
    # A full-boost KITSUNE doubles its 8.2 kHz whistle to 16.4 kHz.
    # Fade this partial smoothly to zero before the 11.025 kHz Nyquist limit.
    var whistle_second: float = 0.28
    if bandlimit_turbo:
        whistle_second *= 1.0-smoothstep(0.40,0.49,2.0*t_inc)
    var g_whistle: float = turbo_level*0.062*boost*lerpf(0.35,1.0,load)*master
    var g_flut: float = turbo_level*turbo_flutter*0.55*master
    var tfl_decay: float = exp(-1.0/(0.32*SAMPLE_RATE))
    var t_ph: float = _turbo_ph
    var t_fph: float = _turbo_fph
    var t_lp: float = _turbo_lp
    var t_fl: float = _flutter
    var sq_g: float = _sq_gain
    var sq_g_target: float = _sq_gain_target
    var overrun_pressure := _overrun_pressure
    for i in range(frames):
        var previous_cycle := cyc
        var spd: float = 1.0
        var gcr: float = 1.0
        if coupled_start:
            cyc += _starter.step(cyc, start_phase == PH_CATCH)
            rpm = _starter.omega * (60.0 / TAU)
        elif physical_run:
            if _until_step == 0:
                var before := motor.omega
                motor.step(float(STRIDE)/SAMPLE_RATE)
                rpm = motor.omega/Mechanics.RAD
                _step_inc = before/(2.0*TAU*SAMPLE_RATE)
                _inc_slope = (motor.omega-before)/(2.0*TAU*SAMPLE_RATE*STRIDE)
                _until_step = STRIDE
            cyc += _step_inc+0.5*_inc_slope
            _step_inc += _inc_slope
            _until_step -= 1
        elif cranking:
            # Every compression stroke slows the crank while the piston compresses (slowly) and lets it run up again
            # after top dead centre (quickly): the shape measured on a real start.
            var cph: float = cyc*cyl_f
            cph -= floorf(cph)
            if cph < 0.3:
                gcr = -cos(cph*10.471976)
            else:
                gcr = cos((cph-0.3)*4.4879895)
            spd = 1.0+cdepth*gcr
            cyc += cyc_inc*spd
        elif voicing:
            # Idle: the crank never turns at one speed (slow hunting + the last combustions).
            cyc += cyc_inc*(1.0+(spd_dev+lv_hunt)*lw)
        else:
            cyc += cyc_inc
        if cyc >= next_fire and eng_g > 0.0 and (not coupled_start or rpm > 1.0):
            var ignition_cycle := _completed_cycles+next_fire
            _next_fire = next_fire
            _pop = pop
            var event_slot := _slot
            var st: float = _fire()
            if bridgeport:
                st *= FullRange.rotary_strength(event_slot,rpm,idle_rpm,load)
            next_fire = _next_fire
            pop = _pop
            _blowdown.schedule(ignition_cycle, _fire_bank, st, _fire_dev, rotary)
            open_at = _blowdown.next_open-_completed_cycles
            if voicing:
                mech += _mech_kick*kick_w
                if run_dev:
                    spd_dev = clampf(spd_dev*0.9+rough_k*_fire_dev,-0.06,0.06)
            else:
                mech += _mech_kick
        if cyc >= open_at:
            var cycle_step := maxf(cyc-previous_cycle, 1.0e-12)
            var age := clampf((cyc-open_at)/cycle_step, 0.0, 1.0)
            _blowdown.release(w, age, cycle_step*120.0*SAMPLE_RATE, idle_rpm, load, pulse_energy, SAMPLE_RATE, rotary)
            open_at = _blowdown.next_open-_completed_cycles
        if cyc >= 1.0:
            cyc -= 1.0
            _completed_cycles += 1
            open_at -= 1.0
            next_fire -= 1.0
            tick_at -= 1.0
        seed = (seed*1103515245+12345) & 0x7fffffff
        var noise: float = float(seed)/1073741823.5-1.0
        seed2 = (seed2*1664525+1013904223) & 0x7fffffff
        var noise2: float = float(seed2)/1073741823.5-1.0
        if voicing and n_ticks > 0 and cyc >= tick_at:
            # Valvetrain tick at its crank angle; no two alike.
            mech += _tick_amp[tick_i]*g_tick*(1.0+0.35*noise)
            var nx: int = tick_i+1
            if nx >= n_ticks:
                tick_at += _tick_ph[0]+1.0-_tick_ph[tick_i]
                tick_i = 0
            else:
                tick_at += _tick_ph[nx]-_tick_ph[tick_i]
                tick_i = nx
        var pulse_pos := w & Blowdown.RING_MASK
        a0 = bank0[pulse_pos]
        bank0[pulse_pos] = 0.0
        pop *= pop_decay
        mech *= mech_decay
        if noise2 > tick_th:
            mech += (noise+1.0)*tick_amp
        # Blow-down pulse with turbulent flow noise, through its header.
        var hp: int = w & 511
        hl0 += (hb0[(w-hd0) & 511]-hl0)*k_damp
        var h: float = a0*(1.0+noise*rasp)+hr*hl0
        hb0[hp] = h
        if two_banks:
            a1 = bank1[pulse_pos]
            bank1[pulse_pos] = 0.0
            hl1 += (hb1[(w-hd1) & 511]-hl1)*k_damp
            hb1[hp] = a1*(1.0+noise2*rasp)+hr*hl1
            h += hb1[(w-lag) & 511]
        var x: float = h+noise*pop*1.4
        if continuous:
            # Pressure bursts on lift and fuel cut pass through the pipe;
            # a raw white discontinuity plus radiation would rail at redline.
            overrun_pressure += (noise*pop-overrun_pressure)*0.23
            x = h+overrun_pressure*0.66
        var ex: float = 0.0
        if not lv_only:
            body += (x-body)*body_k
            var yb: float = cb_z*x+cb_x*b1-cb_y*b2
            b2 = b1
            b1 = yb
            var yp: float = cp_z*x+cp_x*p1-cp_y*p2
            p2 = p1
            p1 = yp
            var yr: float = cr_z*x+cr_x*r1-cr_y*r2
            r2 = r1
            r1 = yr
            ex = body*g_body+yb*g_boom*6.0+yp*g_pipe*3.0+yr*g_rasp*2.0
        if voicing:
            # Muffler chambers: four delay lines with a Hadamard mix and absorbing walls (highs die first). Each
            # pulse is spread over tens of ms into a dense, irregular response instead of ringing a few fixed
            # resonances; muffle = how much of the sound takes that path (stock > sport > straight pipe).
            # (Hadamard, not Householder: a Householder mix rings the sum of all chambers at ~200 Hz.)
            # B retains half-rate processing. C preserves propagation time at full rate.
            fd_x += x
            var hs: float = fd_y1
            if full_chambers or fd_ph == 1:
                var fi: int = fdw & chamber_mask
                var d0: float = fd0[(fdw-n0) & chamber_mask]
                var d1: float = fd1[(fdw-n1) & chamber_mask]
                var d2: float = fd2[(fdw-n2) & chamber_mask]
                var d3: float = fd3[(fdw-n3) & chamber_mask]
                var ha: float = d0+d1
                var hb: float = d0-d1
                var hc: float = d2+d3
                var he: float = d2-d3
                fl0 += (ha+hc-fl0)*k_fdn      # (the Hadamard 1/2 is folded into the feedback gains)
                fl1 += (hb+he-fl1)*k_fdn
                fl2 += (ha-hc-fl2)*k_fdn
                fl3 += (hb-he-fl3)*k_fdn
                # Chambers do not hold a steady (sub-firing) pressure: the loop leaks below ~110 Hz.
                fh0 += (fl0-fh0)*k_fhp
                fh1 += (fl1-fh1)*k_fhp
                fh2 += (fl2-fh2)*k_fhp
                fh3 += (fl3-fh3)*k_fhp
                var xin: float = fd_x*(0.5 if full_chambers else 0.25)
                fd0[fi] = xin+g_f0*(fl0-fh0)
                fd1[fi] = xin+g_f1*(fl1-fh1)
                fd2[fi] = xin+g_f2*(fl2-fh2)
                fd3[fi] = xin+g_f3*(fl3-fh3)
                fdw += 1
                fd_x = 0.0
                fd_y0 = fd_y1
                fd_y1 = ha+hc
                hs = fd_y1 if full_chambers else (fd_y0+fd_y1)*0.5
                fd_ph = 0
            else:
                fd_ph = 1
            var lv_ex: float = x*g_dry+hs*g_wet
            ex += (lv_ex-ex)*chamber_mix
        # Tail pipe: the whole exhaust note rings through its modes.
        tl += (tb[(w-td) & 511]-tl)*k_damp
        var t_out: float = ex+tr*tl
        tb[hp] = t_out
        var t_mix: float = t_out
        var bass: float = 0.0
        if voicing:
            # Tail-pipe radiation: an open pipe end radiates the change of its flow (+6 dB/octave) up to the
            # tip corner, so the firing fundamental is weak and its harmonics carry the note.
            var dr: float = (t_out-rad_x)*rad_k
            rad_x = t_out
            rad_y += (dr-rad_y)*k_rad
            t_mix = t_out+(rad_y-t_out)*rad_w
            # v4: the muffler volume and the tail pipe form a Helmholtz resonator (60-110 Hz) that rings from one
            # firing into the next: the bass body, a rumble. What leaves the pipe is the change of that flow, so the
            # radiated sound drives it (no sub-bass under the firing note). Added after the soft saturation below:
            # the bass must not squeeze the rest of the note.
            bass = cz_z*t_mix+cz_x*bz1-cz_y*bz2
            bz2 = bz1
            bz1 = bass
            # ... and the pipe between muffler and tip resonates at a few hundred Hz: the warm body of the note.
            var bdy: float = cy_z*t_mix+cy_x*by1-cy_y*by2
            by2 = by1
            by1 = bdy
            t_mix += bdy*g_body_lv
            # A few metres of air and the car body soften the very top (real idle falls ~3 dB/octave above 1 kHz).
            air += (t_mix-air)*k_air
            t_mix += (air-t_mix)*lw
        var xi: float = noise*(0.25+a0+a1)
        if continuous:
            # Coherent excitation of the runner resonance grows with charge.
            xi = lerpf(xi,(a0+a1)*1.25,acoustics.w)
        var yi: float = ci_z*xi+ci_x*i1-ci_y*i2
        i2 = i1
        i1 = yi
        var xm: float = noise2*mech
        var ym: float = cm_z*xm+cm_x*m1-cm_y*m2
        m2 = m1
        m1 = ym
        if voicing:
            # v4: the valve ticks also ring a higher, metallic mode of the head (a tick, not a thud).
            # v6: at half the v4 level: with the jet hiss gone the 5-11 kHz band of a real idle sits 1-14 dB
            # (median ~3 dB) under its 2.5-5 kHz band; at 0.8 ours was level with it (a sizzle on every tick).
            var ym2: float = cm2_z*xm+cm2_x*mk1-cm2_y*mk2
            mk2 = mk1
            mk1 = ym2
            ym += ym2*0.4*lw
        # Turbulent jet at the pipe exit: band-passed noise that breathes
        # with every exhaust pulse (where a real recording's 1-4 kHz is).
        # Low revs: the flow at the tail pipe never stops between pulses (smoothed pulse envelope).
        var drive_j: float = a0+a1
        if voicing:
            flow += (drive_j-flow)*k_flow
            drive_j += (flow-drive_j)*lw
        jh += (noise2*(drive_j+0.02)-jh)*k_jlp
        jh2 += (jh-jh2)*k_jlp
        jl += (jh2-jl)*k_jhp
        var mix: float = t_mix+yi*g_intake*1.6+(jh2-jl)*g_jet
        # DC blocker (pulses are one-sided pressure).
        var dc: float = mix-dc_x+0.996*dc_y
        dc_x = mix
        dc_y = dc
        var e: float = dc*amp
        e = e*make_up/(1.0+drive*(e if e >= 0.0 else -e))
        var s: float = (e+ym*g_mech*amp)*engine_gain*eng_g
        if voicing:
            s += bass*g_bass*amp*engine_gain*eng_g
            s *= lv_out
        if coupled_start:
            s += _starter.sound(noise, noise2) * master * starter_level * engine_gain * 0.23
        elif starting:
            # Starter v3 / v4: the motor whine (six wavering tones, since v4 over a broadband whirr) carries the
            # sound; the pinion against the ring gear (tooth hits through two housing resonances), the brushes and
            # the armature hum sit under it. Pitch and level follow the motor speed: quiet and low while a piston
            # compresses, up again after top dead centre.
            if (i & 7) == 0:
                var sf: float = wsp*spd
                wc0 = 2.0*wr0*cos(wf0*sf)
                wc1 = 2.0*wr1*cos(wf1*sf)
                wc2 = 2.0*wr2*cos(wf2*sf)
                wc3 = 2.0*wr3*cos(wf3*sf)
                wc4 = 2.0*wr4*cos(wf4*sf)
                wc5 = 2.0*wr5*cos(wf5*sf)
                wzc = 2.0*wzr*cos(wzf*sf)
            var y0: float = wg0*noise+wc0*wa0-wq0*wb0
            wb0 = wa0
            wa0 = y0
            var y1: float = wg1*noise+wc1*wa1-wq1*wb1
            wb1 = wa1
            wa1 = y1
            var y2: float = wg2*noise+wc2*wa2-wq2*wb2
            wb2 = wa2
            wa2 = y2
            var y3: float = wg3*noise+wc3*wa3-wq3*wb3
            wb3 = wa3
            wa3 = y3
            var y4: float = wg4*noise+wc4*wa4-wq4*wb4
            wb4 = wa4
            wa4 = y4
            var y5: float = wg5*noise+wc5*wa5-wq5*wb5
            wb5 = wa5
            wa5 = y5
            st_ph += st_mesh*spd
            var tooth: float = 0.0
            if st_ph >= 1.0:
                st_ph -= 1.0
                tooth = 0.65+0.35*noise      # no two teeth hit alike
                tg = tooth
            st_hum += st_hinc*spd
            if st_hum >= 1.0:
                st_hum -= 1.0
            var hy1: float = h1z*tooth+h1x*sb0-h1y*sb1
            sb1 = sb0
            sb0 = hy1
            var hy2: float = h2z*tooth+h2x*sb2-h2y*sb3
            sb3 = sb2
            sb2 = hy2
            st_lp += (noise2-st_lp)*0.5
            var u: float = 0.5+0.5*gcr
            var am: float = 0.32+0.68*u*sqrt(u)
            # Starter v4: the whirr under the tones (band-passed noise at the motor speed, a little grit per tooth).
            var yz: float = wzg*noise2*(1.0-STARTER_GRIT+STARTER_GRIT*tg)+wzc*za-wzq*zb
            zb = za
            za = yz
            tg *= tg_decay
            zh += (yz-zh)*k_zhp
            yz -= zh
            var whine: float = (y0+y1+y2+y3+y4+y5)*STARTER_WHINE+yz*STARTER_WHIRR
            s += (whine+(hy1*0.9+hy2*0.75)*0.3+(noise2-st_lp)*0.03+sin(TAU*st_hum)*0.02)*st_amp*am*engine_gain
            if st_click > 0.0005:
                # Solenoid / pinion clack: a short burst with a metallic body (~2-3 kHz), not a raw spike.
                st_cl += (noise*st_click-st_cl)*0.55
                s += st_cl*master*0.7*engine_gain
                st_click *= click_decay
        if turbo_on:
            t_ph += t_inc
            if t_ph >= 1.0:
                t_ph -= 1.0
            t_fl *= tfl_decay
            t_fph += 0.00045
            if t_fph >= 1.0:
                t_fph -= 1.0
            t_lp += (noise2-t_lp)*0.30
            s += (sin(TAU*t_ph)+whistle_second*sin(TAU*2.0*t_ph))*g_whistle*engine_gain
            s += t_lp*t_fl*g_flut*(0.6+0.4*sin(TAU*t_fph))*engine_gain
        if squealing:
            var y0: float = q0_z*noise+q0_x*sq0-q0_y*sq1
            sq1 = sq0
            sq0 = y0
            var y1: float = q1_z*noise+q1_x*sq2-q1_y*sq3
            sq3 = sq2
            sq2 = y1
            var y2: float = q2_z*noise+q2_x*sq4-q2_y*sq5
            sq5 = sq4
            sq4 = y2
            fl_ph += fl_inc
            if fl_ph >= 1.0:
                fl_ph -= 1.0
            var tri: float = fl_ph*2.0-1.0
            if tri < 0.0:
                tri = -tri
            sq_g += (sq_g_target-sq_g)*0.0006
            s += (y0*7.2+y1*3.6+y2*1.8)*(1.0-fl_depth*tri)*sq_g*sq_scale
        if sc_amp > 0.002:
            # Grinding scrape: bright grit + low body rumble, gritty AM.
            if (i & 63) == 0:
                _grit = _rng.randf_range(0.45,1.0)
            var z1: float = s1_z*noise+s1_x*_sc1-s1_y*_sc2
            _sc2 = _sc1
            _sc1 = z1
            var z2: float = s2_z*noise+s2_x*_sc3-s2_y*_sc4
            _sc4 = _sc3
            _sc3 = z2
            s += (z1*2.6+z2*3.2)*_grit*sc_amp*fx_gain
        if _imp_t < 0.45:
            # Impact: falling-pitch body thud, crunch and panel rattle.
            var a_imp: float = _thump*master*1.25
            var f_thud: float = 42.0+95.0*exp(-_imp_t/0.035)
            _thump_phase = fmod(_thump_phase+f_thud/SAMPLE_RATE,1.0)
            var thud: float = sin(TAU*_thump_phase)*exp(-_imp_t/0.11)
            var yc: float = 0.42*noise+1.55*_imp_c1-0.70*_imp_c2
            _imp_c2 = _imp_c1
            _imp_c1 = yc
            var crunch: float = yc*exp(-_imp_t/0.030)
            _imp_lp += (noise-_imp_lp)*0.12
            var rattle: float = _imp_lp*exp(-_imp_t/0.07)*(0.6+0.4*float((i>>7)&1))
            s += (thud*0.95+crunch*0.55+rattle*0.9)*a_imp*fx_gain
            _imp_t += 1.0/SAMPLE_RATE
        # Early reflections (darkened): different taps left and right.
        rl += (s-rl)*0.45
        var rp: int = w & 1023
        rb[rp] = rl
        var left: float = s+room_g*(rb[(w-room_l1) & 1023]-0.5*rb[(w-room_l2) & 1023])
        var right: float = s+room_g*(rb[(w-room_r1) & 1023]-0.5*rb[(w-room_r2) & 1023])
        w = (w+1) & 0xfffff
        # Soft knee limiter: never clips, untouched below 0.8.
        # (comparisons instead of absf()/signf() calls: same values, cheaper per sample)
        if left > 0.8:
            left = 0.8+0.19*(1.0-exp(-(left-0.8)/0.19))
        elif left < -0.8:
            left = -(0.8+0.19*(1.0-exp(-(-left-0.8)/0.19)))
        if right > 0.8:
            right = 0.8+0.19*(1.0-exp(-(right-0.8)/0.19))
        elif right < -0.8:
            right = -(0.8+0.19*(1.0-exp(-(-right-0.8)/0.19)))
        out[i] = Vector2(left,right)
    _overrun_pressure = overrun_pressure
    _flow = flow
    _fd0 = fd0
    _fd1 = fd1
    _fd2 = fd2
    _fd3 = fd3
    _fdw = fdw & 0xffff
    _fd_ph = fd_ph
    _fd_x = fd_x
    _fd_y0 = fd_y0
    _fd_y1 = fd_y1
    _fl = PackedFloat32Array([fl0,fl1,fl2,fl3,fh0,fh1,fh2,fh3])
    _rad_x = rad_x
    _rad_y = rad_y
    _air = air
    _hb0 = hb0
    _hb1 = hb1
    _tb = tb
    _rb = rb
    _turbo_ph = t_ph
    _st_ph = st_ph
    _st_hum = st_hum
    _st_b = PackedFloat32Array([sb0,sb1,sb2,sb3,0.0])
    if starting:
        _wh = PackedFloat32Array([wa0,wb0,wa1,wb1,wa2,wb2,wa3,wb3,wa4,wb4,wa5,wb5])
        _wz = PackedFloat32Array([za,zb,tg,zh])
    _spd_dev = spd_dev
    _tick_at = tick_at
    _tick_i = tick_i
    _bz1 = bz1
    _bz2 = bz2
    _by1 = by1
    _by2 = by2
    _mk1 = mk1
    _mk2 = mk2
    _st_lp = st_lp
    _st_click = st_click
    _turbo_fph = t_fph
    _turbo_lp = t_lp
    _flutter = t_fl
    _cycle = cyc
    _next_fire = next_fire
    _a0 = a0
    _a1 = a1
    _mech = mech
    _pop = pop
    _body = body
    _b1 = b1
    _b2 = b2
    _p1 = p1
    _p2 = p2
    _r1 = r1
    _r2 = r2
    _i1 = i1
    _i2 = i2
    _m1 = m1
    _m2 = m2
    _jh = jh
    _jh2 = jh2
    _jl = jl
    _hl0 = hl0
    _hl1 = hl1
    _tl = tl
    _t_last = tb[(w-1) & 511]
    _rl = rl
    _dc_x = dc_x
    _dc_y = dc_y
    _seed = seed
    _seed2 = seed2
    _w = w
    _sq_state = PackedFloat32Array([sq0,sq1,sq2,sq3,sq4,sq5])
    _sq_flutter_ph = fl_ph
    _sq_gain = sq_g
    return out
