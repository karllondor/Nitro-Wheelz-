"""Run the exported Linux LAB and sample process CPU and resident memory."""
import argparse
import csv
import json
import math
import os
from pathlib import Path
import subprocess
import threading
import time


def sample(pid):
    directory = Path(f"/proc/{pid}")
    # Skip the command field (parentheses and spaces are legal in it).
    fields = (directory / "stat").read_text().rsplit(")", 1)[1].split()
    rss_pages = int((directory / "statm").read_text().split()[1])
    return [time.monotonic(), (int(fields[11]) + int(fields[12])) / os.sysconf("SC_CLK_TCK"),
            rss_pages * os.sysconf("SC_PAGE_SIZE")]


def p95(values):
    return sorted(values)[math.ceil(0.95 * len(values)) - 1] / 1000 if values else None


def run(args, destination, size, method, collision):
    destination.mkdir()
    raw = destination / "engine.json"
    command = ["stdbuf", "-oL", "-eL", str(args.executable.resolve()), "--audio-driver", "Dummy", "--disable-vsync",
               "--resolution", args.resolution, "--", "--trial=1", f"--cell={size}",
               f"--method={method}", f"--out={raw}", f"--frames={args.frames}"]
    if args.soak:
        command.append(f"--seconds={args.soak}")
    if collision:
        command.append("--collision")
    started = threading.Event()
    finished = threading.Event()
    samples = []
    proc = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    clock = time.monotonic()

    def read_log():
        with (destination / "engine.log").open("w") as output:
            for line in proc.stdout:
                output.write(line)
                output.flush()
                if line.strip() == "SNOW_WINDOW_START":
                    started.set()
                if line.strip() == "SNOW_WINDOW_END":
                    finished.set()

    reader = threading.Thread(target=read_log)
    reader.start()
    try:
        while proc.poll() is None:
            if time.monotonic() - clock > (args.soak + 180 if args.soak else 480):
                raise TimeoutError(destination)
            if started.is_set() and not finished.is_set():
                try:
                    samples.append(sample(proc.pid))
                except (FileNotFoundError, ProcessLookupError, IndexError):
                    pass
            time.sleep(0.25)
    finally:
        if proc.poll() is None:
            proc.terminate()
        proc.wait()
        reader.join()
    log = (destination / "engine.log").read_text()
    if proc.returncode or not raw.is_file() or "ERROR:" in log or not finished.is_set():
        raise RuntimeError(f"trial failed; see {destination}/engine.log")
    with (destination / "process.csv").open("w") as out:
        writer = csv.writer(out)
        writer.writerow(["monotonic_s", "process_cpu_s", "rss_bytes"])
        writer.writerows(samples)
    r = json.loads(raw.read_text())
    if r["dirty_at_end"] or r["rebuilds"] <= 0 or min(r["wheel_contact_steps"]) <= 0 or len(samples) < 2:
        raise RuntimeError(f"incomplete trial: {destination}")
    if not args.soak and (len(r["frame_us"]) != args.frames or not r["edit_to_post_draw_us"]
                          or len(r["mesh_us"]) != r["rebuilds"]):
        raise RuntimeError(f"incomplete timing data: {destination}")
    result = dict(cell_m=size, method=method, collision=collision, frames=r["frames"],
                  simulated_s=r["simulated_s"], wall_s=r["wall_s"], fps=r["frames"] / r["wall_s"],
                  frame_p95_ms=p95(r["frame_us"]), tile_mesh_p95_ms=p95(r["mesh_us"]),
                  edit_to_mesh_p95_ms=p95(r["edit_to_publish_us"]),
                  edit_to_post_draw_p95_ms=p95(r["edit_to_post_draw_us"]),
                  shape_build_submit_p95_ms=p95(r["collision_us"]), rebuilds=r["rebuilds"],
                  updates_per_frame=r["rebuilds"] / r["frames"], owned_tiles=r["owned_tiles"],
                  cpu_pct_one_core=100*(samples[-1][1]-samples[0][1])/(samples[-1][0]-samples[0][0]),
                  rss_start_mib=samples[0][2]/2**20, rss_end_mib=samples[-1][2]/2**20,
                  rss_peak_sampled_mib=max(s[2] for s in samples)/2**20, samples=len(samples),
                  cuts=r["cuts"], deposits=r["deposits"], window_px=r["window_px"], adapter=r["adapter"])
    (destination / "summary.json").write_text(json.dumps(result, indent=2) + "\n")
    print(destination.name, json.dumps(result), flush=True)
    return result


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("executable", type=Path)
    cli.add_argument("output", type=Path, help="new directory")
    cli.add_argument("--frames", type=int, default=480)
    cli.add_argument("--resolution", default="640x360")
    cli.add_argument("--repeat", type=int, default=2)
    cli.add_argument("--soak", type=int, default=0, help="wall-clock soak duration in seconds")
    args = cli.parse_args()
    args.output = args.output.resolve()
    args.output.mkdir(parents=True, exist_ok=False)
    if args.soak:
        run(args, args.output / "soak", 0.08, "frame", False)
    else:
        cases = [(size, method, False) for size in (0.16, 0.08, 0.04) for method in ("wheel", "frame")]
        cases.append((0.08, "frame", True))
        rows = []
        for i in range(args.repeat):
            for size, method, collision in (cases if i % 2 == 0 else reversed(cases)):
                name = f"{i+1}-{round(size*1000)}mm-{method}" + ("-collider" if collision else "")
                rows.append(run(args, args.output / name, size, method, collision))
        with (args.output / "matrix.csv").open("w") as f:
            table = csv.DictWriter(f, fieldnames=rows[0])
            table.writeheader()
            table.writerows(rows)
