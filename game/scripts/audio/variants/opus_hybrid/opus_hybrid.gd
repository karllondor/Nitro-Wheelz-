extends "res://scripts/audio/engine_synth.gd"
## OPUS HYBRID: one engine from the starter to the limiter.
##
## Foundation: the STOCK exhaust chain (per-bank header waveguides, tail pipe, muffler boom, pipe body, rasp,
## room, saturation). It runs unchanged from the first cranking stroke to the rev limiter: there is no second
## generator, no low-revs voice and no hand-over, so nothing switches timbre at any rpm.
##
## From OPUS 2.0 (variants/opus/engine_synth.gd, #123 @ 9bd0239a) this voice takes, re-implemented in the same
## sample loop and the same crank clock:
##  * the starter exactly as the owner preferred it: solenoid / pinion clack, the ring-gear mesh table, the whirr,
##    tooth hits, armature hum, the per-stroke crank-speed swing, the cranking breath, the first pops, the misses
##    while catching and the starter running away when it catches. The breath goes into the SAME exhaust input as
##    the combustion pulses, so cranking, ignition, flare and idle are one pipe and one crank angle;
##  * realistic combustion impulses: the blow-down lasts a fraction of the firing interval and the valve opens
##    with a rounded edge (never shorter than the STOCK pulse), so idle and low revs are a rounded pressure wave,
##    not a click per firing;
##  * the crank answering each combustion (its strength moves the speed), slow idle hunting, sample-accurate
##    speed / level glides between control blocks (no zipper steps), and a slow drift of the muffler and pipe
##    modes (gas temperature), which removes the fixed "plastic" tone without adding noise.
##
## Not taken from OPUS 2.0 (owner 2026-12-10: "too metallic and aggressive"; KAIJU "like an F1 car"):
## the muffler chamber network, the tail-pipe radiation derivative (+6 dB/octave), the cam tick table with its
## second metallic head mode (mech_hz x 1.85), the v4 V8 low-voice patches (bass 0.4 / ring 1.5 / pipe 3.5 /
## ticks 1.3) measured against the owner's carburetted big-block start, and the low-voice -> v0.1.66 hand-over.
## See docs/dev/handoffs/issue-135-opus-hybrid.md for the provenance audit.
const Opus = preload("res://scripts/audio/variants/opus/engine_synth.gd")
const OpusProfiles = preload("res://scripts/audio/variants/opus/profiles.gd")

## Per-engine acoustic character. Values are design assumptions from each engine's construction (valvetrain,
## induction, turbine, layout); they scale the shared chain, they never replace the car's own STOCK profile.
## pulse   : blow-down length as a fraction of the firing interval (floor: the STOCK pulse)
## att     : valve / port opening rise at idle and at the limiter (s; floor: the STOCK rise)
## rasp    : turbulent rasp on each pulse at high revs (1 = STOCK). A turbine wheel smooths the pulse tops.
## mech    : per-firing valvetrain tick (1 = STOCK). Bucket DOHC quiet, hydraulic I6 quieter, rotary none.
## jet     : tail-pipe flow noise (1 = STOCK)
## bass    : muffler boom and body (1 = STOCK)
## itb     : coherent induction pulses under load (individual throttle bodies / bridgeport runners)
## turbo   : whistle level (1 = STOCK), turbo_top: highest whistle pitch (Hz), turbo_tone: tone vs breath
const CHARACTER := {
    # 1UZ-FE turbo: 32-valve DOHC, shim-over-bucket (no lifter tick), cross-plane V8; the turbine sits in the
    # exhaust and takes the edge off every pulse; a turbo V8 is a deep, smooth roar, not a screaming top end.
    "a86_kaiju": {"pulse":0.13, "att":Vector2(0.00025,0.00013), "rasp":0.70, "mech":0.45, "jet":0.70,
        "bass":1.08, "itb":0.0, "turbo":0.45, "turbo_top":4600.0, "turbo_tone":0.40},
    # 3S-GE BEAMS turbo: DOHC 16-valve, bucket tappets (a little tick at idle), I4 second-order buzz.
    "a86_kitsune": {"pulse":0.13, "att":Vector2(0.00025,0.00010), "rasp":0.80, "mech":0.70, "jet":0.85,
        "bass":1.04, "itb":0.0, "turbo":0.60, "turbo_top":6000.0, "turbo_tone":0.45},
    # 4.0 V8 with individual throttle bodies: naturally aspirated, open induction roar under load.
    "ryu32_v8": {"pulse":0.13, "att":Vector2(0.00025,0.00010), "rasp":0.90, "mech":0.60, "jet":0.80,
        "bass":1.06, "itb":0.45, "turbo":1.0, "turbo_top":7200.0, "turbo_tone":0.45},
    # M52B28: hydraulic lifters, smooth even-firing I6.
    "e30_blessed": {"pulse":0.13, "att":Vector2(0.00025,0.00010), "rasp":0.85, "mech":0.35, "jet":0.85,
        "bass":1.04, "itb":0.0, "turbo":1.0, "turbo_top":7200.0, "turbo_tone":0.45},
    # 13B bridgeport ITB: no valvetrain; the port opens abruptly (a short rise) and blows down long.
    "lada_13b": {"pulse":0.16, "att":Vector2(0.00015,0.00006), "rasp":1.0, "mech":0.0, "jet":0.90,
        "bass":1.0, "itb":0.55, "turbo":1.0, "turbo_top":7200.0, "turbo_tone":0.45},
}
const DEFAULT_CHARACTER := {"pulse":0.13, "att":Vector2(0.00025,0.00010), "rasp":0.8, "mech":0.6, "jet":0.85,
    "bass":1.05, "itb":0.0, "turbo":0.6, "turbo_top":6000.0, "turbo_tone":0.45}
## Bridgeport lope: residual gas differs from chamber to chamber at low flow (design assumption; the effect falls
## with fresh charge and shaft speed). Two runners with different transfer keep the odd shaft orders at high flow.
const ROTOR_RESIDUAL := [-0.20,0.12,-0.35,0.17]
const DRIFT := 0.025          # muffler / pipe mode wander (fraction of the frequency)
## Cranking breath against the OPUS 2.0 value: the STOCK pipe body rings more than the OPUS chambers, so the
## same puff is trimmed to keep the OPUS 2.0 crank-to-idle level gap (measured in tests/opus_hybrid_audition.gd).
const BREATH_GAIN := 1.0
## The open tail pipe radiates the change of the cranking flow (OPUS 2.0 radiation, applied to the breath only).
const BREATH_RADIATE := 5.0
## Pipe ringing and pipe body at idle (OPUS 2.0 low_ring / low_pipe direction, smaller): the tail pipe rings from
## one firing into the next, so the idle carries a note above the STOCK boom. Fades out continuously by
## idle + RING_SPAN rpm (no hand-over: the same pipes at every rpm).
const IDLE_RING := 1.9
const IDLE_PIPE := 2.6
const RING_SPAN := 2500.0

const PH_OFF := 0
const PH_CRANK := 1
const PH_CATCH := 2
const PH_RUN := 3
var start_phase: int = PH_RUN
var start_t: float = 1.0
var crank_rpm: float = 200.0
var ring_teeth: float = 120.0
var starter_hz: float = 52.0
var start_flare: float = 1.0
var comp_depth: float = 0.16
var starter_level: float = 1.0
var starter_whine_hz: float = 2400.0
var start_breath: float = 1.0
var start_breath_hz: float = 520.0
var start_whine: float = 1.0
var start_breath_hp: float = -1.0

var _char: Dictionary = DEFAULT_CHARACTER
var _rotary := false
var _ignited := true
var _st_rpm := 0.0
var _flare_rpm := 0.0
var _mesh_tab := PackedFloat32Array()
var _mesh_ph := 0.0
var _cr := PackedFloat32Array([0.0,1.0,1.0,0.0,0.0,0.0,0.0,0.0,0.0])
var _wz := PackedFloat32Array([0.0,0.0,0.0,0.0])
var _st_b := PackedFloat32Array([0.0,0.0,0.0,0.0])
var _st_ph := 0.0
var _st_hum := 0.0
var _st_click := 0.0
var _st_click2 := false
var _st_lp := 0.0
var _rng_st := RandomNumberGenerator.new()
var _rng_h := RandomNumberGenerator.new()
# Crank response, idle hunting, block glides.
var _spd_dev := 0.0
var _fire_dev := 0.0
var _hunt := 0.0
var _hunt_to := 0.0
var _hunt_t := 0.0
var _ci_prev := -1.0
var _amp_prev := -1.0
# Mode drift: current and target for boom / pipe / rasp, and the time to the next target.
var _drift := PackedFloat32Array([0.0,0.0,0.0,0.0,0.0,0.0])
var _drift_t := 0.0
var _popf := 0.0
var _tw := PackedFloat32Array([0.0,0.0])
var _br_last := 0.0
var _br_rad := 0.0

func _init() -> void:
    super._init()
    _rng_st.seed = 4086
    _rng_h.seed = 1906
    _mesh_tab = Opus._build_mesh()

## Called by the comparison host with the car's STOCK settings.
func configure(profile: Dictionary, car_key: String) -> void:
    var settings := profile.duplicate()
    # The OPUS 2.0 starter settings of this car (RYU: the open ITB breathes louder while cranking).
    var patch: Dictionary = OpusProfiles.PATCHES.get(car_key,{})
    if patch.has("start") and patch["start"] != null:
        settings["start"] = patch["start"]
    apply_profile(settings)
    _char = CHARACTER.get(car_key,DEFAULT_CHARACTER)

func apply_profile(engine: Dictionary) -> void:
    super.apply_profile(engine)
    _rotary = layout.contains("ROTARY")
    var st: Dictionary = engine.get("start",{})
    for pair in [["crank_rpm","crank_rpm"],["starter_hz","starter_hz"],["ring_teeth","ring_teeth"],
            ["flare","start_flare"],["compression_dip","comp_depth"],["starter_level","starter_level"],
            ["whine_hz","starter_whine_hz"],["breath","start_breath"],["breath_hz","start_breath_hz"],
            ["whine","start_whine"],["breath_hp","start_breath_hp"]]:
        if st.has(pair[0]):
            set(pair[1],float(st[pair[0]]))

func reset_state() -> void:
    super.reset_state()
    start_phase = PH_RUN
    start_t = 1.0
    _ignited = true
    _spd_dev = 0.0
    _fire_dev = 0.0
    _ci_prev = -1.0
    _amp_prev = -1.0
    _popf = 0.0
    _br_last = 0.0
    _br_rad = 0.0
    _st_click = 0.0
    _st_click2 = false
    _mesh_ph = 0.0
    _cr = PackedFloat32Array([0.0,1.0,1.0,0.0,0.0,0.0,0.0,0.0,0.0])
    _wz.fill(0.0)
    _st_b.fill(0.0)
    _tw.fill(0.0)
    # A restart begins from a quiet pipe: nothing of the last run rings on.
    _hb0.fill(0.0)
    _hb1.fill(0.0)
    _tb.fill(0.0)
    _rb.fill(0.0)
    for v in ["_hl0","_hl1","_tl","_rl","_body","_b1","_b2","_p1","_p2","_r1","_r2","_i1","_i2","_m1","_m2",
            "_jh","_jh2","_jl","_dc_x","_dc_y"]:
        set(v,0.0)

## OPUS 2.0 start-up phase (OFF / CRANK / CATCH / RUN, progress 0..1).
func set_engine_phase(phase: int, t: float) -> void:
    if phase == PH_CRANK and start_phase != PH_CRANK:
        reset_state()
        _st_click = 1.0          # starter solenoid
        _st_click2 = true        # pinion engages a moment later
        _st_rpm = crank_rpm*0.5
        rpm = _st_rpm
        _cycle = 0.0
        _slot = 0
        _jit_prev = 0.0
        _next_fire = cyl_timing[0]/float(cylinders)
    if phase == PH_CATCH and start_phase != PH_CATCH:
        _flare_rpm = _st_rpm if start_phase == PH_CRANK else rpm
    start_phase = clampi(phase,PH_OFF,PH_RUN)
    start_t = clampf(t,0.0,1.0)

## Host hook (same contract as NITRO HYBRID): called after the operating point for this tick was supplied.
## ACOUSTIC: revs from the OPUS 2.0 start (starter speed, then a catch that lands on the STOCK map's revs).
## DYNAMICS: the shared OPUS 2.1 powertrain already set the revs from rest; only the phase is taken here.
func drive_start(phase: int, progress: float, dt: float, dynamics: bool, ignited: bool) -> void:
    var map_rpm := rpm
    var map_load := load
    _ignited = ignited
    set_engine_phase(phase,progress)
    match start_phase:
        PH_OFF:
            rpm = 0.0
            load = 0.0
        PH_CRANK:
            if not dynamics:
                _st_rpm = lerpf(_st_rpm,crank_rpm*lerpf(0.9,1.05,start_t),1.0-exp(-25.0*dt))
                rpm = _st_rpm
            else:
                rpm = map_rpm
                _st_rpm = rpm
            load = 0.0
        PH_CATCH:
            if not dynamics:
                # It catches: from the cranking speed to the revs the STOCK map asks for (idle, or the throttle).
                var k: float = 1.0-pow(1.0-start_t,3.0)
                rpm = lerpf(_flare_rpm,maxf(map_rpm,idle_rpm*start_flare),k)
                load = maxf(0.25*(1.0-start_t),map_load)
            _st_rpm = rpm
        PH_RUN:
            return
    target_rpm = rpm
    boost = 0.0
    afterfire = 0.0
    _cut_timer = 0.0

func _fire() -> float:
    var k: int = _slot
    var rev_t: float = clampf((rpm-idle_rpm)/2500.0,0.0,1.0)
    var uneven: float = lerpf(uneven_idle,uneven_high,rev_t)
    var strength: float = cyl_gain[k]*(1.0+_rng.randf_range(-uneven,uneven))
    strength *= lerpf(0.42,1.0,load)
    var nominal: float = maxf(cyl_gain[k]*lerpf(0.42,1.0,load),0.01)
    var catching := start_phase == PH_CATCH and _ignited
    if start_phase == PH_CRANK or (start_phase == PH_CATCH and not _ignited):
        # OPUS 2.0: cranking pushes only air; in the last third the first cylinders fire now and then.
        var one_idle_firing: float = strength
        strength = cyl_gain[k]*0.09
        var t := start_t if start_phase == PH_CRANK else 1.0
        if _rng.randf() < clampf((t-0.62)/0.38,0.0,1.0)*0.45*4.0/float(maxi(cylinders,4)):
            strength = one_idle_firing*_rng.randf_range(0.8,1.2)
            _pop = maxf(_pop,_rng.randf_range(0.06,0.14))
    elif catching:
        if _rng.randf() < 0.3*(1.0-start_t):
            strength *= 0.2      # still catching: an occasional cylinder misses
        else:
            strength *= 1.0+0.35*(1.0-start_t)   # the first full combustions are a little strong (rich mixture)
    elif _cut_timer > 0.0:
        strength *= 0.08
        if rpm > 5000.0 and _rng.randf() < 0.35:
            _pop = maxf(_pop,_rng.randf_range(0.4,0.8))
    elif afterfire > 0.0 and load < 0.25:
        var p: float = 0.30*afterfire*clampf((rpm-2200.0)/3000.0,0.0,1.0)
        if _rng.randf() < p:
            _pop = maxf(_pop,_rng.randf_range(0.5,1.0))
            strength += 0.9
    elif load < 0.3 and rpm > 1800.0 and _rng.randf() < misfire*(1.0-load/0.3):
        strength *= _rng.randf_range(0.10,0.35)
        misfires += 1
    if _rotary:
        var residual := (1.0-smoothstep(idle_rpm+160.0,idle_rpm+1550.0,rpm))*lerpf(1.0,0.14,load)
        var transfer := -0.12 if (k & 1) == 0 else 0.12
        strength *= 1.0+transfer+residual*float(ROTOR_RESIDUAL[k & 3])
    _fire_bank = cyl_bank[k] if _banks > 1 else 0
    _mech_kick = mech_level*_rng.randf_range(0.45,1.0)
    _slot = (k+1)%cylinders
    var jit_amt: float = lerpf(jitter_idle,jitter_high,rev_t)
    var j: float = _rng.randf_range(-jit_amt,jit_amt)
    _next_fire += (1.0+cyl_timing[_slot]-cyl_timing[k]+j-_jit_prev)/float(cylinders)
    _jit_prev = j
    _fire_dev = strength/nominal-1.0
    return strength

func supports_stems() -> bool:
    return true

func render(frames: int) -> PackedVector2Array:
    var out := PackedVector2Array()
    out.resize(frames)
    if start_phase == PH_OFF:
        clear_stems(frames)
        return out
    var span: float = float(frames)/SAMPLE_RATE
    var rev_t: float = clampf((rpm-idle_rpm)/2500.0,0.0,1.0)
    var rt: float = smoothstep(idle_rpm,limit_rpm,rpm)
    _wander_t -= span
    if _wander_t <= 0.0:
        _wander_target = _rng.randf_range(-1.0,1.0)
        _wander_t = _rng.randf_range(0.08,0.30)
    _wander += (_wander_target-_wander)*minf(1.0,span/0.15)
    var cyc_inc: float = rpm*(1.0+_wander*wander*lerpf(1.0,0.25,rev_t))/120.0/SAMPLE_RATE
    # Sample-by-sample glide from the previous block's crank speed (no zipper sidebands on a fast rev).
    var cinc: float = _ci_prev if _ci_prev >= 0.0 else cyc_inc
    var dci: float = (cyc_inc-cinc)/float(maxi(frames,1))
    _ci_prev = cyc_inc
    # Idle hunting (idle air control) and the crank's answer to each combustion (OPUS 2.0 scale).
    _hunt_t -= span
    if _hunt_t <= 0.0:
        _hunt_to = _rng_h.randf_range(-1.0,1.0)
        _hunt_t = _rng_h.randf_range(0.35,1.1)
    _hunt += (_hunt_to-_hunt)*minf(1.0,span/0.45)
    var running := start_phase == PH_RUN
    var hunt: float = _hunt*0.002*(1.0-load)*(1.0-smoothstep(idle_rpm,idle_rpm+400.0,rpm)) if running else 0.0
    var irr: float = minf(idle_rpm/maxf(rpm,1.0),1.0)
    var rough_k: float = 0.0125*irr*irr*lerpf(1.0,0.3,load)
    var spd_dev: float = _spd_dev
    # Muffler / pipe modes wander slowly with the gas temperature and flow.
    _drift_t -= span
    if _drift_t <= 0.0:
        _drift_t = _rng_h.randf_range(0.2,0.5)
        for d in 3:
            _drift[3+d] = _rng_h.randf_range(-DRIFT,DRIFT)
    var k_drift: float = minf(1.0,span/0.3)
    for d in 3:
        _drift[d] += (_drift[3+d]-_drift[d])*k_drift
    var cb: Vector3 = _reso(f_boom.x*(1.0+_drift[0]),f_boom.y)
    var cp: Vector3 = _reso(f_pipe.x*(1.0+_drift[1]),f_pipe.y)
    var cr: Vector3 = _reso(f_rasp.x*(1.0+_drift[2]),f_rasp.y)
    var ci: Vector3 = _coef["intake"]
    var cm: Vector3 = _coef["mech"]
    # Combustion impulse: blow-down a fraction of the firing interval, rounded valve / port opening; never sharper
    # or shorter than the STOCK pulse (the STOCK bass and mass stay; only the click per firing goes).
    var fire_hz: float = rpm/120.0*float(cylinders)
    var idle_fire_hz: float = idle_rpm/120.0*float(cylinders)
    var att_v: Vector2 = _char["att"]
    var tau: float = maxf(lerpf(0.0019,0.0010,load),float(_char["pulse"])/maxf(fire_hz,maxf(idle_fire_hz,1.0)))
    var att: float = maxf(lerpf(0.00010,0.00004,load),lerpf(att_v.x,att_v.y,rt))
    var env_decay: float = exp(-1.0/(tau*SAMPLE_RATE))
    var k_att: float = 1.0-exp(-1.0/(att*SAMPLE_RATE))
    var pop_decay: float = exp(-1.0/(0.009*SAMPLE_RATE))
    var mech_decay: float = exp(-1.0/(0.0006*SAMPLE_RATE))
    var rasp: float = lerpf(0.12,0.55,load)*lerpf(1.0,float(_char["rasp"]),rt)
    var body_k: float = lerpf(0.10,0.22,load)
    var rev: float = clampf(rpm/limit_rpm,0.0,1.0)
    var bass_c: float = float(_char["bass"])
    var g_body: float = 0.55*bass_c
    var g_boom: float = lerpf(1.0,0.55,rev)*boom_gain*bass_c
    var g_pipe: float = lerpf(0.55,0.95,load)*lerpf(1.0,IDLE_PIPE,1.0-smoothstep(idle_rpm,idle_rpm+RING_SPAN,rpm))
    var g_rasp: float = lerpf(0.12,0.60,load)*lerpf(0.6,1.4,rev)*lerpf(1.0,float(_char["rasp"]),rt)
    var g_intake: float = lerpf(0.0,0.75,load)*rev*intake_gain
    # Valvetrain: heard at idle, masked as the revs rise (it no longer grows with the revs as in STOCK).
    var g_mech: float = MECH_GAIN*lerpf(1.0,0.55,load)*lerpf(0.9,0.45,rt)*float(_char["mech"])
    var g_jet: float = JET_GAIN*jet*lerpf(0.12,1.0,load*load)*lerpf(0.55,1.25,rev)*float(_char["jet"])
    # Slow tail-pipe gas at idle: its turbulence starts low (no steady hiss over the idle).
    var jlp_hz: float = lerpf(900.0,2400.0,smoothstep(idle_rpm,idle_rpm+3000.0,rpm))
    var k_jlp: float = 1.0-exp(-TAU*jlp_hz/SAMPLE_RATE)
    var k_jhp: float = 1.0-exp(-TAU*500.0/SAMPLE_RATE)
    var amp_to: float = master*0.66*lerpf(0.85,1.0,load)*lerpf(0.85,1.35,rev)
    var amp: float = _amp_prev if _amp_prev >= 0.0 else amp_to
    var d_amp: float = (amp_to-amp)/float(maxi(frames,1))
    _amp_prev = amp_to
    var itb: float = float(_char["itb"])*load
    # Start-up (OPUS 2.0): the starter, the strokes and the breath; boom and body barely ring while cranking.
    var cranking: bool = start_phase == PH_CRANK or (start_phase == PH_CATCH and not _ignited)
    var c_t: float = start_t if start_phase == PH_CATCH and _ignited else 0.0
    var starting: bool = cranking or (start_phase == PH_CATCH and c_t < 0.12)
    var crank_w: float = 1.0 if cranking else (1.0-smoothstep(0.0,0.5,c_t) if start_phase == PH_CATCH else 0.0)
    g_boom *= lerpf(1.0,0.3,crank_w)
    g_body *= lerpf(1.0,0.5,crank_w)
    g_pipe *= lerpf(1.0,0.6,crank_w)
    var drive: float = lerpf(0.35,0.9,load)
    var make_up: float = 1.0+drive*0.25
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
    var low_w: float = 1.0-smoothstep(idle_rpm,idle_rpm+RING_SPAN,rpm)
    var hr: float = clampf(header_reflect*lerpf(1.0,IDLE_RING,low_w),-0.7,0.7)
    var tr: float = clampf(tail_reflect*lerpf(1.0,IDLE_RING,low_w),-0.7,0.7)
    var two_banks: bool = _banks > 1
    var room_g: float = room
    var sq_amp: float = SQUEAL_GAIN*squeal
    for k in range(3):
        _sq_drift[k] = clampf(_sq_drift[k]*0.94+_rng.randf_range(-0.035,0.035),-0.12,0.12)
    var f0: float = (860.0+340.0*squeal)*(1.0+_sq_drift[0])
    var q0: Vector3 = _reso(f0,38.0)
    var q1: Vector3 = _reso(f0*1.93*(1.0+_sq_drift[1]*0.5),70.0)
    var q2: Vector3 = _reso(520.0*(1.0+_sq_drift[2]),260.0)
    if _rng.randf() < 0.08:
        _sq_flutter_rate = _rng.randf_range(9.0,24.0)
        _sq_gain_target = _rng.randf_range(0.65,1.0)
    var fl_inc: float = _sq_flutter_rate/SAMPLE_RATE
    var fl_depth: float = 0.35
    scrape = lerpf(scrape,scrape_target,0.35)
    var sc_amp: float = master*scrape
    var s1: Vector3 = _reso(1900.0,1300.0)
    var s2: Vector3 = _reso(430.0,260.0)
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
    var e0: float = _e0
    var e1: float = _e1
    var a0: float = _a0
    var a1: float = _a1
    var mech: float = _mech
    var pop: float = _pop
    var popf: float = _popf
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
    var sq_g: float = _sq_gain
    var sq_g_target: float = _sq_gain_target
    # Turbo: a breathy whistle (tone inside a band of air), its pitch capped per engine; the flutter on a lift.
    var turbo_on: bool = turbo_level > 0.0 and (boost > 0.02 or _flutter > 0.01) and running
    var t_hz: float = lerpf(turbo_hz.x,minf(turbo_hz.y,float(_char["turbo_top"])),boost)
    var t_inc: float = t_hz/SAMPLE_RATE
    var tw_c: Vector3 = _reso(t_hz,0.45*t_hz)
    var tw1: float = _tw[0]
    var tw2: float = _tw[1]
    var t_tone: float = float(_char["turbo_tone"])
    var g_whistle: float = turbo_level*0.062*boost*lerpf(0.35,1.0,load)*master*float(_char["turbo"])
    var g_flut: float = turbo_level*turbo_flutter*0.55*master*0.7
    var tfl_decay: float = exp(-1.0/(0.32*SAMPLE_RATE))
    var t_ph: float = _turbo_ph
    var t_fph: float = _turbo_fph
    var t_lp: float = _turbo_lp
    var t_fl: float = _flutter
    # ---- starter (OPUS 2.0) ----
    var st_ph: float = _st_ph
    var st_hum: float = _st_hum
    var st_lp: float = _st_lp
    var st_click: float = _st_click
    var st_cl: float = 0.0
    var st_mesh: float = 0.0
    var st_hinc: float = 0.0
    var st_amp: float = 0.0
    var cyl_f: float = float(cylinders)
    var cdepth: float = comp_depth*4.0/maxf(cyl_f,1.0)
    var click_decay: float = exp(-1.0/(0.004*SAMPLE_RATE))
    var sb0: float = _st_b[0]
    var sb1: float = _st_b[1]
    var sb2: float = _st_b[2]
    var sb3: float = _st_b[3]
    var h1c: Vector3 = _reso(1150.0,520.0)
    var h2c: Vector3 = _reso(2700.0,1100.0)
    var wsp: float = 1.0
    if starting:
        if _st_click2 and cranking and (start_t >= 0.06 or start_phase == PH_CATCH):
            st_click = maxf(st_click,0.7)   # pinion meets the flywheel
            _st_click2 = false
        var sp: float = rpm/maxf(crank_rpm,1.0)
        if cranking:
            wsp = sp
            st_mesh = rpm/60.0*ring_teeth/SAMPLE_RATE
            st_hinc = starter_hz*sp/SAMPLE_RATE
            st_amp = master*starter_level*0.255
        else:
            # It caught: the engine runs away from the starter (pitch up) and the pinion lets go.
            var off: float = smoothstep(0.0,0.12,c_t)
            wsp = 1.0+0.35*off
            st_mesh = crank_rpm/60.0*ring_teeth*wsp/SAMPLE_RATE
            st_hinc = starter_hz*wsp/SAMPLE_RATE
            st_amp = master*starter_level*0.255*(1.0-off)*(1.0-off)
    var mesh: PackedFloat32Array = _mesh_tab
    var mesh_inc: float = starter_whine_hz*0.5/Opus.MESH_TEETH/SAMPLE_RATE
    var mesh_ph: float = _mesh_ph
    var cr_prev: float = _cr[0]
    var cr_swing: float = _cr[1]
    var cr_rate: float = _cr[2]
    var cr_wan: float = _cr[3]
    var cr_wan_to: float = _cr[4]
    var cr_depth: float = minf(3.1*cdepth,0.26)*(0.65 if _rotary else 1.0)
    var mesh_jit: float = _cr[5]
    var br1: float = _cr[6]
    var br2: float = _cr[7]
    var br3: float = _cr[8]
    var br_hp: float = start_breath_hp
    if br_hp < 0.0:
        br_hp = 200.0 if cylinders <= 4 else (130.0 if cylinders <= 6 else 70.0)
    var k_brh: float = 1.0-exp(-TAU*br_hp/SAMPLE_RATE)
    var br_e: float = 0.0
    var br_last: float = _br_last
    var g_brad: float = BREATH_RADIATE*SAMPLE_RATE/(TAU*400.0)
    var k_brad: float = 1.0-exp(-TAU*800.0/SAMPLE_RATE)   # OPUS 2.0 radiate_hz: the pipe tip's corner
    var br_rad: float = _br_rad
    var k_br: float = 1.0-exp(-TAU*start_breath_hz/SAMPLE_RATE)
    var g_br: float = Opus.START_BREATH*start_breath*sqrt(clampf(cyl_f/8.0,0.25,1.0))*BREATH_GAIN if cranking else 0.0
    var g_wh: float = Opus.START_WHINE*start_whine
    var k_mj: float = 1.0-exp(-TAU*Opus.MESH_JIT_HZ/SAMPLE_RATE)
    var k_wan: float = 1.0-exp(-1.0/(0.04*SAMPLE_RATE))
    var cph: float = 0.0
    var wzr: float = exp(-PI*Opus.STARTER_WHIRR_BW/SAMPLE_RATE)
    var wzf: float = TAU*Opus.STARTER_WHIRR_HZ/SAMPLE_RATE
    var wzg: float = (1.0-wzr*wzr)*sin(wzf)
    var wzq: float = wzr*wzr
    var wzc: float = 0.0
    var za: float = _wz[0]
    var zb: float = _wz[1]
    var tg: float = _wz[2]
    var zh: float = _wz[3]
    var k_zhp: float = 1.0-exp(-TAU*Opus.STARTER_WHIRR_HP/SAMPLE_RATE)
    var tg_decay: float = exp(-1.0/(0.0006*SAMPLE_RATE))
    # SPATIAL stems (engine_voice.gd): written next to the unchanged stereo mix.
    var stem_on: bool = stem_mode
    var stb := PackedFloat32Array()
    if stem_on:
        stb.resize(frames*STEM_COUNT)
    var s_eng := 0.0
    var s_in := 0.0
    var s_ty := 0.0
    var s_co := 0.0
    var stem_bits: int = 7 | (8 if squealing else 0) | (16 if sc_amp > 0.002 or _imp_t < 0.45 else 0)
    for i in range(frames):
        cinc += dci
        amp += d_amp
        var spd: float = 1.0
        if cranking:
            # OPUS 2.0 starter v5/v6: the crank jumps after each top dead centre and slows while the next
            # piston compresses; the breath of the stroke swells and fades with it. No two strokes alike.
            cph = cyc*cyl_f
            cph -= floorf(cph)
            if cph < cr_prev:
                cr_swing = _rng_st.randf_range(0.75,1.25)
                cr_rate = _rng_st.randf_range(0.85,1.15)
            cr_prev = cph
            var shp: float = smoothstep(0.03,0.15,cph)-smoothstep(0.18,0.62,cph)
            spd = (1.0+cr_depth*cr_swing*(shp-0.31))*cr_rate
            cyc += cinc*spd
            br_e = g_br*(0.2+0.8*smoothstep(0.0,0.12,cph)*(1.0-smoothstep(0.45,0.9,cph)))*cr_swing
        else:
            cyc += cinc*(1.0+spd_dev+hunt)
        if cyc >= next_fire:
            _next_fire = next_fire
            _pop = pop
            var st: float = _fire()
            next_fire = _next_fire
            pop = _pop
            if _fire_bank == 0:
                e0 += st
            else:
                e1 += st
            mech += _mech_kick*0.5
            if running:
                spd_dev = clampf(spd_dev*0.9+rough_k*_fire_dev,-0.06,0.06)
        if cyc >= 1.0:
            cyc -= 1.0
            next_fire -= 1.0
        seed = (seed*1103515245+12345) & 0x7fffffff
        var noise: float = float(seed)/1073741823.5-1.0
        seed2 = (seed2*1664525+1013904223) & 0x7fffffff
        var noise2: float = float(seed2)/1073741823.5-1.0
        e0 *= env_decay
        a0 += (e0-a0)*k_att
        pop *= pop_decay
        mech *= mech_decay
        var hp: int = w & 511
        hl0 += (hb0[(w-hd0) & 511]-hl0)*k_damp
        var h: float = a0*(1.0+noise*rasp)+hr*hl0
        hb0[hp] = h
        if two_banks:
            e1 *= env_decay
            a1 += (e1-a1)*k_att
            hl1 += (hb1[(w-hd1) & 511]-hl1)*k_damp
            hb1[hp] = a1*(1.0+noise2*rasp)+hr*hl1
            h += hb1[(w-lag) & 511]
        # Overrun pops as pressure bursts through the pipe (rounded, not a raw white spike).
        popf += (noise*pop-popf)*0.35
        var x: float = h+popf*1.9
        var br_out: float = 0.0
        if starting:
            # The air the cranking pistons push into the same exhaust (zero once it catches: br_e = 0).
            br1 += (noise*br_e-br1)*k_br
            br2 += (br1-br2)*k_br
            br3 += (br2-br3)*k_brh
            x += br2-br3
            br_rad += ((br2-br3-br_last)*g_brad-br_rad)*k_brad
            br_out = br_rad
            br_last = br2-br3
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
        var ex: float = body*g_body+yb*g_boom*6.0+yp*g_pipe*3.0+yr*g_rasp*2.0
        tl += (tb[(w-td) & 511]-tl)*k_damp
        var t_out: float = ex+tr*tl
        tb[hp] = t_out
        var xi: float = noise*(0.25+a0+a1)
        if itb > 0.0:
            # Individual runners: under load the induction resonance is driven by the charge pulses themselves.
            xi = lerpf(xi,(a0+a1)*1.2,itb)
        var yi: float = ci_z*xi+ci_x*i1-ci_y*i2
        i2 = i1
        i1 = yi
        var xm: float = noise2*mech
        var ym: float = cm_z*xm+cm_x*m1-cm_y*m2
        m2 = m1
        m1 = ym
        jh += (noise2*(a0+a1+0.02)-jh)*k_jlp
        jh2 += (jh-jh2)*k_jlp
        jl += (jh2-jl)*k_jhp
        var mix: float = t_out+yi*g_intake*1.6+(jh2-jl)*g_jet+br_out
        if stem_on:
            # The intake is its own source: it leaves the exhaust's saturation and DC path.
            mix = t_out+(jh2-jl)*g_jet+br_out
        var dc: float = mix-dc_x+0.996*dc_y
        dc_x = mix
        dc_y = dc
        var e: float = dc*amp
        e = e*make_up/(1.0+drive*(e if e >= 0.0 else -e))
        var s: float = (e+ym*g_mech*amp)*engine_gain
        if stem_on:
            s_eng = ym*g_mech*amp*engine_gain
            s_in = yi*g_intake*1.6*amp*engine_gain
            s += s_in
            s_ty = 0.0
            s_co = 0.0
        if starting:
            var sf: float = wsp*spd
            if (i & 7) == 0:
                wzc = 2.0*wzr*cos(wzf*sf)
                if (i & 255) == 0:
                    cr_wan_to = _rng_st.randf_range(-1.0,1.0)
            cr_wan += (cr_wan_to-cr_wan)*k_wan
            mesh_jit += (noise2-mesh_jit)*k_mj
            mesh_ph += mesh_inc*sf*(1.0+Opus.MESH_JIT*mesh_jit)
            if mesh_ph >= 1.0:
                mesh_ph -= 1.0
            var mx: float = mesh_ph*Opus.MESH_N
            var mi: int = int(mx)
            var m0: float = mesh[mi]
            var mv: float = m0+(mesh[mi+1]-m0)*(mx-float(mi))
            st_ph += st_mesh*spd
            var tooth: float = 0.0
            if st_ph >= 1.0:
                st_ph -= 1.0
                tooth = 0.65+0.35*noise
                tg = tooth
            st_hum += st_hinc*spd
            if st_hum >= 1.0:
                st_hum -= 1.0
            var hy1: float = h1c.z*tooth+h1c.x*sb0-h1c.y*sb1
            sb1 = sb0
            sb0 = hy1
            var hy2: float = h2c.z*tooth+h2c.x*sb2-h2c.y*sb3
            sb3 = sb2
            sb2 = hy2
            st_lp += (noise2-st_lp)*0.5
            var am: float = 1.0
            if cranking:
                am = 0.25+0.75*smoothstep(0.04,0.2,cph)*(1.0-0.8*smoothstep(0.6,1.0,cph))
            var yz: float = wzg*noise2*(1.0-Opus.STARTER_GRIT+Opus.STARTER_GRIT*tg)+wzc*za-wzq*zb
            zb = za
            za = yz
            tg *= tg_decay
            zh += (yz-zh)*k_zhp
            yz -= zh
            var whine: float = (mv*Opus.STARTER_MESH*0.7*(1.0+0.15*cr_wan)+yz*Opus.STARTER_WHIRR*1.3+(hy1*0.9+hy2*0.75)*0.3)*g_wh
            var st_s: float = (whine+(noise2-st_lp)*0.03+sin(TAU*st_hum)*0.02)*st_amp*am*engine_gain
            s += st_s
            if stem_on:
                s_eng += st_s
        if st_click > 0.0005:
            # Solenoid / pinion clack: a short burst with a metallic body, not a raw spike.
            st_cl += (noise*st_click-st_cl)*0.55
            var cl_s: float = st_cl*master*0.7*engine_gain
            s += cl_s
            if stem_on:
                s_eng += cl_s
            st_click *= click_decay
        if turbo_on:
            t_ph += t_inc
            if t_ph >= 1.0:
                t_ph -= 1.0
            var twy: float = tw_c.z*noise2+tw_c.x*tw1-tw_c.y*tw2
            tw2 = tw1
            tw1 = twy
            var tb_s: float = (sin(TAU*t_ph)*t_tone+twy*1.1)*g_whistle*engine_gain
            s += tb_s
            if stem_on:
                s_in += tb_s
            t_fl *= tfl_decay
            t_fph += 0.00045
            if t_fph >= 1.0:
                t_fph -= 1.0
            t_lp += (noise2-t_lp)*0.30
            var fl_s: float = t_lp*t_fl*g_flut*(0.6+0.4*sin(TAU*t_fph))*engine_gain
            s += fl_s
            if stem_on:
                s_in += fl_s
        if squealing:
            var y0: float = q0.z*noise+q0.x*sq0-q0.y*sq1
            sq1 = sq0
            sq0 = y0
            var y1: float = q1.z*noise+q1.x*sq2-q1.y*sq3
            sq3 = sq2
            sq2 = y1
            var y2: float = q2.z*noise+q2.x*sq4-q2.y*sq5
            sq5 = sq4
            sq4 = y2
            fl_ph += fl_inc
            if fl_ph >= 1.0:
                fl_ph -= 1.0
            var tri: float = fl_ph*2.0-1.0
            if tri < 0.0:
                tri = -tri
            sq_g += (sq_g_target-sq_g)*0.0006
            var ty: float = (y0*7.2+y1*3.6+y2*1.8)*(1.0-fl_depth*tri)*sq_g*sq_scale
            s += ty
            if stem_on:
                s_ty = ty
        if sc_amp > 0.002:
            if (i & 63) == 0:
                _grit = _rng.randf_range(0.45,1.0)
            var z1: float = s1.z*noise+s1.x*_sc1-s1.y*_sc2
            _sc2 = _sc1
            _sc1 = z1
            var z2: float = s2.z*noise+s2.x*_sc3-s2.y*_sc4
            _sc4 = _sc3
            _sc3 = z2
            var co: float = (z1*2.6+z2*3.2)*_grit*sc_amp*fx_gain
            s += co
            if stem_on:
                s_co = co
        if _imp_t < 0.45:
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
            var hit: float = (thud*0.95+crunch*0.55+rattle*0.9)*a_imp*fx_gain
            s += hit
            if stem_on:
                s_co += hit
            _imp_t += 1.0/SAMPLE_RATE
        if stem_on:
            var k: int = i*STEM_COUNT
            stb[k] = s_eng
            stb[k+1] = s-s_eng-s_in-s_ty-s_co
            stb[k+2] = s_in
            stb[k+3] = s_ty
            stb[k+4] = s_co
        rl += (s-rl)*0.45
        var rp: int = w & 1023
        rb[rp] = rl
        var left: float = s+room_g*(rb[(w-room_l1) & 1023]-0.5*rb[(w-room_l2) & 1023])
        var right: float = s+room_g*(rb[(w-room_r1) & 1023]-0.5*rb[(w-room_r2) & 1023])
        w = (w+1) & 0xfffff
        if left > 0.8:
            left = 0.8+0.19*(1.0-exp(-(left-0.8)/0.19))
        elif left < -0.8:
            left = -(0.8+0.19*(1.0-exp(-(-left-0.8)/0.19)))
        if right > 0.8:
            right = 0.8+0.19*(1.0-exp(-(right-0.8)/0.19))
        elif right < -0.8:
            right = -(0.8+0.19*(1.0-exp(-(-right-0.8)/0.19)))
        out[i] = Vector2(left,right)
    _spd_dev = spd_dev
    _hb0 = hb0
    _hb1 = hb1
    _tb = tb
    _rb = rb
    _tw[0] = tw1
    _tw[1] = tw2
    _turbo_ph = t_ph
    _turbo_fph = t_fph
    _turbo_lp = t_lp
    _flutter = t_fl
    _cycle = cyc
    _next_fire = next_fire
    _e0 = e0
    _e1 = e1
    _a0 = a0
    _a1 = a1
    _mech = mech
    _pop = pop
    _popf = popf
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
    _rl = rl
    _dc_x = dc_x
    _dc_y = dc_y
    _seed = seed
    _seed2 = seed2
    _w = w
    _sq_state = PackedFloat32Array([sq0,sq1,sq2,sq3,sq4,sq5])
    _sq_flutter_ph = fl_ph
    _sq_gain = sq_g
    _st_ph = st_ph
    _st_hum = st_hum
    _st_lp = st_lp
    _st_click = st_click
    _st_b = PackedFloat32Array([sb0,sb1,sb2,sb3])
    _mesh_ph = mesh_ph
    _br_last = br_last
    _br_rad = br_rad
    _cr = PackedFloat32Array([cr_prev,cr_swing,cr_rate,cr_wan,cr_wan_to,mesh_jit,br1,br2,br3])
    _wz = PackedFloat32Array([za,zb,tg,zh])
    if stem_on:
        stems = stb
        stem_active = stem_bits
    return out
