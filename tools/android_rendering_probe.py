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


def build(out, godot, profile_matrix=False):
    with tempfile.TemporaryDirectory() as tmp:
        game = Path(tmp) / "game"
        shutil.copytree(ROOT / "game", game, ignore=shutil.ignore_patterns(".godot"))
        script_name = "opaque_profile_visibility.gd" if profile_matrix else "opaque_visibility.gd"
        script = game / "tests/rendering" / script_name
        if profile_matrix:
            # The physical A/B must still be able to submit unqualified settings.
            # Bypass the fallback only in the disposable diagnostic export.
            quality = game / "scripts/lighting/render_quality.gd"
            source = quality.read_text()
            original = '    if os_name != "Android" or renderer != "gl_compatibility":'
            if source.count(original) != 1:
                raise ValueError("Cannot isolate the PowerVR policy in the test export")
            quality.write_text(source.replace(original,
                '    if os_name != "Android" or renderer != "gl_compatibility" or OS.has_feature("debug"):'))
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


def run(out, serial, profile_matrix=False, cold_profile=None):
    adb = ["adb", "-s", serial]
    subprocess.run(adb + ["wait-for-device"], check=True, timeout=90)
    subprocess.run(adb + ["install", "--no-streaming", "-r", str(out / "frameprobe.apk")],
                   check=True, timeout=300)
    # A previous successful result must never pass a new run.
    subprocess.run(adb + ["shell", "am", "force-stop", PACKAGE], check=True)
    subprocess.run(adb + ["shell", "run-as", PACKAGE, "rm", "-f", REPORT], check=True)
    if profile_matrix:
        mode_file = "files/opaque-cold-profile.txt"
        subprocess.run(adb + ["shell", "run-as", PACKAGE, "mkdir", "-p", "files"], check=True)
        if cold_profile:
            subprocess.run(adb + ["shell", f"run-as {PACKAGE} sh -c 'echo {cold_profile} > {mode_file}'"], check=True)
        else:
            subprocess.run(adb + ["shell", "run-as", PACKAGE, "rm", "-f", mode_file], check=True)
    subprocess.run(adb + ["shell", "am", "start", "-a", "android.intent.action.MAIN",
                          "-c", "android.intent.category.LAUNCHER", "-p", PACKAGE], check=True)
    deadline = time.monotonic() + 600
    pid = None
    try:
        while time.monotonic() < deadline:
            if not pid:
                running = subprocess.run(adb + ["shell", "pidof", PACKAGE], capture_output=True,
                                         text=True, timeout=30)
                ids = running.stdout.split()
                if ids and ids[0].isdigit():
                    pid = ids[0]
            result = subprocess.run(adb + ["exec-out", "run-as", PACKAGE, "cat", REPORT],
                                    capture_output=True, timeout=30)
            try:
                report = json.loads(result.stdout)
            except (ValueError, UnicodeError):
                # FileAccess opens the destination before the last write completes.
                time.sleep(5)
                continue
            (out / "android-opaque.json").write_text(json.dumps(report, indent=2) + "\n")
            if profile_matrix:
                expected = 2 if cold_profile else 48
                if len(report.get("cases", [])) != expected:
                    raise RuntimeError("Incomplete Android profile matrix, see android-opaque.json")
                print(f"Collected {expected} configured A/B cases on {report['adapter']}")
                return
            if report.get("passed") is not True or len(report.get("cases", [])) != 60:
                raise RuntimeError("Android opaque surface gate failed, see android-opaque.json")
            print(f"PASS: 60 Android framebuffer cases on {report['adapter']} / {report['api']}")
            return
        raise TimeoutError("No complete Android framebuffer report within 600 s")
    finally:
        # Save render markers for this app process only, including startup.
        if pid:
            log = subprocess.run(adb + ["logcat", "-d", f"--pid={pid}", "-s", "godot"],
                                 capture_output=True, timeout=30).stdout
        else:
            (out / "android-render.log").write_text("Probe process ID was unavailable.\n")
            log = None
        markers = (b"OPAQUE_", b"Program linking failed", b"GL_MAX_FRAGMENT_UNIFORM_VECTORS", b"OpenGL API",
                   b"framebuffer", b"GL_OUT_OF_MEMORY", b"GL_INVALID_OPERATION")
        if log is not None:
            lines = [line for line in log.splitlines() if any(key in line for key in markers)]
            (out / "android-render.log").write_bytes(b"\n".join(lines) + b"\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["build", "run"])
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--serial")
    parser.add_argument("--profile-matrix", action="store_true")
    parser.add_argument("--cold-profile", choices=["HIGH", "ULTRA"])
    args = parser.parse_args()
    if args.cold_profile and not args.profile_matrix:
        parser.error("--cold-profile requires --profile-matrix")
    out_dir = args.out.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    if args.action == "build":
        build(out_dir, args.godot, args.profile_matrix)
    elif args.serial:
        run(out_dir, args.serial, args.profile_matrix, args.cold_profile)
    else:
        parser.error("run requires --serial")
