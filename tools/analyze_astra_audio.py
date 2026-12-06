#!/usr/bin/env python3
"""Measure the Astra comparison WAVs and publish sequential, level-matched phone trials."""
import argparse
import hashlib
import json
import random
from collections import defaultdict
from pathlib import Path

import numpy as np
import scipy
from scipy import ndimage, signal
from scipy.io import wavfile


def db(power):
    return 10 * np.log10(max(float(power), 1e-24))


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_wav(path):
    rate, samples = wavfile.read(path)
    if samples.ndim not in (1, 2) or samples.dtype != np.dtype('int16'):
        raise ValueError(f'{path}: expected PCM16')
    return rate, samples.reshape(len(samples), -1).astype(np.float64) / 32768.0


def k_db(samples, rate):
    # ITU-R BS.1770 prefilter and RLB high-pass, coefficients for this sample rate.
    # Coefficients are derived by the same bilinear transform as the 48 kHz table.
    k = np.tan(np.pi * 1681.974450955533 / rate)
    q = 0.7071752369554196
    high_gain = 10 ** (3.999843853973347 / 20)
    mid_gain = high_gain ** 0.4996667741545416
    den = 1 + k / q + k * k
    shelf_b = np.array([high_gain + mid_gain * k / q + k*k, 2*(k*k-high_gain),
                        high_gain - mid_gain*k/q + k*k]) / den
    shelf_a = [1, 2*(k*k-1)/den, (1-k/q+k*k)/den]
    k = np.tan(np.pi * 38.13547087602444 / rate)
    q = 0.5003270373238773
    den = 1 + k/q + k*k
    rlb_a = [1, 2*(k*k-1)/den, (1-k/q+k*k)/den]
    samples = samples.reshape(len(samples), -1)
    after_shelf = signal.lfilter(shelf_b, shelf_a, samples, axis=0)
    weighted = signal.lfilter([1., -2., 1.], rlb_a, after_shelf, axis=0)
    return -0.691 + db(np.sum(np.mean(weighted ** 2, axis=0)))


def idle_metrics(samples, rate, rpm, events_per_rev):
    # v4 describes the filter bands and lock windows, but does not publish its
    # filter design / correlation lag search / PSD window. Fix them explicitly.
    sos = signal.butter(2, [25, 2000], btype='bandpass', fs=rate, output='sos')
    filtered = signal.sosfilt(sos, samples)
    filtered = signal.resample_poly(filtered, 8000, rate)[8000:48000]
    filtered -= np.mean(filtered)
    period = 8000 * 120 / rpm
    lags = np.arange(int(0.90 * period), int(1.10 * period) + 1)
    corr = [float(np.corrcoef(filtered[n:], filtered[:-n])[0, 1]) for n in lags]
    sos = signal.butter(2, [150, 400], btype='bandpass', fs=rate, output='sos')
    envelope = np.abs(signal.hilbert(signal.sosfilt(sos, samples)))[rate:6*rate]
    f, p = signal.welch(envelope, rate, nperseg=min(rate, len(envelope)), noverlap=rate//2)
    firing = rpm * events_per_rev / 60
    band = (f >= 2) & (f <= 200)
    locked = (np.abs(f - firing) <= .05 * firing) | (np.abs(f - 2*firing) <= .10*firing)
    return {'r_cycle': max(corr), 'peak_cycle_ms': lags[np.argmax(corr)] / 8,
            'firing_lock_150_400': p[band & locked].sum() / p[band].sum()}


def crank_metrics(samples, rate):
    crank = samples[round(.55*rate):round(1.08*rate)]
    n = round(.040*rate)
    window = signal.windows.hann(n, sym=False)
    f = np.fft.rfftfreq(n, 1/rate)
    band = (f >= 700) & (f <= 5000)
    bins = 2 * round(250*n/rate) + 1
    tonal = total = 0.
    for start in range(0, crank.size - n + 1, n//2):
        p = abs(np.fft.rfft(crank[start:start+n] * window)) ** 2
        floor = ndimage.median_filter(p, size=bins)
        tonal += p[band & (p >= 10*floor)].sum()
        total += p[band].sum()
    def level(a, b):
        return k_db(samples[round(a*rate):round(b*rate)], rate)
    return {'tonal_share_crank': tonal / total, 'crank_k_db': level(.55, 1.08),
            'catch_k_db': level(1.12, 1.45), 'run_k_db': level(2.0, 2.6)}


def high_metrics(samples, rate, firing):
    n = round(.20 * rate)
    window = signal.windows.hann(n, sym=False)
    f = np.fft.rfftfreq(n, 1 / rate)
    band = (f >= .5*firing) & (f <= 10.5*firing)
    on_orders = np.zeros_like(f, dtype=bool)
    for order in range(1, 11):
        center = order*firing
        on_orders |= abs(f-center) <= 6 + .02*center
    shares = []
    for start in range(0, len(samples) - n + 1, n//2):
        power = abs(np.fft.rfft(samples[start:start+n] * window))**2
        shares.append(power[on_orders & band].sum() / power[band].sum())
    return {'harmonic_share_median': np.median(shares), 'frame_count': len(shares)}


def faded_excerpt(samples, rate, scene):
    a, b = 0, len(samples)
    if scene == 'idle' or scene.startswith('rpm'):
        a = rate if scene == 'idle' else round(.75 * rate)
        b = min(b, a + round(2.5 * rate))
    clip = samples[a:b].copy()
    count = round(.010 * rate)
    ramp = np.linspace(0., 1., count)[:, None]
    clip[:count] *= ramp
    clip[-count:] *= ramp[::-1]
    return a, b, clip


def listening_trial(paths, order, dst, scene):
    clips = []
    rows = []
    for author in order:
        rate, samples = read_wav(paths[author])
        start, end, clip = faded_excerpt(samples, rate, scene)
        clips.append(clip)
        rows.append({'variant': author, 'source_start_frame': start, 'source_end_frame': end,
                     'before_k_db': k_db(clip, rate)})
    if any(c.shape != clips[0].shape for c in clips):
        raise ValueError(f'unequal excerpt duration at {dst}')
    # First match to -20; lower the common target if either clip needs headroom.
    target = min([-20.] + [row['before_k_db'] -1 - db(np.max(abs(clip))**2)
                            for row, clip in zip(rows, clips)])
    segments = []
    gap = int(round(.45 * rate))
    for row, clip in zip(rows, clips):
        row['gain_db'] = target - row['before_k_db']
        scaled = clip * 10 ** (row['gain_db'] / 20)
        segments.append(np.rint(scaled * 32768).astype('<i2'))
    dst.parent.mkdir(parents=True, exist_ok=True)
    wavfile.write(dst, rate, np.concatenate([segments[0], np.zeros((gap, clips[0].shape[1]), dtype='<i2'), segments[1]]))
    # Read the deliverable back so reported match/peaks describe playable PCM.
    _, pcm = read_wav(dst)
    for i, row in enumerate(rows):
        offset = i * (len(clips[0]) + gap)
        decoded = pcm[offset:offset + len(clips[i])]
        row['offset_frame'] = offset
        row['decoded_k_db'] = k_db(decoded, rate)
        row['decoded_peak_dbfs'] = db(np.max(abs(decoded))**2)
    difference = abs(rows[0]['decoded_k_db'] - rows[1]['decoded_k_db'])
    if difference > .3 or max(r['decoded_peak_dbfs'] for r in rows) > -.99:
        raise ValueError(f'level / peak check failed for {dst}')
    return {'positions': dict(zip('AB', rows)), 'delta_db': difference, 'sha256': sha256(dst)}


def write_json(path, data):
    def compact(value):
        if isinstance(value, dict):
            return {k: compact(v) for k, v in value.items()}
        if isinstance(value, (tuple, list)):
            return [compact(v) for v in value]
        if isinstance(value, (float, np.floating)):
            return round(float(value), 6)
        if isinstance(value, np.integer):
            return int(value)
        return value
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(compact(data), indent=2, allow_nan=False) + '\n')


SCENES = ['start_tap', 'start_held', 'idle', 'rpm1200', 'rpm1800', 'rpm2500', 'sweep_high', 'lift_shift']
TITLES = ['Rozruch po krótkim naciśnięciu', 'Rozruch z trzymanym gazem', 'Bieg jałowy', '1200 RPM',
          '1800 RPM', '2500 RPM', 'Wzrost do wysokich obrotów', 'Zmiana biegu i odjęcie gazu']
PROFILES = ['a86_kitsune', 'a86_kaiju']


def publish_phone(raw, out, seed, drive_manifest):
    drive_assets = {}
    if drive_manifest:
        for asset in json.loads(drive_manifest.read_text())['assets']:
            parts = Path(asset['local_path']).parts
            if 'listen' in parts:
                drive_assets['/'.join(parts[parts.index('listen'):])] = asset
    rows = {}
    links = {scene: [] for scene in SCENES}
    for car in PROFILES:
        flips = [False, True] * (len(SCENES) // 2)
        random.Random(f'astra trials 1/{seed}/{car}').shuffle(flips)
        for number, (scene, flip) in enumerate(zip(SCENES, flips), start=1):
            trial = f'listen/{car.removeprefix("a86_")}/{number:02d}_{scene}.wav'
            pair = ['baseline', 'candidate']
            if flip:
                pair.reverse()
            paths = {v: raw / v / car / str(seed) / f'{scene}.wav' for v in pair}
            rows[trial] = listening_trial(paths, pair, out / trial, scene)
            url = trial
            if drive_manifest:
                asset = drive_assets[trial]
                if rows[trial]['sha256'] != asset['media']['sha256']:
                    raise ValueError(f'published trial differs from local file: {trial}')
                url = asset['drive']['web_view_link']
            links[scene].append(f'[{car.removeprefix("a86_").upper()}]({url})')
    write_json(out / 'author_map.json', {
        'seed': seed, 'A': 'first excerpt', 'B': 'second excerpt', 'gap_seconds': .45,
        'encoding': 'WAV, signed little-endian PCM16 at native rate, original channel layout',
        'level_method': 'One gain per complete excerpt after 10 ms endpoint fades. '
                        'Ungated BS.1770 channel-summed level, target -20 or lower for -1 dBFS peak. '
                        'Each startup includes the complete OFF/CRANK/CATCH/RUN trace at that one gain.',
        'authors': {'baseline': 'frozen reference f6e2c46458d776f8ccf4948e7adb5857ec16a31c',
                    'candidate': 'Astra'}, 'trials': rows})
    src = ['# Odsłuch A/B', '', 'W każdym pliku najpierw gra A, po 0,45 s ciszy gra B. '
           'Kolejność wariantów zależy od pliku. Obu fragmentów posłuchaj przy tym samym ustawieniu '
           'głośności telefonu. Cały rozruch ma jedno wzmocnienie, od ciszy po pracę silnika.', '',
           '| Próba | I4 turbo | V8 turbo |', '| --- | --- | --- |']
    for scene, title in zip(SCENES, TITLES):
        src.append(f'| {title} | {" | ".join(links[scene])} |')
    src += ['', '[Mapa autorów i wzmocnienia](author_map.json)', '']
    (out / 'LISTEN.md').write_text('\n'.join(src))
    return max(row['delta_db'] for row in rows.values())


def paired_levels(records):
    group = defaultdict(dict)
    for key, row in records.items():
        v, car, seed, scene = Path(key).parts
        group[(car, seed, scene)][v] = row['rms_dbfs']
    pairs = defaultdict(list)
    for (car, seed, scene), levels in group.items():
        for name in ['source', 'candidate']:
            if name in levels and 'baseline' in levels:
                pairs[f'{name}/{car}/{scene}'].append(levels[name] - levels['baseline'])
    return {name: {'n': len(items), 'median': np.median(items), 'min': min(items), 'max': max(items)}
            for name, items in sorted(pairs.items())}


def check_start_controls(raw, records):
    checks = {}
    for key, tap in records.items():
        if Path(key).name != 'start_tap.wav':
            continue
        held = str(Path(key).with_name('start_held.wav'))
        if held not in records:
            continue
        run = tap['run_frame']
        _, a = read_wav(raw / key)
        _, b = read_wav(raw / held)
        before = np.max(abs(a[:run] - b[:run]))
        after = db(np.mean((a[run:] - b[run:]) ** 2))
        if before > 0 or after < -90:
            raise ValueError(f'unexpected gated tap/held response at {key}')
        checks[str(Path(key).parent)] = {'max_difference_before_run': before,
                                       'tap_minus_held_after_run_rms_dbfs': after}
    return checks


def source_checksums(records):
    """Count identical PCM WAVs at matching drives. A digest compares the complete file."""
    checks = defaultdict(list)
    for key, row in records.items():
        variant, car, seed, scene = Path(key).parts
        if variant != 'source':
            continue
        final = records.get(f'candidate/{car}/{seed}/{scene}')
        if final:
            checks[f'{car}/{scene}'].append(row['sha256'] == final['sha256'])
    return {key: {'identical': sum(matches), 'tested': len(matches)}
            for key, matches in sorted(checks.items())}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('raw', type=Path, help='raw render directory (variant/profile/seed/scenario.wav)')
    parser.add_argument('output', type=Path, help='review directory to receive metrics, map and trials')
    parser.add_argument('--phone-seed', type=int, default=2106)
    parser.add_argument('--drive-manifest', type=Path, help='use published Drive links in LISTEN.md')
    args = parser.parse_args()
    records = {}
    controls = {}
    for manifest_path in sorted(args.raw.glob('*/manifest_*.json')):
        manifest = json.loads(manifest_path.read_text())
        for entry in manifest['records']:
            key = entry['path']
            car = entry['profile_id']
            if car not in PROFILES:
                continue
            path = args.raw / key
            rate, pcm = read_wav(path)
            checksum = sha256(path)
            if checksum != entry['sha256'] or len(pcm) != entry['frames'] or rate != manifest['sample_rate']:
                raise ValueError(f'render differs from its manifest: {path}')
            # compare actual commands and game-phase boundaries for every variant
            trial = (car, entry['seed'], entry['scenario'])
            trace = (entry['segments'], entry['phase_frames'], len(pcm), pcm.shape[1], rate)
            if controls.setdefault(trial, trace) != trace:
                raise ValueError(f'unequal controls for {trial}')
            profile = manifest['profiles'][car]
            mono = pcm.mean(axis=1)
            events = profile['cylinders'] / 2
            row = {'rate': rate, 'channels': pcm.shape[1], 'frames': len(pcm),
                   'sha256': checksum, 'rms_dbfs': db(np.mean(pcm**2)),
                   'sample_peak': np.max(abs(pcm)), 'peak_sample_step': np.max(abs(np.diff(pcm, axis=0)))}
            if entry['phase_frames']:
                row['run_frame'] = entry['phase_frames']['RUNNING']
                crank_frame = entry['phase_frames']['CRANKING']
                row['off_peak'] = np.max(abs(pcm[:crank_frame]))
                if row['off_peak'] != 0:
                    raise ValueError(f'nonzero samples before start: {path}')
                row['phase_boundary_step'] = {name: np.max(abs(pcm[i] - pcm[i - 1]))
                                              for name, i in entry['phase_frames'].items() if i > 0}
            if path.stem == 'idle':
                row.update(idle_metrics(mono, rate, profile['idle_rpm'], events))
            elif path.stem == 'start_tap':
                row.update(crank_metrics(mono, rate))
            elif path.stem == 'sweep_high':
                plateau_rpm = entry['segments'][-1]['rpm']
                if plateau_rpm[0] != plateau_rpm[1]:
                    raise ValueError(f'expected a steady final plateau in {key}')
                row['plateau_rpm'] = plateau_rpm[1]
                row.update(high_metrics(mono[-rate:], rate, plateau_rpm[1] * events / 60))
            records[key] = row
    delta = publish_phone(args.raw, args.output, args.phone_seed, args.drive_manifest)
    write_json(args.output / 'metrics.json', {
        'versions': {'numpy': np.__version__, 'scipy': scipy.__version__, 'script_sha256': sha256(Path(__file__))},
        'method': {
            'level': 'Raw full trace RMS over both stereo channels, dBFS. Pressure metrics use stereo mean.',
            'r_cycle': 'Idle 1–6 s. Causal 2nd-order Butterworth bandpass 25–2000 Hz, resample_poly to 8 kHz. '
                       'Peak Pearson correlation at lags within 10% of a 720-degree engine cycle.',
            'firing_lock': 'Idle 1–6 s. 2nd-order 150–400 Hz Butterworth bandpass, Hilbert amplitude. '
                           'Welch Hann 1 s, 50% overlap, fraction of 2–200 Hz modulation power within ±5% of '
                           'firing rate or its second harmonic. Nominal profile idle RPM.',
            'high': 'Last second of the high plateau, Hann 0.20 s/0.10 s hop. Power in ±(6 Hz + 2% of '
                    'harmonic frequency) of firing harmonics 1..10, divided by power in [0.5,10.5] f0. '
                    'Pinned plateau RPM. No pooling with sweeps or interpretation as a quality score.',
            'start': 'Tap at 0.50 s. CRANK 0.55–1.08 s, CATCH 1.12–1.45 s, RUN 2.0–2.6 s. Ungated '
                     'K-level on mono. Tonal share sums power in 700–5000 Hz bins at least 10 dB over '
                     '±250 Hz frequency median, 40 ms Hann frames and 20 ms hop; divided by total band power.',
            'comparability': 'New renders and an independent implementation of the definitions in v4/v5/v6. '
                             'Exact earlier unpublished estimator settings and seeds may differ. '
                             'The original JSON and its references are historical controls.',
            'phone_delta_db': delta,
            'source_stage': 'Compare raw/source against raw/baseline for the excitation-only intervention. '
                            'The candidate also changes startup and band-limits the turbo. '
                            'source_vs_final_wav records actual agreement by scenario and seed count.',
        }, 'paired_full_trace_rms_delta_db': paired_levels(records),
        'source_vs_final_wav': source_checksums(records),
        'tap_held_controls': check_start_controls(args.raw, records), 'raw_files': records})
    print(f'{len(records)} measured WAVs; maximum decoded A/B mismatch {delta:.5f} dB')


if __name__ == '__main__':
    main()
