"""OPUS HYBRID (#135 follow-up): band balance per operating window and level-matched A/B/C listening files.

python3 tools/opus_hybrid_evidence.py RAW_DIR OUT_DIR [--report-only]

RAW_DIR is the OUT_DIR of game/tests/opus_hybrid_audition.gd. Every measurement uses the same telemetry for
A (STOCK + DYNAMICS), B (NITRO HYBRID + DYNAMICS), C (OPUS HYBRID + DYNAMICS) and R (OPUS 2.0 + DYNAMICS,
reference). Bands are shares of the 20 Hz - 11 kHz power of the mono mix:
  bass 20-150 Hz, body 150-500, mid 500-2000, bright 2-6 kHz (metallic / whine region), top 6-11 kHz.
tonal = share of the 1.5-8 kHz power in narrow peaks >= 10 dB over the local median floor (whine / screaming).
Level matching uses FFmpeg EBU R128 integrated loudness, one constant gain per clip, 0.4 s gaps.
"""
import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.ndimage import median_filter
from scipy.signal import welch

RATE = 22050
CARS = {"a86_kaiju": "KAIJU", "a86_kitsune": "KITSUNE", "blue": "RYU", "e30": "BMW-E30", "red": "LADA-13B"}
BANDS = [("bass", 20, 150), ("body", 150, 500), ("mid", 500, 2000), ("bright", 2000, 6000), ("top", 6000, 11025)]


def read(path):
    rate, data = wavfile.read(path)
    assert rate == RATE
    return data.astype(np.float64) / 32768.0


def loudness(samples):
    result = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ac", "2", "-ar", str(RATE),
                             "-i", "pipe:0", "-af", "ebur128", "-f", "null", "-"],
                            input=samples.astype("<f4").tobytes(), capture_output=True, check=True)
    return float(re.findall(rb"I:\s+(-?[\d.]+) LUFS", result.stderr)[-1])


def spectrum(mono):
    f, psd = welch(mono, RATE, nperseg=4096)
    return f, psd


def bands(mono):
    f, psd = spectrum(mono)
    total = psd[(f >= 20)].sum() + 1e-20
    out = {name: float(psd[(f >= a) & (f < b)].sum() / total) for name, a, b in BANDS}
    out["centroid_hz"] = float((f * psd).sum() / (psd.sum() + 1e-20))
    sel = (f >= 1500) & (f < 8000)
    db = 10 * np.log10(psd + 1e-20)
    floor = median_filter(db, size=31)
    peaks = sel & (db - floor >= 10.0)
    out["tonal"] = float(psd[peaks].sum() / (psd[sel].sum() + 1e-20))
    return out


def windows(log):
    """Operating windows from the drive log (rows at 120 Hz)."""
    t, rpm, load, pedal = log["time"], log["rpm"], log["load"], log["pedal"]
    idle = rpm[(t > 0.3) & (t < 1.5)].mean()
    limit = rpm.max()
    sel = {
        "idle": (t > 0.3) & (t < 1.5),
        "low": (pedal > 0.2) & (rpm > idle * 1.3) & (rpm < idle + 1900),
        "mid": (pedal > 0.2) & (rpm >= idle + 2200) & (rpm < 0.62 * limit),
        "high": (pedal > 0.5) & (rpm >= 0.82 * limit),
        "lift": (t > 10.8) & (pedal == 0),
    }
    return sel


def cut(audio, mask):
    idx = np.flatnonzero(mask)
    if idx.size == 0:
        return None
    parts = [audio[round(i * RATE / 120):round((i + 1) * RATE / 120)] for i in idx]
    return np.concatenate(parts)


def matched(out, files, gap=8820):
    signals = [read(p) for p in files]
    levels = [loudness(w) for w in signals]
    reference = min(-21.0, *(level + 20 * np.log10(.94 / np.abs(w).max()) for level, w in zip(levels, signals)))
    clips, notes = [], []
    for file, pcm, level in zip(files, signals, levels):
        gain = float(reference - level)
        buf = np.rint(np.clip(pcm * 10 ** (gain / 20), -1, 32767 / 32768) * 32768).astype("<i2")
        actual = loudness(buf.astype(float) / 32768)
        clips.extend((buf, np.zeros((gap, 2), np.int16)))
        notes.append({"source": Path(file).name, "seconds": round(len(buf) / RATE, 3), "gain_db": round(gain, 2),
                      "LUFS": actual})
    if out is not None:
        wavfile.write(out, RATE, np.concatenate(clips[:-1]))
    return notes


def startup_metrics(audio):
    """Crank (0.15-0.55 s), catch (0.62-0.95 s) and settled idle (1.4-1.95 s) of a STARTUP preview."""
    def seg(a, b):
        return audio[round(a * RATE):round(b * RATE)].mean(axis=1)
    out = {}
    rms = {}
    for name, a, b in [("crank", 0.15, 0.55), ("catch", 0.62, 0.95), ("idle", 1.4, 1.95)]:
        m = seg(a, b)
        rms[name] = 20 * np.log10(np.sqrt((m ** 2).mean()) + 1e-12)
        out[name] = bands(m)
    out["idle_over_crank_db"] = float(rms["idle"] - rms["crank"])
    out["catch_over_crank_db"] = float(rms["catch"] - rms["crank"])
    # Largest step of 20 ms RMS around the catch -> run boundary (0.85-1.15 s), in dB.
    m = audio.mean(axis=1)
    hop = round(0.02 * RATE)
    frames = [20 * np.log10(np.sqrt((m[i:i + hop] ** 2).mean()) + 1e-12)
              for i in range(round(0.85 * RATE), round(1.15 * RATE), hop)]
    out["boundary_max_step_db"] = float(np.max(np.abs(np.diff(frames))))
    return out


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("raw", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--report-only", action="store_true")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    report, order = {}, {}
    for key, name in CARS.items():
        log = np.genfromtxt(args.raw / f"{key}_A.csv", delimiter=",", names=True)
        sel = windows(log)
        car = {"windows_rpm": {w: [float(log["rpm"][m].min()), float(log["rpm"][m].max())] if m.any() else None
                               for w, m in sel.items()}}
        for v in "ABCR":
            audio = read(args.raw / f"{key}_{v}_drive.wav")
            car[v] = {}
            for w, m in sel.items():
                seg = cut(audio, m)
                if seg is not None and len(seg) > 4096:
                    car[v][w] = bands(seg.mean(axis=1))
            car[v]["peak"] = float(np.abs(audio).max())
        car["start_acoustic"] = {v: startup_metrics(read(args.raw / f"{key}_{v}_start_acoustic.wav")) for v in "BCR"}
        report[name] = car
        if not args.report_only:
            order[f"{name}_drive_ABC.wav"] = matched(args.output / f"{name}_drive_ABC.wav",
                                                     [args.raw / f"{key}_{v}_drive.wav" for v in "ABC"])
            order[f"{name}_start_ABC.wav"] = matched(args.output / f"{name}_start_ABC.wav",
                                                     [args.raw / f"{key}_{v}_start_acoustic.wav" for v in "ABC"])
            order[f"{name}_start_OPUS20_vs_C.wav"] = matched(
                args.output / f"{name}_start_OPUS20_vs_C.wav",
                [args.raw / f"{key}_R_start_acoustic.wav", args.raw / f"{key}_C_start_acoustic.wav"])
            order[f"{name}_full_cycle_B_C.wav"] = matched(args.output / f"{name}_full_cycle_B_C.wav",
                                                          [args.raw / f"{key}_{v}_cycle.wav" for v in "BC"])
    (args.output / "opus-hybrid-metrics.json").write_text(json.dumps(report, indent=1) + "\n")
    if not args.report_only:
        (args.output / "listening-order.json").write_text(json.dumps(order, indent=1) + "\n")
        hashes = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(args.raw.glob("*.wav"))}
        (args.output / "raw-sha256.json").write_text(json.dumps(hashes, indent=1) + "\n")


if __name__ == "__main__":
    main()
