"""Check the paired 960x540 Task 06 captures, including a deliberately leaking control."""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent


def read(name):
    with Image.open(root / f"{name}.png") as image:
        assert image.size == (960, 540), (name, image.size)
        return image.convert("RGB")


def mean_rgb(name, box):
    return ImageStat.Stat(read(name).crop(box)).mean


def brighter(bright, dark, box, minimum):
    delta = [a - b for a, b in zip(mean_rgb(bright, box), mean_rgb(dark, box))]
    assert min(delta) > minimum, (bright, dark, delta)
    print(f"{bright} minus {dark}, mean RGB delta", [round(x, 2) for x in delta])


assert ImageChops.difference(read("leak-masked"), read("leak-off")).getbbox() is None
brighter("leak-unmasked", "leak-off", (400, 285, 560, 390), 10)
brighter("bore-lamps-on", "bore-lamps-off", (430, 245, 530, 285), 15)
brighter("bridge-shadow-control", "bridge-shadow", (430, 245, 530, 285), 35)
print("PASS: lower-deck light isolation, tunnel headlights and bridge shadow")
