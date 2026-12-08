#!/usr/bin/env python3
"""OPUS Engine System 2.1 - analysis of the opus21_lab.gd renders (WAV + per-tick CSV).

Usage: opus21_lab_analyze.py <lab_dir> <out_dir> [--plots]
Needs numpy and scipy (matplotlib for --plots). Writes <out_dir>/metrics.json and, with --plots, PNG charts and
<out_dir>/abc/ loudness-matched A/B/C WAVs (-23 LUFS integrated, BS.1770-4 K-weighting and gating).

Every number is measured on the renders; nothing here was listened to.
"""
import csv
import glob
import json
import math
import os
import sys
import wave

import numpy as np
from scipy import signal

RATE = 22050
TICK = 1.0 / 120.0


def read_wav(path):
    with wave.open(path) as w:
        b = w.readframes(w.getnframes())
    return np.frombuffer(b, dtype="<i2").reshape(-1, 2).astype(np.float64) / 32768.0


def write_wav(path, x):
    y = np.clip(np.round(x * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(y.tobytes())


def read_csv(path):
    with open(path) as f:
        rows = list(csv.reader(f))
    head = rows[0]
    data = np.array([[float(v) for v in r] for r in rows[1:]], dtype=np.float64)
    return {h: data[:, i] for i, h in enumerate(head)}


def _biquad(kind, f0, q, gain_db, fs):
    a = 10 ** (gain_db / 40.0)
    w0 = 2 * math.pi * f0 / fs
    al = math.sin(w0) / (2 * q)
    c = math.cos(w0)
    if kind == "shelf":
        b0 = a * ((a + 1) + (a - 1) * c + 2 * math.sqrt(a) * al)
        b1 = -2 * a * ((a - 1) + (a + 1) * c)
        b2 = a * ((a + 1) + (a - 1) * c - 2 * math.sqrt(a) * al)
        a0 = (a + 1) - (a - 1) * c + 2 * math.sqrt(a) * al
        a1 = 2 * ((a - 1) - (a + 1) * c)
        a2 = (a + 1) - (a - 1) * c - 2 * math.sqrt(a) * al
    else:
        b0 = (1 + c) / 2
        b1 = -(1 + c)
        b2 = (1 + c) / 2
        a0 = 1 + al
        a1 = -2 * c
        a2 = 1 - al
    return np.array([b0, b1, b2]) / a0, np.array([1.0, a1 / a0, a2 / a0])


def k_weight(x):
    b1, a1 = _biquad("shelf", 1681.97, 0.7072, 3.9998, RATE)
    b2, a2 = _biquad("hp", 38.135, 0.5003, 0.0, RATE)
    return signal.lfilter(b2, a2, signal.lfilter(b1, a1, x, axis=0), axis=0)


def lufs(x):
    """BS.1770-4 integrated loudness (400 ms blocks, 75 % overlap, -70 LUFS absolute, -10 LU relative gate)."""
    y = k_weight(x)
    n = int(0.4 * RATE)
    hop = n // 4
    if len(y) < n:
        return float("-inf")
    z = np.array([np.mean(np.sum(y[i:i + n] ** 2, axis=1)) for i in range(0, len(y) - n + 1, hop)])
    lk = -0.691 + 10 * np.log10(np.maximum(z, 1e-20))
    z1 = z[lk > -70]
    if len(z1) == 0:
        return float("-inf")
    rel = -0.691 + 10 * np.log10(np.mean(z1)) - 10
    z2 = z[lk > rel]
    return float(-0.691 + 10 * np.log10(np.mean(z2)))


def short_lufs(x, win=0.4):
    y = k_weight(x)
    n = int(win * RATE)
    hop = int(TICK * RATE * 6)
    t, v = [], []
    for i in range(0, len(y) - n + 1, hop):
        t.append((i + n / 2) / RATE)
        v.append(-0.691 + 10 * np.log10(max(np.mean(np.sum(y[i:i + n] ** 2, axis=1)), 1e-20)))
    return np.array(t), np.array(v)


# ---------------------------------------------------------------- dynamics metrics (from the 120 Hz CSV)

def upshifts(c, rpm_key="rpm_audio"):
    """Each upshift: revs before / after, 10-90 % fall time of the drop (s), time from the gear change to the
    lowest revs. A drop is measured on the audio revs the listener hears."""
    t, g, r = c["t"], c["gear"], c[rpm_key]
    out = []
    for i in np.nonzero(np.diff(g) > 0.5)[0] + 1:
        if t[i] < 0.3:
            continue
        a = np.searchsorted(t, t[i] - 0.35)
        b = np.searchsorted(t, t[i] + 0.9)
        pre_i = a + int(np.argmax(r[a:i + 1]))
        post_i = i + int(np.argmin(r[i:b]))
        pre, post = r[pre_i], r[post_i]
        drop = pre - post
        if drop < 50:
            out.append({"t": float(t[i]), "gear": int(g[i]), "pre": float(pre), "post": float(post),
                        "fall_s": 0.0})
            continue
        seg = r[pre_i:post_i + 1]
        hi = pre - 0.1 * drop
        lo = post + 0.1 * drop
        i10 = int(np.argmax(seg < hi))
        i90 = int(np.argmax(seg < lo))
        out.append({"t": float(t[i]), "gear": int(g[i]), "pre": float(pre), "post": float(post),
                    "fall_s": float((i90 - i10) * TICK), "to_min_s": float(t[post_i] - t[i])})
    return out


def limiter(c, rpm_key="rpm_audio", t0=None, t1=None):
    """Limiter bounce: dominant frequency of the revs around the limiter (FFT of the detrended 120 Hz revs)
    and the swing (p5-p95)."""
    t, r = c["t"], c[rpm_key]
    top = np.max(r)
    m = r > top - 700
    if t0 is not None:
        m &= (t >= t0) & (t <= t1)
    idx = np.nonzero(m)[0]
    if len(idx) < 60:
        return {}
    a, b = idx[0] + 12, idx[-1]
    seg = r[a:b]
    if len(seg) < 48:
        return {}
    seg = seg - np.polyval(np.polyfit(np.arange(len(seg)), seg, 1), np.arange(len(seg)))
    win = np.hanning(len(seg))
    sp = np.abs(np.fft.rfft(seg * win, n=8192))
    f = np.fft.rfftfreq(8192, TICK)
    k = (f > 1.0) & (f < 55.0)
    fpk = float(f[k][np.argmax(sp[k])])
    return {"freq_hz": fpk, "swing_rpm": float(np.percentile(r[a:b], 95) - np.percentile(r[a:b], 5)),
            "top_rpm": float(top), "mean_rpm": float(np.mean(r[a:b])), "window_s": float((b - a) * TICK)}


def start(c, idle_rpm, rpm_key="rpm_audio"):
    t, r, ph = c["t"], c[rpm_key], c["phase"]
    run = t[np.argmax(ph >= 3)] if np.any(ph >= 3) else None
    cat = t[np.argmax(ph >= 2)] if np.any(ph >= 2) else None
    after = t >= (cat if cat is not None else 0)
    peak_i = int(np.argmax(np.where(after, r, 0)))
    settle = None
    band = 0.06 * idle_rpm
    for i in range(peak_i, len(t)):
        j = np.searchsorted(t, t[i] + 0.5)
        if j < len(t) and np.all(np.abs(r[i:j] - idle_rpm) < band):
            settle = float(t[i])
            break
    crank = r[(ph == 1)]
    tail = r[t > t[-1] - 1.5]
    return {"crank_rpm_mean": float(np.mean(crank)) if len(crank) else None,
            "flare_rpm": float(r[peak_i]), "flare_t": float(t[peak_i]),
            "settle_t": settle, "catch_t": cat, "run_t": run,
            "idle_mean": float(np.mean(tail)), "idle_sd": float(np.std(tail))}


def blips(c, rpm_key="rpm_audio"):
    """Each throttle pulse at standstill: peak revs, the rise and fall rates (rpm/s, 10-90 %)."""
    t, r, g = c["t"], c[rpm_key], c["gas"]
    on = np.nonzero(np.diff((g > 0.5).astype(int)) == 1)[0] + 1
    off = np.nonzero(np.diff((g > 0.5).astype(int)) == -1)[0] + 1
    base = float(np.median(r[t < 0.5]))
    out = []
    for a in on:
        b = off[off > a][0] if np.any(off > a) else len(t) - 1
        e = np.searchsorted(t, t[b] + 1.2)
        pk = a + int(np.argmax(r[a:e]))
        rise = (r[pk] - r[a]) / max(t[pk] - t[a], TICK)
        tail = r[pk:e]
        lo_i = pk + int(np.argmax(tail < base + 0.1 * (r[pk] - base))) if np.any(tail < base + 0.1 * (r[pk] - base)) else e
        fall = (r[pk] - r[lo_i]) / max(t[lo_i] - t[pk], TICK)
        out.append({"gas_s": float(t[b] - t[a]), "peak": float(r[pk]), "peak_after_lift_s": float(t[pk] - t[b]),
                    "rise_rpm_s": float(rise), "fall_rpm_s": float(fall)})
    return out


def regrip(c):
    """Rear regrip at constant throttle and gear (the last slip -> grip transition after 3 s): the crank's fall
    from the slide back to the road revs over [regrip - 0.6 s, regrip + 0.5 s], the undershoot below the road
    revs, the shuffle (crossings of the road revs, 15 rpm hysteresis, in the next second) and its decay."""
    if np.all(np.isnan(c["pt_grip"])):
        return {}
    t, r, road, gr = c["t"], c["pt_rpm"], c["pt_rpm_road"], c["pt_grip"]
    ev = [i for i in np.nonzero(np.diff(gr) > 0.5)[0] + 1 if t[i] > 3.0]
    if not ev:
        return {"events": 0}
    i = ev[-1]
    a = max(0, i - 72)
    b = min(len(t), i + 60)
    d = r - road
    j = min(len(t), i + 120)
    last, cross, peaks = 0.0, 0, []
    for k in range(i, j):
        if abs(d[k]) > 15:
            if last != 0 and np.sign(d[k]) != last:
                cross += 1
            last = np.sign(d[k])
    seg = np.abs(d[i:j])
    pk = [seg[k] for k in range(1, len(seg) - 1) if seg[k] >= seg[k - 1] and seg[k] > seg[k + 1] and seg[k] > 15]
    decay = None
    if len(pk) >= 2 and pk[0] > 0:
        e = np.nonzero(seg < pk[0] / math.e)[0]
        e = [k for k in e if k > np.argmax(seg)]
        decay = float(e[0] * TICK) if e else None
    return {"events": len(ev), "t": float(t[i]), "rpm_before": float(np.max(r[a:i])),
            "drop_rpm": float(np.max(r[a:i]) - np.min(r[a:b])), "undershoot_rpm": float(max(0.0, -np.min(d[i:b]))),
            "crossings_1s": int(cross), "decay_s": decay,
            "t_clutch_max": float(np.nanmax(np.abs(c["pt_t_clutch"][i:j])))}


def clutch_open_control(c, t_open=2.5):
    """Control: after the clutch opens, no driveline torque may reach the crank; the wheel-attributed crank
    acceleration is t_clutch / J_e = 0 and the crank revs must not correlate with the wheel speed."""
    t = c["t"]
    m = t > t_open + 0.3
    tc = np.abs(c["pt_t_clutch"][m])
    dw = np.diff(c["pt_w_wheel"][m])
    dr = np.diff(c["pt_rpm"][m])
    corr = float(np.corrcoef(dw, dr)[0, 1]) if np.std(dw) > 0 and np.std(dr) > 0 else 0.0
    return {"t_clutch_max_nm": float(np.max(tc)), "corr_dwheel_drpm": corr,
            "wheel_rpm_swing": float(np.ptp(c["pt_w_wheel"][m]) * 60 / (2 * math.pi)),
            "crank_regrips_seen": int(c["pt_regrips"][-1] - c["pt_regrips"][np.argmax(m)])}


# ---------------------------------------------------------------- acoustic metrics (from the WAV)

def centroid(x, t0, t1):
    m = x.mean(axis=1)[int(t0 * RATE):int(t1 * RATE)]
    f, p = signal.welch(m, RATE, nperseg=2048)
    return float(np.sum(f * p) / np.sum(p))


def band_db(x, lo, hi, t0, t1):
    m = x.mean(axis=1)[int(t0 * RATE):int(t1 * RATE)]
    y = signal.sosfilt(signal.butter(4, [lo, hi], "band", fs=RATE, output="sos"), m)
    return float(10 * np.log10(np.mean(y ** 2) + 1e-20))


def transients(x, thr_db=9.0):
    """Short events standing out of the running level by thr_db (pops, clunks): count."""
    m = x.mean(axis=1)
    hp = signal.sosfilt(signal.butter(2, 300, "high", fs=RATE, output="sos"), m)
    e = signal.sosfilt(signal.butter(1, 200, fs=RATE, output="sos"), hp ** 2)
    slow = signal.sosfilt(signal.butter(1, 4, fs=RATE, output="sos"), hp ** 2)
    r = 10 * np.log10((e + 1e-12) / (slow + 1e-12))
    on = np.nonzero(np.diff((r > thr_db).astype(int)) == 1)[0]
    return int(len(on))


PT_COLS = ("pt_rpm", "pt_throttle", "pt_pm", "pt_t_clutch", "pt_twist", "pt_grip", "pt_shift", "gear")


def same_mechanics(runs):
    """B and C of the same car / scenario / seed must have identical powertrain traces (the acoustic changes
    never feed back into the mechanics): the dynamics and the acoustics are measured independently."""
    out = {"pairs": 0, "identical": 0, "differ": []}
    for stem, r in runs.items():
        if r["variant"] != "B":
            continue
        c_stem = stem.replace("__B__", "__C__")
        if c_stem not in runs:
            continue
        b = read_csv(r["csv"])
        c = read_csv(runs[c_stem]["csv"])
        out["pairs"] += 1
        ok = all(np.array_equal(b[k], c[k], equal_nan=True) for k in PT_COLS if k in b)
        if ok:
            out["identical"] += 1
        else:
            out["differ"].append(stem)
    return out


def export_abc(runs, res, out, target=-20.0):
    """Loudness-matched listening files: every variant of a car / scenario / seed 1 at the same integrated
    loudness (target LUFS; all three lowered together if one would peak over -1 dBFS), and one A|B|C file with
    0.6 s of silence between them. Raw renders stay untouched."""
    os.makedirs(out, exist_ok=True)
    groups = {}
    for stem, r in runs.items():
        if r["seed"] != "s1" or r["variant"] not in ("A", "B", "C"):
            continue
        groups.setdefault((r["car"], r["scenario"]), {})[r["variant"]] = r
    for (car, sc), g in sorted(groups.items()):
        if len(g) < 3:
            continue
        xs = {v: read_wav(g[v]["wav"]) for v in ("A", "B", "C")}
        gains = {v: 10 ** ((target - lufs(x)) / 20.0) for v, x in xs.items()}
        head = min(10 ** (-1 / 20) / max(np.max(np.abs(xs[v])) * gains[v], 1e-9) for v in xs)
        trim = min(1.0, head)
        gap = np.zeros((int(0.6 * RATE), 2))
        parts = []
        for v in ("A", "B", "C"):
            y = xs[v] * gains[v] * trim
            write_wav(os.path.join(out, "%s__%s__%s.wav" % (car, sc, v)), y)
            parts += [y, gap]
            res["%s__%s__%s__s1" % (car, sc, v)]["abc_gain_db"] = float(20 * np.log10(gains[v] * trim))
        write_wav(os.path.join(out, "%s__%s__ABC.wav" % (car, sc)), np.concatenate(parts[:-1]))
    with open(os.path.join(os.path.dirname(out), "metrics.json"), "w") as f:
        json.dump(res, f, indent=1, sort_keys=True)


def main():
    lab, out = sys.argv[1], sys.argv[2]
    plots = "--plots" in sys.argv
    os.makedirs(out, exist_ok=True)
    runs = {}
    for w in sorted(glob.glob(os.path.join(lab, "*.wav"))):
        stem = os.path.basename(w)[:-4]
        p = stem.split("__")
        car, sc, var, seed = p[0], p[1], p[2], p[3]
        rigid = len(p) > 4
        runs[stem] = {"car": car, "scenario": sc, "variant": var + ("-rigid" if rigid else ""), "seed": seed,
                      "wav": w, "csv": w[:-4] + ".csv"}
    res = {}
    for stem, r in runs.items():
        x = read_wav(r["wav"])
        c = read_csv(r["csv"])
        m = {"car": r["car"], "scenario": r["scenario"], "variant": r["variant"], "seed": r["seed"],
             "finite": bool(np.all(np.isfinite(x))), "peak_dbfs": float(20 * np.log10(np.max(np.abs(x)) + 1e-12)),
             "lufs": lufs(x), "clip_samples": int(np.sum(np.abs(x) >= 0.9999)),
             "centroid_hz": centroid(x, 0.5, len(x) / RATE - 0.2), "transients": transients(x)}
        sc = r["scenario"]
        dyn = not np.all(np.isnan(c["pt_rpm"]))
        if sc in ("pull", "lift", "drift"):
            m["upshifts"] = upshifts(c)
        if sc in ("limiter_free", "limiter_gear"):
            m["limiter"] = limiter(c)
        if sc.startswith("start"):
            idle = float(np.median(c["rpm_audio"][c["t"] > c["t"][-1] - 1.0])) if sc == "start_idle" else None
            m["start"] = start(c, idle if idle else 900.0)
        if sc == "blips":
            m["blips"] = blips(c)
        if dyn and sc == "regrip":
            m["regrip"] = regrip(c)
        if dyn and sc == "regrip_clutch_open":
            m["regrip"] = regrip(c)
            m["control"] = clutch_open_control(c)
        if sc == "start_idle":
            m["idle_band_db"] = {k: band_db(x, lo, hi, 3.0, 5.0) for k, (lo, hi) in
                                 {"40_160": (40, 160), "160_640": (160, 640), "640_2560": (640, 2560),
                                  "2560_8000": (2560, 8000)}.items()}
            st = short_lufs(x[int(3.0 * RATE):])[1]
            m["idle_level_sd_lu"] = float(np.std(st))
        if dyn:
            m["clunks"] = int(c["pt_clunks"][-1])
            m["regrips"] = int(c["pt_regrips"][-1])
            m["cuts"] = int(c["pt_cuts"][-1])
        res[stem] = m
    res["_checks"] = same_mechanics(runs)
    with open(os.path.join(out, "metrics.json"), "w") as f:
        json.dump(res, f, indent=1, sort_keys=True)
    if plots:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import opus21_lab_plots
        opus21_lab_plots.make(runs, res, out)
        export_abc(runs, res, os.path.join(out, "abc"))
    print("analysed", len(res))


if __name__ == "__main__":
    main()
