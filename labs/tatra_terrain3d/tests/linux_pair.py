"""Drive release executables in separate processes, retaining Linux peak RSS and raw frames."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import time


def run(exe, variant, out):
    env = dict(os.environ, TATRA_EVIDENCE=str(out))
    mode = "--original" if variant == "original" else "--terrain3d"
    with (out / f"{variant}.log").open("w") as log:
        with subprocess.Popen([exe.resolve(), "--audio-driver", "Dummy", "--resolution", "640x360",
                               "--", mode, "--benchmark"], stdout=log, stderr=log, env=env) as proc:
            peak = 0
            started = time.monotonic()
            while proc.poll() is None:
                try:
                    for line in Path(f"/proc/{proc.pid}/status").read_text().splitlines():
                        if line.startswith("VmHWM:"):
                            peak = max(peak, int(line.split()[1]))
                except FileNotFoundError:
                    pass
                if time.monotonic() - started > 240:
                    proc.kill()
                    raise TimeoutError(variant)
                time.sleep(0.05)
            if proc.returncode:
                raise RuntimeError(f"{variant} failed. See {log.name}")
    path = out / f"{variant}.json"
    data = json.loads(path.read_text())
    data["linux_peak_rss_kib"] = peak
    path.write_text(json.dumps(data, indent=2) + "\n")
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original_exe", type=Path)
    parser.add_argument("native_exe", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--reverse", action="store_true", help="run Terrain3D first")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    lanes = [(args.original_exe, "original"), (args.native_exe, "native")]
    if args.reverse:
        lanes.reverse()
    results = [run(exe, variant, out) for exe, variant in lanes]
    for key in ("fixture_sha256", "poses_sha256", "camera_transform", "car", "time", "camera",
                "quality", "viewport", "scale", "msaa", "method", "gpu", "warmup", "samples"):
        if results[0][key] != results[1][key]:
            raise ValueError(f"A/B inputs diverged: {key}")


if __name__ == "__main__":
    main()
