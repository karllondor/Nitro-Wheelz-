"""Prepare a disposable, independently exportable Godot project outside the checkout."""
import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile
from urllib.request import urlopen
from zipfile import ZipFile

LAB = Path(__file__).resolve().parent
ROOT = LAB.parents[1]
TAG = "v1.1.0-stable"
URL = f"https://github.com/TokisanGames/Terrain3D/releases/download/{TAG}/Terrain3D_{TAG}.zip"
SHA256 = "51b78bc758f5759cbc8eaaab14e5cf4e8661717e265fdd760f5abf945f15b243"


def install(project, archive):
    if hashlib.sha256(archive.read_bytes()).hexdigest() != SHA256:
        raise ValueError("Terrain3D archive SHA-256 mismatch")
    addon = "addons/terrain_3d/"
    with ZipFile(archive) as z:
        files = ["terrain.gdextension", "icons/terrain3d.svg", "LICENSE.txt"]
        for name in z.namelist():
            if name.startswith(tuple(addon + "bin/libterrain." + p for p in
                                     ("linux.", "windows.", "android.", "web."))):
                files.append(name.removeprefix(addon))
        for name in files:
            z.extract(addon + name, project)


def replace(path, before, after):
    source = path.read_text(encoding='utf-8')
    if source.count(before) != 1:
        raise ValueError(f"Unexpected {path.name} setting: {before}")
    path.write_text(source.replace(before, after), encoding='utf-8')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("destination", type=Path, help="new directory outside repository")
    mode = p.add_mutually_exclusive_group()
    mode.add_argument("--archive", type=Path, help="use an already downloaded release ZIP")
    mode.add_argument("--original-only", action="store_true", help="omit GDExtension entirely")
    p.add_argument("--qualify", action="store_true", help="enable manual trials on unqualified targets")
    args = p.parse_args()
    dest = args.destination.resolve()
    if dest.exists() or dest.is_relative_to(ROOT):
        p.error("destination must be new and outside the checkout")
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        project = Path(tmp) / "project"
        project.mkdir()
        tracked = subprocess.check_output(["git", "ls-files", "-z", "game/"], cwd=ROOT)
        for raw in tracked.split(b"\0"):
            if raw:
                src = ROOT / raw.decode()
                out = project / src.relative_to(ROOT / "game")
                out.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(src, out)
        shutil.copytree(LAB / "runtime", project / "lab")
        shutil.copytree(LAB / "tests", project / "lab/tests", ignore=shutil.ignore_patterns("*.ps1", "*.py", "*.sh"))
        cfg = project / "project.godot"
        replace(cfg, 'config/name="Nitro Wheelz"', 'config/name="Nitro Wheelz Tatra Laboratory"')
        replace(cfg, 'run/main_scene="res://scenes/boot.tscn"', 'run/main_scene="res://lab/menu.tscn"')
        with cfg.open("a", encoding='utf-8') as f:
            f.write("\n[tatra_lab]\nqualification_build=" + str(args.qualify).lower() + "\n")
        presets = project / "export_presets.cfg"
        replace(presets, "architectures/x86_64=true", "architectures/x86_64=false")
        replace(presets, "package/signed=true", "package/signed=false")
        if not args.original_only:
            archive = args.archive
            if archive is None:
                archive = Path(tmp) / "terrain3d.zip"
                with urlopen(URL, timeout=90) as remote, archive.open("wb") as local:
                    shutil.copyfileobj(remote, local)
            install(project, archive)
            replace(presets, "variant/extensions_support=false", "variant/extensions_support=true")
            presets.write_text(presets.read_text(encoding='utf-8').replace('include_filter="*.json"',
                              'include_filter="*.json,lab/licenses/*.txt,lab/licenses/*.md"'), encoding='utf-8')
            shutil.copytree(LAB / "licenses", project / "lab/licenses")
        project.rename(dest)
    print(dest)


if __name__ == "__main__":
    main()
