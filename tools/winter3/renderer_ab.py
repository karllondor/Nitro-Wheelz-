#!/usr/bin/env python3
"""Export the same Winter A120 ARM64 game with two Android renderer settings."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
PRESET = "Winter 3 Android ARM64 LAB"


def replace_setting(text, before, after):
    if text.count(before) != 1:
        raise ValueError(f"Expected exactly one setting {before!r}")
    return text.replace(before, after)


def game_payload(apk):
    # The index records the size and checksum of the renderer-specific project.binary.
    with ZipFile(apk) as archive:
        return {
            entry.filename: hashlib.sha256(archive.read(entry)).hexdigest()
            for entry in archive.infolist()
            if entry.filename.startswith(("assets/", "lib/"))
            and entry.filename not in {"assets/project.binary", "assets/assets.sparsepck"}
        }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    out = parser.parse_args().output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    engine = os.environ.get("GODOT_BIN", "godot")
    if not subprocess.check_output([engine, "--version"], text=True).startswith("4.7.2.stable."):
        raise ValueError("Use the repository's pinned Godot 4.7.2")

    with tempfile.TemporaryDirectory(prefix="winter-a120-") as temp:
        game = Path(temp) / "game"
        shutil.copytree(ROOT / "game", game, ignore=shutil.ignore_patterns(".godot"))
        config = game / "project.godot"
        project = replace_setting(config.read_text(), "rendering_device/fallback_to_opengl3=true",
                                  "rendering_device/fallback_to_opengl3=false")
        preset_file = game / "export_presets.cfg"
        presets = preset_file.read_text()
        preset = (ROOT / "tools/winter3/arm64-preset.cfg").read_text()
        preset = replace_setting(preset, 'custom_features="winter3_lab"',
                                 'custom_features="winter3_lab,winter_a120"')
        base_package = preset.split('package/unique_name="', 1)[1].split('"', 1)[0]
        command = [engine, "--headless", "--path", str(game)]
        subprocess.run(command + ["--import"], check=True)
        outputs = []
        for variant, renderer in (("GL", "gl_compatibility"), ("VULKAN", "mobile")):
            package = f"{base_package}.a120.{variant.lower()}"
            title = f"Nitro Winter A120 {variant}"
            variant_preset = replace_setting(preset, f'package/unique_name="{base_package}"',
                                             f'package/unique_name="{package}"')
            variant_preset = replace_setting(variant_preset, 'package/name="Nitro Winter 3 LAB"',
                                             f'package/name="{title}"')
            preset_file.write_text(presets + variant_preset)
            config.write_text(replace_setting(project, 'renderer/rendering_method.mobile="mobile"',
                                               f'renderer/rendering_method.mobile="{renderer}"'))
            apk = out / f"Winter-A120-{variant}.apk"
            subprocess.run(command + ["--export-debug", PRESET, str(apk)], check=True)
            subprocess.run(["python3", ROOT / "tools/apk_identity.py", apk, "--expect-package", package],
                           check=True)
            outputs.append(apk)
        gl, vulkan = map(game_payload, outputs)
        if not gl or gl != vulkan:
            raise ValueError("The two APKs must contain identical game resources and native libraries")
        print(f"{len(gl)} matching Android payload entries")


if __name__ == "__main__":
    main()
