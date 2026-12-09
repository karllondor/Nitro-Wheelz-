#!/usr/bin/env python3
"""Runtime contract, real process kill, truncated log and privacy negative controls."""
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SECRETS = [b"player@example.invalid", b"PRIVATE_PERSON", b"192.0.2.1", b"fAkE_T0kEn_130"]
ENTRY = [os.environ.get("GODOT_BIN", "godot"), "--headless", "--path", str(ROOT / "game"), "--script",
         "res://tests/black_box_contract.gd", "--"]


def main():
    with tempfile.TemporaryDirectory(prefix="nitro-black-box-") as tmp:
        profile = Path(tmp) / "data/godot/app_userdata/Nitro Wheelz"
        profile.mkdir(parents=True)
        (profile / "black-box-test-profile").touch()
        env = dict(os.environ, XDG_DATA_HOME=str(Path(tmp) / "data"),
                   XDG_CONFIG_HOME=str(Path(tmp) / "config"))
        # Player content belongs to the host game. Use opaque bytes for files
        # the recorder must never open, change, or export.
        sentinels = {
            "nitro_track_private.json": b'{"id":"custom","name":"PRIVATE_PERSON"}',
            "cinematic_replays/synthetic.nwr": SECRETS[0],
            "nitro_settings.cfg": b'[player]\nvolume=0.375\n',
            "nitro_driver.cfg": b'[player]\ndriver_name="PRIVATE_PERSON"\n',
            "nitro_local_runs.json": b'{"synthetic":[]}',
            "nitro_park.cfg": b'[stars]\nsynthetic=3\n',
            "nitro_garage.cfg": b'[garage]\npaint="white"\n',
        }
        for key in sentinels:
            p = profile / key
            p.parent.mkdir(exist_ok=True)
            p.write_bytes(sentinels[key])
        def exercise(*args, enable=True, **options):
            activation = ["--black-box-on"] if enable else []
            result = subprocess.run(ENTRY + activation + list(args), env=env, text=True, stdout=subprocess.PIPE,
                                    stderr=subprocess.STDOUT, timeout=120, **options)
            if result.returncode or "SCRIPT ERROR" in result.stdout or "PASS:" not in result.stdout:
                raise RuntimeError(result.stdout)
            print(next(line for line in result.stdout.splitlines() if line.startswith("PASS:")))
        exercise("--policy=enable", enable=False)
        assert not (profile / "black_box").exists()
        exercise("--policy=disable", enable=False)
        recorded = {p.relative_to(profile): p.read_bytes() for p in (profile / "black_box").rglob("*") if p.is_file()}
        assert recorded
        exercise("--policy=off", enable=False)
        assert recorded == {p.relative_to(profile): p.read_bytes() for p in (profile / "black_box").rglob("*") if p.is_file()}
        exercise()
        if os.name == "posix":
            import resource
            import signal

            def cap_regular_files():
                resource.setrlimit(resource.RLIMIT_FSIZE, (32768, 32768))
                signal.signal(signal.SIGXFSZ, signal.SIG_IGN)

            exercise("--short-write", preexec_fn=cap_regular_files)
        kill_log = Path(tmp) / "kill.log"
        with kill_log.open("w") as stream:
            proc = subprocess.Popen(ENTRY + ["--black-box-on", "--wait-for-kill"], env=env, stdout=stream,
                                    stderr=subprocess.STDOUT)
            try:
                for _ in range(300):
                    found = re.search(r"READY_FOR_KILL ([0-9a-f-]+)", kill_log.read_text())
                    if found:
                        break
                    time.sleep(0.1)
                else:
                    raise RuntimeError(kill_log.read_text())
            finally:
                proc.kill()
                proc.wait(timeout=10)
        session_id = found.group(1)
        bb = profile / "black_box"
        session = bb / "sessions" / session_id
        with sorted(session.glob("*.jsonl"))[-1].open("ab") as segment:
            segment.write(b'{"seq":')
        exercise("--check-previous", "--previous=" + session_id)
        assert len(list((bb / "sessions").iterdir())) <= 3
        for path in bb.rglob("*"):
            if not path.is_file():
                continue
            if path.suffix == ".zip":
                with zipfile.ZipFile(path) as report:
                    assert report.testzip() is None
                    payload = b"".join(report.read(k) for k in report.namelist())
                    m = json.loads(report.read("manifest.json"))
                    assert m["schema"] == "black-box/1"
            else:
                payload = path.read_bytes()
            assert not any(s in payload for s in SECRETS), path
        for p in (profile / "logs").glob("*"):
            assert not any(s in p.read_bytes() for s in SECRETS)
        for key in sentinels:
            assert (profile / key).read_bytes() == sentinels[key]
        print("PASS: independent ZIP CRC, session retention, privacy and player canaries")


if __name__ == "__main__":
    main()
