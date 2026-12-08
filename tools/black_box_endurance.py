#!/usr/bin/env python3
"""Drive isolated ON/OFF endurance runs. The Godot runner uses wall time."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import shutil
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def run(args, mode):
    with tempfile.TemporaryDirectory(prefix="black-box-endurance-") as sandbox:
        profile = Path(sandbox) / "data/godot/app_userdata/Nitro Wheelz"
        profile.mkdir(parents=True)
        (profile / "black-box-test-profile").touch()
        env = dict(os.environ, XDG_DATA_HOME=str(Path(sandbox) / "data"),
                   XDG_CONFIG_HOME=str(Path(sandbox) / "config"))
        project = ROOT / "game"
        game_entry = getattr(args, "game_entry", False)
        if game_entry:
            from build_black_box_lab import register_test_driver
            env.setdefault("XDG_CACHE_HOME", str(Path(sandbox) / "cache"))
            project = Path(sandbox) / "game"
            shutil.copytree(ROOT / "game", project, ignore=shutil.ignore_patterns(".godot"))
            config = project / "project.godot"
            config.write_text(register_test_driver(config.read_text(), "black_box_endurance_driver"))
            import_log = args.out / (mode + "-import.log")
            with import_log.open("w") as stream:
                subprocess.run(["godot", "--headless", "--editor", "--path", str(project), "--import"],
                               stdout=stream, stderr=subprocess.STDOUT, env=env, check=True, timeout=180)
            if "ERROR:" in import_log.read_text():
                raise RuntimeError(f"Game fixture import reported an error: {import_log}")
        command = ["godot", "--path", str(project), "--audio-driver", "Dummy"]
        if args.display:
            command += ["--resolution", "540x960"]
        else:
            command += ["--headless"]
        command += ["--max-fps", str(args.max_fps)]
        if not game_entry:
            command += ["--script", "res://tests/black_box_endurance.gd"]
        command += ["--", f"--duration={args.seconds}", f"--cycles={args.cycles}"]
        if args.quality:
            command.append("--quality=" + args.quality)
        if mode == "off":
            command += ["--black-box-off"]
        log = args.out / (mode + ".log")
        with log.open("w") as stream:
            subprocess.run(command, env=env, stdout=stream, stderr=subprocess.STDOUT,
                           timeout=max(300, args.seconds * 2 + args.cycles * 60), check=True)
        lines = log.read_text().splitlines()
        assert not any("SCRIPT ERROR" in line for line in lines), log
        result = json.loads(next(s.removeprefix("BLACK_BOX_ENDURANCE ") for s in lines
                                 if s.startswith("BLACK_BOX_ENDURANCE ")))
        assert result["recorder"] == (mode == "on")
        assert result["elapsed_s"] >= args.seconds
        assert result["counts"] == dict(races=args.cycles, garages=args.cycles,
                                         builders=args.cycles, camera_changes=4 * args.cycles)
        history = profile / "black_box/sessions"
        segments = list(history.rglob("*.jsonl"))
        result["history_bytes"] = sum(p.stat().st_size for p in history.rglob("*") if p.is_file())
        assert result["history_bytes"] <= 5 * 1024**2
        if mode == "on":
            records = [json.loads(line) for p in sorted(segments) for line in p.read_text().splitlines()]
            assert any(row.get("message") == "switch" for row in records)
            assert any(row.get("message") == "teardown" for row in records)
            result["history_seconds"] = (records[-1]["mono_ms"] - records[0]["mono_ms"]) / 1000
            if args.seconds >= 600:
                assert result["history_seconds"] >= 600
        else:
            assert not segments
        (args.out / (mode + ".json")).write_text(json.dumps(result, indent=2) + "\n")
        return result


def differences(on, off):
    return {"fps_loss_pct":100 * (1 - on["median_fps"] / off["median_fps"]),
            "p95_change_pct":100 * (on["p95_frame_ms"] / off["p95_frame_ms"] - 1)}


def compare(on, off):
    from statistics import median
    changes = differences(on, off)
    fps_loss = changes["fps_loss_pct"]
    p95_cost = changes["p95_change_pct"]
    print(f"Median FPS loss {fps_loss:.2f}%, p95 frame-time change {p95_cost:+.2f}%")
    performance_ok = fps_loss <= 2 and p95_cost <= 5
    print("Within performance limits" if performance_ok else "Outside performance limits")
    # Ignore the first three car loads. Compare medians over a full car rotation
    # at either end so different garage models cannot create a spurious trend.
    def growth(result, metric):
        samples = result["teardowns"]
        return median(x[metric] for x in samples[-3:]) - median(x[metric] for x in samples[3:6])
    if min(len(on["teardowns"]), len(off["teardowns"])) >= 12:
        for metric, allowance in {"nodes": 0, "resources": 2, "heap": 1024**2}.items():
            excess = growth(on, metric) - growth(off, metric)
            print(f"Post-warmup differential growth ({metric}): {excess:+g}, allowance {allowance}")
            if excess > allowance:
                raise AssertionError("Investigate excess growth in " + metric)
    return performance_ok


def balanced(out):
    pairs = []
    settings = None
    for directory in ("pair-1", "pair-2"):
        on, off = [json.loads((out / directory / (mode + ".json")).read_text()) for mode in ("on", "off")]
        for mode, result in (("on", on), ("off", off)):
            configuration = [result[key] for key in ("seed", "device", "requested_quality", "counts")]
            if result["recorder"] != (mode == "on") or (settings is not None and configuration != settings):
                raise ValueError("Unmatched recorder, device, quality, seed or scenario in " + directory + "/" + mode)
            settings = configuration
        data = differences(on, off)
        if "race_render_states" in on or "race_render_states" in off:
            on_states, off_states = (leg.get("race_render_states", []) for leg in (on, off))
            data["matching_race_render_states"] = (
                len(on_states) == on["counts"]["races"] and on_states == off_states
                and all(state.get("profile") is not None and state.get("atlas_px") is not None
                        for state in on_states))
        if "retained_engine_log" in on or "retained_engine_log" in off:
            data["engine_checks_clean"] = all(
                leg.get("retained_engine_log", {}).get("script_error_seen") is False for leg in (on, off))
        try:
            data["within_limits"] = compare(on, off) and data.get("matching_race_render_states", True) and data.get("engine_checks_clean", True)
            data["growth_ok"] = True
        except AssertionError as error:
            data.update(within_limits=False, growth_ok=False, growth_error=str(error))
        pairs.append(data)
    mean = {key:sum(pair[key] for pair in pairs) / len(pairs) for key in differences(on, off)}
    ok = mean["fps_loss_pct"] <= 2 and mean["p95_change_pct"] <= 5 and all(
        p["growth_ok"] and p.get("matching_race_render_states", True) and p.get("engine_checks_clean", True)
        for p in pairs)
    summary = {"order":["off/on", "on/off"], "pairs":pairs, "balanced_change_pct":mean, "within_limits":ok}
    (out / "balanced.json").write_text(json.dumps(summary, indent=2) + "\n")
    print(json.dumps(summary))
    return ok


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seconds", type=int, default=3600)
    parser.add_argument("--cycles", type=int, default=30)
    parser.add_argument("--max-fps", type=int, default=60)
    parser.add_argument("--quality", choices=("AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA"),
                        help="set the graphics profile in the disposable game profile")
    parser.add_argument("--mode", choices=("on", "off", "both"), default="both")
    parser.add_argument("--display", action="store_true")
    parser.add_argument("--game-entry", action="store_true",
                        help="load the driver as an autoload in a disposable normal game with asynchronous scenes")
    parser.add_argument("--compare-only", action="store_true", help="compare existing on.json and off.json")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--balanced-only", action="store_true", help="summarize both matched order pairs")
    args = parser.parse_args()
    if args.balanced_only:
        raise SystemExit(0 if balanced(args.out) else 1)
    if args.compare_only:
        on, off = (json.loads((args.out / (mode + ".json")).read_text()) for mode in ("on", "off"))
        raise SystemExit(0 if compare(on, off) else 1)
    args.out.mkdir(parents=True, exist_ok=True)
    results = {mode: run(args, mode) for mode in (["off","on"] if args.mode == "both" else [args.mode])}
    if args.mode == "both":
        if not compare(results["on"],results["off"]):
            raise SystemExit(1)
