#!/usr/bin/env python3
"""NITRO PRO DRIVER LAB (#157): run the course x car x profile x seed matrix headless.

Every trial is the REAL race scene driven only through the real input actions
(game/tests/pro_driver/pd_trial.gd). Each worker process gets its OWN isolated user-data
profile (XDG_DATA_HOME + LAB marker file), so the owner's saves, records, stars, unlocks,
garage choice and replay library are never touched.

Usage:
  GODOT_BIN=/path/to/Godot python3 tools/pro_driver/run_matrix.py --out OUT \
      [--courses sweepers,fuji,cargo,touge] [--cars all] [--profiles SAFE,PRO,CONTENT] \
      [--seeds 1,2,3] [--strategies mpc] [--jobs 4] [--no-telemetry] [--no-ghost]
Then: python3 tools/pro_driver/run_matrix.py --aggregate OUT
"""
from __future__ import annotations

import argparse
import json
import os
import statistics
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CARS = ["red", "white", "blue", "e30", "flame", "a86_kitsune", "a86_kaiju"]
COURSES = ["sweepers", "fuji", "cargo", "touge"]
PROFILES = ["SAFE", "PRO", "CONTENT"]
MARKER = "NITRO_PRO_DRIVER_LAB_PROFILE"


def worker(godot: str, out: Path, idx: int, trials: list[dict], timeout: int) -> dict:
    home = out / "_profiles" / f"w{idx}"
    user = home / "godot" / "app_userdata" / "Nitro Wheelz"
    user.mkdir(parents=True, exist_ok=True)
    (user / MARKER).write_text("isolated LAB profile for NITRO PRO DRIVER (#157)\n")
    spec = out / "_specs" / f"w{idx}.json"
    spec.parent.mkdir(parents=True, exist_ok=True)
    spec.write_text(json.dumps(trials))
    log = out / "_logs" / f"w{idx}.log"
    log.parent.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, XDG_DATA_HOME=str(home))
    cmd = [godot, "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "game"), "--fixed-fps", "120",
           "--script", "res://tests/pro_driver/pd_trial.gd", "--", "--trials", str(spec), "--out", str(out / "trials")]
    t0 = time.time()
    with log.open("w") as fh:
        proc = subprocess.Popen(cmd, stdout=fh, stderr=subprocess.STDOUT, env=env)
        passed_at = None
        while proc.poll() is None:
            time.sleep(1.0)
            text = log.read_text(errors="replace")
            if passed_at is None and "\nPASS: pd_trial" in text:
                passed_at = time.time()
            # Known headless engine shutdown hang after PASS (see tools/run_godot_checks.sh).
            if passed_at is not None and time.time() - passed_at > 20:
                proc.kill()
                break
            if time.time() - t0 > timeout:
                proc.kill()
                break
    text = log.read_text(errors="replace")
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR:")]
    return {"worker": idx, "trials": len(trials), "seconds": round(time.time() - t0, 1),
            "passed": "PASS: pd_trial" in text, "errors": errors[:20], "log": str(log)}


def rank_value(r: dict) -> float:
    """Ordering for best / median / worst (documented in docs/dev/pro_driver/METRICS.md)."""
    if not r.get("ticks"):
        return -1e9
    angle = (r.get("angle_deg") or {}).get("p50", 0.0)
    return (1000.0 * bool(r.get("completed")) + 500.0 * bool(r.get("clean")) + 250.0 * bool(r.get("accepted"))
            - 50.0 * r.get("contacts", 0) - 80.0 * r.get("recoveries", 0) - 2.0 * r.get("offtrack_m", 0.0)
            + 100.0 * r.get("drift_fraction", 0.0) + angle - r.get("run_time_s", 0.0) / 10.0)


def aggregate(out: Path) -> dict:
    rows = []
    for f in sorted((out / "trials").glob("*.json")):
        r = json.loads(f.read_text())
        t = r.get("trial", {})
        rows.append({"file": f.name, "course": t.get("course"), "car": t.get("car"), "profile": t.get("profile"),
                     "strategy": t.get("strategy", "mpc"), "seed": t.get("seed"), "rank": rank_value(r), **{
                         k: r.get(k) for k in ["reason", "completed", "checkpoint_order_valid", "clean", "accepted",
                                               "reject_reasons", "contacts", "impacts_reported", "recoveries", "spins",
                                               "reversals", "offtrack_m", "offtrack_s", "drift_fraction",
                                               "drift_time_share", "angle_deg", "speed_kmh", "beta_tracking_rms_deg",
                                               "line_rms_m", "min_clearance_m", "min_clearance_drift_m",
                                               "near_wall_drift_m", "clip_error_m_mean", "clip_error_m_max",
                                               "apex_inner_gap_m_mean", "transitions_planned", "transitions_ok",
                                               "transition_success", "transition_time_s_p50", "steer_rate_rms",
                                               "steer_reversals_per_s", "banked_score", "lap_times_s", "run_time_s",
                                               "cargo_missed_checkpoints", "jump_failures", "cpu", "track_sha256",
                                               "car_profile_sha256", "physics_sha256", "predictor_physics_sha256",
                                               "ghost_file", "ghost_sha256", "telemetry_csv", "route", "plan"]}})
    groups: dict[tuple, list] = {}
    for r in rows:
        groups.setdefault((r["course"], r["car"], r["profile"], r["strategy"]), []).append(r)
    summary = []
    for (course, car, profile, strategy), rs in sorted(groups.items()):
        rs_sorted = sorted(rs, key=lambda x: x["rank"], reverse=True)
        cpu95 = [x["cpu"]["controller_tick_us_p95"] for x in rs if x.get("cpu")]
        summary.append({
            "course": course, "car": car, "profile": profile, "strategy": strategy, "seeds": len(rs),
            "completed": sum(1 for x in rs if x.get("completed")), "clean": sum(1 for x in rs if x.get("clean")),
            "accepted": sum(1 for x in rs if x.get("accepted")),
            "best": rs_sorted[0]["file"], "median": rs_sorted[len(rs_sorted) // 2]["file"], "worst": rs_sorted[-1]["file"],
            "contacts_total": sum(x.get("contacts") or 0 for x in rs),
            "recoveries_total": sum(x.get("recoveries") or 0 for x in rs),
            "drift_fraction_median": statistics.median([x.get("drift_fraction") or 0.0 for x in rs]),
            "angle_p50_median": statistics.median([(x.get("angle_deg") or {}).get("p50", 0.0) for x in rs]),
            "time_median_s": statistics.median([x.get("run_time_s") or 0.0 for x in rs]),
            "cpu_tick_p95_us_max": max(cpu95) if cpu95 else None,
            "verdict": "PASS" if all(x.get("accepted") for x in rs) else (
                "PARTIAL" if any(x.get("accepted") for x in rs) else "FAIL"),
            "reject_reasons": sorted({reason for x in rs for reason in (x.get("reject_reasons") or [])}),
            "track_sha256": sorted({x.get("track_sha256") for x in rs}),
        })
    result = {"generated_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "trials": len(rows),
              "summary": summary, "rows": rows}
    (out / "matrix_results.json").write_text(json.dumps(result, indent=1))
    return result


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=False)
    ap.add_argument("--courses", default=",".join(COURSES))
    ap.add_argument("--cars", default="all")
    ap.add_argument("--profiles", default=",".join(PROFILES))
    ap.add_argument("--seeds", default="1,2,3")
    ap.add_argument("--strategies", default="mpc")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--timeout", type=int, default=7200)
    ap.add_argument("--no-telemetry", action="store_true")
    ap.add_argument("--no-ghost", action="store_true")
    ap.add_argument("--aggregate")
    a = ap.parse_args()
    if a.aggregate:
        res = aggregate(Path(a.aggregate))
        print(json.dumps(res["summary"], indent=1))
        return 0
    godot = os.environ.get("GODOT_BIN", "godot")
    out = Path(a.out).resolve()
    (out / "trials").mkdir(parents=True, exist_ok=True)
    cars = CARS if a.cars == "all" else a.cars.split(",")
    trials = [{"course": c, "car": car, "profile": p, "seed": int(s), "strategy": st,
               "telemetry": not a.no_telemetry, "ghost": not a.no_ghost}
              for c in a.courses.split(",") for car in cars for p in a.profiles.split(",")
              for st in a.strategies.split(",") for s in a.seeds.split(",")]
    # Round-robin so every worker gets a similar mix of slow and fast courses.
    chunks = [trials[i::a.jobs] for i in range(a.jobs)]
    with ThreadPoolExecutor(max_workers=a.jobs) as ex:
        reports = list(ex.map(lambda ic: worker(godot, out, ic[0], ic[1], a.timeout),
                              [(i, c) for i, c in enumerate(chunks) if c]))
    (out / "workers.json").write_text(json.dumps(reports, indent=1))
    res = aggregate(out)
    bad = [r for r in reports if not r["passed"] or r["errors"]]
    print(json.dumps({"trials": res["trials"], "workers": reports}, indent=1))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
