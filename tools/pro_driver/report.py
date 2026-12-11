#!/usr/bin/env python3
"""NITRO PRO DRIVER LAB (#157): build the human report and the machine-readable result set.

Usage:
  python3 tools/pro_driver/report.py --mpc OUT_MPC --feedback OUT_FB --bench BENCH.json [--bench BENCH2.json] \
      --sha TESTED_SHA --md docs/dev/pro_driver/RESULTS.md --json docs/dev/pro_driver/results/matrix_results.json

Reads the per-trial JSON written by game/tests/pro_driver/pd_trial.gd (through run_matrix.py)
and writes every trial (nothing filtered, failures included) plus group verdicts.
"""
from __future__ import annotations

import argparse
import collections
import json
import statistics
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from run_matrix import aggregate  # noqa: E402

COURSES = ["sweepers", "fuji", "cargo", "touge"]
CARS = ["red", "white", "e30", "blue", "flame", "a86_kitsune", "a86_kaiju"]
PROFILES = ["PRO", "CONTENT", "SAFE"]
SLIM_DROP = ("route", "plan", "telemetry_csv")
EMPTY_SHA256 = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"


def fmt(x, nd=1):
    if x is None:
        return "–"
    if isinstance(x, float):
        return f"{x:.{nd}f}"
    return str(x)


def portable(r):
    """One result row without bulky/local-only fields: replay file kept by name + SHA-256."""
    out = {k: v for k, v in r.items() if k not in SLIM_DROP}
    if out.get("ghost_sha256") == EMPTY_SHA256:
        # Trial runner before 9a49817 copied the replay under the wrong name: the archived file was
        # empty. Report that instead of a hash that only names an empty file.
        out["ghost_file"] = None
        out["ghost_sha256"] = None
        out["ghost_note"] = "replay not archived (empty copy, trial runner bug fixed in 9a49817)"
    elif out.get("ghost_file"):
        out["ghost_file"] = Path(out["ghost_file"]).name
    return out


def row_line(r):
    a = r.get("angle_deg") or {}
    laps = r.get("lap_times_s")
    t = r.get("run_time_s")
    return (f"{r['file'][:-5]} · {'ACCEPTED' if r.get('accepted') else ('clean' if r.get('clean') else 'rejected')}"
            f" · contacts {r.get('contacts')}/{r.get('impacts_reported')} · rec {r.get('recoveries')}"
            f" · drift {fmt(r.get('drift_fraction'), 2)} · angle p50 {fmt(a.get('p50'))}"
            f" · {('laps ' + str(laps)) if laps else ('time ' + fmt(t))}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mpc", required=True)
    ap.add_argument("--feedback")
    ap.add_argument("--bench", action="append", default=[], help="pd_bench.gd output; repeat for several courses")
    ap.add_argument("--sha", required=True)
    ap.add_argument("--feedback-sha", help="code SHA of the feedback run when it differs from --sha")
    ap.add_argument("--md", required=True)
    ap.add_argument("--json", required=True)
    a = ap.parse_args()
    res = aggregate(Path(a.mpc))
    fb = aggregate(Path(a.feedback)) if a.feedback else {"rows": [], "summary": []}
    rows = res["rows"] + fb["rows"]
    summary = res["summary"] + fb["summary"]
    by = {(s["course"], s["car"], s["profile"], s["strategy"]): s for s in summary}
    rows_by = collections.defaultdict(list)
    for r in rows:
        rows_by[(r["course"], r["car"], r["profile"], r["strategy"])].append(r)

    slim = [portable(r) for r in rows]
    benches = [json.loads(Path(b).read_text()) for b in a.bench if Path(b).exists()]
    out_json = {"issue": 157, "tested_sha": a.sha, "feedback_tested_sha": a.feedback_sha or a.sha, "metrics_doc": "docs/dev/pro_driver/METRICS.md",
                "trials": len(rows), "summary": summary, "rows": slim, "benchmark": benches}
    Path(a.json).parent.mkdir(parents=True, exist_ok=True)
    Path(a.json).write_text(json.dumps(out_json, indent=1))

    L = []
    L.append("# NITRO PRO DRIVER 1.0 — matrix results (issue #157)\n")
    sha_line = f"`{a.sha}`" + (f" (feedback baseline: `{a.feedback_sha}`)" if a.feedback_sha and a.feedback_sha != a.sha else "")
    L.append(f"Tested code SHA: {sha_line}. Trials: {len(rows)} (every trial listed in "
             f"`{a.json}`; failures are kept). Metric definitions and the unchanged acceptance "
             "thresholds: `METRICS.md`. Seeds 1, 2, 3 per group. `human_visual_review` = REQUIRED for "
             "every run: ACCEPTED is a machine gate, not a style verdict.\n")
    # Coverage matrix
    L.append("## Coverage — anticipatory driver (`mpc`), accepted / clean / completed of 3 seeds\n")
    L.append("| Course | Car | PRO | CONTENT | SAFE |")
    L.append("|---|---|---|---|---|")
    for c in COURSES:
        for car in CARS:
            cells = []
            for p in PROFILES:
                s = by.get((c, car, p, "mpc"))
                cells.append("–" if s is None else f"**{s['verdict']}** {s['accepted']}/{s['clean']}/{s['completed']}")
            L.append(f"| {c} | {car} | " + " | ".join(cells) + " |")
    # Totals
    L.append("\n## Totals per profile (`mpc`)\n")
    L.append("| Profile | trials | completed | clean | accepted | groups PASS / PARTIAL / FAIL |")
    L.append("|---|---|---|---|---|---|")
    for p in PROFILES:
        rs = [r for r in res["rows"] if r["profile"] == p]
        ss = [s for s in res["summary"] if s["profile"] == p]
        v = collections.Counter(s["verdict"] for s in ss)
        L.append(f"| {p} | {len(rs)} | {sum(bool(r.get('completed')) for r in rs)} | {sum(bool(r.get('clean')) for r in rs)} | "
                 f"{sum(bool(r.get('accepted')) for r in rs)} | {v.get('PASS', 0)} / {v.get('PARTIAL', 0)} / {v.get('FAIL', 0)} |")
    # Per course PRO detail best/median/worst
    for p in ["PRO", "CONTENT", "SAFE"]:
        L.append(f"\n## {p} — best / median / worst per course × car (`mpc`)\n")
        for c in COURSES:
            L.append(f"### {c}\n")
            L.append("| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |")
            L.append("|---|---|---|---|---|---|---|---|")
            for car in CARS:
                s = by.get((c, car, p, "mpc"))
                if not s:
                    continue
                L.append(f"| {car} | {s['verdict']} | {fmt(s['drift_fraction_median'], 2)} | {fmt(s['angle_p50_median'])} | "
                         f"{s['contacts_total']} | {s['recoveries_total']} | {fmt(s['time_median_s'])} | "
                         f"{s['best'][:-5]} · {s['median'][:-5]} · {s['worst'][:-5]} |")
            L.append("")
    # Strategy comparison
    if fb["rows"]:
        L.append("\n## Feedback baseline vs anticipatory policy search (PRO, 3 seeds each)\n")
        L.append("| Course | Car | feedback acc/clean/compl | mpc acc/clean/compl | contacts fb → mpc | recoveries fb → mpc | drift fb → mpc | time fb → mpc | ctrl p95 µs fb → mpc |")
        L.append("|---|---|---|---|---|---|---|---|---|")
        tot = collections.Counter()
        for c in COURSES:
            for car in CARS:
                f_ = by.get((c, car, "PRO", "feedback"))
                m = by.get((c, car, "PRO", "mpc"))
                if not f_ or not m:
                    continue
                for k in ("accepted", "clean", "completed", "contacts_total", "recoveries_total"):
                    tot["fb_" + k] += f_[k]
                    tot["mpc_" + k] += m[k]
                L.append(f"| {c} | {car} | {f_['accepted']}/{f_['clean']}/{f_['completed']} | {m['accepted']}/{m['clean']}/{m['completed']} | "
                         f"{f_['contacts_total']} → {m['contacts_total']} | {f_['recoveries_total']} → {m['recoveries_total']} | "
                         f"{fmt(f_['drift_fraction_median'], 2)} → {fmt(m['drift_fraction_median'], 2)} | {fmt(f_['time_median_s'])} → {fmt(m['time_median_s'])} | "
                         f"{fmt(f_['cpu_tick_p95_us_max'], 0)} → {fmt(m['cpu_tick_p95_us_max'], 0)} |")
        L.append(f"| **all** | | {tot['fb_accepted']}/{tot['fb_clean']}/{tot['fb_completed']} | {tot['mpc_accepted']}/{tot['mpc_clean']}/{tot['mpc_completed']} | "
                 f"{tot['fb_contacts_total']} → {tot['mpc_contacts_total']} | {tot['fb_recoveries_total']} → {tot['mpc_recoveries_total']} | | | |")
    # Reject reasons
    L.append("\n## Why runs were rejected (count of trials per reason, `mpc`)\n")
    for p in PROFILES:
        cnt = collections.Counter(reason.split(":")[0] for r in res["rows"] if r["profile"] == p for reason in (r.get("reject_reasons") or []))
        L.append(f"* {p}: " + (", ".join(f"{k} {v}" for k, v in cnt.most_common()) or "none"))
    # CPU
    cpu = [r["cpu"] for r in res["rows"] if r.get("cpu")]
    if cpu:
        L.append("\n## Controller CPU in the matrix (`mpc`, all trials)\n")
        L.append(f"* controller tick mean (median of trials): {statistics.median([c['controller_tick_us_mean'] for c in cpu]):.0f} µs; "
                 f"p95 (median / max of trials): {statistics.median([c['controller_tick_us_p95'] for c in cpu]):.0f} / {max(c['controller_tick_us_p95'] for c in cpu):.0f} µs; "
                 f"replan mean (median): {statistics.median([c['replan_us_mean'] for c in cpu]):.0f} µs, max {max(c['replan_us_max'] for c in cpu)} µs")
        fbc = [r["cpu"] for r in fb["rows"] if r.get("cpu")]
        if fbc:
            L.append(f"* feedback baseline tick p95 (median / max): {statistics.median([c['controller_tick_us_p95'] for c in fbc]):.0f} / {max(c['controller_tick_us_p95'] for c in fbc):.0f} µs")
        L.append("* Measured on the cloud container's CPU with 4 trials in parallel; not a phone measurement.")
    for bench in benches:
        L.append(f"\n## Driver OFF vs ON — `{bench['course']}` (identical scene and settings, headless, one process)\n")
        L.append(f"Course `{bench['course']}`, car `{bench['car']}`, {bench['ticks']} ticks at {bench['physics_ticks']} Hz, "
                 f"{bench.get('processor')} ×{bench.get('cores')}, Godot {bench['godot']}.\n")
        L.append("| Mode | frame ms p50 | p95 | p99 | max | ticks over 8.33 ms | controller µs mean / p95 | replan µs mean / max | static MB max | objects max | distance m |")
        L.append("|---|---|---|---|---|---|---|---|---|---|---|")
        for m, v in bench["modes"].items():
            L.append(f"| {m} | {v['frame_ms_p50']} | {v['frame_ms_p95']} | {v['frame_ms_p99']} | {v['frame_ms_max']} | {v['ticks_over_budget']} ({100 * v['ticks_over_budget_share']:.2f} %) | "
                     f"{fmt(v.get('controller_tick_us_mean'), 0)} / {fmt(v.get('controller_tick_us_p95'), 0)} | {fmt(v.get('replan_us_mean'), 0)} / {fmt(v.get('replan_us_max'), 0)} | "
                     f"{v['static_memory_mb_max']} | {v['objects_max']} | {v.get('distance_m')} |")
        L.append("\nFrame ms = wall time of the whole engine frame per 120 Hz tick (headless, so no rendering). "
                 "In `off` nobody drives and the car stays at the start; the driver's own cost is the controller column.")
    # Best accepted runs list
    acc = sorted([r for r in res["rows"] if r.get("accepted")], key=lambda r: (r["course"], r["profile"], -r["rank"]))
    L.append(f"\n## All accepted runs (`mpc`): {len(acc)}\n")
    for r in acc:
        L.append(f"* {row_line(r)}")
    Path(a.md).write_text("\n".join(L) + "\n")
    print(f"wrote {a.md} and {a.json}: {len(rows)} trials")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
