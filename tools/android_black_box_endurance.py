#!/usr/bin/env python3
"""Drive only the dedicated Black Box endurance package on an attached device."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import time

from build_black_box_lab import PACKAGE, build

TEST_PACKAGE = PACKAGE + ".endurance"
LAUNCH = ["shell","am","start","-a","android.intent.action.MAIN","-c","android.intent.category.LAUNCHER","-p",TEST_PACKAGE]


def run(args, mode):
    # The test driver is registered only in a temporary copy of the project.
    apk = args.apk or build(args.out, mode, args.seconds + 10, args.cycles)
    client = ["adb", "-s", args.serial]
    def adb(*parts, check=True):
        result = subprocess.run(client + list(parts), text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600)
        if check and result.returncode:
            raise RuntimeError(f"ADB {parts[0]} failed: {result.stdout.strip()}")
        return result
    # The Godot Android exporter can stop its ADB server on exit. Wait for
    # this exact target to reconnect before asking it to install the fixture.
    adb("wait-for-device")
    # Start every matched leg from the same first-install state. The ordinary
    # short/hour fixture already launches successfully through this path.
    if args.clean_fixture and adb("shell", "pm", "path", TEST_PACKAGE, check=False).stdout.startswith("package:"):
        adb("uninstall", TEST_PACKAGE)
    install = adb("install", "--no-streaming", "-r", str(apk), check=False)
    if install.returncode:
        if "device offline" not in install.stdout:
            raise RuntimeError(install.stdout)
        adb("wait-for-device")
        adb("install", "--no-streaming", "-r", str(apk))
    adb("shell", "am", "force-stop", TEST_PACKAGE)
    own = ["shell", "run-as", TEST_PACKAGE]
    adb(*own, "mkdir", "-p", "files")
    adb(*own, "touch", "files/black-box-test-profile")
    adb(*own, "rm", "-f", "files/black-box-test-result.json", "files/black-box-test-started", "files/black-box-test-failed")

    def log_evidence(pid):
        # Scope the test-only diagnostic to a known game PID and its engine tag.
        # Keep counts and checked-in project locations, never raw log lines.
        log = adb("logcat", "-d", "--pid", pid, "-s", "godot", check=False).stdout
        cycles = re.findall(r"BLACK_BOX_CYCLE (\d+)/", log)
        locations = set(re.findall(r"(res://[A-Za-z0-9_/.-]+\.gd):([0-9]+)", log))
        root = Path(__file__).resolve().parents[1] / "game"
        return {
            "completed_cycles": int(cycles[-1]) if cycles else 0,
            "script_error_seen": "SCRIPT ERROR:" in log,
            "renderer_initialized": "NITRO_RENDER " in log,
            "script_locations": sorted(
                f"{path}:{line}" for path, line in locations
                if ".." not in path and (root / path.removeprefix("res://")).is_file())[:12],
        }

    def progress():
        pid = adb("shell", "pidof", TEST_PACKAGE, check=False).stdout.strip()
        phases = {"process_alive":bool(pid), "ready":active_since is not None,
                  "home_resume_sent":backgrounded}
        if pid.isdigit():
            phases.update(log_evidence(pid))
        if mode == "on" and session and re.fullmatch(r"[0-9]{13}-[0-9a-f]{16}", session):
            last = adb(*own,"sh","-c",f"'tail -n 4 files/black_box/sessions/{session}/*.jsonl'",check=False)
            labels = []
            for line in last.stdout.splitlines():
                try:
                    row = json.loads(line)
                except ValueError:
                    continue
                labels.append(row.get("type","unknown"))
            phases["last_record_types"] = labels
        return phases

    adb(*LAUNCH)
    start = time.monotonic()
    active_since = None
    session = None
    backgrounded = False
    next_progress = start + 60
    checkpoint = 0
    next_checkpoint = 0.0
    initial_pid = ""
    while time.monotonic() - start < max(2 * args.seconds + 60 * args.cycles,
                                          args.seconds + 90 * args.cycles) + 180:
        time.sleep(5)
        if time.monotonic() >= next_progress:
            print(f"Android endurance {mode}, {int(time.monotonic() - start)} seconds, "
                  f"ready={active_since is not None}, home_resume_sent={backgrounded}", flush=True)
            next_progress += 300
        failed = adb(*own, "cat", "files/black-box-test-failed", check=False)
        if failed.returncode == 0:
            break
        if active_since is None:
            marker = adb(*own, "cat", "files/black-box-test-started", check=False)
            if marker.returncode:
                if time.monotonic() - start > 120:
                    break
                continue
            session = marker.stdout.strip()
            if mode == "on":
                assert re.fullmatch(r"[0-9]{13}-[0-9a-f]{16}", session), session
            else:
                assert session == "off", session
            active_since = time.monotonic()
            next_checkpoint = active_since + args.seconds + max(180, 3 * args.cycles)
            initial_pid = adb("shell", "pidof", TEST_PACKAGE).stdout.strip()
            if not initial_pid.isdigit():
                raise RuntimeError("No single game process at the initial race")
            print("Synthetic game signalled readiness", flush=True)
        if not backgrounded:
            adb("shell","input","keyevent","KEYCODE_HOME")
            time.sleep(3)
            adb(*LAUNCH)
            backgrounded = True
            print("Sent HOME and launcher intent", flush=True)
        result = adb(*own,"cat","files/black-box-test-result.json",check=False)
        if result.returncode == 0:
            try:
                data = json.loads(result.stdout)
            except json.JSONDecodeError:
                continue
            data["retained_engine_log"] = log_evidence(initial_pid)
            assert data["elapsed_s"] >= args.seconds and data["recorder"] == (mode == "on")
            assert data["counts"] == dict(races=args.cycles,garages=args.cycles,
                                           builders=args.cycles,camera_changes=4*args.cycles)
            if mode == "on":
                # Read only this test package's recorder rows.
                read = adb(*own, "sh", "-c", f"'cat files/black_box/sessions/{session}/*.jsonl'")
                events = [json.loads(line) for line in read.stdout.splitlines() if line.strip()]
                ends = [row["message"] for row in events if row.get("category") == "lifecycle"]
                assert "background" in ends and "foreground" in ends, ends
                data["lifecycle"] = ends
                data["history_bytes"] = len(read.stdout.encode("utf-8"))
                assert data["history_bytes"] <= 5 * 1024**2
                data["history_seconds"] = (events[-1]["mono_ms"] - events[0]["mono_ms"]) / 1000
                if args.seconds >= 600:
                    assert data["history_seconds"] >= 600
            (args.out / (mode + ".json")).write_text(json.dumps(data, indent=2) + "\n")
            if data["retained_engine_log"]["script_error_seen"]:
                raise RuntimeError(f"Game script error during the fixture: {data['retained_engine_log']['script_locations']}")
            return data
        if time.monotonic() >= next_checkpoint:
            # Complete scene generation on slow software AVDs can exceed the
            # driving target. Extend only while the measured game is advancing.
            observed = progress()
            finished = observed.get("completed_cycles", 0)
            if observed.get("script_error_seen") or finished <= checkpoint:
                break
            checkpoint = finished
            next_checkpoint = time.monotonic() + 180
            print(f"Slow AVD completed {finished}/{args.cycles} scene cycles", flush=True)
    final = progress()
    marker = adb(*own, "cat", "files/black-box-test-failed", check=False)
    if marker.returncode == 0 and marker.stdout.strip() in {
        "write_readiness", "builder_not_ready", "change_race", "unexpected_race",
        "change_terrain_builder", "unexpected_terrain_builder", "change_garage", "unexpected_garage"
    }:
        final["failed_phase"] = marker.stdout.strip()
    (args.out / (mode + "-timeout.json")).write_text(json.dumps(final, indent=2) + "\n")
    raise TimeoutError(f"The endurance APK did not produce its result: {final}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--serial", required=True, help="ADB target; never written into reports")
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--seconds", default=3600, type=int)
    parser.add_argument("--cycles", default=30, type=int)
    parser.add_argument("--mode", choices=("on","off","both"), default="both")
    parser.add_argument("--apk", type=Path, help="existing matching single-mode endurance APK")
    parser.add_argument("--clean-fixture", action="store_true", help="freshly install only the synthetic endurance app before a matched leg")
    args = parser.parse_args()
    if args.apk and args.mode == "both":
        parser.error("a prebuilt APK requires --mode on or off")
    args.out.mkdir(parents=True, exist_ok=True)
    results = {mode: run(args, mode) for mode in (["off", "on"] if args.mode == "both" else [args.mode])}
    if args.mode == "both":
        from black_box_endurance import compare
        if not compare(results["on"], results["off"]):
            raise SystemExit(1)
