#!/usr/bin/env python3
"""Check the actual stable and QA recorder policies in a pinned Linux release template."""
import argparse
import json
import os
from pathlib import Path
import shutil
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
        "build_version":box.build_identity().version,
        "inert":box.process_mode == Node.PROCESS_MODE_DISABLED and box.get_child_count() == 0
            and box.engine_log == null and box.journal == null and box.reports == null}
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
        editor_env = dict(os.environ, XDG_CACHE_HOME=str(tmp / "cache"), XDG_CONFIG_HOME=str(tmp / "config"),
                          XDG_DATA_HOME=str(tmp / "editor-data"))
        subprocess.run([command, "--headless", "--editor", "--path", project, "--import"],
                       env=editor_env, stdout=subprocess.DEVNULL, check=True)
        for channel in ("stable", "qa"):
            pack = tmp / (channel + ".pck")
            stamp = {"channel":channel, "version_code":69, "commit":"synthetic"}
            (project / "black_box_build.json").write_text(json.dumps(stamp))
            subprocess.run([command, "--headless", "--path", project, "--export-pack", "Linux x86_64", pack],
                           env=editor_env, stdout=subprocess.DEVNULL, check=True)
            binary = tmp / (channel + ".x86_64")
            shutil.copy2(template, binary)
            for opted_in in (False, True):
                data = tmp / f"{channel}-{opted_in}"
                if opted_in:
                    profile = data / "godot/app_userdata/Nitro Wheelz"
                    profile.mkdir(parents=True)
                    (profile / "nitro_dev.cfg").write_text("[developer]\nblack_box_recording=true\n")
                env = dict(os.environ, XDG_DATA_HOME=str(data), XDG_CONFIG_HOME=str(data / "cfg"))
                process = subprocess.run([binary, "--headless", "--audio-driver", "Dummy"],
                                         env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                         cwd=tmp, timeout=120)
                logs = process.stdout
                assert process.returncode == 0, logs
                assert "SCRIPT ERROR" not in logs, logs
                gate = json.loads(next(line.removeprefix("BLACK_BOX_GATE ") for line in logs.splitlines()
                                       if line.startswith("BLACK_BOX_GATE ")))
                enabled = channel == "qa" and opted_in
                sessions = list(data.rglob("black_box/sessions/*/session.json"))
                assert not gate["editor"] and gate["active"] == enabled and gate["inert"] != enabled, gate
                assert len(sessions) == int(enabled), sessions
                print(f"PASS: {channel} template, opt-in={opted_in}, recorder={enabled}, sessions={len(sessions)}")



if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--template", required=True, type=Path,
                        help="pinned executable linux_release.x86_64")
    run(parser.parse_args().template.resolve())
