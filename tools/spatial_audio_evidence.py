"""SPATIAL AUDIO 3.0 (#135 follow-up): measure Movie Maker captures of game/tests/spatial_capture.gd.

python3 tools/spatial_audio_evidence.py CAPTURE_DIR [CAPTURE_DIR ...] --out REPORT_DIR

Each CAPTURE_DIR holds frame.wav (Godot's real 3D mix: 48 kHz stereo) and segments.json. Per segment, from
0.35 s after its start to its end (fades and the ring settle excluded):
  lufs     EBU R128 integrated loudness (FFmpeg) of the stereo mix
  lr_db    left / right RMS balance (+ = left louder)
  bands    shares of the 20 Hz - 11 kHz power: bass 20-150, body 150-500, mid 500-2k, bright 2-6k, top 6-11k
  centroid spectral centroid (Hz)
Per event boundary (LEGACY <-> SPATIAL, camera cut), against the steady levels before (t-0.6..t-0.1 s) and after
(t+0.45..t+0.95 s): dip_db = lowest 50 ms RMS in t-0.05..t+0.45 below the quieter side (a hole in the crossfade),
bump_db = highest above the louder side (a doubled overlap), click = the largest sample step there divided by the
99.9th percentile of the steady sample steps before (about 1 or below: no click), and any 10 ms window below
-60 dBFS (a dropout). The engine's own firing pulses make 10 ms steps of 3-8 dB in steady state; they are not used.
Whole capture: peak, samples at full scale (clipping), dropouts inside segments.
Writes REPORT_DIR/<capture>.json and REPORT_DIR/summary.md, and level-matched-free 24-bit FLAC excerpts are left
to the caller (the raw WAV is the master).
"""
import argparse
import json
import re
import subprocess
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import welch

BANDS = [("bass", 20, 150), ("body", 150, 500), ("mid", 500, 2000), ("bright", 2000, 6000), ("top", 6000, 11025)]
SETTLE = 0.35


def read(path):
    rate, data = wavfile.read(path)
    if data.dtype == np.int32:
        x = data.astype(np.float64) / 2147483648.0
    elif data.dtype == np.int16:
        x = data.astype(np.float64) / 32768.0
    else:
        x = data.astype(np.float64)
    return rate, x


def lufs(x, rate):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ac", "2", "-ar", str(rate), "-i", "pipe:0",
                        "-af", "ebur128", "-f", "null", "-"], input=x.astype("<f4").tobytes(), capture_output=True, check=True)
    return float(re.findall(rb"I:\s+(-?[\d.]+) LUFS", r.stderr)[-1])


def db(v):
    return float(20.0 * np.log10(max(v, 1e-12)))


def spectrum(mono, rate):
    f, p = welch(mono, rate, nperseg=4096)
    total = p[(f >= 20) & (f < 11025)].sum() or 1e-30
    bands = {name: round(float(p[(f >= lo) & (f < hi)].sum() / total), 4) for name, lo, hi in BANDS}
    sel = (f >= 20) & (f < 11025)
    centroid = float((f[sel] * p[sel]).sum() / max(p[sel].sum(), 1e-30))
    return bands, round(centroid, 1)


def windows_rms(x, rate, win=0.01):
    n = int(rate * win)
    m = (len(x) // n) * n
    w = x[:m].reshape(-1, n, x.shape[1]) if x.ndim == 2 else x[:m].reshape(-1, n)
    return np.sqrt((w ** 2).mean(axis=(1, 2) if x.ndim == 2 else 1))


def measure(cap: Path):
    info = json.loads((cap / "segments.json").read_text())
    rate, x = read(cap / "frame.wav")
    out = {"variant": info["variant"], "profile": info["profile"], "voice": info["voice"], "rate": rate,
           "emitters": info.get("emitters", ""), "seconds": round(len(x) / rate, 2),
           "peak_dbfs": round(db(np.abs(x).max()), 2), "full_scale_samples": int((np.abs(x) >= 0.999).sum()),
           "segments": [], "events": []}
    for s in info["segments"]:
        a = int((s["start"] + SETTLE) * rate)
        b = int(s["end"] * rate)
        seg = x[a:b]
        if len(seg) < rate * 0.3:
            continue
        mono = seg.mean(axis=1)
        bands, centroid = spectrum(mono, rate)
        l, r = np.sqrt((seg[:, 0] ** 2).mean()), np.sqrt((seg[:, 1] ** 2).mean())
        w = windows_rms(seg, rate)
        out["segments"].append({"name": s["name"], "output": s["output"], "camera": s["camera"],
                                "lufs": round(lufs(seg, rate), 2), "rms_dbfs": round(db(np.sqrt((seg ** 2).mean())), 2),
                                "lr_db": round(db(l) - db(r), 2), "bands": bands, "centroid": centroid,
                                "dropouts_10ms": int((w < 10 ** (-60 / 20)).sum())})
        if "event" in s:
            t = s["start"]

            def lvl(a0, a1):
                q = x[int(a0 * rate):int(a1 * rate)]
                return db(float(np.sqrt((q ** 2).mean())))
            pre, post = lvl(t - 0.6, t - 0.1), lvl(t + 0.45, t + 0.95)
            win = x[int((t - 0.05) * rate):int((t + 0.45) * rate)]
            env = 20 * np.log10(np.maximum(windows_rms(win, rate, 0.05), 1e-9))
            steady = np.abs(np.diff(x[int((t - 0.6) * rate):int((t - 0.1) * rate)], axis=0)).max(axis=1)
            ref = float(np.percentile(steady, 99.9)) or 1e-9
            click = float(np.abs(np.diff(win, axis=0)).max() / ref)
            w10 = windows_rms(win, rate)
            out["events"].append({"at": round(t, 3), "event": s["event"], "into": s["name"],
                                  "pre_db": round(pre, 2), "post_db": round(post, 2),
                                  "dip_db": round(float(env.min()) - min(pre, post), 2),
                                  "bump_db": round(float(env.max()) - max(pre, post), 2),
                                  "click": round(click, 2), "dropout": bool((w10 < 10 ** (-60 / 20)).any())})
    return out


def summary(results):
    lines = ["# SPATIAL AUDIO 3.0 — measured captures", "",
             "Godot Movie Maker, real 3D mix (AudioStreamPlayer3D + AudioListener3D), 48 kHz stereo. "
             "Same engine operating point (drive_tick 70 km/h, gas 0.55) in every steady segment.", ""]
    for r in results:
        seg = {s["name"]: s for s in r["segments"]}
        lines += [f"## {r['variant']} ({r['profile']}) · {r['voice']}", "",
                  f"emitters: {r['emitters']} · peak {r['peak_dbfs']} dBFS · full-scale samples {r['full_scale_samples']}", "",
                  "| segment | LUFS | ΔLUFS vs LEGACY | L/R dB | bass | body | mid | bright | top | centroid Hz | dropouts |",
                  "|---|---|---|---|---|---|---|---|---|---|---|"]
        ref = seg.get("LEGACY", {}).get("lufs", 0.0)
        for s in r["segments"]:
            b = s["bands"]
            lines.append(f"| {s['name']} | {s['lufs']} | {s['lufs'] - ref:+.2f} | {s['lr_db']:+.2f} | {b['bass']:.3f} | "
                         f"{b['body']:.3f} | {b['mid']:.3f} | {b['bright']:.3f} | {b['top']:.3f} | {s['centroid']:.0f} | "
                         f"{s['dropouts_10ms']} |")
        lines += ["", "| event | into | before dB | after dB | dip dB | bump dB | click | dropout |",
                  "|---|---|---|---|---|---|---|---|"]
        for e in r["events"]:
            lines.append(f"| {e['event']} @ {e['at']:.2f} s | {e['into']} | {e['pre_db']} | {e['post_db']} | "
                         f"{e['dip_db']:+.2f} | {e['bump_db']:+.2f} | {e['click']} | {e['dropout']} |")
        lines.append("")
    return "\n".join(lines) + "\n"


def matrix(results):
    """One row per capture: the checks the brief asks for, in numbers."""
    lines = ["| car · voice | CHASE−LEGACY LU | REAR−FRONT LU | L/R from LEFT / RIGHT dB | ENGINE solo FRONT−REAR dB | "
             "INTAKE solo FRONT−REAR dB | EXHAUST solo REAR−FRONT dB | centroid ENGINE / EXHAUST solo Hz | "
             "FAR−CHASE LU | switch dip worst dB | cut dip worst dB | clicks > 2 | dropouts | peak dBFS |",
             "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in results:
        g = {s["name"]: s for s in r["segments"]}
        if "SPATIAL LEFT" not in g:  # start captures: per-capture summary only
            continue

        def lu(n):
            return g[n]["lufs"] if n in g else float("nan")
        sw = [e["dip_db"] for e in r["events"] if "LEGACY" in e["event"] or "SPATIAL" in e["event"]]
        cut = [e["dip_db"] for e in r["events"] if e["event"] == "camera cut"]
        clicks = sum(1 for e in r["events"] if e["click"] > 2.0)
        drops = sum(s["dropouts_10ms"] for s in r["segments"] if not s["name"].startswith(("FLOOR", "SOLO")))
        eng = g.get("SOLO ENGINE CHASE", {}).get("centroid", float("nan"))
        exh = g.get("SOLO EXHAUST CHASE", {}).get("centroid", float("nan"))
        lines.append(f"| {r['variant']} · {r['voice']} | {lu('SPATIAL CHASE') - lu('LEGACY'):+.1f} | "
                     f"{lu('SPATIAL REAR') - lu('SPATIAL FRONT'):+.1f} | "
                     f"{g['SPATIAL LEFT']['lr_db']:+.1f} / {g['SPATIAL RIGHT']['lr_db']:+.1f} | "
                     f"{lu('SOLO ENGINE FRONT') - lu('SOLO ENGINE REAR'):+.1f} | "
                     f"{lu('SOLO INTAKE FRONT') - lu('SOLO INTAKE REAR'):+.1f} | "
                     f"{lu('SOLO EXHAUST REAR') - lu('SOLO EXHAUST FRONT'):+.1f} | {eng:.0f} / {exh:.0f} | "
                     f"{lu('SPATIAL FAR') - lu('SPATIAL CHASE'):+.1f} | {min(sw):+.2f} | {min(cut):+.2f} | {clicks} | "
                     f"{drops} | {r['peak_dbfs']} |")
    return "\n".join(lines) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("captures", nargs="+")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    results = []
    for c in args.captures:
        r = measure(Path(c))
        (out / f"{Path(c).name}.json").write_text(json.dumps(r, indent=1))
        results.append(r)
    (out / "summary.md").write_text(summary(results))
    (out / "matrix.md").write_text(matrix(results))
    print(matrix(results))


if __name__ == "__main__":
    main()
