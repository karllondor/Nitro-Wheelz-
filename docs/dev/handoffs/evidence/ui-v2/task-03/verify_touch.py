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
    current = portrait(HERE / "final/layouts/geometry-and-input.json")
    assert set(baseline) == set(current) and len(current) == 5
    for size, before in baseline.items():
        after = current[size]
        for key in ["touch_viewport_units", "input_trace"]:
            assert before[key] == after[key], (size, key)
        assert len(after["input_trace"]) == 11
        print("PASS", size, "identical targets and 11 normalized pointer transitions")
    repo = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())
    old = subprocess.check_output(["git", "show", f"{BASE}:{TOUCH}"], text=True)
    new = (repo / TOUCH).read_text()
    for name in ["_layout", "_zone_at", "_input", "_recompute", "release_all", "gas_visual", "pedal_face"]:
        expected = method(old, name)
        assert method(new, name) == expected, name
        print("PASS", name, hashlib.sha256(expected).hexdigest())


if __name__ == "__main__":
    main()
