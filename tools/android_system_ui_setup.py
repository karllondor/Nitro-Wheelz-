#!/usr/bin/env python3
"""Dismiss only Android's identified immersive education before measured app input.

The secure immersive_mode_confirmations setting is insufficient on some API 36
images. A UIAutomator SystemUI window must own both exact labels; the only tap is
the centre of its returned, validated button bounds. No app buttons or BACK
events are used. Keep setup evidence separate from the measured screenshots.
"""
from pathlib import Path
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

SYSTEM_UI = "com.android.systemui"
TITLE = "Viewing full screen"
DISMISS = "Got it"


class SetupError(RuntimeError):
    pass


def bounds(node):
    value = node.get("bounds", "")
    match = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", value)
    if not match:
        raise SetupError(f"Malformed SystemUI bounds: {value!r}")
    left, top, right, bottom = map(int, match.groups())
    if right <= left or bottom <= top:
        raise SetupError(f"Empty or reversed SystemUI bounds: {value!r}")
    return left, top, right, bottom


def inside(inner, outer):
    return (outer[0] <= inner[0] < inner[2] <= outer[2]
            and outer[1] <= inner[1] < inner[3] <= outer[3])


def immersive_dismiss_point(xml):
    """Return the identified SystemUI button centre, None when absent, or fail."""
    try:
        root = ET.fromstring(xml)
    except ET.ParseError as exc:
        raise SetupError(f"Cannot parse UIAutomator hierarchy: {exc}") from exc
    if root.tag != "hierarchy" or not root.findall("node"):
        raise SetupError("UIAutomator returned no window hierarchy")
    titles = [node for node in root.iter("node")
              if node.get("package") == SYSTEM_UI and node.get("text") == TITLE]
    if not titles:
        return None  # App-owned lookalikes must never become setup taps.
    if len(titles) != 1:
        raise SetupError("Ambiguous immersive education title")
    title = titles[0]
    windows = [window for window in root if title in list(window.iter("node"))]
    if len(windows) != 1 or windows[0].get("package") != SYSTEM_UI:
        raise SetupError("Immersive education is not in an identified SystemUI window")
    window = windows[0]
    buttons = [node for node in window.iter("node")
               if node.get("package") == SYSTEM_UI and node.get("text") == DISMISS]
    if len(buttons) != 1:
        raise SetupError("Immersive education has no unique SystemUI dismissal button")
    button = buttons[0]
    if button.get("clickable") != "true" or button.get("enabled") != "true":
        raise SetupError("Immersive education dismissal button is not enabled/clickable")
    if any(node.get("visible-to-user") == "false" for node in (window, title, button)):
        raise SetupError("Immersive education dismissal target is not visible")
    window_bounds, title_bounds, button_bounds = map(bounds, (window, title, button))
    if not inside(title_bounds, window_bounds) or not inside(button_bounds, window_bounds):
        raise SetupError("Immersive education bounds escape the SystemUI window")
    left, top, right, bottom = button_bounds
    return (left + right) // 2, (top + bottom) // 2


def prepare_input(capture, tap):
    """One identified dismissal at most; a persistent overlay is a setup failure."""
    point = immersive_dismiss_point(capture("before"))
    if point is None:
        return "PASS: no SystemUI immersive education present; no setup input sent"
    tap(*point)
    if immersive_dismiss_point(capture("after")) is not None:
        raise SetupError("SystemUI immersive education persisted after its one dismissal tap")
    return f"PASS: dismissed identified SystemUI immersive education at {point}; verified absent"


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: android_system_ui_setup.py EVIDENCE_DIRECTORY")
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)

    def adb(*args):
        return subprocess.run(["adb", *args], check=True, capture_output=True, timeout=30).stdout

    def capture(stage):
        # Remove the remote dump first so failed dumps cannot reuse stale bounds.
        remote = "/sdcard/nitro-system-ui-setup.xml"
        (out / f"{stage}.png").write_bytes(adb("exec-out", "screencap", "-p"))
        (out / f"{stage}-windows.txt").write_bytes(adb("shell", "dumpsys", "window", "windows"))
        adb("shell", "rm", "-f", remote)
        (out / f"{stage}-dump.txt").write_bytes(adb("shell", "uiautomator", "dump", remote))
        xml = adb("exec-out", "cat", remote)
        (out / f"{stage}.xml").write_bytes(xml)
        # UIAutomator waits for an idle hierarchy; retain that settled frame too.
        (out / f"{stage}-settled.png").write_bytes(adb("exec-out", "screencap", "-p"))
        return xml

    def tap(x, y):
        (out / "dismissal.txt").write_text(f"Identified SystemUI {TITLE!r} / {DISMISS!r}; tap {x} {y}\n")
        adb("shell", "input", "tap", str(x), str(y))

    try:
        result = prepare_input(capture, tap)
    except (SetupError, OSError, subprocess.SubprocessError) as exc:
        result = f"FAIL: Android SystemUI setup: {exc}"
        (out / "setup-verdict.txt").write_text(result + "\n")
        print(result, file=sys.stderr)
        return 1
    (out / "setup-verdict.txt").write_text(result + "\n")
    print(result)
    return 0


if __name__ == "__main__":
    sys.exit(main())
