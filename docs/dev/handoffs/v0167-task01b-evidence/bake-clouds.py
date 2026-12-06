"""Bake periodic cloud banks and sun-facing slopes from the project's cloud noise."""
from pathlib import Path

import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[4]
source = np.asarray(Image.open(root / "game/assets/surfaces/cloud_noise.png").convert("L"), dtype=np.float32) / 255
height, width = source.shape
v, u = np.indices(source.shape, dtype=np.float32)
u /= width
v /= height


def sample(x, y):
    """Periodic bilinear sample. Integer basis vectors preserve the tile seams."""
    x = (x % 1) * width
    y = (y % 1) * height
    ix, iy = x.astype(int), y.astype(int)
    fx, fy = x - ix, y - iy
    a = source[iy % height, ix % width] * (1 - fx) + source[iy % height, (ix + 1) % width] * fx
    b = source[(iy + 1) % height, ix % width] * (1 - fx) + source[(iy + 1) % height, (ix + 1) % width] * fx
    return a * (1 - fy) + b * fy


warp_x = sample(u + .31, v + .47) - .5
warp_y = sample(v - .14, -u + .53) - .5
x, y = u + .23 * warp_x, v + .15 * warp_y
bank = .73 * sample(x, y) + .19 * sample(3*x + y, 2*y - x) + .08 * sample(7*x - y, x + 5*y)
wisps = .71 * sample(u + .14 * warp_y, v + .25 * warp_x) + .29 * sample(3*u + v, 2*v - u)
slope_x = .5 + 2 * (np.roll(bank, -4, axis=1) - np.roll(bank, 4, axis=1))
slope_y = .5 + 2 * (np.roll(bank, -4, axis=0) - np.roll(bank, 4, axis=0))
packed = np.stack([bank, slope_x, slope_y, wisps], axis=-1)
Image.fromarray(np.round(np.clip(packed, 0, 1) * 255).astype("uint8")).save(root / "game/assets/shaders/race_cloud_banks.png", optimize=True)
