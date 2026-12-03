"""Build a device-local Task B qualification from native GLES observations."""

import argparse
import json
import math
from pathlib import Path
from tempfile import NamedTemporaryFile


SCHEMA = 3
POLICY = "camera-aware-native-v0165-task-b"
SOFTWARE = ("llvmpipe", "softpipe", "swiftshader", "lavapipe", "software", "dummy")
ATLAS_TIERS = {"HIGH": (4096, 8192), "ULTRA": (4096, 8192, 16384), "LAB": (4096, 8192, 16384)}


def observations(lines, marker):
    return [dict(field.split("=", 1) for field in line.split()[1:])
            for line in lines if line.startswith(marker + " ")]


def read_trial(manifest, log):
    run = json.loads(manifest.read_text())
    lines = log.read_text().splitlines()
    completed = [line.removeprefix("RENDER_QUALITY wrote ").replace("\\", "/")
                 for line in lines if line.startswith("RENDER_QUALITY wrote ")]
    if not completed or Path(completed[-1]).name != manifest.name:
        raise ValueError("capture did not finish or log belongs to a different capture")
    if any(marker in line for line in lines for marker in ("SCRIPT ERROR", "ERROR:", "FAIL:")):
        raise ValueError("capture reported a rendering or script error")
    context = run["context"]
    adapter = context["adapter"].lower()
    if context["method"] != "gl_compatibility" or not adapter or any(token in adapter for token in SOFTWARE):
        raise ValueError("qualification requires a native hardware Compatibility adapter")
    if run["adapter"] != context["adapter"]:
        raise ValueError("capture and device adapter differ")
    if run["experimental_overrides"] or not run["tree_shadows"] or run["overlays"] or run["scaling_3d_scale"] != 1:
        raise ValueError("use native scale, stock lighting/AA, tree shadows on and overlays off")
    quality = run["quality"]
    atlas = int(run.get("atlas_override", [quality["atlas_submitted_px"]])[0])
    option = quality["option"]
    profile = "LAB" if option == f"LAB {atlas}" else option
    if atlas not in ATLAS_TIERS.get(profile, ()):
        raise ValueError("expected fixed HIGH, ULTRA or a matching atlas-only LAB")
    requested_aa = {"HIGH": 1, "ULTRA": 2, "LAB": 1}[profile]
    if run["msaa_3d"] != requested_aa:
        raise ValueError("capture AA request differs from the profile")
    depth = 16 if quality["atlas_16_bits"] else 24
    rows = observations(lines, "ATLAS_GL")
    if not rows:
        raise ValueError("no shadow depth attachment observed")
    gl = rows[-1]
    if (gl["size"] != f"{atlas}x{atlas}" or int(gl["depth_bits"]) != depth
            or int(gl["format"], 16) != {16: 0x81A5, 24: 0x81A6}[depth]
            or int(gl["fbo_status"], 16) != 0x8CD5):
        raise ValueError("final shadow framebuffer was incomplete or did not match the size and format")
    vx, vy = map(int, gl["viewport"].split("x"))
    limits = {"texture": int(gl["max_texture"]), "renderbuffer": int(gl["max_renderbuffer"]),
              "viewport_x": vx, "viewport_y": vy}
    if min(limits["texture"], vx, vy) < atlas:
        raise ValueError("atlas exceeds observed texture or viewport limits")
    width, height = run["window"]
    aa = {int(row["observed"]) for row in observations(lines, "MSAA_GL")
          if row["size"] == f"{width}x{height}" and int(row["requested"]) == 1 << requested_aa}
    if len(aa) != 1 or next(iter(aa)) not in (2, 4, 8, 16, 32):
        raise ValueError("no consistent native 3D MSAA sample observation")
    frame_p95 = []
    for view in run["shots"].values():
        samples = view["bench"]["frame_ms"]
        if len(samples) < 24 or not all(math.isfinite(sample) and sample > 0 for sample in samples):
            raise ValueError("each view needs 24 or more valid frame intervals")
        frame_p95.append(sorted(samples)[math.ceil(len(samples) * 0.95) - 1])
    if not frame_p95 or min(width, height) <= 0:
        raise ValueError("missing race or window measurement")
    trial = {"width": atlas, "height": atlas, "depth_bits": depth, "fbo_complete": True,
             "window_width": width, "window_height": height, "msaa": requested_aa,
             "msaa_observed_samples": aa.pop(), "p95_ms": max(frame_p95)}
    return context, limits, f"{profile}/{atlas}", trial


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", nargs=2, action="append", metavar=("MANIFEST", "NATIVE_LOG"), required=True, type=Path)
    parser.add_argument("--budget-mib", type=int, required=True, help="independently established shadow allocation budget")
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if args.budget_mib <= 0:
        parser.error("budget must be positive")
    report = {"schema": SCHEMA, "policy": POLICY, "budget_bytes": args.budget_mib * 1024**2, "trials": {}}
    try:
        for manifest, log in args.run:
            context, limits, tier, trial = read_trial(manifest, log)
            if report.setdefault("context", context) != context or report.setdefault("limits", limits) != limits:
                raise ValueError("all captures must share the same device context and GL limits")
            previous = report["trials"].get(tier)
            if previous:
                if any(previous[key] != trial[key] for key in trial if key != "p95_ms"):
                    raise ValueError(f"{tier} captures must match in depth format, window and AA")
                trial["p95_ms"] = max(previous["p95_ms"], trial["p95_ms"])
            report["trials"][tier] = trial
        with NamedTemporaryFile(mode="w", dir=args.output.parent, delete=False) as staged:
            json.dump(report, staged, indent=2)
            staged.write("\n")
        Path(staged.name).replace(args.output)
    except (KeyError, OSError, TypeError, ValueError) as exc:
        parser.error(str(exc))
    for tier, trial in report["trials"].items():
        print(f"{tier} prior FBO and {trial['msaa_observed_samples']}x observed AA, worst p95 {trial['p95_ms']:.1f} ms")


if __name__ == "__main__":
    main()
