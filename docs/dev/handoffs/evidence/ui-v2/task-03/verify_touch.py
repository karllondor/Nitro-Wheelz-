"""Compare actual input captured by ui_v2_hud_capture.gd on both runnable trees."""
import hashlib
import json
from pathlib import Path
import re
import subprocess

HERE = Path(__file__).resolve().parent
BASE = "650760cd585efb0309b6bcb65b61f2440a2524ef"
TOUCH = "game/scripts/ui/race_touch.gd"


def portrait(path):
    data = json.loads(path.read_text())
    assert not data["failures"], data["failures"]
    return {tuple(row["window_px"]): row for row in data["reports"] if row["profile"] == "mobile"}


def method(source, name):
    start = re.search(rf"^(?:static )?func {name}\(", source, re.M).start()
    lines = source[start:].splitlines()
    body = [lines[0]]
    for line in lines[1:]:
        if line and not line[0].isspace():
            break
        body.append(line)
    return "\n".join(body).rstrip().encode()


def main():
    baseline = portrait(HERE / "baseline/geometry-and-input.json")
    current = portrait(HERE / "portrait-scoreline/geometry-and-input.json")
    assert set(baseline) == set(current) and len(current) == 5
    for size, before in baseline.items():
        after = current[size]
        assert before["input_trace"] == after["input_trace"] and len(after["input_trace"]) == 11
        old_targets = before["touch_viewport_units"]
        new_targets = after["touch_viewport_units"]
        assert old_targets.keys() == new_targets.keys()
        for name, rect in new_targets.items():
            if name in ("camera", "pause"):
                old_x, old_y, old_w, old_h = map(float, re.findall(r"-?[0-9.]+", old_targets[name]))
                x, y, w, h = map(float, re.findall(r"-?[0-9.]+", rect))
                assert (x, w, h) == (old_x, old_w, old_h) and y < old_y, (size, name)
                assert rect == after["hud_viewport_units"][name], (size, name)
            else:
                assert rect == old_targets[name], (size, name)
        print("PASS", size, "driving geometry, raised action targets and 11 pointer transitions")
    repo = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())
    old = subprocess.check_output(["git", "show", f"{BASE}:{TOUCH}"], text=True)
    new = (repo / TOUCH).read_text()
    for name in ["_zone_at", "_input", "_recompute", "release_all", "gas_visual", "pedal_face"]:
        expected = method(old, name)
        assert method(new, name) == expected, name
        print("PASS", name, hashlib.sha256(expected).hexdigest())


if __name__ == "__main__":
    main()
