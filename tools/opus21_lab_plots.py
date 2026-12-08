"""OPUS Engine System 2.1 - charts for the lab analysis (imported by opus21_lab_analyze.py --plots).

Static PNG for the report (light surface). Palette: the validated categorical order (validate_palette.js:
all checks pass; two slots sit under 3:1 contrast, so every line is direct-labelled). One y-axis per panel;
quantities of different units go into stacked panels sharing the time axis.
"""
import os

import numpy as np

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

A = "#257de0"     # OPUS 2.0 as the panel plays it
B = "#f47230"     # 2.1 dynamics, 2.0 acoustics
C = "#00b894"     # 2.1 complete
INK = "#191919"
INK2 = "#666666"
GRID = "#e6e6e6"

plt.rcParams.update({
    "font.size": 9, "axes.edgecolor": GRID, "axes.labelcolor": INK2, "xtick.color": INK2, "ytick.color": INK2,
    "axes.grid": True, "grid.color": GRID, "grid.linewidth": 0.6, "axes.spines.top": False,
    "axes.spines.right": False, "axes.titlesize": 9.5, "axes.titleweight": "bold", "axes.titlecolor": INK,
    "axes.titlelocation": "left", "legend.frameon": False, "lines.linewidth": 1.6, "savefig.dpi": 140,
    "figure.facecolor": "white", "axes.facecolor": "white",
})


def _csv(runs, car, sc, var, seed="s1"):
    from opus21_lab_analyze import read_csv
    key = "%s__%s__%s__%s" % (car, sc, var.replace("-rigid", ""), seed) + ("__rigid" if var.endswith("-rigid") else "")
    r = runs.get(key)
    return read_csv(r["csv"]) if r else None


def _label_end(ax, x, y, text, color, dy=0):
    ax.annotate(text, (x[-1], y[-1]), xytext=(4, dy), textcoords="offset points", color=INK, fontsize=8,
                va="center", ha="left")
    ax.plot([x[-1]], [y[-1]], "o", ms=4, color=color)


def revs_overview(runs, out, car):
    scen = [("start_gas", "Start, throttle held from mid-crank"), ("blips", "Standstill blips (0.12 / 0.3 / 0.6 / 1.8 s)"),
            ("pull", "Full-throttle pull through the gears, lift at 7 s"), ("lift", "Lift-off and re-apply"),
            ("limiter_gear", "Limiter in 2nd (road speed held)"), ("regrip", "Power slide in 2nd, regrip at constant gas"),
            ("drift", "Drift: handbrake entry, direction changes")]
    fig, axes = plt.subplots(len(scen), 1, figsize=(8.6, 2.0 * len(scen)), constrained_layout=True)
    for ax, (sc, title) in zip(axes, scen):
        a = _csv(runs, car, sc, "A")
        c = _csv(runs, car, sc, "C")
        if a is None or c is None:
            ax.set_visible(False)
            continue
        ax.plot(a["t"], a["rpm_audio"], color=A, label="A  OPUS 2.0 (QA synth revs)")
        ax.plot(c["t"], c["rpm_audio"], color=C, label="2.1  powertrain revs (B = C)")
        _label_end(ax, a["t"], a["rpm_audio"], "A", A)
        _label_end(ax, c["t"], c["rpm_audio"], "2.1", C)
        ax.set_title(title)
        ax.set_ylabel("rpm")
        ax.set_xlim(0, max(a["t"][-1], c["t"][-1]) + 0.45)
    axes[0].legend(loc="upper left", ncol=2, fontsize=8)
    axes[-1].set_xlabel("time (s)")
    fig.suptitle("%s - revs the listener hears: OPUS 2.0 vs 2.1 dynamics (seed 1)" % car.upper(), x=0.01,
                 ha="left", fontsize=11, fontweight="bold", color=INK)
    p = os.path.join(out, "revs_%s.png" % car)
    fig.savefig(p)
    plt.close(fig)
    return p


def regrip(runs, out, car):
    t = _csv(runs, car, "regrip", "C")
    r = _csv(runs, car, "regrip", "C-rigid")
    o = _csv(runs, car, "regrip_clutch_open", "C")
    if t is None:
        return None
    fig, axes = plt.subplots(3, 1, figsize=(8.6, 7.0), sharex=True, constrained_layout=True)
    lines = [(t, "compliant shaft", C), (r, "rigid shaft (torsion off)", A), (o, "clutch held open (control)", B)]
    for d, name, col in lines:
        if d is None:
            continue
        axes[0].plot(d["t"], d["pt_rpm"], color=col, label=name)
        axes[2].plot(d["t"], d["pt_t_clutch"], color=col, label=name)
    axes[0].plot(t["t"], t["pt_rpm_road"], color=INK2, lw=1.0, ls="--", label="road revs in 2nd")
    axes[1].plot(t["t"], 1.0 - t["rear_traction"], color=INK2, lw=1.2, label="1 - rear traction (drive model)")
    axes[1].plot(t["t"], t["pt_slip"], color=C, label="rear wheel slip (powertrain)")
    for ax in axes:
        ax.axvspan(3.0, 5.0, color="#f3f3f3", zorder=0, lw=0)
    axes[0].set_title("Crank speed")
    axes[0].set_ylabel("rpm")
    axes[1].set_title("Rear tyres: the drive model's traction loss and the wheel slip it allows")
    axes[1].set_ylabel("ratio")
    axes[2].set_title("Torque through the clutch")
    axes[2].set_ylabel("N m")
    axes[2].set_xlabel("time (s)   (grey: steering input of the power slide; throttle 0.85 and 2nd gear throughout)")
    for ax, where in zip(axes, ("center right", "upper left", "center right")):
        ax.legend(loc=where, fontsize=8)
    lo = 2.5
    hi = t["t"][-1]
    axes[0].set_xlim(lo, hi)
    m = (t["t"] > lo)
    ymin = min(np.min(t["pt_rpm"][m]), np.min(t["pt_rpm_road"][m])) - 300
    axes[0].set_ylim(ymin, None)
    fig.suptitle("%s - regrip at constant throttle and gear, with the controls" % car.upper(), x=0.01, ha="left",
                 fontsize=11, fontweight="bold", color=INK)
    p = os.path.join(out, "regrip_%s.png" % car)
    fig.savefig(p)
    plt.close(fig)
    return p


def shift_drops(res, out, cars):
    fig, axes = plt.subplots(1, len(cars), figsize=(8.6, 3.2), constrained_layout=True, sharey=False)
    for ax, car in zip(np.atleast_1d(axes), cars):
        rows = []
        for var, col, dy in (("A", A, 0.12), ("C", C, -0.12)):
            m = res.get("%s__pull__%s__s1" % (car, var), {})
            for k, s in enumerate(m.get("upshifts", [])):
                y = s["gear"] + dy
                ax.plot([s["post"], s["pre"]], [y, y], color=col, lw=2.0, solid_capstyle="round")
                ax.plot([s["post"]], [y], "o", color=col, ms=5)
                rows.append(s)
        ax.set_title(car.upper())
        ax.set_xlabel("rpm before -> lowest after the upshift")
        ax.set_ylabel("upshift into gear")
        ax.invert_yaxis()
    ax0 = np.atleast_1d(axes)[0]
    ax0.plot([], [], color=A, lw=2, label="A  OPUS 2.0")
    ax0.plot([], [], color=C, lw=2, label="2.1 (B = C)")
    ax0.legend(loc="lower left", fontsize=8)
    fig.suptitle("Upshift drops in the full-throttle pull (dot = revs after the shift)", x=0.01, ha="left",
                 fontsize=11, fontweight="bold", color=INK)
    p = os.path.join(out, "shift_drops.png")
    fig.savefig(p)
    plt.close(fig)
    return p


def limiter(runs, out, cars):
    fig, axes = plt.subplots(len(cars), 2, figsize=(8.6, 2.4 * len(cars)), constrained_layout=True)
    for i, car in enumerate(cars):
        for j, (sc, title) in enumerate((("limiter_free", "free rev (standstill)"), ("limiter_gear", "2nd gear held (A: QA synth picks its own gear)"))):
            ax = axes[i][j]
            for var, col, name in (("A", A, "A"), ("C", C, "2.1")):
                d = _csv(runs, car, sc, var)
                if d is None:
                    continue
                w = (d["t"] > (1.0 if sc == "limiter_free" else 2.5)) & (d["t"] < (2.0 if sc == "limiter_free" else 4.5))
                ax.plot(d["t"][w], d["rpm_audio"][w], color=col, label=name)
                _label_end(ax, d["t"][w], d["rpm_audio"][w], name, col)
            ax.set_title("%s - %s" % (car.upper(), title))
            ax.set_ylabel("rpm")
    axes[-1][0].set_xlabel("time (s)")
    axes[-1][1].set_xlabel("time (s)")
    fig.suptitle("Limiter: the revs at the cut (120 Hz control trace)", x=0.01, ha="left", fontsize=11,
                 fontweight="bold", color=INK)
    p = os.path.join(out, "limiter.png")
    fig.savefig(p)
    plt.close(fig)
    return p


def spectrogram(runs, out, car, sc="pull"):
    from opus21_lab_analyze import read_wav, RATE
    from scipy import signal
    fig, axes = plt.subplots(1, 3, figsize=(8.6, 3.4), constrained_layout=True, sharey=True)
    ims = []
    vmax = None
    data = []
    for var in ("A", "B", "C"):
        r = runs.get("%s__%s__%s__s1" % (car, sc, var))
        if r is None:
            data.append(None)
            continue
        x = read_wav(r["wav"]).mean(axis=1)
        f, t, s = signal.spectrogram(x, RATE, nperseg=1024, noverlap=768)
        sdb = 10 * np.log10(s + 1e-12)
        data.append((t, f, sdb))
        vmax = np.max(sdb) if vmax is None else max(vmax, np.max(sdb))
    for ax, var, d in zip(axes, ("A  OPUS 2.0", "B  2.1 dynamics", "C  2.1 complete"), data):
        if d is None:
            continue
        t, f, sdb = d
        ims.append(ax.pcolormesh(t, f, sdb, shading="auto", cmap="Blues", vmin=vmax - 70, vmax=vmax))
        ax.set_ylim(0, 4000)
        ax.set_title(var)
        ax.set_xlabel("time (s)")
        ax.grid(False)
    axes[0].set_ylabel("Hz")
    if ims:
        cb = fig.colorbar(ims[-1], ax=axes, shrink=0.85, pad=0.01)
        cb.set_label("dB (relative)")
    fig.suptitle("%s - %s: spectrogram (raw level, 70 dB range)" % (car.upper(), sc), x=0.01, ha="left",
                 fontsize=11, fontweight="bold", color=INK)
    p = os.path.join(out, "spectrogram_%s_%s.png" % (car, sc))
    fig.savefig(p)
    plt.close(fig)
    return p


def make(runs, res, out):
    cars = sorted({r["car"] for r in runs.values() if r["car"] in ("a86_kaiju", "a86_kitsune")})
    made = []
    for car in cars:
        made.append(revs_overview(runs, out, car))
        made.append(regrip(runs, out, car))
        made.append(spectrogram(runs, out, car, "pull"))
        made.append(spectrogram(runs, out, car, "start_idle"))
    made.append(shift_drops(res, out, cars))
    made.append(limiter(runs, out, cars))
    for p in made:
        if p:
            print("chart", p)
