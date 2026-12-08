#!/usr/bin/env python3
"""Export a side-by-side #130 device-test APK from a committed tree.

Uses the installed pinned Godot, standard Android SDK, templates and local
debug signing settings. Official export presets are edited only in a temp copy.
"""
import argparse
import json
import re
from pathlib import Path
import subprocess
import tarfile
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "com.karllondor.nitrowheelz.lab.blackbox"


def register_test_driver(settings, driver):
    """Add an autoload to the disposable game project after the normal game services."""
    anchor = 'AndroidBack="*res://scripts/ui/android_back.gd"'
    if settings.count(anchor) != 1:
        raise ValueError("Expected the standard AndroidBack autoload in the test project")
    return settings.replace(anchor, anchor + f'\nBlackBoxTest="*res://tests/{driver}.gd"')


def build(out, endurance=None, seconds=3600, cycles=30, picker=False):
    head = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    with tempfile.TemporaryDirectory(prefix="nitro-lab-") as tmp:
        tmp = Path(tmp)
        archive = tmp / "source.tar"
        subprocess.run(["git", "archive", "-o", archive, head, "game"], cwd=ROOT, check=True)
        with tarfile.open(archive) as src:
            src.extractall(tmp, filter="data")
        project = tmp / "game"
        cfg = project / "export_presets.cfg"
        text = cfg.read_text()
        code = int(re.search(r"^version/code=(\d+)$", text, re.M)[1])
        package = PACKAGE + (".endurance" if endurance else ".picker" if picker else "")
        text = re.sub(r'^package/unique_name=.*$', f'package/unique_name="{package}"', text, flags=re.M)
        text = re.sub(r'^package/name=.*$', 'package/name="Nitro Black Box LAB"', text, flags=re.M)
        cfg.write_text(text)
        if picker or endurance:
            # Android launchers may discard script arguments. An autoload in
            # the disposable test project follows the normal app entry point.
            cfg = project / "project.godot"
            settings = cfg.read_text()
            driver = "black_box_android_picker" if picker else "black_box_endurance_driver"
            settings = register_test_driver(settings, driver)
            settings += f"\n[black_box_test]\nseconds={seconds}\ncycles={cycles}\n"
            if endurance == "off":
                # Keep the ordinary game autoload, UI and scene graph present.
                # Disable recording through its normal build-policy hook.
                adapter = "res://scripts/diagnostics/nitro_black_box.gd"
                (project / "tests/black_box_off.gd").write_text(
                    f'extends "{adapter}"\nfunc enabled_for_build() -> bool:\n    return false\n')
                settings = settings.replace(f'BlackBox="*{adapter}"', 'BlackBox="*res://tests/black_box_off.gd"')
            cfg.write_text(settings)
        (project / "black_box_build.json").write_text(json.dumps({
            "channel":"lab", "version_code":code, "commit":head}) + "\n")
        variant = f"endurance-{endurance}" if endurance else "picker" if picker else "LAB"
        apk = out.resolve() / f"Nitro-Black-Box-{variant}-{head[:12]}.apk"
        apk.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(["godot","--headless","--editor","--path",project,"--import"], check=True)
        subprocess.run(["godot","--headless","--path",project,"--export-debug","Android Debug",apk], check=True)
        with zipfile.ZipFile(apk) as packaged:
            assert packaged.testzip() is None
        subprocess.run(["python3", ROOT / "tools/apk_identity.py", apk,
                        "--expect-package",package,"--min-version-code",str(code)], check=True)
        print(f"LAB APK {apk}")
        return apk


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--endurance", choices=("on", "off"))
    mode.add_argument("--picker", action="store_true")
    parser.add_argument("--seconds", type=int, default=3600)
    parser.add_argument("--cycles", type=int, default=30)
    args = parser.parse_args()
    build(args.out, args.endurance, args.seconds, args.cycles, args.picker)
