"""Stage an isolated, exportable Voxel Snow lab alongside the Nitro checkout."""
import argparse
import hashlib
import json
import re
from pathlib import Path
import shutil
import subprocess
import tempfile
from urllib.request import urlopen
from zipfile import ZipFile

LAB = Path(__file__).resolve().parent
ROOT = LAB.parents[1]
ARCHIVE_URL = "https://github.com/Zylann/godot_voxel/releases/download/v1.7x/GodotVoxelExtension.zip"
ARCHIVE_SHA = "600737572a5e25541ba6f503e842a3717ba19afafa5474510a6ceff995a1d2d8"
LAB_CAR_FILES = ("assets/cars/lada_2106/*", "assets/cars/wheels/wheel_lada_5spoke*", "assets/cars/wheels/wheels.json")



def export_presets(stage):
    """Include script preloads and named GDScript classes in both native exports.

    The editor dependency picker does not follow every GDScript preload. The
    car body, wheels, their textures and the shadow proxy also load by path.
    """
    scripts = [*stage.glob("scripts/**/*.gd"), *stage.glob("lab/*.gd")]
    classes = {}
    for script in scripts:
        name = re.search(r"^class_name (\w+)", script.read_text(), re.M)
        if name:
            classes[name[1]] = script
    queue = [stage / p for p in ("lab/main.tscn", "lab/main.gd", "addons/zylann.voxel/voxel.gdextension",
             "scripts/vehicles/shadow_meshes/red.res")]
    for pattern in LAB_CAR_FILES:
        queue.extend(p for p in stage.glob(pattern) if p.suffix in {".png", ".glb"})
    included = set()
    while queue:
        path = queue.pop()
        if path in included:
            continue
        included.add(path)
        if path.suffix not in {".gd", ".tscn", ".gdshader", ".gdshaderinc"}:
            continue
        code = path.read_text()
        for name in set(re.findall(r"\b[A-Za-z_]\w*\b", code)).intersection(classes):
            queue.append(classes[name])
        for name in re.findall(r'(?:preload\(|extends |#include )"res://([^"]+)"', code):
            dependency = stage / name
            if dependency.is_file():
                queue.append(dependency)
    names = sorted("res://" + p.relative_to(stage).as_posix() for p in included)
    cfg = (LAB / "export_presets.cfg").read_text()
    (stage / "export_presets.cfg").write_text(cfg.replace("PACKED_LAB_RESOURCES",
             "PackedStringArray(" + ", ".join(map(json.dumps, names)) + ")"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--archive", type=Path, help="local GodotVoxelExtension.zip from release v1.7x")
    args = parser.parse_args()
    dest = args.destination.resolve()
    if dest.exists() or dest.is_relative_to(ROOT):
        parser.error("choose a new staging directory outside the checkout")
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dest.parent) as scratch:
        scratch = Path(scratch)
        archive = args.archive or scratch / "extension.zip"
        if args.archive is None:
            with urlopen(ARCHIVE_URL, timeout=120) as src, archive.open("wb") as dst:
                shutil.copyfileobj(src, dst)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != ARCHIVE_SHA:
            raise ValueError("incorrect Voxel Tools release digest")
        stage = scratch / "stage"
        for raw in subprocess.check_output(["git", "ls-files", "-z", "game/"], cwd=ROOT).split(b"\0"):
            if raw:
                source = ROOT / raw.decode()
                relative = source.relative_to(ROOT / "game")
                # Only the red Lada and its factory wheel are used by this project.
                # Other GLBs would still be imported by the editor before export.
                if relative.parts[:2] == ("assets", "cars") and not any(relative.match(p) for p in LAB_CAR_FILES):
                    continue
                out = stage / relative
                out.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, out)
        with ZipFile(archive) as package:
            package.extractall(stage)  # the entire archive is authenticated above
        shutil.copytree(LAB / "runtime", stage / "lab")
        shutil.copytree(LAB / "licenses", stage / "lab" / "licenses")
        shutil.copyfile(stage / "addons/zylann.voxel/LICENSE.md", stage / "lab/licenses/VoxelTools.txt")
        config = stage / "project.godot"
        cfg = config.read_text()
        for old, new in [('config/name="Nitro Wheelz"', 'config/name="Nitro Voxel Snow LAB"'),
                         ('run/main_scene="res://scenes/boot.tscn"', 'run/main_scene="res://lab/main.tscn"')]:
            if cfg.count(old) != 1:
                raise ValueError(f"unexpected project setting: {old}")
            cfg = cfg.replace(old, new)
        cfg = re.sub(r"(?ms)^\[autoload\].*?(?=^\[)", "", cfg)
        config.write_text(cfg.replace("config/quit_on_go_back=false", "config/quit_on_go_back=true"))
        # Parallel headless GLB texture imports failed intermittently on 4.7.2.
        # Serialize this stage's editor import independently of game rendering.
        (stage / "override.cfg").write_text("[editor]\nimport/use_multiple_threads=false\n")
        export_presets(stage)
        stage.rename(dest)
    print(dest)


if __name__ == "__main__":
    main()
