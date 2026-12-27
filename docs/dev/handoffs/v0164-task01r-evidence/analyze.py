"""Task 01R matched shadow analysis. Usage: python3 -I analyze.py RAW_DIR OUT_DIR [TIMING_DIR]

RAW_DIR holds task01r_shadow_capture.gd output (PNG frames + one JSON manifest per run).
Two metric families:
  * astra_*: the Task 01C metric, copied unchanged from PR #86 measure.py (fixed transects,
    valid only for the 960x540 Touge chase / Golden Hour pose at arc 942.657 m), so the
    numbers compare 1:1 with the published 01C table.
  * car_*: a region-free metric for any view. The car-only shadow signal (lit minus the
    frame with the car's casters off) is normalised by its plateau. Edge width = pixels in
    the 10-90 % transition / length of the 50 % contour. Crawl = mean contour displacement
    between 4 cm poses in px (car and camera move together, so ideal motion is zero).
"""
import csv
import hashlib
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

LUMA = np.array([0.2126, 0.7152, 0.0722], np.float32)


def rgb(path):
    with Image.open(path) as image:
        return image.convert("RGB")


def caster_mask(stem, control):
    on, off = (np.array(rgb(f"{stem}-{suffix}.png"), np.float32) for suffix in ("lit", control))
    return np.maximum(0, (off - on) @ LUMA)


# ---- Task 01C metric, verbatim from PR #86 docs/dev/handoffs/v0164-task01c-evidence/measure.py
def _edge(line):
    level = line / line[:7].mean()

    def crossing(fraction):
        i = np.flatnonzero((level[:-1] >= fraction) & (level[1:] < fraction))[0]
        return i + (level[i] - fraction) / (level[i] - level[i + 1])

    return [crossing(0.1) - crossing(0.9), crossing(0.5)]


def astra_edges(stem):
    car = np.stack([caster_mask(f"{stem}-drive{i:02d}", "no-car-shadow") for i in range(9)])
    traces = np.array([[_edge(line) for line in pose[349:375, 506:518].T] for pose in car])
    barrier = caster_mask(stem, "no-barrier-shadow")
    wall = np.array([_edge(line) for line in barrier[394:407, 670:742]])
    mass = car.sum(axis=(1, 2))
    return dict(astra_car_width_px=float(np.median(traces[0, :, 0])),
                astra_barrier_width_px=float(np.median(wall[:, 0])),
                astra_car_edge_step_px=float(np.abs(np.diff(traces[:, :, 1], axis=0)).mean()),
                astra_car_mass_cv_pct=float(100 * mass.std() / mass.mean()))
# ---- end of the 01C metric


def _contour_len(binary):
    return float(np.count_nonzero(binary[1:, :] != binary[:-1, :]) + np.count_nonzero(binary[:, 1:] != binary[:, :-1]))


def car_metrics(stem, poses=9):
    masks = np.stack([caster_mask(f"{stem}-drive{i:02d}", "no-car-shadow") for i in range(poses)])
    plateau = np.percentile(masks[0][masks[0] > 1.0], 90) if np.any(masks[0] > 1.0) else 1.0
    level = np.clip(masks / plateau, 0.0, 1.0)
    widths, crawl = [], []
    for i in range(poses):
        inside = level[i] >= 0.5
        widths.append(np.count_nonzero((level[i] > 0.1) & (level[i] < 0.9)) / max(_contour_len(inside), 1.0))
        if i:
            crawl.append(np.abs(level[i] - level[i - 1]).sum() / max(_contour_len(inside), 1.0))
    mass = masks.sum(axis=(1, 2))
    return dict(car_edge_width_px=float(np.median(widths)), car_crawl_px=float(np.mean(crawl)),
                car_mass_cv_pct=float(100 * mass.std() / mass.mean()), car_plateau=float(plateau)), level


def load_runs(raw):
    runs = {}
    for path in sorted(raw.glob("*.json")):
        run = json.loads(path.read_text())
        runs[(run["label"], run["track"])] = run
    return runs


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    runs = load_runs(raw)
    rows, metrics, controls = [], {}, []
    for (label, track), run in runs.items():
        for shot, info in run["shots"].items():
            stem = raw / f"{label}-{track}-{shot}"
            bench = info["bench"]
            seam = run.get("seam_" + shot, {})
            rows.append(dict(run=label, track=track, view=shot, profile=run["quality"].get("resolved"),
                window="x".join(str(int(v)) for v in run["window"]), atlas_px=(run.get("atlas_override") or [run["quality"]["atlas_px"]])[0],
                blend=info["blend"], split_end_m=round(seam.get("split_end_m", float("nan")), 2), range_m=round(seam.get("range_m", float("nan")), 2),
                msaa=run["msaa_3d"], frame_median_ms=round(bench["frame_ms_median"], 1), p90_ms=round(bench["frame_ms_p90"], 1),
                p95_ms=round(bench["frame_ms_p95"], 1), visible_draws=bench["visible_draw_calls"], visible_primitives=bench["visible_primitives"],
                shadow_primitives=bench["shadow_primitives"], video_mib=round(bench["video_mem_bytes"] / 1048576, 1)))
            key = f"{label}/{track}/{shot}"
            if Path(f"{stem}-drive00-lit.png").exists():
                m, _ = car_metrics(stem)
                if Path(f"{stem}-no-barrier-shadow.png").exists() and track == "touge" and shot == "chase-golden-hour" \
                        and run["window"] == [960, 540]:
                    m.update(astra_edges(stem))
                metrics[key] = m
            # Matched-scene control: with sun shadows off every run of a view must be identical.
            for other in sorted({lb for lb, _ in runs if "base" in lb}):
                ref = raw / f"{other}-{track}-{shot}-flat.png"
                peer = runs.get((other, track), {})
                matched = all(peer.get(k) == run.get(k) for k in ("window", "msaa_3d", "scaling_3d_scale")) \
                    and peer.get("quality", {}).get("resolved") == run["quality"].get("resolved")
                if ref.exists() and other != label and matched:
                    same = rgb(f"{stem}-flat.png").tobytes() == rgb(ref).tobytes()
                    controls.append(dict(run=label, reference=other, track=track, view=shot, identical_unshadowed=same))
                    break
    with (out / "matrix.csv").open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    (out / "metrics.json").write_text(json.dumps({"shadow": metrics, "unshadowed_controls": controls}, indent=1) + "\n")
    return runs, metrics, controls


def timing(directory, out):
    """Alternating repeats tA<n> (base) / tB<n> (candidate): per view, the median of the run medians."""
    rows = []
    groups = {}
    for path in sorted(directory.glob("t[AB][0-9]-touge.json")):
        run = json.loads(path.read_text())
        side = "base" if run["label"].startswith("tA") else "candidate"
        for shot, info in run["shots"].items():
            groups.setdefault((shot, side), []).append(info["bench"])
    for (shot, side), benches in sorted(groups.items()):
        medians = sorted(b["frame_ms_median"] for b in benches)
        rows.append(dict(view=shot, build=side, runs=len(benches), median_of_medians_ms=round(medians[len(medians) // 2], 1),
            run_medians_ms=" ".join("%.1f" % m for m in (b["frame_ms_median"] for b in benches)),
            worst_p95_ms=round(max(b["frame_ms_p95"] for b in benches), 1),
            shadow_primitives=benches[0]["shadow_primitives"], visible_draws=benches[0]["visible_draw_calls"]))
    if rows:
        with (out / "timing.csv").open("w", newline="") as f:
            writer = csv.DictWriter(f, fieldnames=list(rows[0]), lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)
    return rows


if __name__ == "__main__":
    raw, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    if len(sys.argv) > 3:
        for row in timing(Path(sys.argv[3]), out):
            print(row)
    _, metrics, controls = main(raw, out)
    for key, m in metrics.items():
        print(key, {k: round(v, 3) for k, v in m.items()})
    bad = [c for c in controls if not c["identical_unshadowed"]]
    print("unshadowed controls:", len(controls), "differing:", bad)
