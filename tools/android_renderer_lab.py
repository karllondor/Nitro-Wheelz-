"""Run both instrumented APKs serially on one connected handset or emulator."""
import argparse
import json
from pathlib import Path
import subprocess
import time

PACKAGE = "com.karllondor.nitrowheelz.lab.renderer89.probe"
REPORT = "files/renderer89/run.json"


def run(out, serial, method):
    adb = ["adb", "-s", serial]
    subprocess.run(adb + ["install", "--no-streaming", "-r", str(out / f"probe-{method}.apk")], check=True)
    subprocess.run(adb + ["shell", "am", "force-stop", PACKAGE], check=True)
    subprocess.run(adb + ["shell", "run-as", PACKAGE, "rm", "-f", REPORT, "files/renderer89/chase.png"], check=True)
    subprocess.run(adb + ["shell", "am", "start", "-W", "-a", "android.intent.action.MAIN",
                          "-c", "android.intent.category.LAUNCHER", "-p", PACKAGE], check=True)
    start = time.monotonic()
    deadline = start + 720
    pid = subprocess.check_output(adb + ["shell", "pidof", PACKAGE], text=True).strip().split()[0]
    try:
        while time.monotonic() < deadline:
            result = subprocess.run(adb + ["exec-out", "run-as", PACKAGE, "cat", REPORT], capture_output=True)
            try:
                record = json.loads(result.stdout)
            except (ValueError, UnicodeError):
                if time.monotonic() - start > 15 and subprocess.run(
                        adb + ["shell", "pidof", PACKAGE], capture_output=True).returncode:
                    raise RuntimeError(f"{method} stopped before writing the measurement")
                if method == "mobile" and time.monotonic() - start > 45:
                    errors = subprocess.run(adb + ["logcat", "-d", "--pid", pid, "-s", "godot:E"],
                                            capture_output=True, text=True).stdout
                    if errors.count("Couldn't present to Vulkan queue") >= 3:
                        raise RuntimeError("Repeated Vulkan presentation errors without a completed measurement")
                time.sleep(3)
                continue
            (out / f"android-{method}.json").write_text(json.dumps(record, indent=2))
            with (out / f"android-{method}.png").open("wb") as frame:
                subprocess.run(adb + ["exec-out", "run-as", PACKAGE, "cat", "files/renderer89/chase.png"],
                               stdout=frame, check=True)
            diagnostics = subprocess.check_output(adb + ["logcat", "-d", "--pid", pid, "-s", "godot:E"], text=True)
            if "Program linking failed" in diagnostics or "Shader compilation failed" in diagnostics:
                raise RuntimeError(f"{method} produced a shader error")
            if record.get("viewport_sample_colors", 0) < 32:
                raise RuntimeError(f"{method} produced an empty or uniform viewport")
            if record["method"] != method or len(record["cases"]) != 4 or any(
                    len(case["ms"]) != 60 for case in record["cases"].values()):
                raise RuntimeError("Unexpected renderer or incomplete benchmark")
            print(method, record["quality"]["adapter"], record["quality"]["window_px"])
            for name, case in record["cases"].items():
                ms = sorted(case["ms"])
                print(f"{name}: {1000 * len(ms) / sum(ms):.2f} fps, p95 {ms[56]:.2f} ms")
            return record
        raise TimeoutError(f"No complete {method} run")
    finally:
        with (out / f"android-{method}.log").open("w") as stream:
            subprocess.run(adb + ["logcat", "-d", "--pid", pid], stdout=stream)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--serial", required=True)
    parser.add_argument("--method", choices=["gl_compatibility", "mobile"])
    args = parser.parse_args()
    if args.method:
        run(args.out, args.serial, args.method)
        raise SystemExit(0)
    runs = []
    failures = []
    for method in ("gl_compatibility", "mobile"):
        try:
            runs.append(run(args.out, args.serial, method))
        except (RuntimeError, TimeoutError, subprocess.CalledProcessError) as error:
            failures.append(f"{method}: {error}")
    if failures:
        raise SystemExit("\n".join(failures))
    if runs[0]["pose"] != runs[1]["pose"] or runs[0]["quality"]["window_px"] != runs[1]["quality"]["window_px"]:
        raise SystemExit("Unmatched Android poses or output dimensions")
