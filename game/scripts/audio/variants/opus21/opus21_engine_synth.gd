extends "res://scripts/audio/engine_voice.gd"
## OPUS ENGINE SYSTEM 2.1 (experiment, issue #109, owner brief 2026-12-08).
## This file starts as an exact copy of OPUS 2.0 (variants/opus/engine_synth.gd, PR #123 9bd0239) and
## adds, without touching 2.0:
##  * DYNAMICS (dynamics = true): the revs, the load, the gear, the throttle, the boost and every
##    combustion event come from NitroPowertrain (crank / flywheel inertia, manifold fill, turbo, idle
##    control, limiter and overrun cut strategies, clutch, gearbox ratios, driveline torsion with
##    backlash, rear tyre stick / slip). The 2.0 imitations of crank behaviour (wander, idle hunting,
##    the tuned crank response) are replaced by the model: hunting comes from the idle control, the
##    crank's answer to each combustion from its work / (inertia x speed^2).
##    dynamics = false keeps the 2.0 control path (the panel's ACOUSTIC comparison: common rpm / load).
##  * ACOUSTICS 2.1 (acoustic21 = true): combustion phasing scatter (a late burn does less work on
##    the crank but leaves more energy and a longer blow-down in the exhaust), exhaust pops from the
##    fuel a spark-cut limiter leaves unburnt, and the driveline's own sounds (backlash clunk, gear
##    engagement) from the powertrain's events. acoustic21 = false = the OPUS 2.0 DSP unchanged.
## A = OPUS 2.0, B = this file with acoustic21 = false, C = this file (the complete 2.1).
## Procedural car sound: engine, tyre squeal, wall scrape and impacts.
## Engine = a small physical model of a piston engine and its exhaust,
## cheap enough for Android (per-sample maths, no samples):
##  * every cylinder firing pushes a blow-down pressure pulse (rounded
##    attack, exponential decay) into its exhaust bank; cylinders differ a
##    little in strength and timing (lumpy idle), and every combustion is
##    slightly different from the last (cycle-to-cycle variation: strength
##    and timing jitter) - a perfectly periodic pulse train is what makes
##    engine synths sound synthetic;
##  * the crank speed wanders a little (more at idle), so the pitch is never
##    a frozen tone;
##  * exhaust acoustics: per-bank header pipe and a main tail pipe are
##    waveguides (delay lines with lossy reflections), so the pipe modes
##    colour the pulses and the timbre sweeps with rpm like a real exhaust;
##    a V8's two banks have their own headers, which is where the uneven
##    cross-plane burble comes from; fixed muffler / body resonances on top;
##  * turbulent flow noise rides on every pulse (rasp under load), ITB
##    induction roar, valvetrain / timing-chain ticking (heard at idle);
##  * overrun: softer pulses, occasional lean misfires (decel burble) and
##    afterfire crackle after lifting off at high revs; ignition cut on
##    upshifts and a bouncing rev limiter;
##  * a short early-reflection "room" (car body, ground) decorrelates left
##    and right so the sound is not bone dry.
## Tyres: squeal = white noise through narrow resonances whose pitch
## wanders, with stick-slip flutter (no fixed siren tone). Impacts: a
## falling-pitch body thud + crunch + rattle. Wall contact: grinding scrape.

const SAMPLE_RATE: float = 22050.0
const CYLINDERS: int = 4
const IDLE_RPM: float = 950.0
const LIMIT_RPM: float = 7400.0
# Upper speed (km/h) of gears 1..5 for a short-ratio drift box.
const GEAR_TOP: Array[float] = [48.0,82.0,116.0,150.0,195.0]
# Real engines are never perfectly even: per-cylinder pulse strength and
# timing scatter (fraction of one firing interval).
const CYL_GAIN: Array[float] = [1.0,0.84,0.95,0.79]
const CYL_TIMING: Array[float] = [0.0,0.018,-0.010,0.012]
# Fixed resonances: [Hz, bandwidth Hz]. Muffler boom, pipe body, header rasp,
# ITB intake honk.
const F_BOOM: Vector2 = Vector2(105.0,95.0)
const F_PIPE: Vector2 = Vector2(320.0,120.0)
const F_RASP: Vector2 = Vector2(820.0,300.0)
const F_INTAKE: Vector2 = Vector2(610.0,220.0)
# Speed of sound in hot exhaust gas (m/s): sets the pipe delay lengths.
const GAS_C: float = 480.0
const PIPE_BUF: int = 512        # max pipe round trip ~5.5 m
const ROOM_BUF: int = 1024
const MECH_GAIN: float = 0.3
const JET_GAIN: float = 2.2
const SQUEAL_GAIN: float = 0.41
# Early reflections (samples at 22.05 kHz) per channel: ~6.5 / 10.6 ms left,
# ~8.4 / 13.1 ms right.
const ROOM_L: Vector2i = Vector2i(143,233)
const ROOM_R: Vector2i = Vector2i(185,289)

# Engine profile (defaults = the Lada's inline-four above). A car profile
# can change the layout, firing pattern, revs, gearing, exhaust geometry and
# resonances through apply_profile(); the synthesis itself is shared.
const SHIFT_FLOOR_RPM: float = 2600.0   # revs right after an upshift
const GEAR_END_RPM: float = 7000.0      # revs at the end of each gear
var layout: String = "I4 ITB"
var cylinders: int = CYLINDERS
var idle_rpm: float = IDLE_RPM
var limit_rpm: float = LIMIT_RPM
var shift_floor_rpm: float = SHIFT_FLOOR_RPM
var gear_end_rpm: float = GEAR_END_RPM
var gear_top: Array[float] = GEAR_TOP.duplicate()
var cyl_gain: Array[float] = CYL_GAIN.duplicate()
var cyl_timing: Array[float] = CYL_TIMING.duplicate()
var f_boom: Vector2 = F_BOOM
var f_pipe: Vector2 = F_PIPE
var f_rasp: Vector2 = F_RASP
var f_intake: Vector2 = F_INTAKE
var boom_gain: float = 1.0
var intake_gain: float = 1.0
var uneven_idle: float = 0.24
var uneven_high: float = 0.06
# Exhaust geometry and engine character (v0.1.21).
var cyl_bank: Array[int] = [0,0,0,0]   # exhaust bank of each firing slot
var header_m: Array[float] = [0.95]    # header length per bank (m)
var bank_lag_m: float = 0.0            # extra pipe run of bank 1 to the collector (m)
var tail_m: float = 3.0                # collector -> tail pipe exit (m)
var header_reflect: float = -0.32      # header loop gain (valve <-> collector)
var tail_reflect: float = 0.34         # tail loop gain (muffler <-> open end)
var pipe_damp_hz: float = 1000.0       # wall/radiation loss per round trip
var jet: float = 1.0                   # turbulent jet noise at the pipe exit
var jitter_idle: float = 0.016         # combustion timing scatter at idle
var jitter_high: float = 0.005         # ... and at high revs
var wander: float = 0.010              # crank speed wander at idle
var misfire: float = 0.10              # overrun lean-misfire probability
var mech_level: float = 1.0            # valvetrain / timing-chain noise
var mech_hz: float = 2900.0
var room: float = 0.20                 # early-reflection level
# Synth 2.0 low-rpm voice (issue #109, owner: idle and low revs sound "flapping", not like an engine).
# Measured against real idle recordings (Subaru BRZ, Mazda3, Civic Type R, RX-7; reference analysis only):
# - real idle has a broad plateau from ~80 Hz to ~1.5 kHz and still real energy at 2-5 kHz (centroid 360-450 Hz);
#   the firing fundamental itself is weak (a tail pipe radiates the CHANGE of its flow);
# - every combustion differs (per-firing energy CV 0.1-0.3);
# - between pulses the sound never stops (envelope p10/p90 ~0.5, stock muffler);
# - the old voice put the fundamental on top and almost nothing above 1 kHz.
# Below low_voice_end_rpm this voice takes over (weight 1 at idle, 0 at low_voice_end_rpm):
# - sharp blow-down pulses (valve opening);
# - a muffler made of 4 diffusing chambers (feedback delay network), not fixed narrow resonances;
# - tail-pipe radiation (derivative of the flow up to the pipe-tip corner);
# - continuous turbulent flow noise up to ~5.5 kHz;
# - larger cycle-to-cycle scatter, occasional weak combustions (cam "lope").
# From low_voice_end_rpm up the sound is exactly the v0.1.66 synth.
var low_voice_end_rpm: float = 3600.0
var low_pulse: float = 0.22         # blow-down decay as a fraction of the firing interval (v4: a real blow-down lasts
                                     # 40-60 crank degrees; v3's 0.07 made every firing a click in every band;
                                     # v8: 0.3 -> 0.22 and low_attack_s 0.002 -> 0.0004, see low_attack_s)
var low_attack_s: float = 0.0004    # valve-opening rise (s)
# v8 (owner: idle still "an 8-bit / plastic engine"): measured against real idles (S13, BMW 330i / X4 30i, Evo VI,
# Civic, RX-7, Lexus LS400 1UZ-FE, GS F), 69-78 % of our idle sat under 100 Hz and only 1-6 % at 200-400 Hz, where a
# real idle carries its note (I4s 61-99 % at 100-400 Hz). The waveform showed why: one smooth one-sided hump per
# firing (2 ms valve rise, heavily damped pipe) with near silence between, a pulse wave, where a real tail pipe rings
# from one firing into the next (S13: ~5 swings of its ~200 Hz mode per firing). Now the valve opens in 0.4 ms, the
# blow-down is a little shorter, the pipes ring longer (low_ring 1.5 -> 2.06, loop gain 0.7) and the pipe body is
# louder, the Helmholtz boom quieter (lv_bass 1 -> 0.6): the energy moves to 100-400 Hz, the waveform fills the
# firing interval (crest / energy duty in the real range), and the level is trimmed back (LV_NOTE).
var low_boom: float = 0.25            # (old chain at idle, kept for the cross-fade region)
var low_pipe: float = 2.5
var low_ring: float = 2.06            # header / tail reflection factor at idle (v8: 1.5 -> 2.06, see low_attack_s)
var low_uneven: float = 1.25          # random pulse-strength scatter factor at idle
var low_jet: float = 17.0              # tail-pipe flow noise gain factor at idle
var low_jet_hz: Vector2 = Vector2(120.0,650.0)    # tail-pipe flow noise band at idle (v6: 1900 -> 650 Hz, see render())
var low_flow: float = 6.0             # flow smoothing: follower time constant / firing interval (v4: the tail-pipe
                                      # flow behind a muffler is nearly steady; its hiss breathes slowly, not per firing)
var low_rasp: float = 0.3             # turbulent rasp riding on each pulse, factor at idle
var low_level: float = 1.6            # level of the low voice against the old chain
var muffle: float = 0.9              # share of the sound that goes through the muffler chambers (stock ~0.6, sport ~0.35, straight pipe ~0.1)
var muffle_t60_ms: float = 62.0       # how long the muffler chambers ring
var muffle_size: float = 1.0          # chamber size (x the base lengths): each car's own muffler colour
var muffle_damp_hz: float = 900.0    # chamber wall / packing absorption (highs die first)
# v8 (owner: "an artificial tone" at idle): four fixed chambers ring a few fixed modes. With the jet hiss gone (v6)
# they stood out: single peaks 14-17 dB over the floor in 0.3-3 kHz (KAIJU 1.3 kHz, RYU-32 1.66 kHz, 13B 0.73 kHz;
# muting the chambers removes them), real idles 7-12 dB. In a real muffler the gas temperature and flow never hold
# still, so its modes wander. The chamber and tail-pipe lengths now drift with a slow random walk (+- muffle_wobble of
# their length): each narrow mode smears over a band instead of ringing one tone (KAIJU 1.3 kHz 16.3 -> 10.1 dB,
# RYU-32 1.66 kHz 14.9 -> 11.3, 13B 0.73 kHz 15.9 -> 12.8). The header's mode is ~50 Hz wide already (no tone);
# drifting it measured no change, so it stays fixed.
var muffle_wobble: float = 0.06
var radiate: float = 0.95             # tail-pipe radiation (0 = flow, 1 = pure derivative)
var radiate_hz: float = 800.0         # corner at idle: above it the radiation is flat again (tip size, muffler losses)
var radiate_load_hz: float = 300.0    # corner under load (the pulses are already bright; real low-rev pulls sit at 400-800 Hz)
var lope: float = 0.04                # chance of a weak combustion per firing at idle (cams with overlap: 0.1-0.25)
var crackle: float = 1.0              # overrun crackle factor (exhaust builds: a freer exhaust pops more)
var build: Dictionary = {}            # installed sound-relevant parts (see BUILD_PARTS); empty = the car as approved
var _build_base: Dictionary = {}      # the car's own values the installed parts replaced (restored by apply_profile)

## Synth 2.0: what installed parts do to the sound, as factors on the car's own values ("x") or replacements
## ("="). Physically: a sport (straight-through) muffler has less chamber volume and absorption, so more of the
## raw pulse and the flow noise gets out, louder and raspier, with more crackle; a straight pipe (no muffler, no
## cat) has almost none; cams with more overlap idle higher with uneven, slow-burning cycles (the lumpy "lope");
## an open pod filter / individual throttle bodies let the induction roar through. "stock" = no change.
const BUILD_PARTS: Dictionary = {
    "exhaust": {
        "stock": {},
        "sport": {"muffle": 0.6, "muffle_t60_ms": 0.7, "muffle_damp_hz": 1.5, "low_level": 1.5, "low_jet": 1.4,
            "jet": 1.25, "master": 1.15, "low_rasp": 1.5, "crackle": 1.8, "low_pipe": 1.3},
        "straight": {"muffle": 0.25, "muffle_t60_ms": 0.45, "muffle_damp_hz": 2.5, "low_level": 2.2, "low_jet": 2.0,
            "jet": 1.6, "master": 1.3, "low_rasp": 2.2, "crackle": 2.8, "misfire": 1.5, "low_pipe": 1.5},
    },
    "cam": {
        "stock": {},
        "fast": {"=lope": 0.14, "uneven_idle": 1.5, "jitter_idle": 1.4, "wander": 1.3, "+idle_rpm": 100.0},
        "race": {"=lope": 0.3, "uneven_idle": 2.3, "jitter_idle": 1.8, "wander": 1.8, "misfire": 1.4, "+idle_rpm": 250.0},
    },
    "intake": {
        "airbox": {},
        "pod": {"intake_gain": 1.6},
        "itb": {"intake_gain": 2.3, "intake_hz": 1.2},
    },
}
var low_mech: float = 2.4             # valvetrain / injector ticking at idle (heard at idle, masked later)
var _lw: float = 0.0
# Low voice v4 (owner, 2026-12-06, after v3: "still synthetic, most of all the start; idle a bit better; no bass, no
# mechanics of a real engine"). Measured against the owner's own V8 start-up recording (Plymouth Barracuda: crank,
# catch, idle) and the earlier real idles (reference analysis only, nothing of them is in the game):
# - in v3 every band clicked with every firing (firing-locked share of the band envelopes 0.3-0.8; real 0.00-0.22):
#   a real blow-down lasts 40-60 crank degrees and the flow behind a muffler barely stops between pulses;
# - real V8 idles put 91-96 % of their energy below 150 Hz (ours 47-60 %): a muffler / tail pipe "boom" at 60-90 Hz
#   that rings from one firing into the next (a rumble, not separate thumps);
# - a real idle repeats itself less than ours (engine-cycle correlation 0.06-0.66, v3 0.50-0.79); the crank's answer
#   to each combustion is modelled at its physical size (lv_rough), the rest of that gap is not (README, part 4);
# - the high band of a real idle is a few distinct mechanical ticks per engine cycle (kurtosis 8-73), not a dense
#   crackle tied to every firing (ours 4-8).
var lv_bass: float = 0.6              # muffler / tail-pipe Helmholtz boom (the bass body), level factor (v8: 1 -> 0.6)
var lv_bass_hz: float = 72.0
var lv_bass_q: float = 1.6
var lv_rough: float = 1.0             # crank-speed response to each combustion's strength (idle irregularity)
var lv_body: float = 3.0              # pipe resonance (f_pipe) in the low voice: the 150-400 Hz body of the note (v8: 1 -> 3)
const LV_OUT: float = 0.84            # output trim of the low voice at lw = 1 (render)
const LV_NOTE: float = 0.37           # v8: level of the low voice after the note moved up to 100-400 Hz (same K-weighted idle)
var lv_wander: float = 0.002          # slow idle-speed hunting (fraction of the revs; a modern warm idle holds +-0.2 %)
var lv_ticks: float = 1.0             # cam-synchronous valvetrain ticks (a few distinct ones per engine cycle)
var lv_kick: float = 0.25             # share of the old per-firing tick that stays at idle
var _spd_dev: float = 0.0             # crank speed deviation (fraction) from the last combustions
var _fire_dev: float = 0.0            # strength deviation of the last combustion (set by _fire)
var _lvw: float = 0.0
var _lvw_target: float = 0.0
var _lvw_t: float = 0.0
var _bz1: float = 0.0                 # boom resonator state
var _bz2: float = 0.0
var _by1: float = 0.0                 # pipe body resonator state
var _by2: float = 0.0
var _mk1: float = 0.0                 # second (metallic) valvetrain resonance
var _mk2: float = 0.0
var _tick_ph := PackedFloat32Array()  # cycle phase of each valvetrain tick (sorted)
var _tick_amp := PackedFloat32Array()
var _tick_i: int = 0
var _tick_at: float = 2.0
var _rng_lv := RandomNumberGenerator.new()
# Engine start-up (issue #109): the phase comes from NitroEngineStart (race.gd). RUNNING is the default, so a
# synth that is never told otherwise (garage, tests, benchmark) sounds exactly as before.
const PH_OFF: int = 0
const PH_CRANK: int = 1
const PH_CATCH: int = 2
const PH_RUN: int = 3
var start_phase: int = PH_RUN
var start_t: float = 1.0                # progress 0..1 of CRANKING / CATCH
# Measured on real starts (Opel Corsa, Subaru BRZ, Civic Type R; reference analysis only): the starter is a
# broadband, gritty whir (pinion / ring-gear teeth, brushes) whose speed and strain swing with every
# compression stroke (envelope rhythm ~5-8 Hz, deep), 8-15 dB under the running engine; the first combustions
# are distinct broadband pops; a warm engine then settles at idle (owner: no rev flare unless the throttle is held).
var crank_rpm: float = 200.0            # starter cranking speed
var ring_teeth: float = 120.0           # flywheel ring gear: tooth-mesh rate = crank turns/s x teeth
var starter_hz: float = 52.0            # armature hum at crank_rpm
var start_flare: float = 1.0            # catch target (x idle) with the throttle released: 1 = no flare
var comp_depth: float = 0.16            # crank speed swing on every compression stroke (4 cylinders; fewer, bigger
                                        # strokes swing more: x 4 / cylinders)
var starter_level: float = 1.0
# Starter v3 (owner's real V8 start: the starter is a WHINE, not a buzz). Measured on the recording:
# - a set of inharmonic tones (gear mesh, armature) from ~1.1 to ~4.3 kHz, strongest ~2.4 kHz, each one
#   wavering in level from one 30 ms frame to the next;
# - all of them follow the motor speed: +-8 % pitch on every compression stroke (V8 at ~145 rpm: 9.6 strokes / s),
#   a slow fall while the piston compresses, a quick rise after top dead centre;
# - quietest (-8 to -10 dB) at the slowest point, loudest once it speeds up again;
# - the low end (compression "chuff") stays ~15 dB under the whine; when it catches, the whine is gone in ~40 ms.
var starter_whine_hz: float = 2400.0    # main whine at cranking speed (v5: the mesh's octave line)
var start_breath: float = 1.0           # starter v6: cranking breath through the exhaust (x START_BREATH)
var start_breath_hz: float = 520.0      # ... its puff corner (bigger cylinders / softer pipes: lower)
var start_whine: float = 1.0            # starter v6: starter whine / whirr level (x START_WHINE)
var start_breath_hp: float = -1.0       # starter v6: the breath's low cut in Hz; -1 = from the cylinder count (four
                                        # puffs per two turns barely fill the bass: the four-cylinder starts measured
                                        # 7-21 % under 250 Hz, the V8 56 %): 4 cyl 200 Hz, 6 cyl 130, 8 cyl 70
# Starter v4 (owner: "the start sounds like an Atari"). Measured on the same recording, the real whine rides on a
# broadband whirr (gear mesh, brushes, air): only 19 % of its 0.7-5 kHz energy sits in tonal peaks (10 dB or more
# over the local floor). The v3 tones stood alone: 38 %. So the tones sit on a whirr: noise through a wide band-pass
# that follows the motor speed (2.2 kHz, 1.2 kHz wide, cut under 800 Hz), roughened a little by every ring-gear tooth.
# Starter v5 (owner on v4: "still an 8-bit sound; it sounds like neither a starter nor an engine"). The whine tracked
# through 11 compression strokes of the same recording and resampled to the motor's rotation (order analysis):
# - it is ONE gear mesh, not six tones: a line near 1.2 kHz and its octave near 2.4 kHz with weaker sidebands, all
#   sliding together with the motor speed. The six v3 / v4 ratios were these two lines caught at different speeds;
#   played at once as narrow noise bands they made a warbling six-note chord whose level fluttered like filtered
#   noise (a real gear line holds steady);
# - after each top dead centre the speed jumps ~25 % within ~15 % of the stroke, falls back by mid-stroke and stays
#   low while the next piston compresses; the whine is quietest at that low point (-12 dB), loudest mid-stroke;
# - no two strokes are alike: stroke length cv 0.14, speed swing cv 0.17.
# v5 plays the mesh as one coherent waveform: a table of one armature turn holding the tooth orders (12 teeth: the
# 1.2 kHz line, 24: its octave, 36) and their sidebands at the armature speed, read at the motor speed.
const MESH_TEETH: float = 12.0
const MESH_N: int = 1024
# [order, level]: orders of the armature turn (12 = tooth mesh); levels from the order spectrum of the recording.
const MESH_ORDERS: Array = [[12,0.70],[11,0.22],[13,0.22],[10,0.08],[14,0.08],[24,1.0],[23,0.32],[25,0.32],
        [22,0.12],[26,0.12],[36,0.18],[35,0.07],[37,0.07],[48,0.05]]
const STARTER_MESH: float = 0.28         # crank loudness within ~1 dB of v4, tonal share ~0.15-0.2 (recording 0.19)
const MESH_JIT: float = 0.03            # tooth-to-tooth phase wander of the mesh: lines a few tens of Hz wide, as recorded
const MESH_JIT_HZ: float = 150.0
const STARTER_WHIRR: float = 0.75
const STARTER_WHIRR_HZ: float = 2200.0
const STARTER_WHIRR_BW: float = 1200.0
const STARTER_WHIRR_HP: float = 800.0
const STARTER_GRIT: float = 0.35         # share of the whirr that pulses with the tooth hits
# Starter v6 (owner on v5, 2026-12-06: the start is still not acceptable). Measured on three modern starts (Lexus GS F
# V8, Nissan 200SX S13 four, BMW 330i four; Wikimedia Commons, reference analysis only, see the part 8 README):
# - most of the cranking sound is BREATH, not starter: on each compression stroke the pistons pump air through the
#   intake and the exhaust; a broad low-mid puff (GS F 56 % under 250 Hz, S13 44 % at 250 Hz-1 kHz, centroid
#   0.36-0.85 kHz). The starter whine sits 8-10 dB under it on the V8 (steady, barely moving with the strokes), it
#   leads only on the 330i;
# - v3-v5 copied the one older carburetted V8 with a direct starter the owner sent (centroid 2 kHz, 81 % at
#   1-4.5 kHz): every car's crank was a starter whine with a quiet engine under it (ours: 77-89 % at 1-4.5 kHz).
# v6 changes the method: the cranking pistons push a puff of noise into the car's own exhaust (header, muffler,
# pipe and tail modes colour it, as for the running engine), shaped by each stroke (loud while the crank speeds up
# after top dead centre, quiet while the next piston compresses; no two alike), and the starter (mesh, whirr, tooth
# hits) drops to START_WHINE x the profile's start.whine.
const START_BREATH: float = 0.7
const START_WHINE: float = 0.4
static var _mesh_tab := PackedFloat32Array()   # one armature turn of the mesh (MESH_N + 1 points), built once
var _mesh_ph: float = 0.0                       # armature turn, 0..1
# Compression strokes while cranking: phase at the last sample, this stroke's speed swing and pace, level wander.
var _cr := PackedFloat32Array([0.0,1.0,1.0,0.0,0.0,0.0,0.0,0.0,0.0])   # (v6: + the breath filter)
var _rng_st := RandomNumberGenerator.new()      # starter v5 only: the other voices keep their random sequences
# Synth 2.0 v7: the crank speed and the output level of the previous block, to glide across each block instead of
# stepping at its start (-1 = start from the new value).
var _ci_prev: float = -1.0
var _tk_n: int = 0          # v7 valve-event cluster: samples to the next hit, its level, hits left
var _tk_a: float = 0.0
var _tk_k: int = 0
var _amp_prev: float = -1.0
var _wz := PackedFloat32Array([0.0,0.0,0.0,0.0])   # starter whirr: resonator (2), tooth grit, high-pass
var _st_ph: float = 0.0
var _st_hum: float = 0.0
var _st_click: float = 0.0
var _st_click2: bool = false
var _st_lp: float = 0.0
var _st_b: PackedFloat32Array = PackedFloat32Array([0.0,0.0,0.0,0.0,0.0])
var _flare_rpm: float = 0.0
var _start_gas: float = 0.0
var _flow: float = 0.0
# Muffler chambers: 4 delay lines run at half the sample rate (their sound is absorbed above ~1 kHz anyway); half
# the cost of the chamber network, which matters for phones and the single-threaded web build.
var _fd0 := PackedFloat32Array()
var _fd1 := PackedFloat32Array()
var _fd2 := PackedFloat32Array()
var _fd3 := PackedFloat32Array()
var _fdw: int = 0
var _fd_ph: int = 0               # 0 / 1: which of the two samples of a chamber step comes next
var _fd_x: float = 0.0            # input summed over the current step
var _fd_y0: float = 0.0           # the last two chamber outputs (linear interpolation back to the full rate)
var _fd_y1: float = 0.0
var _fdm := PackedFloat32Array([0.0,0.0])   # v8 chamber drift: current, target
var _fl := PackedFloat32Array([0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0])   # chamber absorption: low-pass + DC-leak states
var _rad_x: float = 0.0           # radiation: previous flow sample, smoothed derivative
var _rad_y: float = 0.0
var _air: float = 0.0             # air / distance absorption of the low voice (one-pole)
var _lv_on: bool = false          # the low voice ran in the previous block (else its state is stale)
var _t_last: float = 0.0          # last tail-pipe sample of the previous block (primes the radiation)
const FDN_LEN: Array[int] = [29,41,59,83]   # 1.3 / 1.9 / 2.7 / 3.8 ms chambers at muffle_size 1
var _fdn_len: PackedInt32Array = PackedInt32Array([15,21,30,42])   # in half-rate steps
# Turbo layer (v0.1.38, white Lada N20B20): compressor whistle that rises with boost and a
# short flutter / blow-off when the throttle closes. turbo_level 0 (every other engine) =
# the layer does not run and the sound is bit-identical to before.
var turbo_level: float = 0.0
var turbo_hz: Vector2 = Vector2(2600.0,7200.0)   # whistle pitch at no boost .. full boost
var turbo_spool_s: float = 0.45                  # time constant of the boost build-up
var turbo_flutter: float = 1.0
# v7 (owner: "8-bit"): the whistle was a pure sine (+ a faint octave), sliding as one thin bright line through every
# rev: the one sound in the sweep spectrograms that no real engine recording has. A real compressor's tone is the
# shaft speed's orders; the shaft is driven by the exhaust pulses, so its speed (the pitch) and the tone's level wobble
# with every firing, and the air through the wheel adds a breathy whoosh around it.
const TURBO_FM: float = 0.006          # pitch wobble per exhaust pulse (x the pulse's excess over its running mean)
const TURBO_AM: float = 0.35
const TURBO_TONE: float = 0.75         # share of the old sine's level kept as tone
const TURBO_WHOOSH: float = 1.1        # breathy band around the tone (~0.45 x its pitch wide)
const TURBO_AIR: float = 5.0          # random level flutter of the tone (air through the wheel): a breathy, ~200 Hz wide line
var _tw := PackedFloat32Array([0.0,0.0,0.0,0.0])   # whoosh resonator (2), running mean of the exhaust pulses, air flutter
var boost: float = 0.0                           # 0..1 (state)
var _flutter: float = 0.0
var _turbo_ph: float = 0.0
var _turbo_fph: float = 0.0
var _turbo_lp: float = 0.0

var rpm: float = IDLE_RPM
var target_rpm: float = IDLE_RPM
var load: float = 0.0          # 0 coast/overrun .. 1 full throttle
var squeal: float = 0.0        # tyre slip loudness 0..1
var scrape: float = 0.0        # body sliding along a wall 0..1
var scrape_target: float = 0.0
var gear: int = 1
var master: float = 0.55
# Player mix (pause / settings sliders): engine, tyres, effects.
var engine_gain: float = 1.0
var tyre_gain: float = 1.0
var fx_gain: float = 1.0
var afterfire: float = 0.0     # overrun crackle window after lifting off
var limiter_hits: int = 0
var shifts: int = 0
var misfires: int = 0

var _rng := RandomNumberGenerator.new()
var _seed: int = 2106
var _seed2: int = 6012
var _cycle: float = 0.0        # 0..1 over one 720 degree engine cycle
var _next_fire: float = 0.0
var _slot: int = 0
var _fire_bank: int = 0
var _jit_prev: float = 0.0
var _mech_kick: float = 0.0
var _e0: float = 0.0           # pulse envelope, bank 0 / bank 1
var _e1: float = 0.0
var _a0: float = 0.0           # rounded (attack-smoothed) pulse
var _a1: float = 0.0
var _mech: float = 0.0
var _pop: float = 0.0
var _cut_timer: float = 0.0
var _prev_gas: float = 0.0
var _body: float = 0.0
var _dc_x: float = 0.0
var _dc_y: float = 0.0
var _b1: float = 0.0
var _b2: float = 0.0
var _p1: float = 0.0
var _p2: float = 0.0
var _r1: float = 0.0
var _r2: float = 0.0
var _i1: float = 0.0
var _i2: float = 0.0
var _m1: float = 0.0
var _m2: float = 0.0
var _jh: float = 0.0
var _jh2: float = 0.0
var _jl: float = 0.0
var _hb0 := PackedFloat32Array()   # header waveguides
var _hb1 := PackedFloat32Array()
var _tb := PackedFloat32Array()    # tail pipe waveguide
var _rb := PackedFloat32Array()    # room
var _hl0: float = 0.0
var _hl1: float = 0.0
var _tl: float = 0.0
var _rl: float = 0.0
var _w: int = 0
var _hd0: int = 87
var _hd1: int = 87
var _td: int = 276
var _lag: int = 0
var _banks: int = 1
var _wander: float = 0.0
var _wander_target: float = 0.0
var _wander_t: float = 0.0
var _thump: float = 0.0
var _thump_phase: float = 0.0
var _imp_t: float = 1.0
var _imp_c1: float = 0.0
var _imp_c2: float = 0.0
var _imp_lp: float = 0.0
var _sq_drift := PackedFloat32Array([0.0,0.0,0.0])
var _sq_state := PackedFloat32Array([0.0,0.0,0.0,0.0,0.0,0.0])
var _sq_flutter_ph: float = 0.0
var _sq_flutter_rate: float = 16.0
var _sq_gain: float = 1.0
var _sq_gain_target: float = 1.0
var _sc1: float = 0.0
var _sc2: float = 0.0
var _sc3: float = 0.0
var _sc4: float = 0.0
var _grit: float = 1.0
var _coef: Dictionary = {}

# ---------------------------------------------------------------- OPUS 2.1
const PT = preload("res://scripts/audio/variants/opus21/nitro_powertrain.gd")
const PTParams = preload("res://scripts/audio/variants/opus21/opus21_params.gd")
const PTProfiles = preload("res://scripts/audio/variants/opus21/profiles.gd")
const Tel = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")
# Driveline sound levels (x master). Measured on the isolated clunk (clunk_level 1 minus 0, same seed), 50 ms RMS
# against the engine around it: at 9 / 2.5 / 3 the clunks sat 15-28 dB under the engine (masked); x2 puts the
# tip-in / tip-out clunks 9-22 dB under it and the largest lift-off clunk about 3 dB under it.
const CLUNK_BODY: float = 18.0
const CLUNK_METAL: float = 5.0
const CLUNK_CLICK: float = 6.0
var dynamics: bool = true                 # revs / load / events from the powertrain (DYNAMICS comparison)
var acoustic21: bool = true               # the 2.1 acoustic changes (C); false = the 2.0 DSP (B)
var phasing: float = 1.0                  # combustion phasing scatter (x the default spread)
var clunk_level: float = 1.0              # driveline backlash / gear engagement sounds
var crank_response: float = 1.0           # x the physical crank answer to each combustion
var pt = PT.new()
var car_key: String = ""
var _pt_ok: bool = false
var _tel := Tel.blank()
var _tel_fresh: bool = false
var _rng_c := RandomNumberGenerator.new() # 2.1 acoustics only (B keeps its random sequences)
var _last_kind: int = 0
var _tau_mul: float = 1.0
var _tm0: float = 1.0                     # blow-down length of the pulse ringing in each bank (x tau)
var _tm1: float = 1.0
var _dl := PackedFloat32Array([0.0,0.0,0.0,0.0,0.0,0.0])   # clunk body, clunk metal, engage click (2 poles each)
var _dl_n: int = 0
var _dl_a: float = 0.0
var _en_n: int = 0
var _en_a: float = 0.0
var _synced: bool = false                 # the powertrain has joined the car's present road speed

func _dyn_on() -> bool:
    return dynamics and _pt_ok

## DYNAMICS (true) or ACOUSTIC (false) comparison from the panel.
func set_dynamics(on: bool) -> void:
    if on and not dynamics:
        _synced = false        # the mechanics did not run in ACOUSTIC mode: join the car where it is now
    dynamics = on

## The full driving state of this physics tick (opus21_telemetry.gd capture()).
func set_telemetry(frame: PackedFloat32Array) -> void:
    if frame.size() >= Tel.SIZE:
        _tel = frame
        _tel_fresh = true

## Repeatable runs: one seed for the synth's and the powertrain's random sequences.
func set_seed(seed_value: int) -> void:
    _rng.seed = 2106+seed_value*7919
    _rng_lv.seed = 1906+seed_value*104729
    _rng_st.seed = 4086+seed_value*1299709
    _rng_c.seed = 3301+seed_value*15485863
    pt.set_seed(seed_value)

## Experiments: {"torsion": bool, "clutch_open": bool, "hold_gear": int}.
func set_experiment(flags: Dictionary) -> void:
    pt.torsion = bool(flags.get("torsion",pt.torsion))
    pt.force_clutch_open = bool(flags.get("clutch_open",pt.force_clutch_open))
    pt.hold_gear = int(flags.get("hold_gear",pt.hold_gear))

func _setup_powertrain(engine: Dictionary) -> void:
    car_key = str(engine.get("opus21_car",car_key))
    var car: Dictionary = PTParams.car_json(car_key)
    var data: Dictionary = PTProfiles.POWERTRAIN.get(car_key,{})
    pt.configure(PTParams.build(engine,car,data))
    _pt_ok = true

func _init() -> void:
    _rng_c.seed = 3301
    _rng.seed = 2106
    _rng_lv.seed = 1906   # low voice v4 / starter v3 only: the high-rpm voice keeps its own random sequence
    _rng_st.seed = 4086
    if _mesh_tab.is_empty():
        _mesh_tab = _build_mesh()
    _hb0.resize(PIPE_BUF)
    _hb1.resize(PIPE_BUF)
    _tb.resize(PIPE_BUF)
    _rb.resize(ROOM_BUF)
    for b in [_fd0,_fd1,_fd2,_fd3]:
        b.resize(64)
    _compute_coefs()

## Starter v5: one armature turn of the gear mesh (orders and levels: MESH_ORDERS), fixed phases, RMS 0.5.
static func _build_mesh() -> PackedFloat32Array:
    var r := RandomNumberGenerator.new()
    r.seed = 1186
    var t := PackedFloat32Array()
    t.resize(MESH_N+1)
    var ph := PackedFloat32Array()
    for o in MESH_ORDERS:
        ph.append(r.randf()*TAU)
    var sq: float = 0.0
    for i in range(MESH_N):
        var a: float = TAU*float(i)/float(MESH_N)
        var v: float = 0.0
        for j in range(MESH_ORDERS.size()):
            v += float(MESH_ORDERS[j][1])*sin(float(MESH_ORDERS[j][0])*a+ph[j])
        t[i] = v
        sq += v*v
    var g: float = 0.5/sqrt(sq/float(MESH_N))
    for i in range(MESH_N):
        t[i] *= g
    t[MESH_N] = t[0]
    return t

func _compute_coefs() -> void:
    # Muffler chamber lengths for this car, in half-rate steps (distinct, within the 64-step lines).
    var prev: int = 0
    for i in range(4):
        var n: int = clampi(int(round(float(FDN_LEN[i])*clampf(muffle_size,0.4,1.5)*0.5)),4,63)
        if n <= prev:
            n = mini(prev+1,63)
        _fdn_len[i] = n
        prev = n
    for key in ["boom","pipe","rasp","intake"]:
        var f: Vector2 = {"boom":f_boom,"pipe":f_pipe,"rasp":f_rasp,"intake":f_intake}[key]
        _coef[key] = _reso(f.x,f.y)
    _coef["mech"] = _reso(mech_hz,1400.0)
    _coef["mech2"] = _reso(mech_hz*1.85,2600.0)
    _coef["bass"] = _reso(lv_bass_hz,lv_bass_hz/maxf(lv_bass_q,0.3))
    _coef["body"] = _reso(f_pipe.x,f_pipe.y*1.4)
    # Valvetrain: two valve events per cylinder and engine cycle at fixed crank angles; most are faint, a few (a
    # noisy lifter, an injector) much louder: the slow "tick . . tick" rhythm of a real engine at idle. Fixed per
    # engine layout, so every car has its own pattern.
    var trng := RandomNumberGenerator.new()
    trng.seed = hash(layout)+cylinders*7919
    var n_t: int = 2*maxi(cylinders,1)
    var phs: Array[float] = []
    for i in range(n_t):
        phs.append(fposmod((float(i)+0.5+trng.randf_range(-0.3,0.3))/float(n_t),1.0))
    phs.sort()
    _tick_ph = PackedFloat32Array(phs)
    _tick_amp.resize(n_t)
    for i in range(n_t):
        _tick_amp[i] = trng.randf_range(0.06,0.22)
    for j in range(2 if cylinders <= 4 else 3):
        _tick_amp[trng.randi_range(0,n_t-1)] = trng.randf_range(0.75,1.0)
    _sync_ticks()
    _banks = 1
    for b in cyl_bank:
        _banks = maxi(_banks,b+1)
    _banks = mini(_banks,2)
    # Round trip of a pressure wave: 2 L / c, in samples.
    var h0: float = header_m[0] if header_m.size() > 0 else 0.95
    var h1: float = header_m[1] if header_m.size() > 1 else h0
    _hd0 = clampi(int(round(2.0*h0/GAS_C*SAMPLE_RATE)),8,PIPE_BUF-1)
    _hd1 = clampi(int(round(2.0*h1/GAS_C*SAMPLE_RATE)),8,PIPE_BUF-1)
    _td = clampi(int(round(2.0*tail_m/GAS_C*SAMPLE_RATE)),8,PIPE_BUF-1)
    # Bank 1 arrives later at the collector (one-way trip of the extra pipe):
    # the two banks' uneven pulse trains no longer add up to an even one.
    _lag = clampi(int(round(bank_lag_m/GAS_C*SAMPLE_RATE)),0,PIPE_BUF-1)

## Simple automatic gearbox. Slip (wheelspin / drift) lets revs climb above
## road speed, like clutch-kicking in a drift.
static func gear_for(speed_kmh: float) -> int:
    for g in range(GEAR_TOP.size()):
        if speed_kmh < GEAR_TOP[g]:
            return g+1
    return GEAR_TOP.size()

## Engine profile from a car profile's "engine" block (see game/cars/*.json).
func apply_profile(engine: Dictionary) -> void:
    _restore_build()
    layout = str(engine.get("layout",layout))
    cylinders = int(engine.get("cylinders",cylinders))
    idle_rpm = float(engine.get("idle_rpm",idle_rpm))
    limit_rpm = float(engine.get("limit_rpm",limit_rpm))
    shift_floor_rpm = float(engine.get("shift_floor_rpm",shift_floor_rpm))
    gear_end_rpm = float(engine.get("gear_end_rpm",gear_end_rpm))
    if engine.has("gear_top_kmh"):
        gear_top.assign(engine["gear_top_kmh"])
    if engine.has("cylinder_gain"):
        cyl_gain.assign(engine["cylinder_gain"])
    if engine.has("cylinder_timing"):
        cyl_timing.assign(engine["cylinder_timing"])
    for pair in [["boom_hz","boom_bw","f_boom"],["pipe_hz","pipe_bw","f_pipe"],
            ["rasp_hz","rasp_bw","f_rasp"],["intake_hz","intake_bw","f_intake"]]:
        var cur: Vector2 = get(pair[2])
        set(pair[2],Vector2(float(engine.get(pair[0],cur.x)),float(engine.get(pair[1],cur.y))))
    boom_gain = float(engine.get("boom_gain",boom_gain))
    intake_gain = float(engine.get("intake_gain",intake_gain))
    uneven_idle = float(engine.get("uneven_idle",uneven_idle))
    uneven_high = float(engine.get("uneven_high",uneven_high))
    if engine.has("bank"):
        cyl_bank.assign(engine["bank"])
    if engine.has("header_m"):
        header_m.assign(engine["header_m"])
    for key in [["tail_m","tail_m"],["bank_lag_m","bank_lag_m"],["header_reflect","header_reflect"],["tail_reflect","tail_reflect"],
            ["pipe_damp_hz","pipe_damp_hz"],["jitter_idle","jitter_idle"],["jitter_high","jitter_high"],
            ["wander","wander"],["misfire","misfire"],["jet","jet"],["mech","mech_level"],["mech_hz","mech_hz"],["room","room"]]:
        if engine.has(key[0]):
            set(key[1],float(engine[key[0]]))
    var lv: Dictionary = engine.get("low_voice",{})
    for key in ["low_voice_end_rpm","low_pulse","low_attack_s","low_boom","low_pipe","low_ring","low_uneven",
            "low_jet","low_flow","low_level","low_mech","low_rasp"]:
        var short: String = key.trim_prefix("low_") if key != "low_voice_end_rpm" else "end_rpm"
        if lv.has(short):
            set(key,float(lv[short]))
    for key in ["muffle","muffle_t60_ms","muffle_damp_hz","muffle_size","muffle_wobble","radiate","radiate_hz",
            "radiate_load_hz","lope"]:
        if lv.has(key):
            set(key,float(lv[key]))
    for pair in [["bass","lv_bass"],["bass_hz","lv_bass_hz"],["bass_q","lv_bass_q"],["rough","lv_rough"],
            ["hunt","lv_wander"],["ticks","lv_ticks"],["kick","lv_kick"],["body","lv_body"]]:
        if lv.has(pair[0]):
            set(pair[1],float(lv[pair[0]]))
    if lv.has("jet_hz") and lv["jet_hz"] is Array and lv["jet_hz"].size() == 2:
        low_jet_hz = Vector2(float(lv["jet_hz"][0]),float(lv["jet_hz"][1]))
    var st: Dictionary = engine.get("start",{})
    for pair in [["crank_rpm","crank_rpm"],["starter_hz","starter_hz"],["ring_teeth","ring_teeth"],
            ["flare","start_flare"],["compression_dip","comp_depth"],["starter_level","starter_level"],
            ["whine_hz","starter_whine_hz"],["breath","start_breath"],["breath_hz","start_breath_hz"],
            ["whine","start_whine"],["breath_hp","start_breath_hp"]]:
        if st.has(pair[0]):
            set(pair[1],float(st[pair[0]]))
    if engine.has("loudness"):
        master = 0.55*float(engine["loudness"])
    var turbo: Dictionary = engine.get("turbo",{})
    turbo_level = float(turbo.get("level",0.0))
    if turbo_level > 0.0:
        var hz: Array = turbo.get("whistle_hz",[turbo_hz.x,turbo_hz.y])
        turbo_hz = Vector2(float(hz[0]),float(hz[1]))
        turbo_spool_s = float(turbo.get("spool_seconds",turbo_spool_s))
        turbo_flutter = float(turbo.get("flutter",turbo_flutter))
    var b: Variant = engine.get("build",{})
    build = b.duplicate() if b is Dictionary else {}
    _apply_build()
    # Firing pattern arrays must match the cylinder count.
    while cyl_gain.size() < cylinders:
        cyl_gain.append(1.0)
    while cyl_timing.size() < cylinders:
        cyl_timing.append(0.0)
    while cyl_bank.size() < cylinders:
        cyl_bank.append(0)
    _compute_coefs()
    rpm = idle_rpm
    target_rpm = idle_rpm
    _slot = 0
    _cycle = 0.0
    _jit_prev = 0.0
    _next_fire = cyl_timing[0]/float(cylinders)
    _setup_powertrain(engine)

## Installed parts (BUILD_PARTS) on top of the car's own profile values. Unknown parts / names are ignored.
## The values they replace are remembered: applying a profile again (a garage re-using this synth) starts from the
## car's own values, so parts never compound and never stay on a profile without them.
func _apply_build() -> void:
    for part in build.keys():
        var choices: Dictionary = BUILD_PARTS.get(str(part),{})
        var mods: Dictionary = choices.get(str(build[part]),{})
        for key in mods.keys():
            var k: String = str(key)
            var v: float = float(mods[key])
            var prop: String = k.trim_prefix("=").trim_prefix("+")
            if not _build_base.has(prop):
                _build_base[prop] = f_intake.x if prop == "intake_hz" else float(get(prop))
            if k.begins_with("="):
                set(prop,v)
            elif k.begins_with("+"):
                set(prop,float(get(prop))+v)
            elif prop == "intake_hz":
                f_intake = Vector2(f_intake.x*v,f_intake.y)
            else:
                set(prop,float(get(prop))*v)

func _restore_build() -> void:
    for prop in _build_base.keys():
        if prop == "intake_hz":
            f_intake = Vector2(float(_build_base[prop]),f_intake.y)
        else:
            set(prop,_build_base[prop])
    _build_base.clear()

## Developer benchmark: CPU milliseconds needed to render one second of
## audio for an engine profile (default: full load, mid revs, tyre squeal on). Shown
## under DEVELOPER > AUDIO BENCHMARK so it can be read on Android and Web. rpm <= 0 = the car's idle (Synth 2.0:
## the low voice costs most at idle and in the 1,500-3,600 rpm hand-over).
static func benchmark(engine: Dictionary, seconds: float = 2.0, at_rpm: float = 4500.0, at_load: float = 1.0) -> float:
    var s = load("res://scripts/audio/variants/opus21/opus21_engine_synth.gd").new()
    s.dynamics = false
    s.apply_profile(engine)
    s.rpm = at_rpm if at_rpm > 0.0 else s.idle_rpm
    s.target_rpm = s.rpm
    s.load = at_load
    s.squeal = 0.5 if at_load > 0.5 else 0.0
    var frames: int = int(SAMPLE_RATE*seconds)
    var t0: int = Time.get_ticks_usec()
    var done: int = 0
    while done < frames:
        s.render(512)
        done += 512
    return float(Time.get_ticks_usec()-t0)/1000.0/seconds

func gear_of(speed_kmh: float) -> int:
    for g in range(gear_top.size()):
        if speed_kmh < gear_top[g]:
            return g+1
    return gear_top.size()

func rpm_of(speed_kmh: float, gas: float, slip: float) -> float:
    var g: int = gear_of(speed_kmh)
    var low: float = 0.0 if g == 1 else gear_top[g-2]
    var high: float = gear_top[g-1]
    var t: float = clampf((speed_kmh-low)/maxf(high-low,1.0),0.0,1.0)
    var base: float = lerpf(shift_floor_rpm if g > 1 else idle_rpm,gear_end_rpm,t)
    if speed_kmh < 2.0:
        base = idle_rpm+gas*2200.0
    base += clampf(slip,0.0,1.0)*gas*1600.0
    return clampf(base,idle_rpm,limit_rpm)

static func rpm_for(speed_kmh: float, gas: float, slip: float) -> float:
    var g: int = gear_for(speed_kmh)
    var low: float = 0.0 if g == 1 else GEAR_TOP[g-2]
    var high: float = GEAR_TOP[g-1]
    var t: float = clampf((speed_kmh-low)/maxf(high-low,1.0),0.0,1.0)
    var base: float = lerpf(2600.0 if g > 1 else IDLE_RPM,7000.0,t)
    if speed_kmh < 2.0:
        base = IDLE_RPM+gas*2200.0
    base += clampf(slip,0.0,1.0)*gas*1600.0
    return clampf(base,IDLE_RPM,LIMIT_RPM)

## Gearbox + revs for the current driving state. On the throttle it is the
## plain speed map above (upshift cut, kick-down on the gas, wheelspin revs).
## Off the throttle (lift, braking) the gearbox does not drop gears: the
## engine winds down in the gear it is in and, near a stop, the clutch is in
## and it idles - no artificial rev flares while slowing down (v0.1.21).
func _drive_rpm(speed_kmh: float, gas: float, slip: float) -> float:
    var natural: int = gear_of(speed_kmh)
    if natural > gear:
        if gas > 0.3:
            # Upshift: brief ignition cut while the clutch is in.
            _cut_timer = maxf(_cut_timer,0.11)
            shifts += 1
        gear = natural
    elif natural < gear and (gas > 0.3 or speed_kmh < 12.0):
        gear = natural
    if gas <= 0.3 and gear > natural:
        # Lugging below this gear's range: revs fall with road speed.
        var low: float = gear_top[gear-2]
        return clampf(shift_floor_rpm*speed_kmh/maxf(low,1.0),idle_rpm,limit_rpm)
    if gas <= 0.3 and speed_kmh < 12.0:
        # Rolling to a stop off the throttle: clutch in, engine idles.
        return clampf(idle_rpm+gas*2200.0,idle_rpm,limit_rpm)
    return rpm_of(speed_kmh,gas,slip)

## Clear every transient (crackle window, cut, pops, impact, pipe ringing)
## so a restarted race starts from a quiet idle - nothing carries over.
func reset_state() -> void:
    _overrun_pressure = 0.0
    _port.reset()
    _port_cycles = 0
    rpm = idle_rpm
    target_rpm = idle_rpm
    load = 0.0
    gear = 1
    squeal = 0.0
    scrape = 0.0
    scrape_target = 0.0
    afterfire = 0.0
    _cut_timer = 0.0
    _prev_gas = 0.0
    _pop = 0.0
    _thump = 0.0
    _imp_t = 1.0
    _e0 = 0.0
    _e1 = 0.0
    _a0 = 0.0
    _a1 = 0.0
    _mech = 0.0
    boost = 0.0
    _flutter = 0.0
    shifts = 0
    limiter_hits = 0
    misfires = 0
    _st_click = 0.0
    _st_click2 = false
    _mesh_ph = 0.0
    _cr = PackedFloat32Array([0.0,1.0,1.0,0.0,0.0,0.0,0.0,0.0,0.0])
    _ci_prev = -1.0
    _amp_prev = -1.0
    _tk_n = 0
    _tk_k = 0
    _tw.fill(0.0)
    # (v6: the starter's housing and whirr filters start silent on every restart as well)
    _wz.fill(0.0)
    _fdm.fill(0.0)
    _st_b.fill(0.0)
    _spd_dev = 0.0
    _fire_dev = 0.0
    _bz1 = 0.0
    _bz2 = 0.0
    _by1 = 0.0
    _by2 = 0.0
    _mk1 = 0.0
    _mk2 = 0.0
    _lv_on = false
    _flow = 0.0
    # A restart begins from a quiet engine: nothing of the last run may ring on in the pipes, the resonators, the
    # flow noise or the DC blocker (its memory of a full-load pulse train came out as a thump on restart).
    _hb0.fill(0.0)
    _hb1.fill(0.0)
    _tb.fill(0.0)
    _rb.fill(0.0)
    _hl0 = 0.0
    _hl1 = 0.0
    _tl = 0.0
    _rl = 0.0
    _body = 0.0
    _b1 = 0.0
    _b2 = 0.0
    _p1 = 0.0
    _p2 = 0.0
    _r1 = 0.0
    _r2 = 0.0
    _i1 = 0.0
    _i2 = 0.0
    _m1 = 0.0
    _m2 = 0.0
    _jh = 0.0
    _jh2 = 0.0
    _jl = 0.0
    _dc_x = 0.0
    _dc_y = 0.0
    _t_last = 0.0
    if _pt_ok:
        pt.reset(PT.Phase.RUN)
    _tel = Tel.blank()
    _tel_fresh = false
    _synced = false
    _tau_mul = 1.0
    _dl.fill(0.0)
    _dl_n = 0
    _en_n = 0

## Start-up phase from the race (NitroEngineStart): OFF / CRANKING / CATCH / RUNNING and its progress 0..1.
func set_engine_phase(phase: int, t: float) -> void:
    _set_engine_phase20(phase,t)
    if _pt_ok:
        pt.set_phase(phase,t)

func _set_engine_phase20(phase: int, t: float) -> void:
    if phase == PH_CRANK and start_phase != PH_CRANK:
        _port.reset()
        _port_cycles = 0
        _st_click = 1.0          # starter solenoid
        _st_click2 = true        # pinion engages a moment later
        rpm = crank_rpm*0.5
        _cycle = 0.0
        _next_fire = cyl_timing[0]/float(cylinders)
        _slot = 0
        _spd_dev = 0.0
        _sync_ticks()
    if phase == PH_CATCH and start_phase != PH_CATCH:
        _flare_rpm = rpm
    start_phase = clampi(phase,PH_OFF,PH_RUN)
    start_t = clampf(t,0.0,1.0)

## Low voice v4: the next valvetrain tick after the current crank position.
func _sync_ticks() -> void:
    _tick_i = 0
    _tick_at = 2.0
    var n: int = _tick_ph.size()
    if n == 0:
        return
    for i in range(n):
        if _tick_ph[i] >= _cycle:
            _tick_i = i
            _tick_at = _tick_ph[i]
            return
    _tick_i = 0
    _tick_at = _tick_ph[0]+1.0

## Revs and load while the engine is not RUNNING (tyres and scrape keep working).
func _start_state(speed_kmh: float, gas: float, slip: float, dt: float) -> void:
    _start_gas = clampf(gas,0.0,1.0)
    match start_phase:
        PH_OFF:
            rpm = 0.0
            load = 0.0
        PH_CRANK:
            # The starter spins the engine up to its cranking speed in the first ~100 ms.
            rpm = lerpf(rpm,crank_rpm*lerpf(0.9,1.05,start_t),1.0-exp(-25.0*dt))
            load = 0.0
        PH_CATCH:
            # It catches: the revs climb from cranking speed to idle and settle (a warm engine, no flare). With the
            # throttle held the engine goes straight on to the revs the throttle asks for.
            var target: float = idle_rpm*start_flare
            if _start_gas > 0.05:
                target = clampf(idle_rpm+_start_gas*2200.0,idle_rpm,limit_rpm)
            var k: float = 1.0-pow(1.0-start_t,3.0)
            rpm = lerpf(_flare_rpm,target,k)
            load = maxf(0.25*(1.0-start_t),_start_gas)
    target_rpm = rpm
    boost = 0.0
    afterfire = 0.0
    _prev_gas = 0.0
    var squeal_target: float = clampf(slip,0.0,1.0)*clampf(speed_kmh/60.0,0.0,1.0)
    squeal = lerpf(squeal,squeal_target,1.0-exp(-8.0*dt))

func set_state(speed_kmh: float, gas: float, slip: float, dt: float) -> void:
    if _dyn_on():
        _set_state_dyn(speed_kmh,gas,slip,dt)
    else:
        _set_state20(speed_kmh,gas,slip,dt)

## 2.1: the powertrain runs this tick; the synth reads what the mechanics did.
func _set_state_dyn(speed_kmh: float, gas: float, slip: float, dt: float) -> void:
    var tel: PackedFloat32Array = _tel if _tel_fresh else Tel.degraded(speed_kmh,gas,slip)
    _tel_fresh = false
    if not _synced:
        if start_phase == PH_RUN and absf(tel[Tel.V_FWD]) > 1.0:
            pt.sync_to_road(tel[Tel.V_FWD],tel[Tel.GAS])
        _synced = true
    pt.step(tel,dt)
    var thr: float = pt.throttle
    rpm = pt.rpm_audio()
    target_rpm = rpm
    gear = maxi(pt.gear,1)
    _cut_timer = 0.0
    _start_gas = clampf(gas,0.0,1.0)
    if start_phase == PH_RUN or start_phase == PH_CATCH:
        load = pt.load_acoustic()
    else:
        load = 0.0
    boost = pt.boost() if turbo_level > 0.0 else 0.0
    if start_phase == PH_RUN:
        # Closing the throttle from high revs (a lift, an upshift) opens the crackle window; the blow-off valve
        # vents the boost the closed throttle traps.
        if _prev_gas > 0.55 and thr < 0.15 and rpm > 3200.0:
            afterfire = 1.0
            if turbo_level > 0.0 and boost > 0.35:
                _flutter = maxf(_flutter,boost)
        afterfire = maxf(0.0,afterfire-dt*0.85)
        if thr > 0.4:
            afterfire = 0.0
    else:
        afterfire = 0.0
    _prev_gas = thr
    shifts = pt.shifts
    limiter_hits = pt.limiter_cuts
    var squeal_target: float = clampf(slip,0.0,1.0)*clampf(speed_kmh/60.0,0.0,1.0)
    squeal = lerpf(squeal,squeal_target,1.0-exp(-8.0*dt))

func _set_state20(speed_kmh: float, gas: float, slip: float, dt: float) -> void:
    if start_phase != PH_RUN:
        _start_state(speed_kmh,gas,slip,dt)
        return
    target_rpm = _drive_rpm(speed_kmh,gas,slip)
    _cut_timer = maxf(0.0,_cut_timer-dt)
    if _cut_timer > 0.0:
        rpm = maxf(idle_rpm,rpm-2600.0*dt)
    else:
        # Revs chase the target quickly up, slower down (flywheel inertia).
        var rate: float = 9.0 if target_rpm > rpm else 5.0
        rpm = lerpf(rpm,target_rpm,1.0-exp(-rate*dt))
        if gas > 0.5 and rpm >= limit_rpm-30.0:
            # Bouncing limiter: cut, drop ~200 rpm, fire again.
            _cut_timer = 0.075
            limiter_hits += 1
    # Lifting off from high revs opens a short crackle window.
    if _prev_gas > 0.55 and gas < 0.15 and rpm > 3200.0:
        afterfire = 1.0
    afterfire = maxf(0.0,afterfire-dt*0.85)
    if gas > 0.4:
        afterfire = 0.0
    if turbo_level > 0.0:
        # Boost builds with revs and throttle (spool time), falls faster when the throttle closes;
        # lifting off from boost lets the diverter / blow-off flutter.
        var boost_target: float = clampf((rpm-1800.0)/2600.0,0.0,1.0)*clampf(gas,0.0,1.0)
        var spool: float = turbo_spool_s if boost_target > boost else turbo_spool_s*0.45
        boost = lerpf(boost,boost_target,1.0-exp(-dt/maxf(spool,0.05)))
        if _prev_gas > 0.55 and gas < 0.15 and boost > 0.35:
            _flutter = maxf(_flutter,boost)
    _prev_gas = gas
    load = lerpf(load,clampf(gas,0.0,1.0),1.0-exp(-10.0*dt))
    var squeal_target: float = clampf(slip,0.0,1.0)*clampf(speed_kmh/60.0,0.0,1.0)
    squeal = lerpf(squeal,squeal_target,1.0-exp(-8.0*dt))

func on_limiter() -> bool:
    if _dyn_on():
        return pt.on_limiter()
    return _cut_timer > 0.0 and rpm > limit_rpm-400.0

func impact(strength: float) -> void:
    _thump = maxf(_thump if _imp_t < 0.12 else 0.0,clampf(strength,0.0,1.0))
    _thump_phase = 0.0
    _imp_t = 0.0

## Two-pole resonator coefficients: (a1, a2, input gain).
static func _reso(freq: float, bw: float) -> Vector3:
    var r: float = exp(-PI*bw/SAMPLE_RATE)
    var w: float = TAU*clampf(freq,40.0,SAMPLE_RATE*0.45)/SAMPLE_RATE
    return Vector3(2.0*r*cos(w),r*r,(1.0-r*r)*sin(w))

## Firing frequency: four-stroke fires CYLINDERS/2 times per crank turn.
func firing_hz() -> float:
    return rpm/60.0*float(cylinders)*0.5

## One cylinder fires: returns the pulse strength; sets the bank it goes
## to, the valvetrain tick and the time of the next firing.
func _fire() -> float:
    var st: float = _fire_dyn() if _dyn_on() else _fire20()
    if acoustic21:
        st = _combustion_phasing(st)
    else:
        _tau_mul = 1.0
    return st

## 2.1 acoustics: combustion phasing. A burn that peaks late does less work on the piston (the crank sags) but
## opens the exhaust valve on hotter, higher-pressure gas (a stronger, longer blow-down); an early one the reverse.
## The spread is widest at idle and light load (slow, dilute burns) and narrow at full load.
func _combustion_phasing(st: float) -> float:
    var fired: bool = _last_kind == PT.Kind.FIRE and start_phase != PH_OFF
    if not fired or st <= 0.0:
        _tau_mul = 1.0
        return st
    var sig: float = lerpf(0.16,0.05,load)*phasing
    var ph: float = clampf(_rng_c.randfn(0.0,sig),-0.35,0.35)
    _tau_mul = 1.0+0.6*ph
    _fire_dev = (1.0+_fire_dev)*(1.0-0.5*ph)-1.0
    return st*(1.0+0.8*ph)

## 2.1: the next combustion as the powertrain decided it (fired / cut / air, its charge and any unburnt fuel).
func _fire_dyn() -> float:
    var k: int = _slot
    var rec: Vector4 = pt.pop_firing()
    var kind: int = int(rec.x)
    var e: float = rec.y
    var lf: float = rec.z
    if kind < 0:
        # Nothing queued (the audio clock ran ahead of the mechanics by a firing): the current state.
        kind = PT.Kind.FIRE if (start_phase == PH_RUN or start_phase == PH_CATCH) else PT.Kind.AIR
        e = 1.0
        lf = load
    _last_kind = kind
    var rev_t: float = clampf((rpm-idle_rpm)/2500.0,0.0,1.0)
    var uneven: float = lerpf(uneven_idle,uneven_high,rev_t)*lerpf(1.0,low_uneven,_lw)
    var nominal: float = maxf(cyl_gain[k]*lerpf(0.42,1.0,lf),0.01)
    var strength: float = cyl_gain[k]*(1.0+_rng.randf_range(-uneven,uneven))*lerpf(0.42,1.0,lf)
    match kind:
        PT.Kind.AIR:
            # Air only: a cranking piston or an overrun fuel cut pushes its charge out unburnt.
            strength = cyl_gain[k]*0.09
        PT.Kind.CUT:
            strength = cyl_gain[k]*0.08
            if not acoustic21 and rpm > 5000.0 and _rng.randf() < 0.35:
                _pop = maxf(_pop,_rng.randf_range(0.4,0.8))      # (the 2.0 cut rule)
        _:
            if start_phase == PH_CRANK:
                # One of the first combustions: about one idle firing over the quiet cranking.
                strength = cyl_gain[k]*0.42*(1.0+_rng.randf_range(-uneven,uneven))*e/0.7
                _pop = maxf(_pop,_rng.randf_range(0.06,0.14))
            elif start_phase == PH_CATCH:
                strength *= e
            elif afterfire > 0.0 and lf < 0.25:
                var p: float = 0.30*afterfire*clampf((rpm-2200.0)/3000.0,0.0,1.0)*crackle
                if _rng.randf() < p:
                    _pop = maxf(_pop,_rng.randf_range(0.5,1.0))
                    strength += 0.9
            elif _lw > 0.0 and _rng.randf() < lope*_lw*(1.0-0.6*lf):
                strength *= _rng.randf_range(0.35,0.7)
            elif lf < 0.3 and rpm > 1800.0 and _rng.randf() < misfire*(1.0-lf/0.3):
                strength *= _rng.randf_range(0.10,0.35)
                misfires += 1
            if acoustic21 and rec.w > 0.3:
                # The fuel a spark cut left in the hot exhaust burns when this cylinder's gas reaches it.
                if _rng_c.randf() < clampf(rec.w/3.0,0.0,0.9):
                    _pop = maxf(_pop,_rng_c.randf_range(0.5,1.0)*clampf(rec.w/2.0,0.4,1.0))
                    strength += 0.6
    _fire_bank = cyl_bank[k] if _banks > 1 else 0
    _mech_kick = mech_level*_rng.randf_range(0.45,1.0)
    _slot = (k+1)%cylinders
    var jit_amt: float = lerpf(jitter_idle,jitter_high,rev_t)
    var j: float = _rng.randf_range(-jit_amt,jit_amt)
    _next_fire += (1.0+cyl_timing[_slot]-cyl_timing[k]+j-_jit_prev)/float(cylinders)
    _jit_prev = j
    _fire_dev = strength/nominal-1.0
    return strength

func _fire20() -> float:
    var k: int = _slot
    var rev_t: float = clampf((rpm-idle_rpm)/2500.0,0.0,1.0)
    var uneven: float = lerpf(uneven_idle,uneven_high,rev_t)*lerpf(1.0,low_uneven,_lw)
    var strength: float = cyl_gain[k]*(1.0+_rng.randf_range(-uneven,uneven))
    strength *= lerpf(0.42,1.0,load)
    var nominal: float = maxf(cyl_gain[k]*lerpf(0.42,1.0,load),0.01)
    if start_phase != PH_RUN:
        if start_phase == PH_CRANK:
            # Cranking: no combustion yet, only the air each cylinder pushes out; in the last third the first
            # cylinders fire now and then: distinct pops.
            # A first combustion is about one idle firing (real starts: the first pops sit at or under the level
            # of the running engine), it only stands out against the quiet cranking.
            var one_idle_firing: float = strength
            strength = cyl_gain[k]*0.09
            # (about as many first pops per second whatever the cylinder count)
            if _rng.randf() < clampf((start_t-0.62)/0.38,0.0,1.0)*0.45*4.0/float(maxi(cylinders,4)):
                strength = one_idle_firing*_rng.randf_range(0.8,1.2)
                _pop = maxf(_pop,_rng.randf_range(0.06,0.14))
        elif _rng.randf() < 0.3*(1.0-start_t):
            strength *= 0.2      # still catching: an occasional cylinder misses
        else:
            strength *= 1.0+0.35*(1.0-start_t)   # the first full combustions are a little strong (rich start mixture)
    elif _cut_timer > 0.0:
        strength *= 0.08
        if rpm > 5000.0 and _rng.randf() < 0.35:
            _pop = maxf(_pop,_rng.randf_range(0.4,0.8))
    elif afterfire > 0.0 and load < 0.25:
        var p: float = 0.30*afterfire*clampf((rpm-2200.0)/3000.0,0.0,1.0)*crackle
        if _rng.randf() < p:
            _pop = maxf(_pop,_rng.randf_range(0.5,1.0))
            strength += 0.9
    elif _lw > 0.0 and _rng.randf() < lope*_lw*(1.0-0.6*load):
        # Low revs: now and then a combustion burns slowly (residual gas, cam overlap): a weak, late cycle.
        strength *= _rng.randf_range(0.35,0.7)
    elif load < 0.3 and rpm > 1800.0 and _rng.randf() < misfire*(1.0-load/0.3):
        # Closed throttle, high vacuum: a lean cylinder barely burns.
        strength *= _rng.randf_range(0.10,0.35)
        misfires += 1
    _fire_bank = cyl_bank[k] if _banks > 1 else 0
    _mech_kick = mech_level*_rng.randf_range(0.45,1.0)
    _slot = (k+1)%cylinders
    # Cycle-to-cycle variation: each combustion lands a little early or
    # late (non-accumulating: the cycle itself stays locked to the crank).
    var jit_amt: float = lerpf(jitter_idle,jitter_high,rev_t)
    var j: float = _rng.randf_range(-jit_amt,jit_amt)
    _next_fire += (1.0+cyl_timing[_slot]-cyl_timing[k]+j-_jit_prev)/float(cylinders)
    _jit_prev = j
    _fire_dev = strength/nominal-1.0   # low voice v4: a weak combustion lets the crank sag, a strong one speeds it up
    _last_kind = PT.Kind.FIRE if (start_phase == PH_RUN and _cut_timer <= 0.0) else PT.Kind.CUT
    return strength

const FullRange = preload("res://scripts/audio/full_range_acoustics.gd")
var full_range_acoustics := false
var _overrun_pressure := 0.0
const Pressure = preload("res://scripts/audio/variants/astra/astra_blowdown.gd")
var _port := Pressure.new()
var _port_cycles := 0

func render(frames: int) -> PackedVector2Array:
    var out := PackedVector2Array()
    out.resize(frames)
    var span: float = float(frames)/SAMPLE_RATE
    var rev_t: float = clampf((rpm-idle_rpm)/2500.0,0.0,1.0)
    # Crank speed wander: a slow random walk, strongest at idle.
    _wander_t -= span
    if _wander_t <= 0.0:
        _wander_target = _rng.randf_range(-1.0,1.0)
        _wander_t = _rng.randf_range(0.08,0.30)
    _wander += (_wander_target-_wander)*minf(1.0,span/0.15)
    var dyn: bool = _dyn_on()
    var a21: bool = acoustic21
    # (2.1 dynamics: no imitated wander, the powertrain's crank speed already moves)
    var cyc_inc: float = rpm*(1.0+(0.0 if dyn else _wander*wander*lerpf(1.0,0.25,rev_t)))/120.0/SAMPLE_RATE
    # v7 (owner: "an 8-bit game engine"): the speed and the level used to change in steps, once per block (60 times a
    # second in the game). In a fast rev every harmonic then wobbled by the step, the zipper of old console music:
    # at 12,000 rpm/s the smear around a V8's 3.4 kHz harmonic was 16 dB under it, around 6 kHz 11 dB (computed for
    # the 368-frame block). Both now glide sample by sample from the last block's value to this one's (> 70 dB under).
    var cinc: float = _ci_prev if _ci_prev >= 0.0 else cyc_inc
    var dci: float = (cyc_inc-cinc)/float(maxi(frames,1))
    _ci_prev = cyc_inc
    var lw_pre: float = 1.0-smoothstep(idle_rpm+300.0,maxf(low_voice_end_rpm,idle_rpm+400.0),rpm)
    # Sharper pulses and more rasp under load; softer, hollow on overrun.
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
        # Blow-down pulse at low revs: the valve opening gives a steep rise, the cylinder empties within a
        # fraction of the firing interval (lw squared: by ~3000 rpm the v0.1.66 pulse is back).
        # Below idle (cranking, the first combustions) the cylinder still empties in about the idle time: the
        # blow-down is set by the pressure and the valve area, not by the slow crank.
        var idle_fire_hz: float = idle_rpm/120.0*float(cylinders)
        tau = lerpf(tau,low_pulse/maxf(firing_hz(),maxf(idle_fire_hz,1.0)),lw*lw)
        att = lerpf(att,low_attack_s,lw*lw)
    var env_decay: float = exp(-1.0/(tau*SAMPLE_RATE))
    var dec0: float = env_decay
    var dec1: float = env_decay
    if a21:
        dec0 = pow(env_decay,1.0/_tm0)
        dec1 = pow(env_decay,1.0/_tm1)
    var k_att: float = 1.0-exp(-1.0/(att*SAMPLE_RATE))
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
    var fdm: float = _fdm[0]
    var fdm_to: float = _fdm[1]
    var k_fdm: float = 1.0-exp(-1.0/(0.025*SAMPLE_RATE*0.5))
    var fdm_d: float = clampf(muffle_wobble,0.0,0.1)
    var fl0: float = _fl[0]
    var fl1: float = _fl[1]
    var fl2: float = _fl[2]
    var fl3: float = _fl[3]
    var fh0: float = _fl[4]
    var fh1: float = _fl[5]
    var fh2: float = _fl[6]
    var fh3: float = _fl[7]
    var k_fhp: float = 1.0-exp(-TAU*110.0/(SAMPLE_RATE*0.5))
    var rad_x: float = _rad_x
    var rad_y: float = _rad_y
    var muf: float = muffle
    var k_fdn: float = 1.0-exp(-TAU*muffle_damp_hz/(SAMPLE_RATE*0.5))
    var t60: float = maxf(muffle_t60_ms,1.0)*0.001*SAMPLE_RATE*0.5
    var n0: int = _fdn_len[0]
    var n1: int = _fdn_len[1]
    var n2: int = _fdn_len[2]
    var n3: int = _fdn_len[3]
    # (v8 drift: the read positions are fractional; the longest stays inside the 64-slot line)
    var fn0: float = float(n0)
    var fn1: float = float(n1)
    var fn2: float = float(n2)
    var fn3: float = minf(float(n3),60.0/(1.0+fdm_d))
    var g_f0: float = 0.5*pow(10.0,-3.0*float(n0)/t60)
    var g_f1: float = 0.5*pow(10.0,-3.0*float(n1)/t60)
    var g_f2: float = 0.5*pow(10.0,-3.0*float(n2)/t60)
    var g_f3: float = 0.5*pow(10.0,-3.0*float(n3)/t60)
    var g_lv: float = low_level*9.0*lerpf(1.0,LV_NOTE,lw*lw)   # (the trim follows the lw^2-weighted note changes)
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
    if dyn:
        lv_hunt = 0.0      # 2.1: the idle control's own hunting is in the powertrain's revs
    var spd_dev: float = _spd_dev
    # The same combustion scatter moves a faster crank less (flywheel energy ~ rpm^2), and with the throttle open
    # the combustion itself is steadier (a real engine's cycle-to-cycle scatter falls several-fold from idle to load).
    var irr: float = minf(idle_rpm/maxf(rpm,1.0),1.0)
    # Scale: a warm idle delivers ~25-50 J per firing into a crank and flywheel holding ~450-650 J, so a 5 % stronger
    # or weaker combustion moves the crank speed by ~0.1-0.3 %; the idle control takes a few hundred ms to pull it
    # back. (A larger answer smears the firing harmonics far beyond a real idle: engine_audio_test's cross-plane check.)
    var rough_k: float = 0.0125*lv_rough*irr*irr*lerpf(1.0,0.3,load)
    var spd_decay: float = 0.9
    if dyn:
        # 2.1: the crank's answer to one combustion's extra work dW: d(omega)/omega = dW / (J omega^2), J = crank +
        # flywheel of this car; the idle control and friction take it back within ~0.25 s.
        rough_k = crank_response*pt.work_per_firing()/maxf(pt.j_e*pow(maxf(rpm,60.0)*TAU/60.0,2.0),1e-3)
        spd_decay = exp(-1.0/(maxf(firing_hz(),1.0)*0.25))
    var run_dev: bool = start_phase == PH_RUN
    var kick_w: float = lerpf(1.0,lv_kick,lw)
    var tick_at: float = _tick_at
    var tick_i: int = _tick_i
    var n_ticks: int = 0 if bridgeport else _tick_ph.size()
    # v7: x 0.65 and the faint bed (tick_amp) x 2: on the real idles the distinct ticks stand out of a busy mechanical
    # bed (bed 0.3-0.6 of a tick's peak, Civic Tomei ~0.2); ours were lone clicks over near silence (0.1-0.2).
    var g_tick: float = 1.7*mech_level*lv_ticks*lw   # (a rotary has no valvetrain: its mech level is low)
    var tk_n: int = _tk_n
    var tk_a: float = _tk_a
    var tk_k: int = _tk_k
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
        # (starter v5: the valvetrain at starter speed sits under the starter; on the recording no single valve tick
        # stands out of the whine, ours were sharp clicks over it)
        g_tick *= 0.5
        kick_w *= 0.5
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
        tick_amp = 0.44*mech_level*lw*lerpf(1.0,0.4,lw)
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
    var amp_to: float = master*0.66*lerpf(0.85,1.0,load)*lerpf(0.85,1.35,rev)
    var amp: float = _amp_prev if _amp_prev >= 0.0 else amp_to
    var d_amp: float = (amp_to-amp)/float(maxi(frames,1))
    _amp_prev = amp_to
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
    var e0: float = _e0
    var e1: float = _e1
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
    var ftd: float = float(td)
    # (v8 tail drift: integer and fractional delay, updated with the chambers every second sample)
    var tdi: int = int(ftd*(1.0+fdm*lw))
    var tdf: float = ftd*(1.0+fdm*lw)-float(tdi)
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
    var starting: bool = cranking or (start_phase == PH_CATCH and start_t < 0.12)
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
            # (real starts: the running engine 7-9 dB over the cranking, up to ~26 dB with the microphone at the pipe;
            # v5 -2.5 dB: its mesh lines carry more of the energy, and the four- and six-cylinder cars had come within
            # 2-5 dB of their own idle)
            st_amp = master*starter_level*0.255
        else:
            # It caught: the engine runs away from the starter (a short overrun, pitch up) and the pinion lets go.
            var off: float = smoothstep(0.0,0.12,start_t)
            wsp = 1.0+0.35*off
            st_mesh = crank_rpm/60.0*ring_teeth*wsp/SAMPLE_RATE
            st_hinc = starter_hz*wsp/SAMPLE_RATE
            st_amp = master*starter_level*0.255*(1.0-off)*(1.0-off)
    # Starter v5: the gear mesh as one coherent waveform read at the motor speed (MESH_ORDERS), over the v4 whirr.
    var mesh: PackedFloat32Array = _mesh_tab
    var mesh_inc: float = starter_whine_hz*0.5/MESH_TEETH/SAMPLE_RATE   # armature turns per sample at cranking speed
    var mesh_ph: float = _mesh_ph
    var cr_prev: float = _cr[0]
    var cr_swing: float = _cr[1]
    var cr_rate: float = _cr[2]
    var cr_wan: float = _cr[3]
    var cr_wan_to: float = _cr[4]
    # Speed swing per stroke: V8 ~25 % peak to peak as measured, more for fewer (bigger) cylinders (capped).
    var cr_depth: float = minf(3.1*cdepth,0.26)*(0.65 if bridgeport else 1.0)
    var mesh_jit: float = _cr[5] if _cr.size() > 5 else 0.0
    # Starter v6: the cranking breath (two-pole low-pass state, this sample's stroke envelope) and the whine level.
    var br1: float = _cr[6] if _cr.size() > 7 else 0.0
    var br2: float = _cr[7] if _cr.size() > 7 else 0.0
    var br3: float = _cr[8] if _cr.size() > 8 else 0.0
    var br_hp: float = start_breath_hp
    if br_hp < 0.0:
        br_hp = 200.0 if cylinders <= 4 else (130.0 if cylinders <= 6 else 70.0)
    var k_brh: float = 1.0-exp(-TAU*br_hp/SAMPLE_RATE)
    var br_e: float = 0.0
    var k_br: float = 1.0-exp(-TAU*start_breath_hz/SAMPLE_RATE)
    # (half the cylinders pump half the air: the breath's power follows the cylinder count, 4 cyl -3 dB against 8)
    var g_br: float = START_BREATH*start_breath*sqrt(clampf(float(cylinders)/8.0,0.25,1.0)) if cranking else 0.0
    var g_wh: float = START_WHINE*start_whine
    var k_mj: float = 1.0-exp(-TAU*MESH_JIT_HZ/SAMPLE_RATE)
    var k_wan: float = 1.0-exp(-1.0/(0.04*SAMPLE_RATE))
    var cph: float = 0.0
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
    var h1x: float = h1c.x
    var h1y: float = h1c.y
    var h1z: float = h1c.z
    var h2x: float = h2c.x
    var h2y: float = h2c.y
    var h2z: float = h2c.z
    var t_inc: float = lerpf(turbo_hz.x,turbo_hz.y,boost)/SAMPLE_RATE
    var t_hz: float = lerpf(turbo_hz.x,turbo_hz.y,boost)
    var tw_c: Vector3 = _reso(t_hz,0.45*t_hz)
    var tw_x: float = tw_c.x
    var tw_y: float = tw_c.y
    var tw_z: float = tw_c.z
    var tw1: float = _tw[0]
    var tw2: float = _tw[1]
    var tw_m: float = _tw[2]
    var tw_n: float = _tw[3]
    var k_twm4: float = 1.0-exp(-4.0/(0.08*SAMPLE_RATE))
    var t_fm: float = t_inc
    var t_mod: float = TURBO_TONE
    var g_whistle: float = turbo_level*0.062*boost*lerpf(0.35,1.0,load)*master
    var g_flut: float = turbo_level*turbo_flutter*0.55*master
    var tfl_decay: float = exp(-1.0/(0.32*SAMPLE_RATE))
    var t_ph: float = _turbo_ph
    var t_fph: float = _turbo_fph
    var t_lp: float = _turbo_lp
    var t_fl: float = _flutter
    var sq_g: float = _sq_gain
    var sq_g_target: float = _sq_gain_target
    # 2.1: the driveline's own events from the powertrain (block resolution, ~17 ms): backlash taken up
    # (clunk: a dull body thunk + a metallic ring) and the gear engaging (a short dog / synchro click).
    var dl_on: bool = false
    var clb: Vector3 = Vector3.ZERO
    var clm: Vector3 = Vector3.ZERO
    var clc: Vector3 = Vector3.ZERO
    if a21 and dyn and clunk_level > 0.0:
        if pt.clunk_pending > 0.0:
            _dl_a = clampf(pt.clunk_pending/4.0,0.15,1.0)*clunk_level
            _dl_n = int(0.002*SAMPLE_RATE)
            pt.clunk_pending = 0.0
        if pt.engage_pending > 0.0:
            _en_a = clampf(pt.engage_pending,0.0,1.0)*0.5*clunk_level
            _en_n = int(0.001*SAMPLE_RATE)
            pt.engage_pending = 0.0
        pt.regrip_pending = 0.0
        dl_on = _dl_n > 0 or _en_n > 0 or absf(_dl[0])+absf(_dl[2])+absf(_dl[4]) > 1e-6
        clb = _reso(140.0,10.0)
        clm = _reso(1100.0,13.0)
        clc = _reso(2600.0,120.0)
    var port_mix := 1.0 if bridgeport else (smoothstep(0.0,0.76,1.0-lw) if continuous else 0.0)
    var port_b0 := _port.bank0 if continuous else PackedFloat32Array()
    var port_b1 := _port.bank1 if continuous else PackedFloat32Array()
    var port_open := _port.next_open-_port_cycles
    var port_energy := 0.0
    if continuous:
        _port.full_range = true
        _port.follow_seed(_rng.seed)
        port_energy = Pressure.reference_energy(env_decay,1.0-k_att)
    var overrun_pressure := _overrun_pressure
    for i in range(frames):
        var before_cycle := cyc
        cinc += dci
        amp += d_amp
        var spd: float = 1.0
        if cranking:
            # Starter v5: after each top dead centre the crank jumps ~25 % faster within ~15 % of the stroke, falls
            # back by mid-stroke and stays slow while the next piston compresses (the shape averaged over 11 strokes
            # of a real start; v3 / v4 used one smooth cosine swing). No two strokes alike: swing and pace vary.
            cph = cyc*cyl_f
            cph -= floorf(cph)
            if cph < cr_prev:
                cr_swing = _rng_st.randf_range(0.75,1.25)
                cr_rate = _rng_st.randf_range(0.85,1.15)
            cr_prev = cph
            var shp: float = smoothstep(0.03,0.15,cph)-smoothstep(0.18,0.62,cph)
            spd = (1.0+cr_depth*cr_swing*(shp-0.31))*cr_rate
            cyc += cinc*spd
            # Starter v6: the breath of this stroke swells as the crank speeds up after top dead centre and fades
            # while the next piston compresses (a bigger swing pumps a bigger puff).
            br_e = g_br*(0.2+0.8*smoothstep(0.0,0.12,cph)*(1.0-smoothstep(0.45,0.9,cph)))*cr_swing
        elif voicing:
            # Idle: the crank never turns at one speed (slow hunting + the last combustions).
            cyc += cinc*(1.0+(spd_dev+lv_hunt)*lw)
        else:
            cyc += cinc
        if cyc >= next_fire and eng_g > 0.0:
            _next_fire = next_fire
            _pop = pop
            var event_slot := _slot
            var st: float = _fire()
            if continuous:
                var output := st*FullRange.rotary_strength(event_slot,rpm,idle_rpm,load) if bridgeport else st
                _port.schedule(_port_cycles+next_fire,_fire_bank,output,_fire_dev,bridgeport)
                port_open = _port.next_open-_port_cycles
            next_fire = _next_fire
            pop = _pop
            if _fire_bank == 0:
                e0 += st
                if a21:
                    _tm0 = _tau_mul
                    dec0 = pow(env_decay,1.0/_tau_mul)
            else:
                e1 += st
                if a21:
                    _tm1 = _tau_mul
                    dec1 = pow(env_decay,1.0/_tau_mul)
            if voicing:
                mech += _mech_kick*kick_w
                if run_dev:
                    spd_dev = clampf(spd_dev*spd_decay+rough_k*_fire_dev,-0.06,0.06)
            else:
                mech += _mech_kick
        if continuous and cyc >= port_open:
            var advance := maxf(cyc-before_cycle,1.0e-12)
            _port.release(w,clampf((cyc-port_open)/advance,0,1),advance*120.0*SAMPLE_RATE,idle_rpm,load,port_energy,SAMPLE_RATE,bridgeport)
            port_open = _port.next_open-_port_cycles
        if cyc >= 1.0:
            if continuous:
                _port_cycles += 1
                port_open -= 1.0
            cyc -= 1.0
            next_fire -= 1.0
            tick_at -= 1.0
        seed = (seed*1103515245+12345) & 0x7fffffff
        var noise: float = float(seed)/1073741823.5-1.0
        seed2 = (seed2*1664525+1013904223) & 0x7fffffff
        var noise2: float = float(seed2)/1073741823.5-1.0
        if voicing and n_ticks > 0 and cyc >= tick_at:
            # Valvetrain tick at its crank angle; no two alike.
            var ta: float = _tick_amp[tick_i]*g_tick*(1.0+0.35*noise)
            mech += ta
            # v7: a real valve event is a short cluster, not one click (a cylinder's valves and followers do not land
            # at once): on the measured idles one or two smaller hits follow ~6-8 and ~13-15 ms later.
            tk_a = ta*(0.45+0.2*noise2)
            tk_n = int((0.0068+0.0012*noise)*SAMPLE_RATE)
            tk_k = 2
            var nx: int = tick_i+1
            if nx >= n_ticks:
                tick_at += _tick_ph[0]+1.0-_tick_ph[tick_i]
                tick_i = 0
            else:
                tick_at += _tick_ph[nx]-_tick_ph[tick_i]
                tick_i = nx
        if tk_n > 0:
            tk_n -= 1
            if tk_n == 0:
                mech += tk_a
                tk_k -= 1
                if tk_k > 0:
                    tk_a *= 0.6+0.15*noise
                    tk_n = int((0.0068+0.0012*noise2)*SAMPLE_RATE)
        e0 *= dec0
        a0 += (e0-a0)*k_att
        pop *= pop_decay
        mech *= mech_decay
        if noise2 > tick_th:
            mech += (noise+1.0)*tick_amp
        # Blow-down pulse with turbulent flow noise, through its header.
        var hp: int = w & 511
        hl0 += (hb0[(w-hd0) & 511]-hl0)*k_damp
        var p0 := a0
        var p1_ex := 0.0
        if continuous:
            var pos := w & Pressure.RING_MASK
            p0 = lerpf(a0,port_b0[pos],port_mix)
            p1_ex = port_b1[pos]
            port_b0[pos] = 0.0
            port_b1[pos] = 0.0
        var h: float = p0*(1.0+noise*rasp)+hr*hl0
        hb0[hp] = h
        if two_banks:
            e1 *= dec1
            a1 += (e1-a1)*k_att
            hl1 += (hb1[(w-hd1) & 511]-hl1)*k_damp
            hb1[hp] = lerpf(a1,p1_ex,port_mix)*(1.0+noise2*rasp)+hr*hl1
            h += hb1[(w-lag) & 511]
        var x: float = h+noise*pop*1.4
        if continuous:
            # Pressure bursts on lift and fuel cut pass through the pipe;
            # a raw white discontinuity plus radiation would rail at redline.
            overrun_pressure += (noise*pop-overrun_pressure)*0.23
            x = h+overrun_pressure*0.66
        if starting:
            # Starter v6: the air the cranking pistons push into the exhaust (zero once it catches: br_e = 0).
            br1 += (noise*br_e-br1)*k_br
            br2 += (br1-br2)*k_br
            br3 += (br2-br3)*k_brh
            x += br2-br3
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
            # One chamber step per two samples; the output is interpolated back (one sample late).
            fd_x += x
            var hs: float = fd_y1
            if fd_ph == 1:
                var fi: int = fdw & 63
                # v8: the chamber lengths drift (gas temperature and flow): a new target every ~23 ms, glided.
                if (fdw & 255) == 0:
                    fdm_to = noise*fdm_d
                fdm += (fdm_to-fdm)*k_fdm
                var q: float = 1.0+fdm
                var tdq: float = ftd*(1.0+fdm*lw)
                tdi = int(tdq)
                tdf = tdq-float(tdi)
                var fw: float = float(fdw)
                var qr0: float = fw-fn0*q
                var qj0: int = floori(qr0)
                var qv0: float = fd0[qj0 & 63]
                var d0: float = qv0+(fd0[(qj0+1) & 63]-qv0)*(qr0-float(qj0))
                var qr1: float = fw-fn1*q
                var qj1: int = floori(qr1)
                var qv1: float = fd1[qj1 & 63]
                var d1: float = qv1+(fd1[(qj1+1) & 63]-qv1)*(qr1-float(qj1))
                var qr2: float = fw-fn2*q
                var qj2: int = floori(qr2)
                var qv2: float = fd2[qj2 & 63]
                var d2: float = qv2+(fd2[(qj2+1) & 63]-qv2)*(qr2-float(qj2))
                var qr3: float = fw-fn3*q
                var qj3: int = floori(qr3)
                var qv3: float = fd3[qj3 & 63]
                var d3: float = qv3+(fd3[(qj3+1) & 63]-qv3)*(qr3-float(qj3))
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
                var xin: float = fd_x*0.25
                fd0[fi] = xin+g_f0*(fl0-fh0)
                fd1[fi] = xin+g_f1*(fl1-fh1)
                fd2[fi] = xin+g_f2*(fl2-fh2)
                fd3[fi] = xin+g_f3*(fl3-fh3)
                fdw += 1
                fd_x = 0.0
                fd_y0 = fd_y1
                fd_y1 = ha+hc
                hs = (fd_y0+fd_y1)*0.5
                fd_ph = 0
            else:
                fd_ph = 1
            var lv_ex: float = x*g_dry+hs*g_wet
            ex += (lv_ex-ex)*chamber_mix
        # Tail pipe: the whole exhaust note rings through its modes.
        if voicing:
            # v8: the tail pipe drifts with the chambers (gas temperature), so its modes do not ring one fixed tone
            # either (weighted by lw: from the hand-over up the pipe is fixed, as before).
            var tv: float = tb[(w-tdi) & 511]
            tl += (tv+(tb[(w-tdi-1) & 511]-tv)*tdf-tl)*k_damp
        else:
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
            xi = lerpf(xi,(p0+lerpf(a1,p1_ex,port_mix))*1.25,acoustics.w)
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
        if starting:
            # Starter v5: the gear mesh (one coherent waveform: a ~1.2 kHz line, its octave, sidebands) over the v4
            # whirr carries the sound; the pinion against the ring gear (tooth hits through two housing resonances),
            # the brushes and the armature hum sit under it. Pitch follows the motor speed; the level is lowest at
            # the slowest point of each stroke and highest mid-stroke (measured), with a slow wander of its own.
            var sf: float = wsp*spd
            if (i & 7) == 0:
                wzc = 2.0*wzr*cos(wzf*sf)
                if (i & 255) == 0:
                    cr_wan_to = _rng_st.randf_range(-1.0,1.0)
            cr_wan += (cr_wan_to-cr_wan)*k_wan
            mesh_jit += (noise2-mesh_jit)*k_mj
            mesh_ph += mesh_inc*sf*(1.0+MESH_JIT*mesh_jit)
            if mesh_ph >= 1.0:
                mesh_ph -= 1.0
            var mx: float = mesh_ph*MESH_N
            var mi: int = int(mx)
            var m0: float = mesh[mi]
            var mv: float = m0+(mesh[mi+1]-m0)*(mx-float(mi))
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
            var am: float = 1.0
            if cranking:
                am = 0.25+0.75*smoothstep(0.04,0.2,cph)*(1.0-0.8*smoothstep(0.6,1.0,cph))
            # Starter v4: the whirr under the tones (band-passed noise at the motor speed, a little grit per tooth).
            var yz: float = wzg*noise2*(1.0-STARTER_GRIT+STARTER_GRIT*tg)+wzc*za-wzq*zb
            zb = za
            za = yz
            tg *= tg_decay
            zh += (yz-zh)*k_zhp
            yz -= zh
            var whine: float = (mv*STARTER_MESH*0.7*(1.0+0.15*cr_wan)+yz*STARTER_WHIRR*1.3+(hy1*0.9+hy2*0.75)*0.3)*g_wh
            s += (whine+(noise2-st_lp)*0.03+sin(TAU*st_hum)*0.02)*st_amp*am*engine_gain
            if st_click > 0.0005:
                # Solenoid / pinion clack: a short burst with a metallic body (~2-3 kHz), not a raw spike.
                st_cl += (noise*st_click-st_cl)*0.55
                s += st_cl*master*0.7*engine_gain
                st_click *= click_decay
        if turbo_on:
            # v7: the exhaust pulses drive the shaft (pitch and level wobble with each firing, see TURBO_FM). The slow
            # parts (the pulse ratio and the air flutter) are updated every 4th sample, to keep the CPU cost low.
            if (i & 3) == 0:
                var tpu: float = a0+a1
                tw_m += (tpu-tw_m)*k_twm4
                var tdev: float = clampf(tpu/(tw_m+1e-4)-1.0,-1.0,3.0)
                t_fm = t_inc*(1.0+TURBO_FM*tdev)
                tw_n += (noise-tw_n)*0.115
                t_mod = TURBO_TONE*clampf(1.0+TURBO_AIR*tw_n,0.0,2.0)*(1.0+TURBO_AM*minf(tdev,1.0))
            t_ph += t_fm
            if t_ph >= 1.0:
                t_ph -= 1.0
            var twy: float = tw_z*noise2+tw_x*tw1-tw_y*tw2
            tw2 = tw1
            tw1 = twy
            # second harmonic from the same sine (cos 2x = 1 - 2 sin^2 x): one sin() per sample instead of two
            var sv: float = sin(TAU*t_ph)
            s += ((sv+0.28*(1.0-2.0*sv*sv))*t_mod+twy*TURBO_WHOOSH)*g_whistle*engine_gain
            t_fl *= tfl_decay
            if t_fl > 0.0005:
                t_fph += 0.00045
                if t_fph >= 1.0:
                    t_fph -= 1.0
                t_lp += (noise2-t_lp)*0.30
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
        if dl_on:
            var xin: float = 0.0
            if _dl_n > 0:
                xin = noise*_dl_a
                _dl_n -= 1
            var xe: float = 0.0
            if _en_n > 0:
                xe = noise2*_en_a
                _en_n -= 1
            var yb2: float = clb.z*xin+clb.x*_dl[0]-clb.y*_dl[1]
            _dl[1] = _dl[0]
            _dl[0] = yb2
            var ym2: float = clm.z*xin+clm.x*_dl[2]-clm.y*_dl[3]
            _dl[3] = _dl[2]
            _dl[2] = ym2
            var yc2: float = clc.z*xe+clc.x*_dl[4]-clc.y*_dl[5]
            _dl[5] = _dl[4]
            _dl[4] = yc2
            s += (yb2*CLUNK_BODY+ym2*CLUNK_METAL+yc2*CLUNK_CLICK)*master*engine_gain*eng_g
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
    _fdm = PackedFloat32Array([fdm,fdm_to])
    _fl = PackedFloat32Array([fl0,fl1,fl2,fl3,fh0,fh1,fh2,fh3])
    _rad_x = rad_x
    _rad_y = rad_y
    _air = air
    _hb0 = hb0
    _hb1 = hb1
    _tb = tb
    _rb = rb
    _turbo_ph = t_ph
    _tw = PackedFloat32Array([tw1,tw2,tw_m,tw_n])
    _st_ph = st_ph
    _st_hum = st_hum
    _st_b = PackedFloat32Array([sb0,sb1,sb2,sb3,0.0])
    if starting:
        _mesh_ph = mesh_ph
        _cr = PackedFloat32Array([cr_prev,cr_swing,cr_rate,cr_wan,cr_wan_to,mesh_jit,br1,br2,br3])
        _wz = PackedFloat32Array([za,zb,tg,zh])
    _spd_dev = spd_dev
    _tick_at = tick_at
    _tick_i = tick_i
    _tk_n = tk_n
    _tk_a = tk_a
    _tk_k = tk_k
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
    _e0 = e0
    _e1 = e1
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
