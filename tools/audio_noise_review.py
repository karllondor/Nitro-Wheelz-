#!/usr/bin/env python3
"""Render reproducible audio evidence; this is not a sound-approval test.

Requires NumPy, SciPy and Godot 4.7.2. Run from the repository root, for example:
  python tools/audio_noise_review.py --out /tmp/nitro-noise-review
  python tools/audio_noise_review.py --out /tmp/kaiju-idle --cars a86_kaiju --specs idle

Outputs unprocessed stereo float32 PCM (*.f32), render.log and metrics.json.
No normalization, denoising, encoding, approved-golden updates or game import.
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

import numpy as np
import scipy
from scipy.signal import butter, sosfilt


BASELINE = "c4328cee49244647fbca5c189ea6c7a8929fc435"
SYNTH = "game/scripts/audio/engine_synth.gd"
CARS = ("a86_kaiju", "a86_kitsune", "ryu32_v8", "e30_blessed", "lada_13b", "lada_n20")
SPECS = {"idle": [None, 0.0], "low": [2500.0, 0.7], "high": [4500.0, 1.0]}
SR, BLOCK, SECONDS = 22050, 512, 6
BANDS = ((40, 150), (150, 400), (400, 2500), (2500, 8000))


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def git(repo, *args):
    return subprocess.check_output(["git", "-C", str(repo), *args])


def selection(value, choices):
    names = value.split(",")
    if not names or len(set(names)) != len(names) or any(n not in choices for n in names):
        raise argparse.ArgumentTypeError("choose unique comma-separated names from " + ",".join(choices))
    return names


def dbfs(samples):
    return float(20.0 * np.log10(max(float(np.sqrt(np.mean(samples * samples))), 1e-12)))


def measure(path):
    raw = path.read_bytes()
    if len(raw) % 8:
        raise RuntimeError(f"Invalid interleaved stereo float32 file: {path}")
    pcm = np.frombuffer(raw, dtype="<f4").reshape(-1, 2).astype(np.float64)
    expected_frames = ((SECONDS * SR + BLOCK - 1) // BLOCK) * BLOCK
    if len(pcm) != expected_frames or not np.isfinite(pcm).all():
        raise RuntimeError(f"Wrong frame count or nonfinite samples in {path}")
    steady = pcm[SR:]
    levels = {}
    for lo, hi in BANDS:
        sos = butter(6, [lo, hi], btype="bandpass", fs=SR, output="sos")
        # Match the original review: discard 1 s, filter each channel, then
        # discard another 0.2 s from the band measurement for filter warm-up.
        filtered = sosfilt(sos, steady, axis=0)[int(0.2 * SR):]
        levels[f"{lo}-{hi}"] = dbfs(filtered)
    return {
        "file": path.name, "sha256": sha256(raw), "frames": len(pcm),
        "rms_dbfs": dbfs(steady), "bands_dbfs": levels,
        "peak": float(np.max(np.abs(pcm))),
        "clip_count": int(np.count_nonzero(np.abs(pcm) >= 1.0)),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", required=True, type=Path, help="new or empty output directory outside the repository")
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--baseline", default=BASELINE, help="locally available baseline commit (default: c4328ce)")
    parser.add_argument("--cars", default=list(CARS), type=lambda s: selection(s, CARS))
    parser.add_argument("--specs", default=list(SPECS), type=lambda s: selection(s, SPECS))
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[1]
    out = args.out.resolve()
    if out.is_relative_to(repo):
        parser.error("--out must be outside the repository; raw review audio is not a Git asset")
    if out.exists() and (not out.is_dir() or any(out.iterdir())):
        parser.error("--out must be a new or empty directory")
    version = subprocess.check_output([args.godot, "--version"], text=True).strip()
    if not version.startswith("4.7.2.stable."):
        parser.error(f"Godot 4.7.2 stable is required; found {version}")
    baseline = git(repo, "rev-parse", "--verify", "--end-of-options", args.baseline + "^{commit}").decode().strip()
    sources = {"before": git(repo, "show", f"{baseline}:{SYNTH}"), "clean": (repo / SYNTH).read_bytes()}
    out.mkdir(parents=True, exist_ok=True)
    config = {"out": str(out), "cars": args.cars,
              "specs": [[name, *SPECS[name]] for name in args.specs]}
    profile_hashes = {}
    with tempfile.TemporaryDirectory(prefix="nitro-audio-noise-") as temp:
        lab = Path(temp)
        (lab / "cars").mkdir()
        (lab / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="Nitro audio noise review"\n'
            '[rendering]\nrenderer/rendering_method="gl_compatibility"\n', encoding="utf-8")
        for label, source in sources.items():
            stripped, count = re.subn(r"(?m)^class_name NitroEngineSynth[^\n]*\n", "", source.decode())
            if count != 1:
                raise RuntimeError(f"Expected one NitroEngineSynth class_name in {label}")
            (lab / f"{label}.gd").write_text(stripped, encoding="utf-8")
        for car in args.cars:
            data = (repo / "game/cars" / f"{car}.json").read_bytes()
            (lab / "cars" / f"{car}.json").write_bytes(data)
            profile_hashes[car] = sha256(data)
        shutil.copyfile(repo / "tools/audio_noise_review.gd", lab / "review.gd")
        (lab / "review.json").write_text(json.dumps(config), encoding="utf-8")
        env = os.environ.copy()
        env["XDG_DATA_HOME"] = str(lab / "user-data")
        with (out / "render.log").open("w", encoding="utf-8") as log:
            subprocess.run([args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(lab), "--script", "res://review.gd"],
                           env=env, stdout=log, stderr=subprocess.STDOUT, check=True, timeout=600)
    renders = json.loads((out / "renders.json").read_text())
    expected = {(car, spec, variant) for car in args.cars for spec in args.specs for variant in sources}
    if {(r["car"], r["spec"], r["variant"]) for r in renders} != expected:
        raise RuntimeError("Incomplete renderer output; inspect render.log")
    measurements = {}
    for render in renders:
        measurements[(render["car"], render["spec"], render["variant"])] = {
            **measure(out / render["file"]), "repeat_same_samples": render["repeat_same_samples"]}
    pairs = {}
    for car in args.cars:
        pairs[car] = {}
        for spec in args.specs:
            before = measurements[(car, spec, "before")]
            clean = measurements[(car, spec, "clean")]
            same = before["sha256"] == clean["sha256"]
            pairs[car][spec] = {
                "before": before, "clean": clean, "same_samples": same,
                "same_high": same if spec == "high" else None,
                "rms_db_change": clean["rms_dbfs"] - before["rms_dbfs"],
                "bands_db_change": {b: clean["bands_dbfs"][b] - before["bands_dbfs"][b] for b in before["bands_dbfs"]},
            }
    report = {
        "purpose": "manual review evidence; no approved sound baseline or acceptance gate",
        "baseline_commit": baseline, "working_head": git(repo, "rev-parse", "HEAD").decode().strip(),
        "synth_sha256": {name: sha256(data) for name, data in sources.items()},
        "profile_sha256": profile_hashes, "profiles": "same working-tree profiles for both synth versions",
        "versions": {"godot": version, "python": sys.version.split()[0], "numpy": np.__version__, "scipy": scipy.__version__},
        "method": {"sample_rate": SR, "channels": 2, "pcm": "little-endian interleaved float32, no processing",
                   "block_frames": BLOCK, "requested_seconds": SECONDS, "duration": "rounded up to a whole 512-frame block",
                   "discard_seconds": 1, "band_filter": "scipy butter(6, bandpass), sosfilt(axis=0)",
                   "band_warmup_discard_seconds": 0.2, "rms": "mean square across both channels; no mono downmix",
                   "peak_and_clip_count": "full render; clip_count counts channel samples with abs(sample) >= 1",
                   "state": "fresh synth, apply_profile, reset_state; set_state per block, then pin rpm/target_rpm",
                   "seeds": "synth defaults, unchanged: _rng=2106, _rng_lv=1906, _seed=2106, _seed2=6012",
                   "repeat_check": "fresh repeated renders of KAIJU idle, both variants; null for untested cases"},
        "specs": config["specs"], "pairs": pairs,
        "same_high": all(pairs[c]["high"]["same_samples"] for c in args.cars) if "high" in args.specs else None,
        "listening_approval": "NOT RUN",
    }
    (out / "metrics.json").write_text(json.dumps(report, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    print(f"Wrote {len(renders)} raw renders and {out / 'metrics.json'}; listening approval NOT RUN")


if __name__ == "__main__":
    main()
