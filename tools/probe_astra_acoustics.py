#!/usr/bin/env python3
"""Probe the real exhaust filters, shapers and turbo in a disposable Godot project."""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

import numpy as np
import scipy
from scipy.signal import resample

ROOT = Path(__file__).resolve().parents[1]
RATE = 22050
PRESSURE = 1e-5
REVIEW = ROOT / "docs/review/issue-109/03_engine_synth/astra"
SYNTH = ROOT / "game/scripts/audio"
SCENARIOS = {"kitsune": [1000, 6000], "kaiju": [900, 6000]}


def insert(source, line_start, extra, *, before=False):
    """Require a unique tap point. A refactor must update or remove the probe."""
    matches = [line for line in source.splitlines() if line.startswith(line_start)]
    if len(matches) != 1:
        raise ValueError(f"Expected one {line_start!r} tap, found {len(matches)}")
    line = matches[0]
    replacement = extra + "\n" + line if before else line + "\n" + extra
    return source.replace(line + "\n", replacement + "\n", 1)


def instrument(source):
    source = "\n".join(line for line in source.splitlines() if not line.startswith("class_name "))
    source = insert(source, "extends ", '''
var probe_bank: int = 0
var probe_at: int = 256
var probe_mode: String''')
    source = insert(source, "        var h: float =", f'''        if probe_mode == "ir":
            h = hr*hl0 + ({PRESSURE} if probe_bank == 0 and w == probe_at else 0.0)''')
    source = insert(source, "        hb0[hp] = h", '''        var probe_port0: float = h-hr*hl0
        var probe_port1: float = 0.0''')
    source = insert(source, "            hb1[hp] =", f'''            if probe_mode == "ir":
                hb1[hp] = hr*hl1 + ({PRESSURE} if probe_bank == 1 and w == probe_at else 0.0)
            probe_port1 = hb1[hp]-hr*hl1''')
    source = insert(source, "        var x: float =", '''        if probe_mode == "ir":
            x = h''')
    source = insert(source, "        var mix: float =", '''        if probe_mode == "ir":
            mix = t_mix''')
    source = insert(source, "        var e: float =", "        var probe_pre_shaper: float = e")
    source = insert(source, "        var s: float =", '''        if probe_mode == "ir":
            s = e*engine_gain*eng_g''')
    source = insert(source, "        if turbo_on:", "        var probe_pre_turbo: float = s", before=True)
    source = insert(source, "        var left: float =", "        var probe_pre_knee: float = left")
    return insert(source, "        out[i] = Vector2(left,right)", '''        if probe_mode == "ir":
            out[i] = Vector2(probe_pre_turbo, 0)
        elif probe_mode == "shapers":
            out[i] = Vector2(probe_pre_shaper, probe_pre_knee)
        elif probe_mode == "inlets":
            out[i] = Vector2(probe_port0, probe_port1)
        else:
            out[i] = Vector2(s - probe_pre_turbo, 0)''')


def capture(directory, filename, godot):
    shutil.copytree(SYNTH, directory / "scripts/audio")
    (directory / "project.godot").write_text("config_version=5\n")
    shutil.copytree(ROOT / "game/cars", directory / "cars")
    shutil.copy(ROOT / "tools/astra_acoustic_probe.gd", directory / "run.gd")
    (directory / "probe.gd").write_text(instrument((directory / "scripts/audio" / filename).read_text()))
    proc = subprocess.run([godot, "--headless", "--path", str(directory),
                           "--script", "res://run.gd", "--", str(directory)],
                          env={**os.environ, "XDG_DATA_HOME": str(directory / "xdg")},
                          timeout=120, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if proc.returncode or "ERROR:" in proc.stdout:
        raise RuntimeError(proc.stdout)


def read_capture(path):
    x = np.fromfile(path, dtype="<f4").reshape(-1, 2)
    if not np.isfinite(x).all():
        raise ValueError(f"Non-finite sample in {path.name}")
    return x.astype("float64")


def db(ratio):
    return round(10 * np.log10(max(float(ratio), 1e-16)), 3)


def ir_summary(x, open_loop):
    energy = np.cumsum(x * x)
    if energy[-1] < 1e-10:
        raise ValueError("No impulse response returned")
    spectrum = np.abs(np.fft.rfft(x)) ** 2
    open_spectrum = np.abs(np.fft.rfft(open_loop)) ** 2
    freq = np.fft.rfftfreq(len(x), 1 / RATE)
    measured_bands = {}
    for lo, hi in [(40, 150), (150, 400), (400, 1500), (1500, 5000)]:
        band = (freq >= lo) & (freq < hi)
        measured_bands[f"{lo}-{hi}"] = db(spectrum[band].sum() / open_spectrum[band].sum())
    peaks = (freq >= 40) & (freq < 5000)
    onset = int(np.flatnonzero(np.abs(x) > 1e-6 * np.max(np.abs(x)))[0])
    return {
        "onset_samples_after_pulse": onset,
        "ms_to_99pct_energy": round(1000 * np.searchsorted(energy, 0.99 * energy[-1]) / RATE, 3),
        "largest_response_40_5000_hz": round(freq[peaks][np.argmax(spectrum[peaks])], 2),
        "band_power_db_vs_zero_pipe_reflection": measured_bands,
    }


def common_band_error(native, reference):
    # Interior raised cosine suppresses boundary transients in the FFT comparison.
    mid = slice(2048, -2048)
    ref = reference[mid] * np.hanning(len(reference[mid]))
    err = (native[mid] - reference[mid]) * np.hanning(len(ref))
    freq = np.fft.rfftfreq(len(ref), 1 / RATE)
    idx = (freq >= 40) & (freq <= 9000)
    p = np.abs(np.fft.rfft(ref)[idx]) ** 2
    e = np.abs(np.fft.rfft(err)[idx]) ** 2
    return db(e.sum() / p.sum())


def shaper_measure(x, shape):
    # Only these two stateless transfer functions are evaluated at a higher rate.
    # The interpolation assumes the captured stage input is Nyquist-band-limited.
    # Fade boundaries before FFT interpolation, then exclude all faded samples.
    x = x.copy()
    edge = np.linspace(0, np.pi, 1024)
    x[:1024] *= 0.5 - 0.5 * np.cos(edge)
    x[-1024:] *= 0.5 + 0.5 * np.cos(edge)
    native = shape(x)
    reference = resample(shape(resample(x, len(x) * 8)), len(x))
    return common_band_error(native, reference)


def shaper_summary(stages, load):
    drive = 0.35 + load * 0.55
    e, left = stages.T

    def knee(x):
        excess = np.maximum(abs(x) - 0.8, 0)
        return np.sign(x) * (np.minimum(abs(x), 0.8) - 0.19 * np.expm1(-excess / 0.19))

    return {
        "peak_pre_exhaust_shaper": round(np.max(abs(e)), 6),
        "saturator_native_vs_8x_db_40_9000": shaper_measure(
            e, lambda x: x * (1 + drive * 0.25) / (1 + drive * abs(x))),
        "peak_pre_left_knee": round(np.max(abs(left)), 6),
        "left_knee_active_samples": int((abs(left) > 0.8).sum()),
        "left_knee_native_vs_8x_db_40_9000": shaper_measure(left, knee),
    }


def real_inlet_images(inlets, responses):
    """Estimate half-rate folding for the actual inlets in the linearized exhaust."""
    n = len(inlets)
    input_fft = np.fft.fft(inlets * np.hanning(n)[:, None], axis=0)
    output = np.zeros(n, dtype=complex)
    images = np.zeros(n, dtype=complex)
    for bank, phases in enumerate(responses):
        mean = np.fft.fft(phases.mean(axis=0), n)
        difference = np.fft.fft((phases[0] - phases[1]) / 2, n)
        direct = mean * input_fft[:, bank]
        shifted = difference * np.roll(input_fft[:, bank], n // 2)
        output += direct + shifted
        images += shifted
    freq = np.fft.fftfreq(n, 1 / RATE)
    band = (freq > 150) & (freq < 5000)
    return db(np.sum(abs(images[band]) ** 2) / np.sum(abs(output[band]) ** 2))


def measure(directory, profile, rpm):
    prefix = f"{profile}_{rpm}_"
    result = {"bank_impulses": {}, "half_rate_fdn_probe": {}}
    responses = []
    for bank in range(2):
        phases = []
        for parity in range(2):
            path = prefix + f"ir_{bank}_{parity}_"
            ir = [read_capture(directory / (path + str(reflections) + ".f32"))[
                  256 + parity:256 + parity + 4096, 0] / PRESSURE for reflections in [0, 1]]
            phases.append(ir[1])
            result["bank_impulses"][f"{bank}_phase_{parity}"] = ir_summary(ir[1], ir[0])
        # Half-rate FDN makes one impulse insufficient to characterize idle.
        phases = np.array(phases)
        responses.append(phases)
        # A period-two linear filter is a mean filter on x plus a difference
        # filter on x[n]*(-1)^n. Thus a 7 kHz inlet creates a 4,025 Hz image.
        times = np.arange(phases.shape[1]) / RATE
        direct = np.dot(phases.mean(axis=0), np.exp(-2j * np.pi * 7000 * times))
        image = np.dot((phases[0] - phases[1]) / 2, np.exp(-2j * np.pi * 4025 * times))
        result["half_rate_fdn_probe"][f"bank_{bank}_4025_dbc_for_7000_inlet"] = db(abs(image / direct) ** 2)
    inlets = read_capture(directory / (prefix + "inlets.f32"))[RATE:]
    result["half_rate_fdn_probe"]["real_inlets_folded_db_150_5000_vs_linearized_output"] = real_inlet_images(
        inlets, responses)
    result["shapers"] = shaper_summary(
        read_capture(directory / (prefix + "shapers.f32"))[RATE:], float(rpm == 6000))
    if rpm == 6000:
        turbo = read_capture(directory / (prefix + "turbo.f32"))[RATE:, 0]
        fft = np.abs(np.fft.rfft(turbo))
        f0 = 8200 if profile == "kitsune" else 6400
        alias = RATE - 2 * f0
        result["boost_1_whistle"] = {"fundamental_hz": f0, "fundamental_peak": round(2*fft[f0]/RATE, 7),
                                      "folded_hz": alias,
                                      "folded_dbc": db((fft[alias] / fft[f0]) ** 2)}
    return result, np.array(responses)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--out", type=Path, default=REVIEW / "acoustic_probe.json")
    args = parser.parse_args()
    result = {
        "godot": subprocess.check_output([args.godot, "--version"], text=True).strip(),
        "numpy": np.__version__, "scipy": scipy.__version__,
        "render_rate_hz": RATE, "block_frames": 256, "even_odd_input_frames": [256, 257],
        "inputs": "game/cars/a86_{kitsune,kaiju}.json engine block, stock build; idle load and boost 0, 6000 rpm load and boost 1",
        "seed": "fresh synth, default RNG seeds 2106/1906 and noise states 2106/6012",
        "impulse_pressure": PRESSURE, "speed_of_sound_mps": 480,
        "analyzed_impulse_frames": 4096, "reported_delta_floor_db": -160,
        "nonlinearity_reference": "8x Fourier interpolation, memoryless map, Fourier low-pass and decimation",
        "renderers": {},
    }
    with tempfile.TemporaryDirectory() as tmp:
        reference = {}
        for name, filename in [("base", "engine_synth.gd"), ("astra", "astra_engine_synth.gd")]:
            directory = Path(tmp) / name
            capture(directory, filename, args.godot)
            rows = {}
            snapshot = directory / "scripts/audio"
            sources = [snapshot / "engine_synth.gd"]
            if name == "astra":
                sources.extend(sorted(snapshot.glob("astra_*.gd")))
            result["renderers"][name] = {"sha256": {
                src.name: hashlib.sha256(src.read_bytes()).hexdigest() for src in sources},
                "measurements": rows}
            for car, speeds in SCENARIOS.items():
                for rpm in speeds:
                    key = f"{car}_{rpm}"
                    rows[key], ir = measure(directory, car, rpm)
                    if name == "base":
                        reference[key] = ir
                    else:
                        rows[key]["max_abs_bank_transfer_delta_vs_base"] = float(
                            np.max(np.abs(ir - reference[key])))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(result, indent=2, allow_nan=False) + "\n")


if __name__ == "__main__":
    main()
