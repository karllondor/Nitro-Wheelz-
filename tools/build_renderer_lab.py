#!/usr/bin/env python3
"""Export #89 from a clean staging copy of the specified Git revision."""
import argparse
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "com.karllondor.nitrowheelz.lab.renderer89"


def build(out, revision, probe=None, compatibility=False, direct_present=False):
    out = out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    godot = os.environ.get("GODOT_BIN", "godot")
    version = subprocess.check_output([godot, "--version"], text=True).strip()
    if not version.startswith("4.7.2.stable."):
        raise ValueError(f"Godot 4.7.2 required, found {version}")
    with tempfile.TemporaryDirectory() as folder:
        with tempfile.TemporaryFile() as data:
            subprocess.run(["git", "archive", revision, "game"], cwd=ROOT, stdout=data, check=True)
            data.seek(0)
            with tarfile.open(fileobj=data) as archive:
                archive.extractall(folder, filter="data")
        game = Path(folder) / "game"
        presets = game / "export_presets.cfg"
        package = PACKAGE + (".probe" if probe else ".gl" if compatibility else "")
        title = "Nitro Wheelz Renderer LAB GL" if compatibility else "Nitro Wheelz Renderer LAB"
        if direct_present:
            if compatibility or probe == "gl_compatibility":
                raise ValueError("Direct Vulkan presentation needs the Mobile renderer")
            if not probe:
                package = PACKAGE + ".direct"
                title = "Nitro Wheelz Renderer LAB Vulkan Direct"
            settings = game / "project.godot"
            source = settings.read_text()
            if source.count("[display]") != 1 or "frame_pacing/android/enable_frame_pacing=true" in source:
                raise ValueError("Unexpected Godot frame pacing configuration")
            if "frame_pacing/android/enable_frame_pacing=false" not in source:
                settings.write_text(source.replace("[display]", "[display]\nwindow/frame_pacing/android/enable_frame_pacing=false"))
        text = presets.read_text()
        default = 'package/unique_name="com.karllondor.nitrowheelz"'
        if text.count(default) != 1:
            raise ValueError("Unexpected source Android package")
        presets.write_text(text.replace(default, f'package/unique_name="{package}"')
                           .replace('package/name="Nitro Wheelz"', f'package/name="{title}"'))
        if compatibility:
            settings = game / "project.godot"
            source = settings.read_text()
            mobile_setting = 'renderer/rendering_method.mobile="mobile"'
            if source.count(mobile_setting) != 1:
                raise ValueError("Unexpected Android renderer setting")
            settings.write_text(source.replace(mobile_setting, 'renderer/rendering_method.mobile="gl_compatibility"'))
        if probe:
            script = game / "tests/renderer_migration_capture.gd"
            script.write_text("class_name NitroRendererProbe\n" + script.read_text())
            bootstrap = game / "tests/renderer_probe.tscn"
            bootstrap.write_text('[gd_scene format=3]\n[node name="Lab" type="Node"]\n')
            settings = game / "project.godot"
            source = settings.read_text()
            for expected in ['run/main_scene="res://scenes/boot.tscn"', 'renderer/rendering_method.mobile="mobile"']:
                if source.count(expected) != 1:
                    raise ValueError(f"Unexpected project setting {expected}")
            settings.write_text(source.replace('run/main_scene="res://scenes/boot.tscn"',
                'run/main_scene="res://tests/renderer_probe.tscn"\nrun/main_loop_type="NitroRendererProbe"')
                .replace('renderer/rendering_method.mobile="mobile"', f'renderer/rendering_method.mobile="{probe}"')
                + f'\n[renderer_lab]\nbenchmark_method="{probe}"\n')
        command = [godot, "--headless", "--path", str(game)]
        subprocess.run(command + ["--import"], check=True)
        apk = out / "Nitro-Wheelz-Renderer-LAB.apk"
        if probe:
            apk = out / f"probe-{probe}.apk"
        elif direct_present:
            apk = out / "Nitro-Wheelz-Renderer-LAB-Vulkan-Direct.apk"
        elif compatibility:
            apk = out / "Nitro-Wheelz-Renderer-LAB-GL.apk"
        subprocess.run(command + ["--export-debug", "Android Debug", str(apk)], check=True)
        subprocess.run(["python3", ROOT / "tools/apk_identity.py", apk, "--expect-package", package], check=True)
        if not probe and not compatibility and not direct_present:
            subprocess.run(command + ["--export-release", "Linux x86_64",
                           str(out / "Nitro-Wheelz-Renderer-LAB.x86_64")], check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--revision", default="HEAD")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--compatibility", action="store_true", help="Export the normal game with the Android OpenGL recovery package ID")
    mode.add_argument("--probe", choices=["gl_compatibility", "mobile"])
    parser.add_argument("--direct-present", action="store_true", help="Test Vulkan presentation without Android Swappy")
    args = parser.parse_args()
    build(args.out, args.revision, args.probe, args.compatibility, args.direct_present)
