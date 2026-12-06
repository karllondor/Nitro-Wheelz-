# Issue #109 · Stage 3 · Live Engine Synth 2.0 + engine startup — status

[Independent Astra experiment · phone listening files, raw renders and measurements](astra/README.md)

Status: **CHECKPOINT READY FOR OWNER LISTENING** (not in any APK yet).
- Part 1 is **done**: the limiter harness fix and the first low-rpm voicing (owner: "idle and low revs sound like
  flapping, not an engine"). Its voicing is replaced by part 3.
- Part 2 is **done**: the start-up sequence OFF → CRANKING → CATCH → RUNNING. Its sound is replaced by part 3.
- Part 3 is **done**: owner feedback on part 1 + 2 → low voice v3 tuned against real recordings, start-up v2
  (no rev flare unless the throttle is held), each car its own exhaust colour, sound builds (exhaust / cams /
  intake). Listening files: [listen_v3/](listen_v3/). Its low voice and starter are refined by part 4.
- Part 4 is **done**: owner feedback on v3 (the start-up sounds the most synthetic; idle and low revs lack bass and
  the mechanics of a real engine) → starter v3, measured on the owner's own reference start, and low voice v4
  (longer blow-down, muffler boom, pipe body, cam-synchronous valve ticks). Listening files:
  [listen_v4/](listen_v4/).
- Part 5 is **done**: the owner asked whether the high revs can be improved. Measured against real clips by rev
  rate, only the 13B rotary differed clearly: its odd shaft orders were far too weak. Fixed in its car profile
  only (an 8 cm rotor runner lag); the synth code and every other car are unchanged. Listening files:
  [listen_v5_high_revs/](listen_v5_high_revs/).
- Part 6 is **done**: owner feedback on parts 4 and 5 (idle and low revs better; the start sounds like an Atari;
  the new samples are too noisy to judge the engine). The noise was traced to its sources in the synth and removed
  there; the starter's six tones now ride on a broadband whirr. Listening files: [listen_v6/](listen_v6/).
- The v0.1.67 QA APK keeps the old sound.

## Part 6 · Owner feedback on v4 / v5 → noise removed at its source, starter v4

Owner (2026-12-06, summarised from Polish): idle and low revs are better, but the start sounds like an Atari, and
the new samples are too noisy to judge the engine. Asked for:
- isolate the noise: v3, v4 and v4 with each noise layer muted, at the same rpm, load and listening level;
- compare the raw WAV with the decoded OGG (generator or export?), and do not assume the noise comes from the
  references;
- fix it at the source, not by denoising samples, and keep the improved low end and the natural mechanical sounds;
- starter: compare the crank with the six-tone layer muted and attenuated at similar loudness, CRANK and CATCH
  separately;
- keep the timing and the tap / held throttle behaviour, and leave the high revs alone.

Claude cannot hear: this part is measured, not listened to.

### Method ([analysis/v6_noise_and_starter.json](analysis/v6_noise_and_starter.json))
- A scratch copy of the part-5 synth with one switch per noise layer (never committed):
  - tail-pipe flow noise ("jet");
  - noise riding on each pulse ("rasp");
  - the random tick floor, the cam ticks and the per-firing kick;
  - intake noise, pops, and all mechanical noise together.
  With no switch set it renders the part-5 synth bit for bit, and muting does not change the random sequence.
- KAIJU at idle and at 1,200, 1,800 and 2,500 rpm under load: v3 (the part-3 synth with its KAIJU values), v4 (the
  part-5 synth) and v4 with each layer muted. Then every car.
- Every band is given in dB relative to the A-weighted level of the same window, so the variants are compared at
  the same listening level. Also measured:
  - the floor under the harmonics;
  - the kurtosis of the >2 kHz band (3 = steady hiss, high = separate ticks);
  - the share of each band that disappears when a layer is muted.
- Export: the listening-file pipeline (soundfile Vorbis) at its default quality, at 0.3 and at 0.0; the decoded
  file minus the raw render, per band.
- The five real idles of part 3 through the same metrics (analysis only; never committed or shipped).

### Where the noise came from (measured)
The cause is the generator, not the export:
- **The noise layers made almost all of the sound above 400 Hz.**
  - At KAIJU idle, all noise layers together are more than 99 % of everything above 2.5 kHz, 88 % of 1–2.5 kHz
    and 58 % of 0.4–1 kHz.
  - For the four-cylinders and the rotary they are 88–100 % of everything above 400 Hz: their own pulses barely
    reach above 400 Hz at idle.
- **The biggest single source is the tail-pipe flow noise (jet).** At idle its band reached 1.9 kHz.
  - It is 55–75 % of KAIJU's 0.4–5 kHz at idle and 66–76 % at 1,200 rpm.
  - It is steady: the envelope depth of the >2 kHz band is 0.30 with it and 0.60 without it. That is the "hiss"
    over every car.
- **Next, the v4 cam ticks, mostly through their metallic head mode (5.4 kHz).**
  - They are 54 % of KAIJU's 5–11 kHz at idle.
  - With it, the top band was as loud as the 2.5–5 kHz band. In real idles it sits 1–14 dB lower (median
    ~3 dB).
- **Rasp** (noise riding on each pulse): 8–12 % of the top bands at idle, 19–34 % at 1,200–1,800 rpm and 30–53 %
  at 2,500 rpm.
- **Tick floor and kick:** under 8 % each.

Why v4 sounded noisier than v3:
- The jet code is the same in both.
- v4 moved energy into the bass (A-weighted −5 dB) and added the bright ticks.
- Relative to the listening level, the 2.5–5 kHz band went from −17.3 to −8.9 dB and 5–11 kHz from −23.8 to
  −11.0 dB. In v3 the 0.4–1 kHz band stood 8 dB over its floor; in v4, 2 dB.

The steady hiss was a part-3 / v4 design choice ("the tail-pipe flow behind a muffler is nearly steady"). It was
tuned toward the steady high band of the real recordings, which also holds wind, the microphone and the
YouTube → Opus chain. No such assumption is made now.

Export:
- At the default quality (60–74 kbps), the Vorbis error is only 5–9 dB under the signal above 2.5 kHz, and the
  decoded file has 0.5–1.5 dB more energy there. The v3 files had the same.
- At compression level 0.0 (136–182 kbps), the error is at least 18 dB under the signal in every band, and the
  level change is at most 0.07 dB.
- So the export added a little, but it was not the cause. The listen_v6 files use the highest quality.

### Noise fix (`engine_synth.gd`, below 3,600 rpm only)
- **The low-rev flow noise stops at 650 Hz instead of 1.9 kHz** (the `low_jet_hz` default goes from
  (120, 1900) to (120, 650)).
  - Physically, the gas at the tail pipe is slow at idle, so its turbulent noise peaks low (Strouhal ~0.2 U/D)
    and is weak. A 1–5 kHz hiss from it is not plausible.
  - Its 150–400 Hz "breath" stays.
- **The valve ticks ring their metallic head mode at half the level** (0.8 → 0.4).
- Tried and not taken:
  - a jet that follows each pulse: measurably the same once the hiss is gone;
  - a 450 Hz corner: the RYU cross-plane gate drops to 0.463, too little margin;
  - muting the jet altogether, as PR #127 does: it fails the gate (0.425).
- Result on all six cars, at idle and at 1,200 rpm (KAIJU is at the low end of each range):
  - 1–2.5 kHz −72 to −89 %, 2.5–5 kHz −66 to −90 %, 5–11 kHz −73 to −90 %, 0.4–1 kHz −37 to −66 %;
  - 150–400 Hz −3 to −6 %; 0–150 Hz unchanged (within 0.2 dB).
  - At 2,500 rpm, where the low voice fades out: −11 to −34 % at 1–2.5 kHz.
  - From 3,600 rpm up, bit-identical (the PINNED_HIGH golden cases).
- Against the real idles (bands relative to the A level):
  - In v4, the 2.5–5 kHz and 5–11 kHz bands were at or over the top of the real range for five cars.
  - In v6, every band from 400 Hz up is inside it, for every car.
- Known differences:
  - Relative to the now lower A level, the 80–150 Hz band sits 2.2–5.6 dB over the real maximum for KITSUNE,
    N20, E30 and KAIJU, and the 13B's 150–400 Hz 1.3 dB over. The bass itself is unchanged; only its balance
    against the quieter mids moved. It is not changed: the owner asked to keep the low end.
  - What is left above 2 kHz is separate valve ticks: kurtosis 20–56 (13B 5.5), against 3–23 in the real clips.
    The real ones also carry a steady background (partly road, wind and the microphone).
- Loudness at idle:
  - K-weighted (full range) −0.4 dB;
  - in the phone band (300 Hz–8 kHz) −2.7 dB for KAIJU, because the hiss carried that energy.
- RYU-32 cross-plane gate in `engine_audio_test` (threshold unchanged): 0.52 → 0.48, even banks 0.12 → 0.09. It
  needs at least 0.45 and at least 2× the even banks.

### Starter v4 (`engine_synth.gd`, start-up only)
CRANK, KAIJU, measured against the owner's Barracuda reference start:
- The six tones were 38 % of the 0.7–5 kHz energy in tonal peaks; the real starter 19 %.
  - The real whine rides on a broadband whirr: 81 % of its energy is at 1–4.5 kHz.
  - Ours were tones standing alone, which is the likely "Atari" quality.
- Already real-like, and kept: the regularity of the rhythm (0.56 against 0.59) and the pitch swing (6.3 % against
  6.0 %). Not changed: the running engine is 12.4 dB over our crank and 7.6 dB over the Barracuda's (the part-3
  clips: 7–26 dB, from different microphone positions).
- **Muted:** tonal share 0.02, but the crank turns dull. The centroid is 1,447 Hz (real 2,015), only 20 % is at
  1–4.5 kHz (real 81 %), and the crank is 2.4 dB quieter.
- **Attenuated:** ×0.5 gives 0.30, ×0.25 gives 0.15 and ×0.125 gives 0.05. Each also turns the crank bass-heavy
  and 1.6–2.3 dB quieter.
- **Chosen:** the tones at 0.76 of v3, over a whirr.
  - The whirr is noise through a wide band-pass that follows the motor speed like the tones: 2.2 kHz centre,
    1.2 kHz wide, cut below 800 Hz.
  - It is roughened a little by each ring-gear tooth.
- Result on all six cars:
  - tonal share 0.37–0.45 → 0.15–0.19 (real 0.19);
  - crank loudness within 0.2 dB of v4;
  - 72–82 % of the energy at 1–4.5 kHz (real 81 %);
  - centroid 1,870–2,190 Hz (real 2,015).

CATCH, measured separately and not changed:
- The whine and the whirr are gone within ~40 ms of the catch, as in the real start.
- The catch is 4.0–9.5 dB over the crank, the same as v4 within 0.3 dB.
- The bass jumps 21–24 dB as it catches. The real one jumps about 20 dB on a 0.1 s timeline.

Timing and behaviour:
- CRANK 0.6 s and CATCH 0.35 s are unchanged, as is the tap / held throttle behaviour.
- With the part-5 noise layers, the starter change alters the render only from 0.51 to 1.15 s (the crank plus the
  42 ms fade).
- `reset_state()` now also clears the starter's housing filters and the whirr, so every restart starts silent.

### Tests changed, and why
- `audio_synth_golden_test`: the i4 idle, i4 cruise and v8 idle digests (the low-rev voice changed on purpose).
  Every high-rpm case and every PINNED_HIGH case is unchanged.
- `car_profiles_test`: the AUDIO_GOLDEN fingerprint (a drive from standstill, at low revs).
- No threshold changed.

### Test results
- Full `tools/run_godot_checks.sh` (Godot 4.7.2, fresh profiles) with the final synth: **PASS**, exit 0,
  123 PASS lines.
  - It covers every Godot test, the creative tools, the LAN race rounds, Park LAN in all four roles and
    `--damage`.
  - No process had to be killed. The runner's WARNING lines are ObjectDB leak notices at exit, which it does not
    count as failures.
- Before it, each with a fresh profile:
  - `audio_synth_golden_test` and `car_profiles_test` PASS after the digest / fingerprint update;
  - `engine_audio_test` PASS (V8 burble 0.48, even banks 0.09);
  - `engine_start_test`, `engine_build_test` and `audio_regression_test` PASS. They ran with an earlier whirr
    level and passed again inside the full run with the final one.
- NOT RUN: owner listening, Android, Web, phone CPU / speaker, a LAN round on two devices.

### Listening files ([listen_v6/](listen_v6/), 2 OGG: current, 0.7 s silence, then new)
- [01_KAIJU_IDLE_current_vs_clean.ogg](listen_v6/01_KAIJU_IDLE_current_vs_clean.ogg): KAIJU idle, 4.5 s each.
  - The second half is raised 0.42 dB, so both halves measure −20.3 LUFS (K-weighted).
  - Listen for the steady hiss over the idle: gone in the second half, while the bass and the valve ticks stay.
- [02_KAIJU_START_current_vs_reworked.ogg](listen_v6/02_KAIJU_START_current_vs_reworked.ogg): KAIJU start with
  a throttle tap, 2.3 s each, no gain change (crank −0.1 dB).
  - Listen for the 0.6 s of cranking: tones over a gritty whirr instead of tones alone. The catch is the same.
  - The idle after it is the new clean idle.
- Encoded at the highest Vorbis quality. Decoded peaks 0.46 / 0.67, no sample clipped, and the coding error is
  22–51 dB under the signal in every band.
- RYU-32 and the other profiles were checked by measurement; no extra listening pack was made.

### Relation to PR #127 (another agent's noise review, on HOLD)
- It removes the jet at low revs entirely (`g_jet *= 1.0-lw`). That fails the RYU cross-plane gate (0.42 < 0.45),
  the golden digests and the fingerprint.
- This part reaches the same hiss reduction above 650 Hz while keeping the low breath, so the gate passes with its
  threshold unchanged.
- PR #127 was read, not modified. It would conflict with this change in `render()`.

### NOT RUN / not claimed
- Listening: subjective acceptance is the owner's.
- Phone CPU and the phone speaker. The starter adds one filter while starting, and the noise fix adds nothing.
- The real starter measuring stick is one recording (a carburetted V8 with a direct starter). Every car gets the
  same tone / whirr balance; a modern four-cylinder with a reduction starter may whine less.
- No APK, version bump, merge, release or Owner PASS.

## Part 5 · High revs: measured, one change (13B rotary)

Owner (2026-12-06): check whether something can be improved at high revs. In part 3 the owner had called the
high revs and the turbo good, and above 3,600 rpm the sound is still v0.1.66 bit for bit. Claude cannot hear:
this part is measured, not listened to.

### Method ([analysis/v5_high_revs_vs_real.json](analysis/v5_high_revs_vs_real.json))
- The same real clips as part 3 (Wikimedia Commons, CC BY 3.0 / public domain; analysis only, never committed or
  shipped), at 3,800 rpm and up.
- The firing pitch is tracked in 0.2 s frames. Frames are sorted by how fast the revs move: steady (under
  4 %/s), slow sweep, fast sweep. A first comparison (end of part 4) mixed our sweeps with real frames of any
  rev rate; a moving pitch smears the harmonics, so like must be compared with like.
- Ours: steady renders at 4,500, 6,000 and 7,500 rpm (full and light throttle) and a slow sweep, through the same
  harness.
- Measured: how much of the sound sits on the firing harmonics, the odd shaft orders (the tones between them),
  the brightness and the harmonic profile.

### Findings
- **Four-cylinders (KITSUNE, N20):** inside the real range on every measure, at its clean and bright end.
  - Harmonic share: ours 0.92–0.98; real steady-frame medians: S2000 0.86, Civic Type R (Tomei) 0.81,
    Mazda3 0.70.
  - Odd orders: ours −15 to −23 dB; real −8 to −22 dB.
  - Full-load brightness: ours 4.1–5.8 % above the 10th harmonic; real 0.0–4.6 %.
  - Possibly a little too clean. The real clips also carry road, wind and room sound, which cannot be
    separated, so nothing changed. An option for the owner.
- **I6 (E30) and V8s:** too few real high-rpm frames to compare (Supra 4, E46 16, CTS-V 15–36). For a cross-plane
  V8 the firing pitch is also ambiguous. No conclusion, no change.
- **13B rotary: a clear difference.** In the real RX-7 the odd shaft orders (the tones between the firing
  harmonics) sit only 3–9 dB under the even ones from 2,100 to 7,200 rpm. At 3,800 rpm and up they are real
  tones, 4–10 dB over the floor between them. Ours sat 10–17 dB under: a smoother, four-cylinder-like scream
  without the rotary's rasp.

### The change: an 8 cm rotor runner lag (`game/cars/lada_13b.json` only)
- `engine.bank_lag_m` 0.08: the rear rotor's pulses reach the collector 8 cm later than the front rotor's, as
  with unequal runners. The synth already had this value for V8s and the I6; the 13B had equal runners.
- Odd re even orders (dB), ours before → new, against the real RX-7:
  - 2,200 rpm: −12.4 → −8.9 (real −8.6 at 2,107 rpm);
  - 3,000 rpm: −12.8 → −7.4 (real −6.3);
  - 4,500 rpm: −15.0 → −7.5 (real −4.0 at 4,254 rpm);
  - 6,000 rpm: −11.8 → −4.0 (real −2.6 at 5,767 rpm);
  - 7,500 rpm: −9.7 → −1.7 (real −5.4 at 7,183 rpm).
- Tried and rejected:
  - a longer lag (0.24 m) turns into a comb, with odd orders up to 10 dB over the even ones;
  - a longer second header alone helps only at low revs;
  - lag plus header was no better than the lag alone.
- Loudness −0.04…+0.09 dB on every render. Max peak 0.962 → 0.961, no clipping, limiter hits 7 → 7. The idle
  is practically unchanged: the lag is 0.18 ms against a 52 ms shaft turn.
- Known differences:
  - at 4,500 rpm ours is still 3.5 dB under the real clip, and at 7,500 rpm 3.7 dB over it;
  - the real first shaft order rises from −25 dB at 2,100 rpm to −5 dB at 7,200 rpm, while ours stays at −11 to
    −25 dB. Its cause is not known, so it is not modelled;
  - there is one real rotary clip, of an unknown RX-7 variant, so the measuring stick is thin.
- Replays: `car_sha256` of the red Lada changes, so 13B replays recorded before are refused by the existing
  check, by design.

### Tests
With fresh profiles, all PASS:
- `audio_synth_golden_test`: unchanged, because no golden case uses the 13B profile;
- `car_profiles_test`, `audio_regression_test` (idle peaks under 0.5), `engine_start_test` (the 13B start),
  `engine_audio_test`, `garage_audio_test`, `main_menu_test`.
- Full `tools/run_godot_checks.sh` with the 13B change: PASS (exit 0, 123 PASS lines). The Park LAN rounds
  passed in all four roles, and `--damage` passed.

### Listening files ([listen_v5_high_revs/](listen_v5_high_revs/), 5 OGG, 13B only: before, then new)
1. `lada_13b_hi_1_sweep__before_NEW`: the gradual full-throttle sweep.
2. `lada_13b_hi_2_fast_sweep__before_NEW`: the fast sweep.
3. `lada_13b_hi_3_steady_4500_6000_7500__before_NEW`: before / new pairs at 4,500, 6,000 and 7,500 rpm.
4. `lada_13b_hi_4_gears_limiter__before_NEW`: gear changes, then the limiter (control path).
5. `lada_13b_hi_5_idle_2500__before_NEW`: idle and 2,500 rpm, where the change is meant to be small.

Every file decodes at ≤ 0.97 (file 4 is trimmed by 1 dB as a whole, see the headroom note under part 4).

### NOT RUN / not claimed
- Owner listening (ART_LOCK). The high revs were approved in part 3; this change is the owner's call.
- Phone listening, Web, and a LAN round on two devices.

## Part 4 · Owner feedback on v3 → starter v3, low voice v4

Owner (2026-12-06, after listening to `listen_v3/`, summarised from Polish; a reference recording attached):
- it still sounds synthetic, most of all the start-up;
- idle and low revs are a little better, but the bass and the mechanics of a real engine are missing: it sounds
  artificial;
- "listen to how a starter really sounds".

Claude cannot hear. Everything in this part is measured, not listened to.

### The owner's reference (analysis only)
The owner's MP3 is a real carburetted V8 start: crank, catch, revs, idle (Plymouth Barracuda, Pixabay). It was
decoded and analysed locally as a measuring stick. It is not committed or shipped, and nothing derived from it plays
in the game.
- **The starter is a whine, not a buzz:**
  - inharmonic tones at 1.12, 1.19, 1.44, 1.58, 1.95, **2.41** (the strongest, 26 dB over the floor), 2.81,
    3.16 and 4.34 kHz, plus a 43–45 Hz hum;
  - all of them follow the motor speed: ±8 % with every compression stroke (~9.6 Hz for this V8 at ~145 rpm);
  - the speed rises quickly over ~30 % of a stroke cycle and falls slowly over ~70 %, and the level dips 8–10 dB
    at the slowest point;
  - the low end stays ~15 dB under the whine; the centroid is ~2.0 kHz;
  - when the engine catches, the whine is gone within ~40 ms and the bass jumps 15–20 dB at once.
- **The idle:**
  - a smeared, dominant band at 75–90 Hz;
  - 91 % of the energy below 150 Hz (the CTS-V V8 of part 3: 96 %);
  - slow 2–20 Hz envelope movement and a few loud, sparse mechanical ticks.

### What v3 had wrong (measured)
- **Starter:** a broadband whir of tooth hits (centroid 1.1–1.5 kHz) with no whine at all.
- **Every band of the idle clicked with every firing:** the firing-locked share of the band envelopes was
  0.28–0.86 at 400 Hz–6 kHz and 0.55–0.80 at 150–400 Hz. Real idles: 0.00–0.12 above 400 Hz and 0.04–0.22 at
  150–400 Hz. This is the clearest "synthetic" mark.
- **V8 bass:** the V8 idles had 48–61 % of their energy below 150 Hz (real 91–96 %).
- **No distinct ticks:** the high band was a dense, even crackle (kurtosis 3.7–8.0; real 8–73).

### Changes (`engine_synth.gd`, below 3,600 rpm and at start-up only)
Above 3,600 rpm the sound is still v0.1.66 bit for bit (PINNED_HIGH golden cases).
- **Starter v3:**
  - the whine is six narrow, noise-driven resonances at the measured frequency ratios (main tone 2.4 kHz,
    `start.whine_hz`), each one wavering in level;
  - their pitch follows the motor speed, which follows the measured compression cycle (quick rise, slow fall:
    ±8 % for a V8, more for fewer cylinders), and the level dips at the slowest point;
  - the tooth hits, brush hiss and armature hum stay underneath. While cranking there is no combustion, so the
    engine's own boom and pipe body barely ring;
  - when the engine catches, the whine is gone within ~40 ms;
  - the cranking is 4.0–7.4 dB louder than in v3, all of it from the whine: the old tooth-hit, hiss and hum
    layers play 6–15 dB quieter under it;
  - the running engine is now 7.8–12.2 dB over the cranking (v3 13.3–16.8 dB in the same harness; the owner's
    reference 11.6 dB).
- **Blow-down pulse:** 30 % of the firing interval with a 2 ms rise (v3: 7 % and 0.6 ms). A real blow-down lasts
  40–60 crank degrees. The tail-pipe flow noise now breathes slowly (smoothing of 6 firing intervals, v3: 1.5).
- **Muffler boom (the bass):**
  - the muffler volume and the tail pipe form a Helmholtz resonator (72 Hz, Q 1.6), driven by the radiated flow;
  - it rings from one firing into the next: a rumble, not separate thumps;
  - it fades with revs and load. It is added after the soft saturation, so it does not squeeze the note.
- **Pipe body:** the pipe between the muffler and the tip resonates at the car's `pipe_hz`. This is the warm
  150–400 Hz body.
- **Valvetrain ticks:**
  - each engine layout gets a fixed, cam-synchronous tick pattern: two valve events per cylinder and cycle at
    irregular crank angles;
  - most of them are faint, and two or three are loud (a noisy lifter, an injector);
  - a second, metallic head mode rings with them;
  - they scale with the car's mechanical level, so the rotary stays quiet;
  - v3's dense random tick bed is reduced to a faint floor.
- **Crank speed:**
  - each combustion nudges the crank speed by its physical amount, about 0.1–0.3 %: a warm idle delivers
    25–50 J per firing into a crank and flywheel that hold 450–650 J;
  - the nudge is smaller at higher revs and under load;
  - the idle hunts by ±0.2 %, with a closed throttle near idle only;
  - a ten-times-larger setting matched the real clips' cycle-to-cycle similarity. It also smeared the V8
    harmonics far beyond the real cross-plane V8: burble ratio 4.8 against 0.58 real, and
    `engine_audio_test` failed. The physical size was kept.
- **Level:** the low voice is 1.5 dB quieter at idle, and the trim fades out by 3,600 rpm. This keeps the idle's
  headroom with the added bass.
- **Per car** (`engine.low_voice`; new keys `bass`, `bass_hz`, `bass_q`, `body`, `ticks`, `rough`, `hunt`,
  `kick`):
  - RYU-32 and KAIJU get less boom (0.4) and pipe body (0.25), because their firing note already sits on the
    boom. More pipe body would also lift a firing harmonic over the cross-plane burble;
  - both V8s get louder valve ticks (1.3) over a quieter jet;
  - KAIJU's level goes from 3.2 to 2.75, which keeps its idle peaks under 0.5;
  - the E30 gets a little less boom (0.8).

### Result (same render harness and traces as part 3; [analysis/v4_vs_real.json](analysis/v4_vs_real.json))
- **Starter against the owner's reference:**
  - centroid 1.83–1.96 kHz (real 2.0 kHz; v3 1.1–1.5 kHz);
  - share below 250 Hz 6.6–15.1 % (real 11.3 %);
  - whine prominence 14.8–18.5 dB (real 16.7 dB);
  - pitch swing 5.3–7.7 % (real 6.0 %);
  - level swing 8.2–9.0 dB (real 9.5 dB);
  - the running engine is 7.8–12.2 dB louder than the cranking (real 11.6 dB). `engine_start_test` requires 6–28 dB.
- **Idle:**
  - energy below 150 Hz: V8s 81–90 % (v3 48–61 %, real 91–96 %), the I4s, I6 and rotary 76–86 % (v3 38–69 %);
  - firing-locked share of the band envelopes at 400 Hz–6 kHz: 0.03–0.18 (v3 0.28–0.86, real 0.00–0.12);
  - high-band kurtosis (distinct ticks): 5.5–16.1 (v3 3.7–8.0, real 8–73). The 13B rotary reads 2.9: it has no
    valvetrain;
  - V8 burble (RYU-32): 0.52, against 0.12 with even banks (real warm V8 0.58; v3 0.63).
- **Idle, known differences:**
  - the firing-locked share at 150–400 Hz is still 0.33–0.71 (real 0.04–0.22);
  - the engine cycle still repeats more than in the real clips: 0.67–0.87 (v3 0.50–0.79, real 0.06–0.66). The
    crank-speed part of that is modelled at its physical size. The rest (combustion-shape scatter, recording
    conditions) is not.
- **Loudness against v3 (full band):**
  - idle −0.5…+1.6 dB (steady 1–6 s window);
  - idle peaks through the game's audio path 0.36–0.45 (v3 0.30–0.43; the `audio_regression_test` limit is
    0.5);
  - under load at 1,200–2,500 rpm −1.7…+3.5 dB. The extremes are the N20 at 1,800 rpm (+3.5 dB) and KAIJU at
    2,500 rpm (−1.7 dB);
  - sweeps −1.6…+1.7 dB below the hand-over, unchanged above it, no step at 3,600 rpm;
  - no clipping: the maximum peak is 0.990 in the 98 renders, as in v3.
- **Phone speaker, a trade-off for the owner:** through the phone model the V8 idles are 4.1 dB (RYU-32) and
  6.1 dB (KAIJU) quieter than v3. Their energy moved into the bass, as in the real V8s, and a phone plays almost
  nothing below 150 Hz. The I4s, the I6 and the rotary are within −2.3…+0.9 dB. If the phone matters more, one
  value per car (`body`, `jet`) brings the V8s back up.

### CPU (desktop GDScript, best of 7; one 368-frame block = 16.7 ms of audio)
- Against v3: idle ×1.08–1.28, 2,500 rpm ×1.14–1.19, 5,000 rpm ×1.00–1.06, cranking ×1.36–1.42 (only for the
  0.6 s of cranking).
- Against v0.1.66: idle ×1.55–1.79 (1.5–1.8 ms per block), 2,500 rpm ×1.80–1.87, 5,000 rpm ×1.01–1.24.
- **Phone CPU / underruns: NOT RUN.** Developer → Audio benchmark reports idle and 2,500 rpm on the phone.

### Tests changed, and why
- **`audio_synth_golden_test`:** the i4 idle, i4 cruise and v8 idle digests changed on purpose. Every
  PINNED_HIGH case and every case above 3,600 rpm is unchanged.
- **`car_profiles_test`:** the Lada fingerprint is updated. Synth defaults == `lada_baseline.json` is still
  proven.
- No check was loosened. `engine_audio_test`'s cross-plane check failed with the first v4 draft; it led to the
  physical crank-speed size above. Its floor (0.45) and the even-bank control are unchanged.

### Test results
- **Full `tools/run_godot_checks.sh`** (Godot 4.7.2, fresh profiles), on this code with the V8 valve ticks at 1.6:
  - 108 PASS lines: every Godot test, the creative tools and the LAN race rounds;
  - it stopped at the Park LAN stunt step (`test_net_rounds.py --park`), the intermittent step described in part
    3: the host waited at `stunt_end` for the guest, which never got there (the harness prints only the host's
    log);
  - `test_net_rounds.py --park` run alone four more times, each with fresh profiles: FAIL, then PASS three
    times. With the suite run, 3 of 5 passed. This part does not touch the net code, the game loop or
    `drive_audio.gd`;
  - `--damage`, run alone: PASS (both host roles, collisions on and off).
- **After the last per-car value** (V8 valve ticks 1.6 → 1.3, car JSON only), each with a fresh profile, all
  PASS: `audio_synth_golden_test`, `engine_start_test`, `engine_audio_test`, `audio_regression_test`,
  `engine_build_test`, `car_profiles_test`, `garage_audio_test`, `audio_lifecycle_test`, `main_menu_test`,
  `a86_drive_test`.

### Listening files ([listen_v4/](listen_v4/), 34 OGG)
For each engine (kitsune, kaiju, ryu32_v8, lada_13b, lada_n20, e30), each file plays its parts in order,
separated by short gaps:
1. `…_1_idle__v3_NEW`: idle, v3 then new (5 s each).
2. `…_2_low_revs_1200_1800_2500__v3_NEW`: v3 / new pairs at 1,200, 1,800 and 2,500 rpm under load.
3. `…_3_sweep__v3_NEW`: the gradual full-throttle sweep, v3 then new.
4. `…_4_startup__v3_NEW_tap_NEW_held`: the v3 start, the new start with a throttle tap, the new start with the
   throttle held.
5. `…_5_gears_liftoff_NEW`: gear changes, then a lift-off (control path).

For the builds (kitsune, ryu32_v8): `…_6_builds_idle / 2500rpm__stock_sport_straight_racecam_full`. Each plays
stock, sport exhaust, straight pipe, race cams, then straight pipe + race cams + ITB. Above 3,600 rpm the builds
sound as in `listen_v3/`.

Headroom fix (part 5): the OGG encoder overshot full scale on the loudest passages, although the renders never
clip (peak ≤ 0.99). Decoded, 7 of these files went over 1.0, up to 1.29 in a RYU-32 build demo, and could
crackle on playback: the file, not the synth. Ten files are re-encoded with one gain for the whole file, so
before and after stay comparable: −0.1 to −1.35 dB, −2.5 dB on `ryu32_v8_6_builds_2500rpm`. Every file now
decodes at ≤ 0.97. `listen_v3/` is left as delivered; 11 of its files, mostly the build demos, decode over 1.0,
up to 1.52.

### NOT RUN / not claimed
- **Owner listening (ART_LOCK):** the decision is the owner's. Claude did not hear any of this.
- **An automatic "sounds like an engine" score:** a pretrained audio classifier (YAMNet) was considered as an
  extra measuring stick. The environment's safety check refused the run, and it was not worked around.
- Phone listening, phone CPU / underruns, Web build listening, a LAN round on two devices.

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
