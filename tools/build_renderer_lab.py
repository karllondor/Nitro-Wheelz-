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


def build(out, revision, probe=None):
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
        package = PACKAGE + (".probe" if probe else "")
        text = presets.read_text()
        default = 'package/unique_name="com.karllondor.nitrowheelz"'
        if text.count(default) != 1:
            raise ValueError("Unexpected source Android package")
        presets.write_text(text.replace(default, f'package/unique_name="{package}"')
                           .replace('package/name="Nitro Wheelz"', 'package/name="Nitro Wheelz Renderer LAB"'))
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
        apk = out / ("probe-" + probe + ".apk" if probe else "Nitro-Wheelz-Renderer-LAB.apk")
        subprocess.run(command + ["--export-debug", "Android Debug", str(apk)], check=True)
        subprocess.run(["python3", ROOT / "tools/apk_identity.py", apk, "--expect-package", package], check=True)
        if not probe:
            subprocess.run(command + ["--export-release", "Linux x86_64",
                           str(out / "Nitro-Wheelz-Renderer-LAB.x86_64")], check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--revision", default="HEAD")
    parser.add_argument("--probe", choices=["gl_compatibility", "mobile"])
    args = parser.parse_args()
    build(args.out, args.revision, args.probe)
