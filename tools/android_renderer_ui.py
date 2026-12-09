#!/usr/bin/env python3
"""Exercise an installed RC through its normal Android menu and retain framebuffer evidence."""
import io
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import time

from PIL import Image
from qa_platform_runtime import foreground, image_delta, text_points


def adb(*args, data=None, check=True):
    return subprocess.run(["adb", *map(str, args)], input=data, capture_output=True,
                          check=check, timeout=60).stdout


def capture(out, name):
    frame = Image.open(io.BytesIO(adb("exec-out", "screencap", "-p"))).convert("RGB")
    frame.save(out / f"{name}.png")
    return frame


def wait_label(out, stage, label, region):
    until = time.monotonic() + 100
    while time.monotonic() < until:
        frame = capture(out, stage)
        w, h = frame.size
        area = tuple(round(v * dim) for v, dim in zip(region, (w, h, w, h)))
        points = list(text_points(frame, label, area))
        if points:
            return frame, points[-1]
        time.sleep(2)
    raise RuntimeError(f"{label!r} was not identified on {stage}")


def main():
    pkg = os.environ["NITRO_PKG"]
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    result = {"package": pkg, "passed": False, "stage": "launch"}
    try:
        adb("shell", "settings", "put", "secure", "immersive_mode_confirmations", "confirmed")
        adb("shell", "input", "keyevent", "KEYCODE_WAKEUP")
        adb("shell", "wm", "dismiss-keyguard")
        adb("shell", "run-as", pkg, "mkdir", "-p", "files")
        profile = b'[player]\ndriver_name="LAB DRIVER"\nlast_track="res://tracks/harbor_drift_lab.json"\n'
        adb("shell", "-T", shlex.join(["run-as", pkg, "sh", "-c", "cat > files/nitro_driver.cfg"]), data=profile)
        adb("logcat", "-c")
        adb("shell", "monkey", "-p", pkg, "-c", "android.intent.category.LAUNCHER", "1")
        time.sleep(12)
        subprocess.run([sys.executable, str(Path(__file__).with_name("android_system_ui_setup.py")),
                        str(out / "system-ui")], check=True, timeout=100)
        result["stage"] = "main"
        _, point = wait_label(out, "01-menu", "DRIFT NOW", (0, 0, 1, 1))
        adb("shell", "input", "tap", *point)
        result["stage"] = "setup"
        _, point = wait_label(out, "02-setup", "DRIFT", (0, .76, 1, 1))
        adb("shell", "input", "tap", *point)
        result["stage"] = "race"
        # Portrait LAP is only a few pixels high. The larger 1/3 counter
        # normalizes to "13" in the shared OCR reader, in this fixed HUD card.
        parked, _ = wait_label(out, "03-race", "13", (0, 0, .225, .082))
        w, h = parked.size
        if h <= w:
            raise RuntimeError("Portrait pedal layout expected")
        roi = foreground(parked)
        result["scene_colors"] = len(set(parked.crop(roi).resize((64, 48)).getdata()))
        if result["scene_colors"] < 32:
            raise RuntimeError("Race framebuffer has insufficient scene detail")
        x, y = round(w * .85), round(h * .87)
        result["stage"] = "throttle"
        adb("shell", "input", "swipe", x, y, x, y, "4800")
        time.sleep(2)
        moved = capture(out, "04-throttle")
        result["throttle_mean_delta"] = round(image_delta(parked, moved, roi), 2)
        if result["throttle_mean_delta"] <= 3:
            raise RuntimeError("Throttle produced insufficient movement in central scene")
        result["stage"] = "camera"
        adb("shell", "input", "keyevent", "KEYCODE_C")
        until = time.monotonic() + 30
        while time.monotonic() < until:
            config = adb("exec-out", "run-as", pkg, "cat", "files/nitro_camera.cfg", check=False)
            if re.search(rb"^mode\s*=\s*1\s*$", config, re.M):
                break
            time.sleep(1)
        else:
            raise RuntimeError("The game did not persist the new camera index")
        time.sleep(4)
        chase = capture(out, "05-chase")
        result["camera_mean_delta"] = round(image_delta(moved, chase, roi), 2)
        if result["camera_mean_delta"] <= 3:
            raise RuntimeError("Camera change produced insufficient difference in central scene")
        result["stage"] = "complete"
        result["passed"] = True
    except (RuntimeError, subprocess.SubprocessError, OSError) as error:
        result["error"] = str(error)
    finally:
        log = adb("logcat", "-d", "-s", "godot", check=False)
        (out / "godot.log").write_bytes(log)
        result["shader_errors"] = len(re.findall(rb"Program linking failed|Shader compilation failed", log, re.I))
        if result["shader_errors"]:
            result["passed"] = False
        (out / "result.json").write_text(json.dumps(result, indent=2) + "\n")
        print(json.dumps(result), flush=True)
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
