"""Build the optional local device profile from shadow captures and GL observations."""
import argparse
import json
import math
from pathlib import Path
import tempfile


def read_trial(manifest_path, log_path):
    run = json.loads(manifest_path.read_text())
    log = log_path.read_text()
    written = [line.removeprefix("RENDER_QUALITY wrote ").replace("\\", "/")
               for line in log.splitlines() if line.startswith("RENDER_QUALITY wrote ")]
    if not written or Path(written[-1]).name != manifest_path.name:
        raise ValueError("capture did not finish or the log belongs to a different capture")
    if any(marker in log for marker in ("SCRIPT ERROR", "ERROR:", "FAIL:")):
        raise ValueError("capture reported a rendering or script error")
    context = run["context"]
    profile = run["quality"]["profile"]
    if (context["method"] != "gl_compatibility" or not context["adapter"]
            or run["adapter"] != context["adapter"] or profile not in ("HIGH", "ULTRA")):
        raise ValueError("expected a fixed HIGH/ULTRA Compatibility race with an identified adapter")
    if run.get("experimental_overrides") != {} or not run["tree_shadows"] or run["overlays"]:
        raise ValueError("use production light/image settings, tree shadows on and overlays off")
    depth = 16 if run["quality"]["atlas_16_bits"] else 24
    size = run.get("atlas_override", [run["quality"]["atlas_px"]])[0]
    if size not in (4096, 8192, 16384) or (profile == "HIGH" and size > 8192):
        raise ValueError("atlas size outside the tested profile's production ladder")
    rows = [dict(item.split("=", 1) for item in line.split()[1:])
            for line in log.splitlines() if line.startswith("ATLAS_GL ")]
    if not rows:
        raise ValueError("no observed depth attachment")
    gl = rows[-1]
    if (gl["size"] != f"{size}x{size}" or int(gl["depth_bits"]) != depth
            or int(gl["format"], 16) != {16: 0x81A5, 24: 0x81A6}[depth]
            or int(gl["fbo_status"], 16) != 0x8CD5):
        raise ValueError("the final observed depth FBO does not match the requested level or format")
    vx, vy = map(int, gl["viewport"].split("x"))
    limits = dict(texture=int(gl["max_texture"]), renderbuffer=int(gl["max_renderbuffer"]),
                  viewport_x=vx, viewport_y=vy)
    if min(limits["texture"], vx, vy) < size:
        raise ValueError("atlas exceeds reported GL dimensions")
    p95 = []
    for shot in run["shots"].values():
        samples = shot["bench"]["frame_ms"]
        if len(samples) < 24 or not all(math.isfinite(x) and x > 0 for x in samples):
            raise ValueError("each view needs at least 24 measured frame intervals")
        p95.append(sorted(samples)[math.ceil(len(samples) * 0.95) - 1])
    width, height = run["window"]
    if not p95 or min(width, height) <= 0:
        raise ValueError("empty race or window")
    trial = dict(width=size, height=size, depth_bits=depth, fbo_complete=True,
                 window_width=width, window_height=height, msaa=run["msaa_3d"], p95_ms=max(p95))
    return context, limits, f"{profile}/{size}", trial


def build_report(pairs, budget_mib):
    if budget_mib <= 0:
        raise ValueError("supply the device's shadow allocation allowance in MiB")
    result = {"schema": 1, "budget_bytes": budget_mib * 1024**2, "trials": {}}
    for manifest, log in pairs:
        context, limits, key, trial = read_trial(Path(manifest), Path(log))
        if result.setdefault("context", context) != context or result.setdefault("limits", limits) != limits:
            raise ValueError("a qualification belongs to one renderer, driver and device")
        previous = result["trials"].get(key)
        if previous:
            if any(previous[k] != trial[k] for k in trial if k != "p95_ms"):
                raise ValueError("combine the same window, AA and depth format per tier")
            trial["p95_ms"] = max(trial["p95_ms"], previous["p95_ms"])
        result["trials"][key] = trial
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", nargs=2, metavar=("MANIFEST", "LOG"), action="append", required=True)
    parser.add_argument("--budget-mib", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        report = build_report(args.run, args.budget_mib)
    except (OSError, KeyError, TypeError, ValueError) as exc:
        parser.error(str(exc))
    destination = args.output
    with tempfile.NamedTemporaryFile(mode="w", dir=destination.parent, delete=False) as temp:
        json.dump(report, temp, indent=2)
        temp.write("\n")
    Path(temp.name).replace(destination)
    for key, trial in report["trials"].items():
        print(f"{key} observed {trial['width']} px, worst per-view p95 {trial['p95_ms']:.1f} ms")
