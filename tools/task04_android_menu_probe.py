"""Exercise Developer in the archived QA APK through Android input commands."""
import io
import os
from pathlib import Path
import subprocess
import time

from PIL import Image

from qa_platform_runtime import find_text

OUT = Path("builds/uxrescue-android")
PACKAGE = os.environ["NITRO_PKG"]


def adb(*args, check=True):
    return subprocess.run(["adb", *args], check=check, capture_output=True)


def capture(filename):
    payload = adb("exec-out", "screencap", "-p").stdout
    path = OUT / filename
    path.write_bytes(payload)
    return Image.open(io.BytesIO(payload)).convert("RGB")


def wait_text(label, filename, box):
    end = time.monotonic() + 50
    while time.monotonic() < end:
        frame = capture(filename)
        points = find_text(frame, label, box)
        if points:
            return frame, points[0]
        time.sleep(.5)
    raise AssertionError(f"Missing {label!r} in {filename}")


def dev_config():
    exists = adb("shell", "-T", "run-as", PACKAGE, "test", "-f",
                 "files/nitro_dev.cfg", check=False)
    if exists.returncode == 1:
        return None
    exists.check_returncode()
    return adb("shell", "-T", "run-as", PACKAGE, "cat", "files/nitro_dev.cfg").stdout


def main():
    home = capture("normal-home-before-developer.png")
    width, height = home.size
    assert (width, height) == (720, 1280), home.size
    before = dev_config()
    adb("shell", "input", "tap", str(round(width * .918)), str(round(height * .043)))
    _, graphics = wait_text("GRAPHICS", "normal-developer.png", (0, 140, 365, 410))
    adb("shell", "input", "tap", *(str(point) for point in graphics))
    frame, (_, tree_y) = wait_text("TREE SUN SHADOWS", "normal-graphics-before-swipe.png", (0, 450, 455, 1000))
    buttons = find_text(frame, "OFF", (460, tree_y - 48, 583, tree_y + 48))
    assert buttons, "Tree sun shadows OFF switch was not located"
    x, y = buttons[0]
    assert not find_text(frame, "TREE DESIGNER", (0, 520, 460, 1140)), "List was already at its lower edge"
    adb("shell", "input", "swipe", str(x), str(y), str(x), "475", "850")
    wait_text("TREE DESIGNER", "normal-graphics-after-swipe.png", (0, 625, 650, 1165))
    assert dev_config() == before, "Developer swipe changed a saved option"
    print("PASS: real Android Developer swipe revealed Tree Designer without changing a setting")
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    wait_text("DRIFT NOW", "normal-home-after-developer-back.png", (35, 540, 550, 940))
    time.sleep(1)
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    wait_text("PRESS BACK AGAIN TO EXIT", "normal-home-single-back.png", (0, 930, 720, 1280))
    adb("shell", "pidof", PACKAGE)
    print("PASS: real Android BACK from Developer returned home and one more BACK kept Home running")


if __name__ == "__main__":
    main()
