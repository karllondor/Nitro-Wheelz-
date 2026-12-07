#!/usr/bin/env python3
"""Check the actual stable and QA recorder policies in a pinned Linux release template."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PROBE = """extends Node
func _ready() -> void:
    call_deferred("probe")

func probe() -> void:
    var box = get_node("/root/BlackBox")
    var result := {"active":bool(box.active), "editor":OS.has_feature("editor"),
        "build_version":box.build_identity().version}
    print("BLACK_BOX_GATE ", JSON.stringify(result))
    get_tree().quit()
"""


def run(template):
    command = os.environ.get("GODOT_BIN", "godot")
    with tempfile.TemporaryDirectory(prefix="black-box-channels-") as scratch:
        tmp = Path(scratch)
        subprocess.run(["git", "archive", "HEAD", "game", "-o", tmp / "source.tar"],
                       cwd=ROOT, check=True)
        with tarfile.open(tmp / "source.tar") as src:
            src.extractall(tmp, filter="data")
        project = tmp / "game"
        cfg = project / "project.godot"
        cfg.write_text(cfg.read_text().replace('AndroidBack="*res://scripts/ui/android_back.gd"',
            'AndroidBack="*res://scripts/ui/android_back.gd"\nGateProbe="*res://tests/gate_probe.gd"'))
        (project / "tests/gate_probe.gd").write_text(PROBE)
        subprocess.run([command, "--headless", "--editor", "--path", project, "--import"],
                       stdout=subprocess.DEVNULL, check=True)
        for channel in ("stable", "qa"):
            pack = tmp / (channel + ".pck")
            stamp = {"channel":channel, "version_code":69, "commit":"synthetic"}
            (project / "black_box_build.json").write_text(json.dumps(stamp))
            subprocess.run([command, "--headless", "--path", project, "--export-pack", "Linux x86_64", pack],
                           stdout=subprocess.DEVNULL, check=True)
            data = tmp / channel
            env = dict(os.environ, XDG_DATA_HOME=str(data), XDG_CONFIG_HOME=str(data / "cfg"))
            logs = subprocess.run([template, "--headless", "--audio-driver", "Dummy", "--main-pack", pack],
                                  env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                  timeout=120, check=True).stdout
            assert "SCRIPT ERROR" not in logs, logs
            gate = json.loads(next(line.removeprefix("BLACK_BOX_GATE ") for line in logs.splitlines()
                                   if line.startswith("BLACK_BOX_GATE ")))
            sessions = list(data.rglob("black_box/sessions/*/session.json"))
            assert not gate["editor"] and gate["active"] == (channel == "qa"), gate
            assert len(sessions) == int(channel == "qa"), sessions
            print(f"PASS: {channel} release template, recorder={gate['active']}, sessions={len(sessions)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--template", required=True, type=Path,
                        help="pinned executable linux_release.x86_64")
    run(parser.parse_args().template.resolve())
