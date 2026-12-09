"""Capture a matched Linux desktop matrix and summarize raw frame intervals."""
import argparse
import csv
import json
import math
import os
from pathlib import Path
import statistics
import subprocess

ROOT = Path(__file__).resolve().parents[1]
METHODS = ("gl_compatibility", "mobile", "forward_plus")


def measure(out, mode, method, resolution, repeat):
    dest = out / method / f"{mode}-{repeat}"
    dest.mkdir(parents=True, exist_ok=False)
    env = dict(os.environ, EXPECT_METHOD=method, OUT_DIR=str(dest), BENCH=str(int(mode == "bench")),
               XDG_DATA_HOME=str(out / "profiles" / method))
    args = [os.environ.get("GODOT_BIN", "godot"), "--path", str(ROOT / "game"), "--display-driver", "x11",
            "--rendering-method", method, "--resolution", resolution, "--disable-vsync", "--audio-driver", "Dummy"]
    if mode == "stills":
        args.extend(["--fixed-fps", "60"])
    args.extend(["--script", "res://tests/renderer_migration_capture.gd"])
    with (dest / "engine.log").open("w") as log:
        process = subprocess.Popen(args, env=env, stdout=log, stderr=subprocess.STDOUT)
        _, status, usage = os.wait4(process.pid, 0)
        process.returncode = os.waitstatus_to_exitcode(status)
    if process.returncode:
        raise RuntimeError(f"{method} exited with {process.returncode}. See {dest}")
    record = json.loads((dest / "run.json").read_text())
    if record["method"] != method or record["quality"]["window_px"] != [int(x) for x in resolution.split("x")]:
        raise ValueError(f"Unexpected renderer or resolution in {dest}")
    (dest / "peak-rss-kib.txt").write_text(str(usage.ru_maxrss) + "\n")
    return record


def summarize(record):
    for case, values in record["cases"].items():
        ms = sorted(values["ms"])
        slow = ms[-math.ceil(len(ms) / 100):]
        yield dict(case=case, n=len(ms), fps=1000 / statistics.mean(ms), median_ms=statistics.median(ms),
                   p95_ms=ms[math.ceil(len(ms)*0.95)-1], p99_ms=ms[math.ceil(len(ms)*0.99)-1],
                   one_pct_low_fps=1000/statistics.mean(slow), over_50ms=sum(t > 50 for t in ms),
                   heap_mib=values["heap_bytes"]/2**20, renderer_mib=values["renderer_bytes"]/2**20,
                   draws=values["visible_draws"], primitives=values["visible_primitives"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["stills", "bench"])
    parser.add_argument("out", type=Path)
    parser.add_argument("--resolution", default="1920x1080")
    parser.add_argument("--repeats", type=int, default=2)
    args = parser.parse_args()
    if args.repeats < 1:
        parser.error("At least one pass is required.")
    rows = []
    reference = None
    out = args.out.resolve()
    for repeat in range(1, args.repeats+1):
        for method in METHODS if repeat % 2 else reversed(METHODS):
            record = measure(out, args.mode, method, args.resolution, repeat)
            quality = record["quality"]
            poses = record["pose"] if args.mode == "bench" else {
                key: (pose["car"], pose["camera"], pose["fov"], pose["size"])
                for key, pose in record["poses"].items() if not key.endswith("-dof")}
            control = (poses, record["track_sha256"], record["car"], quality["render_scale"], quality["msaa_3d"])
            if reference is not None and reference != control:
                raise ValueError(f"Unmatched fixture or render settings for {method}")
            reference = control
            for row in summarize(record):
                rows.append(dict(method=method, repeat=repeat, **row))
            if rows:
                with (out / "bench.csv").open("w", newline="") as stream:
                    writer = csv.DictWriter(stream, fieldnames=rows[0])
                    writer.writeheader()
                    writer.writerows(rows)


if __name__ == "__main__":
    main()
