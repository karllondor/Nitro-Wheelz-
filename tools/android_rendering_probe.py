"""Build and read the #141 framebuffer fixture on the selected ADB device."""
import argparse
import json
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "com.karllondor.nitrowheelz.lab.frameprobe"
REPORT = "files/opaque-visibility/opaque-visibility.json"


def build(out, godot):
    with tempfile.TemporaryDirectory() as tmp:
        game = Path(tmp) / "game"
        shutil.copytree(ROOT / "game", game, ignore=shutil.ignore_patterns(".godot"))
        script = game / "tests/rendering/opaque_visibility.gd"
        script.write_text("class_name NitroLabOpaqueProbe\n" + script.read_text())
        scene = script.with_name("lab_bootstrap.tscn")
        scene.write_text('[gd_scene format=3]\n\n[node name="LabBootstrap" type="Node"]\n')
        # Android launchers can ignore --script. Register the same SceneTree
        # used on desktop as the main loop in this temporary package only.
        settings = game / "project.godot"
        updated, count = re.subn(r"^run/main_scene=.*$",
                                 'run/main_scene="res://tests/rendering/lab_bootstrap.tscn"\n'
                                 'run/main_loop_type="NitroLabOpaqueProbe"',
                                 settings.read_text(), flags=re.M)
        if count != 1:
            raise ValueError("Expected one main scene setting")
        settings.write_text(updated)
        preset = game / "export_presets.cfg"
        updated, count = re.subn(r'^package/unique_name="[^"]*"$',
                                 f'package/unique_name="{PACKAGE}"', preset.read_text(), flags=re.M)
        if count != 1:
            raise ValueError("Expected one Android export package")
        preset.write_text(updated)
        subprocess.run([godot, "--headless", "--editor", "--path", game, "--import"], check=True)
        subprocess.run([godot, "--headless", "--path", game, "--export-debug",
                        "Android Debug", out / "frameprobe.apk"], check=True)


def run(out, serial):
    adb = ["adb", "-s", serial]
    subprocess.run(adb + ["wait-for-device"], check=True, timeout=90)
    subprocess.run(adb + ["install", "--no-streaming", "-r", str(out / "frameprobe.apk")],
                   check=True, timeout=300)
    # A previous successful result must never pass a new run.
    subprocess.run(adb + ["shell", "am", "force-stop", PACKAGE], check=True)
    subprocess.run(adb + ["shell", "run-as", PACKAGE, "rm", "-f", REPORT], check=True)
    subprocess.run(adb + ["shell", "am", "start", "-a", "android.intent.action.MAIN",
                          "-c", "android.intent.category.LAUNCHER", "-p", PACKAGE], check=True)
    deadline = time.monotonic() + 600
    try:
        while time.monotonic() < deadline:
            result = subprocess.run(adb + ["exec-out", "run-as", PACKAGE, "cat", REPORT],
                                    capture_output=True, timeout=30)
            try:
                report = json.loads(result.stdout)
            except (ValueError, UnicodeError):
                # FileAccess opens the destination before the last write completes.
                time.sleep(5)
                continue
            (out / "android-opaque.json").write_text(json.dumps(report, indent=2) + "\n")
            if report.get("passed") is not True or len(report.get("cases", [])) != 60:
                raise RuntimeError("Android opaque surface gate failed, see android-opaque.json")
            print(f"PASS: 60 Android framebuffer cases on {report['adapter']} / {report['api']}")
            return
        raise TimeoutError("No complete Android framebuffer report within 600 s")
    finally:
        # Extract render markers from this task's dedicated emulator.
        log = subprocess.run(adb + ["logcat", "-d", "-s", "godot"], capture_output=True, timeout=30)
        markers = (b"OPAQUE_", b"Program linking failed", b"GL_MAX_FRAGMENT_UNIFORM_VECTORS", b"OpenGL API")
        (out / "android-render.log").write_bytes(b"\n".join(line for line in log.stdout.splitlines()
                                                           if any(key in line for key in markers)) + b"\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["build", "run"])
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--serial")
    args = parser.parse_args()
    out_dir = args.out.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    if args.action == "build":
        build(out_dir, args.godot)
    elif args.serial:
        run(out_dir, args.serial)
    else:
        parser.error("run requires --serial")
