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


def build(out):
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
        text = re.sub(r'^package/unique_name=.*$', f'package/unique_name="{PACKAGE}"', text, flags=re.M)
        text = re.sub(r'^package/name=.*$', 'package/name="Nitro Black Box LAB"', text, flags=re.M)
        cfg.write_text(text)
        (project / "black_box_build.json").write_text(json.dumps({
            "channel":"lab", "version_code":code, "commit":head}) + "\n")
        apk = out.resolve() / f"Nitro-Black-Box-LAB-{head[:12]}.apk"
        apk.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(["godot","--headless","--editor","--path",project,"--import"], check=True)
        subprocess.run(["godot","--headless","--path",project,"--export-debug","Android Debug",apk], check=True)
        with zipfile.ZipFile(apk) as packaged:
            assert packaged.testzip() is None
        subprocess.run(["python3", ROOT / "tools/apk_identity.py", apk,
                        "--expect-package",PACKAGE,"--min-version-code",str(code)], check=True)
        print(f"LAB APK {apk}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    build(parser.parse_args().out)
