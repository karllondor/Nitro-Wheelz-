# Issue #109 · Stage 3 · Live Engine Synth 2.0 + engine startup — status

Status: **CHECKPOINT READY FOR OWNER LISTENING** (not in any APK yet).
- Part 1 is **done**: the limiter harness fix and the first low-rpm voicing (owner: "idle and low revs sound like
  flapping, not an engine"). Its voicing is replaced by part 3.
- Part 2 is **done**: the start-up sequence OFF → CRANKING → CATCH → RUNNING. Its sound is replaced by part 3.
- Part 3 is **done**: owner feedback on part 1 + 2 → low voice v3 tuned against real recordings, start-up v2
  (no rev flare unless the throttle is held), each car its own exhaust colour, sound builds (exhaust / cams /
  intake). Listening files: [listen_v3/](listen_v3/).
- The v0.1.67 QA APK keeps the old sound.

## Part 3 · Owner feedback → low voice v3, start-up v2, sound builds

Owner (2026-12-06, summarised):
- the ignition, the idle and the low revs still sound unnatural;
- no rev flare right after the start unless the throttle is held;
- high revs and the turbo are good;
- the synth must sound like real engines of different types, stock and tuned with upgrades, and should be
  good enough that people play for the engine sound.

### How the top games do it, and what we can use
Public descriptions of the big racing games (talks, interviews, articles):
- **Forza Motorsport / Horizon** record every car (dyno and exterior) and play the recordings as crossfaded
  rpm loops or as granular grains ("granular hybrid looping"). Upgrade sounds are recorded variants.
- **Gran Turismo** records its cars too, with a physical-modelling synthesizer for engines that cannot be
  recorded.
- **Codemasters** games and middleware such as REV / AudioMotors cut recordings into engine-cycle grains
  (granular synthesis).
- **Research and indie work** builds the sound from physics:
  - Baldan et al. 2015, physically informed car engine sound synthesis;
  - engine-sim (AngeTheGreat, MIT): per-cylinder exhaust pressure pulses, pipe delays, an exhaust impulse
    response;
  - Doerfler & Wyse 2026 (arXiv 2603.09391): differentiable pulse trains aligned to the firing order, fed
    through Karplus-Strong resonators.

Our rule (A86_WORKSHOP_MASTER §3) is no recordings, no samples and no hybrid: the sound is 100 % generated in
real time. So we follow the physical line. Real recordings are used only as **measuring sticks**: decoded and
analysed locally, never shipped, never committed.

### What was measured, and how
**Real recordings** (Wikimedia Commons, CC BY 3.0 / public domain). The list with links, licences and what each
was used for is in [analysis/v3_idle_vs_real.json](analysis/v3_idle_vs_real.json).
- Measured:
  - Opel Corsa E (start);
  - Mazda3 stock (idle);
  - Subaru BRZ (idle, 1,500 rpm, cold start);
  - Honda Civic Type R FL5 with a Tomei exhaust (idle, start);
  - Mazda RX-7 (idle);
  - Cadillac CTS-V, a cross-plane V8 (warm and cold idle).
- Downloaded and screened, but not used for any number: Mazda3 modified, Toyota GR86 modified, Civic Type R
  stock, Toyota Supra A80, Honda S2000, BMW E46.
- The idle target is the mean 1/3-octave spectrum of the Mazda3, BRZ and RX-7 idles.

**Metrics:**
- the idle 1/3-octave spectrum against the mean real idle;
- the per-firing energy scatter;
- envelope continuity, also through a small phone-speaker model;
- the V8 ratio of between-firing harmonics to firing harmonics;
- the start envelope: cranking rhythm, and the level jump from cranking to running.

**What the measurements showed, and the design that followed:**
- A real idle is broadband: the 400 Hz–2.5 kHz band carries 8–34 % of the energy (I4, boxer, rotary).
  - v0.1.66 had 0.1–0.4 % there, part 1 had 1.2–3.4 %. Only the 30–60 Hz thumps and the boom were left: that
    was the "flapping".
- Real per-firing scatter is 0.11–0.31 in four clips (the Mazda3 clip reads 0.81). Envelope continuity through
  the phone model is 0.27–0.53.
- A real start:
  - the starter is a gritty, broadband whir pulsed by every compression stroke, not a tonal whine. The
    cranking centroid is 2.8 kHz (BRZ), 1.4 kHz (Civic) and 0.3 kHz (Corsa, mostly engine body);
  - the first combustions are distinct pops;
  - the running engine is about 7 (Corsa), 9 (BRZ) and 26 dB (Civic) louder than the cranking. The
    microphone positions differ, so these gaps are only indicative;
  - a warm engine settles straight at idle.
- A real warm cross-plane V8 idle measures 0.58 on the burble ratio; its fast cold idle measures 7.65.

### Low voice v3 (`engine_synth.gd`, below 3600 rpm; above that, v0.1.66 bit for bit)
The chain follows the gas. Each cylinder's pulse goes through the header / collector (existing), then:
1. **muffler chambers** (new);
2. **tail pipe** (existing);
3. **radiation from the pipe end** (new);
4. **air absorption** (new).

Two sources are added alongside it: **continuous flow noise** and the **valvetrain**.

- **Blow-down pulse:** the valve opens with a steep 0.6 ms rise, and the cylinder empties within about 7 % of
  the firing interval. Below idle (cranking, first firings) a pulse is never longer than at idle: the
  blow-down is set by pressure and valve area, not by the crank speed.
- **Muffler chambers:**
  - a 4-line feedback delay network with a Hadamard mix, lines 1.3–3.8 ms × the car's muffler size;
  - wall absorption is an in-loop low-pass (T60 62 ms), and the loop leaks below 110 Hz;
  - every pulse is spread into a dense, irregular response, like a real muffler, instead of ringing a few
    fixed resonances;
  - it runs at half the sample rate (its sound is absorbed above ~1 kHz anyway), which halves its CPU cost.
- **Tail-pipe radiation:** an open pipe end radiates the *change* of its flow, +6 dB/octave up to a corner that
  drops under load. The firing fundamental gets weaker and its harmonics carry the note. This is the main
  reason a real idle stays full on small speakers.
- **Air absorption:** a few metres of air and the car body soften the very top.
- **Flow noise:** the flow in the tail pipe never stops between pulses. A smoothed pulse envelope drives
  band-limited noise (120–1900 Hz at idle).
- **Valvetrain:** dense ticks between the firings (8–32 valves, lifters, injectors), not one tick per firing.
- **Slow-burn cycles (lope):** now and then a combustion burns weak and late (residual gas), the irregularity
  of a real idle.
- **Per car** (`engine.low_voice` in `game/cars/*.json`):
  - muffler size, so each car has its own colour;
  - idle level and flow noise. The E30 and both V8s keep their v0.1.66 idle loudness.
  - The stale part-1 V8 keys are removed.
- **Restart** begins from a quiet engine. The audio regression test found a real thump on restart: the DC
  blocker remembered the last full-load pulse train. `reset_state()` now clears it, along with the pipes and
  the resonators.

### Start-up v2
- **No rev flare** (owner): with the throttle released, the revs climb from cranking speed to idle and settle
  there, like a warm engine. With the throttle held, they go straight to idle + 2,200 rpm × throttle.
- **Starter:**
  - every ring-gear tooth the pinion strikes rings two broad starter-housing resonances (1.15 / 2.7 kHz), with
    brush hiss and armature hum;
  - speed and strain swing with every compression stroke. At 200 rpm that is a rhythm of ~6–7 Hz for an I4,
    9 Hz for the I6 and 13 Hz for a V8;
  - the solenoid / pinion clacks have a metallic body.
- **First combustions** come in the last third of cranking. Each is about one idle firing, a distinct pop, at
  the same rate per second for every cylinder count. A first firing used to be louder than the running
  engine; that is fixed.
- **Level:** the running engine is 12.8–17.2 dB louder than the cranking (`engine_start_test`, every car; real
  clips about 7–26 dB).
- **Against the real starts** (cranking window):
  - brightness (centroid) 1.1–1.5 kHz, inside the real 0.3–2.8 kHz;
  - envelope period 160 ms (I4, rotary), 110 ms (I6), 80 ms (V8); the real clips measure 50–210 ms;
  - **known difference:** our cranking is more regular (autocorrelation 0.47–0.58) than the real clips
    (0.33–0.43).
- Nothing fires while OFF.

### Sound builds (installed parts)
Set `engine.build` in the car profile, e.g. `{"exhaust": "straight", "cam": "race", "intake": "itb"}`. The
values come from the `BUILD_PARTS` table in `engine_synth.gd`.
- **exhaust: stock / sport / straight.** Sets the chamber volume and absorption, how much of the raw pulse
  and flow noise gets out, loudness, rasp and crackle.
- **cam: stock / fast / race.** Raises the idle by 100 / 250 rpm and adds slow-burn cycles and scatter: the
  lumpy "lope".
- **intake: airbox / pod / itb.** Induction roar +60 % / +130 %; the ITB note is higher.

An all-stock build renders the approved sound sample for sample (tested). The garage cannot install parts yet
("Upgrade installation is unavailable"), so this is the sound side, ready for that.

Measured by `engine_build_test` (KITSUNE, RYU-32 V8, E30):
- idle: sport +2.2–3.3 dB, straight pipe +8.1–9.1 dB;
- 2,500 rpm under load: +1.6–2.1 / +2.9–4.1 dB;
- 1–4 kHz share +30–67 % with the straight pipe;
- lift-off pops ×2.3–3.4;
- race cams: idle +250 rpm, per-firing scatter ×1.7–2.2;
- ITB: induction ×2.4.

### Result against the real recordings ([analysis/v3_idle_vs_real.json](analysis/v3_idle_vs_real.json))
- **1/3-octave distance to the real idle:**
  - v0.1.66: 13.8–18.0 dB;
  - part 1: 9.5–12.9 dB;
  - v3: **3.6–5.5 dB**;
  - for scale: the three real idles that form the target sit 3.7–4.7 dB from it, the Civic (sport exhaust)
    5.4 dB, and the real V8 10.1 dB.
- **400 Hz–2.5 kHz share:** v3 7.8–27.5 % (real 8–34 %).
- **Per-firing scatter:** v3 0.09–0.22 (real 0.11–0.31).
- **Phone continuity:** v3 0.23–0.41 (real 0.27–0.53).
  - Part 1 was smoother for KITSUNE (0.31) and E30 (0.44): v3 brings back distinct firing pulses.
  - KITSUNE (0.23), N20 (0.24) and 13B (0.25) sit just under the real range.
- **V8 burble (RYU-32):** 0.63, against 0.24 with even banks (real warm V8: 0.58).
- **V8 brightness, a known difference:** the one real V8 idle (CTS-V) is far darker. It has 96 % of its energy
  below 150 Hz and a centroid of 83 Hz. Our V8s have 47–60 % below 150 Hz and centroids of 292–328 Hz. A
  phone speaker plays almost nothing below 150 Hz, so a voice that dark would go almost silent on a phone.
  Listening decides.
- **Idle loudness:** −0.4…+0.6 dB against v0.1.66 (full band) for all six engines. Through the phone model it
  is 7.6–12.8 dB louder.
- **Sweeps** (full throttle, gradual):
  - the level is within −0.7…+2.8 dB of v0.1.66 in the first second, and within −1.5…+1.9 dB above 4 s;
  - between 1 and 4 s (low revs under load) it is 0…+5.6 dB louder: more body;
  - the brightness is continuous, with no step at the 3000–3600 rpm hand-over;
  - the low-rpm centroid is 200–400 Hz (v0.1.66: 85–200 Hz).
- **Clipping:** none in the 98 renders (6 engines × 11 traces, plus 4 builds × 2 cars × 4 traces; peak ≤ 0.990).

### CPU
Desktop GDScript, best of 7 runs. One block is 368 frames = 16.7 ms of audio.
- **idle:** 0.91–1.08 ms → 1.27–1.43 ms (×1.33–1.38);
- **2,500 rpm, part load:** 0.93 → 1.44 ms (×1.55);
- **5,000–5,500 rpm, full load:** ×1.07–1.15.

Before optimising, v3 was ×1.87 at idle. Three changes brought it down:
- the chambers run at half rate;
- the unused v0.1.66 resonators are skipped at deep idle;
- the per-sample maths is inlined.

Developer → Audio benchmark (RUN) now also reports idle and 2,500 rpm for the Lada and RYU-32. A phone can read
the cost there.
**Phone CPU / underruns: NOT RUN.**

### Tests changed, and why
- **`audio_synth_golden_test`:**
  - every PINNED_HIGH case (above 3,600 rpm) is unchanged and still bit-identical to v0.1.66;
  - only the i4 idle / i4 cruise / v8 idle digests changed, on purpose.
- **`car_profiles_test`:** the Lada fingerprint is updated. Synth defaults == `lada_baseline.json` is still
  proven.
- **`engine_audio_test`:**
  - the cycle-variation check moved to 4,500 rpm, the v0.1.21 voice it was written for. Below 3,600 rpm the
    flow noise is random by nature;
  - new: the idle per-firing scatter must be in the real range (0.08–0.35) and above a frozen control;
  - the V8 burble floor is now 0.45, from the real cross-plane V8 (0.58). The old 1.5 was taken from the
    synth's own output. The even-bank negative control stays.
- **`engine_start_test`:** the "catch flare" check is replaced by three checks:
  - no flare with the throttle released (< 1.08 × idle);
  - revs with it held (> 1.5 × idle);
  - cranking 6–28 dB under the running engine.
- **`engine_build_test`:** new, added to `run_godot_checks.sh`.

### Test results
- The full `run_godot_checks.sh` passed every Godot test, the creative tools and the LAN race rounds (GO skew
  0–3 ms).
- It stopped at the Park LAN stunt step (`test_net_rounds.py --park`). That step fails intermittently on this
  machine with both old and new code. In interleaved runs, part-2 code passed 1 of 3 and this code 2 of 3.
  Frame times and physics are the same with both synths. Details:
  [handoff](../../../dev/handoffs/issue-109-20261206-claude-engine-synth-v3.md).
- `--damage` passed when run separately.
- After the last fix, the audio set, main menu and A86 drive tests all PASS.

### Listening files ([listen_v3/](listen_v3/), OGG)
For each engine (kitsune, kaiju, ryu32_v8, lada_13b, lada_n20, e30), each file plays its parts in order,
separated by short gaps:
1. `…_1_idle__v0166_part1_NEW`: idle from v0.1.66, then part 1, then the new voice (5 s each).
2. `…_2_low_revs_1200_1800_2500__v0166_NEW`: old / new pairs at 1,200, 1,800 and 2,500 rpm under load.
   13B and E30 have no v0.1.66 render at 2,500 rpm, so only the new one plays there.
3. `…_3_sweep__v0166_NEW`: the gradual full-throttle sweep, old then new.
4. `…_4_startup__part2_NEW_tap_NEW_held`:
   - the part-2 start;
   - the new start with a throttle tap: it idles, then two blips;
   - the new start with the throttle held.
5. `…_5_gears_liftoff_NEW`: gear changes, then a lift-off (control path).

For the builds (kitsune, ryu32_v8): `…_6_builds_idle / 2500rpm / sweep / liftoff__stock_sport_straight_racecam_full`.
Each plays stock, sport exhaust, straight pipe, race cams, then straight pipe + race cams + ITB.

### NOT RUN / not claimed
- Owner listening (ART_LOCK): the decision is the owner's.
- Phone listening, phone CPU / underruns, Web build listening.
- A LAN round on two devices.
- No garage UI for installing parts.

## Part 1a · Limiter test: control path vs DSP

The old `09_limiter` trace pinned the RPM, so the limiter never fired (0 hits in every "before" file). It is now:
- **`09_dsp_high_rpm_pinned`**: a fixed-RPM DSP test of the sound near the cut-off. It has no control logic.
- **`11_limiter_control_path`**: the real `set_state()` path. Pull away, then wheelspin at the end of 1st gear.
  The limiter **fires 8 times** for every car, and the harness exits 1 if it fires 0 times.
- **`12_lift_off_control_path`**: lift-off after real upshifts.

## Part 1b · Low-rpm voicing (`engine_synth.gd`), replaced by part 3

**Measured cause:**
- At idle **93–96 % of the energy was below 150 Hz**: the muffler boom plus the ~30 Hz firing of an I4 at
  idle.
- Every blow-down pulse lasted 1–2 ms, followed by ~30 ms of near silence.
- A phone speaker (nothing below ~300 Hz) therefore played isolated clicks: through a phone-speaker model the
  idle was at −38 to −41 dBFS with a "continuity" of 0.06–0.17.
- Above ~3500 rpm the firing itself is in the speaker's range and the pulses merge. That is the part the
  owner already liked.

**Change.** Every value is weighted by `lw`: 1 at idle, falling to 0 at `low_voice_end_rpm` (3600). From 3600
rpm up the sound is the v0.1.66 synth bit for bit.
- **Pulse length:** the blow-down pulse lasts a fraction of the firing interval (0.20), with a rounded onset
  (0.7 ms). This weight is lw², so it applies mostly at idle.
- **Exhaust body:** a broad 140–900 Hz band of the collector signal carries every firing harmonic. It is not
  a new fixed narrow resonance, so the timbre follows the revs. A cross-plane V8 voices it at 320–1600 Hz
  (profile `low_voice`), where the later bank keeps the burble.
- **Muffler chambers:** three short all-pass diffusers (3.0 / 4.9 / 7.4 ms) smear every pulse in time
  without colouring the spectrum.
- **Tail-pipe flow:** the jet noise follows a smoothed pulse envelope, so the flow never stops between
  pulses. Exhaust reflections ring longer (cooler, slower gas).
- **Levels and scatter:** the muffler boom is lower at idle and the pipe body higher; the random
  pulse-strength scatter is smaller.
- Per-car overrides: `engine.low_voice` in `game/cars/*.json`.

**Result** (idle, phone-speaker model, before → after;
[all numbers](analysis/low_rpm_phone_metrics.json)):
- KITSUNE: −39.3 → −30.6 dBFS, continuity 0.09 → 0.31.
- KAIJU: −37.4 → −30.9 dBFS, continuity 0.16 → 0.25.
- LADA N20: −41.4 → −33.0 dBFS, continuity 0.06 → 0.24.
- RYU-32 V8: −38.1 → −32.3 dBFS, continuity 0.16 → 0.24.
- LADA 13B: −37.9 → −29.3 dBFS, continuity 0.09 → 0.28.
- E30 I6: −38.4 → −29.9 dBFS, continuity 0.17 → 0.44.

On full-band speakers the low revs are 2–5 dB louder; idle stays well below 2500 rpm.

Across all 72 "after" files:
- no sample clips (peak ≤ 0.973);
- there are far fewer sharp sample-to-sample spikes than before, e.g. KITSUNE's gradual sweep goes from
  717 to 14;
- no new discontinuity appears at the 3600 rpm hand-over.

**Locked by tests:**
- `audio_synth_golden_test`:
  - New PINNED_HIGH cases (I4 3600 / 5200 / 7000 rpm, V8 3800 / 6500, turbo 5500), recorded from the
    v0.1.66 synth, must match bit for bit. They do.
  - Every old full-load case keeps its v0.1.62 digest.
  - Only the three low-rpm digests (i4 idle, i4 cruise, v8 idle) changed. That change is intentional, and the
    owner's listening approval is pending.
- `engine_audio_test` (cycle-to-cycle variation, V8 cross-plane burble, overrun misfires, valvetrain tick)
  passes unchanged.

**CPU:** desktop GDScript on a loaded machine.
- At idle: +25–40 % (KITSUNE 63 → 90 ms per audio second, KAIJU 60 → 77).
- At high revs: about the same.
- Earlier calm measurements of this synth were ~21 ms/s (2–4 % of a core).
- **Phone CPU / underruns: NOT RUN.**

### WAVs (22 050 Hz, 16-bit stereo, procedural; same harness and traces)
- [wav/before/](wav/before/) and [wav/before_control_path/](wav/before_control_path/): the v0.1.66 synth.
- [wav/after/](wav/after/) and [wav/after_control_path/](wav/after_control_path/): Synth 2.0 part 1.
- Cars:
  - `a86_kitsune` (3S-GE turbo I4) and `a86_kaiju` (1UZ-FE turbo V8);
  - regression engines `white` (N20 I4 turbo) and `blue` (4.0 V8 ITB);
  - `red` (13B rotary) and `e30` (M52 I6): key traces only (01, 02, 03, 05, 08, 11).
- Render command:
  `OUT_DIR=<abs dir> [SYNTH=<synth.gd>] [CARS=...] [TRACES=...] godot --headless --audio-driver Dummy --path game --script res://tests/engine_wav_demo.gd`.
- To re-render "before": `git show 0212182:game/scripts/audio/engine_synth.gd` into a scratch file, remove its
  `class_name` line, then pass `SYNTH=<that file>`.

## Part 2 · Engine start-up OFF → CRANKING → CATCH → RUNNING

- **State machine:** `game/scripts/driving/engine_start.gd` (`NitroEngineStart`).
  - Every run starts **OFF**: engine, exhaust and turbo are silent, there is no drive torque, and tyres /
    impacts / UI keep working.
  - The first throttle press, once the car may move (after a LAN countdown or Park lesson freeze), starts
    **CRANKING** (0.60 s), then **CATCH** (0.35 s), then **RUNNING**.
  - That is **0.95 s for every car**, inside the owner's 0.7–1.2 s, and the same everywhere, so a LAN round
    stays fair. Only the sound differs per car.
  - Releasing the throttle while cranking still starts the engine, without launching the car.
  - A later press never restarts it. Pause freezes the sequence. Restart (or a LAN `restart_race`) returns to
    OFF. There is no stalling and no fuel.
- **`race.gd`:**
  - Throttle reaches the drive model only once RUNNING.
  - The solo run clock starts with the first throttle while running, so the start does not cost lap time and
    old records stay comparable.
  - The switch is `engine_start_enabled`. `boot.gd` turns it on for the game; scenes instantiated directly
    (most tests) keep a running engine as before.
- **LAN:**
  - The readiness / countdown protocol is unchanged.
  - The car cannot ignite before GO (countdown freeze). The round clock runs from GO, so every player's launch
    is 0.95 s after their first throttle press.
  - Deterministic: advanced only by the fixed physics tick, with no randomness in the timing. Remote cars are
    unaffected (snapshots).
  - **Not tested on two devices.**
- **Sound (`engine_synth.gd`, `set_engine_phase`):**
  - **CRANKING:**
    - starter solenoid clack, then the pinion engaging;
    - the starter motor's rotation plus its pinion / ring-gear whine, both following the crank speed, which
      dips on every compression stroke (louder strain);
    - brush hiss and the air pulses of the cylinders;
    - in the second half, the first cylinders fire more and more often.
  - **CATCH:** the rev flare (1.6 × idle), occasional misses, and the starter overrunning (pitch up) as it
    disengages.
  - Then idle. A throttle held through the start goes straight on to the revs.
  - Per-car tuning: `engine.start` (crank_rpm, starter_hz, starter_teeth, flare, compression_dip,
    starter_level). All cars use the defaults for now.
  - RUNNING is untouched: `audio_synth_golden_test` still matches.
- **Tests:** `engine_start_test` (in `run_godot_checks.sh`):
  - the state machine at 120 / 60 / 30 Hz ticks;
  - the real race scene for KITSUNE, KAIJU and 13B: no motion or clock before RUNNING, synth in step, pause,
    restart, released throttle;
  - the start-up sound of every catalog car: OFF silent, cranking audible at ~250 rpm, catch flare, idle,
    no NaN, no full-scale sample.
- **Demos:** [wav/startup/](wav/startup/), driven by the real state machine at 120 Hz, for all 6 engines.
  - `13_startup_tap`: tap the throttle, it starts and idles, two blips.
  - `14_startup_held`: the throttle is held through the start.
  - Envelope: 0.5 s silence, starter −21…−28 dBFS, catch flare −14, idle −18.
  - Largest sample step at the phase changes: 0.04–0.14 (no click). The solenoid clack is ≤ 0.33, like the
    running engine.
- **Garage:** unchanged. The preview engine sound is as before, with no start-up there.

**Known limitations / not done:**
- no HUD hint ("press throttle to start");
- start-up sound and spectrogram plots: band / continuity numbers only;
- no phone listening or phone CPU measurement;
- no LAN round on two devices;
- no owner approval of either sound yet (ART_LOCK).
**Not claimed (part 2):** no real engine recording was compared, and subjective acceptance is the owner's.
Part 3 compares against real recordings and replaces the part-2 start sound (no flare, new starter).

## Plan (from `docs/dev/tasks/A86_WORKSHOP_MASTER.md` §3)

1. An offline render harness: the game's own `engine_synth.gd`, driven headless with scripted rpm /
   load / throttle / gear traces, writing 16-bit WAVs. It is procedural, with no third-party audio.
2. **Before** WAVs from the current synth with the same traces: idle; 1200 / 1800 / 2500 rpm under
   load; full sweeps; throttle off; gear changes; limiter; boost; blow-off. Recorded for KITSUNE
   (I4 turbo) and KAIJU (V8 turbo), plus I4 / V8 regression cars.
3. Synth 2.0 improves the existing files in place: firing-order pulse train, engine orders,
   intake / exhaust paths, turbo spool / blow-off, afterfire for KAIJU.
4. Startup state machine OFF → CRANKING → CATCH → RUNNING on the first gas press (0.7–1.2 s). It
   gates both the sound and the drive torque.
5. **After** WAVs with the same traces, plus a startup demo. FFT / engine-order analysis plots
   before vs after.
6. Headless tests (state machine timing, torque gating, no NaN / clipping, CPU budget). These go
   in a separate commit.

WAVs and plots will be published in this folder (`03_engine_synth/wav/before`, `wav/after`,
`analysis/`) and linked from `../REVIEW_GALLERY.md`.
