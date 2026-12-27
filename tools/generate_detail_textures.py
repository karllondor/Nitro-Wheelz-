#!/usr/bin/env python3
"""Generate the original close-up surface textures of VISUALS 2.0.

Everything is procedural (seeded numpy noise, no photographs, no third-party
sources), tileable, and can be regenerated bit-for-bit before WebP encoding:

    python3 tools/generate_detail_textures.py

Outputs (game/assets/surfaces/):
  asphalt_detail.webp   512  R,G = tangent-space normal, B = stone / binder tone (1.6 m tile)
  asphalt_macro.webp   1024  R = compaction, G = cracks and tar seams, B = stains (24 m tile)
  grass_detail.webp    1024  RGB blades, clover and dry stems seen from above (5 m tile)
  gravel_detail.webp    512  RGB pebbles over packed earth (3 m tile)
  concrete_detail.webp  512  R,G = normal, B = tone with pores and formwork grain (2 m tile)
  rock_detail.webp      512  R,G = normal, B = tone of a fractured, layered cliff (7 x 5.2 m tile)
Requires numpy + Pillow (developer tool only, not used by the game at runtime).
"""
from pathlib import Path

import numpy as np
from PIL import Image

from generate_surface_textures import periodic_noise

OUT = Path(__file__).resolve().parents[1] / "game" / "assets" / "surfaces"


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def worley(size, cells, rng, jitter=0.9):
    """Tileable cellular noise: F1, F2 (in cell units) and the id of the nearest cell."""
    px = (np.arange(cells)[None, :] + 0.5 + (rng.random((cells, cells)) - 0.5) * jitter)
    py = (np.arange(cells)[:, None] + 0.5 + (rng.random((cells, cells)) - 0.5) * jitter)
    y, x = np.mgrid[0:size, 0:size] * (cells / size)
    cx, cy = np.floor(x).astype(int), np.floor(y).astype(int)
    f1 = np.full((size, size), 9.0)
    f2 = np.full((size, size), 9.0)
    ident = np.zeros((size, size), int)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            ix, iy = cx + ox, cy + oy
            wx, wy = ix % cells, iy % cells
            d = np.hypot(px[wy, wx] + (ix - wx) - x, py[wy, wx] + (iy - wy) - y)
            nearer = d < f1
            f2 = np.where(nearer, f1, np.minimum(f2, d))
            ident = np.where(nearer, wy * cells + wx, ident)
            f1 = np.where(nearer, d, f1)
    return f1, f2, ident


def normal_rg(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    inv = 1.0 / np.sqrt(dx * dx + dy * dy + 1.0)
    return -dx * inv * 0.5 + 0.5, -dy * inv * 0.5 + 0.5


def save(name, channels, quality=92):
    img = np.stack(channels, axis=2) if isinstance(channels, (list, tuple)) else channels
    data = (np.clip(img, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
    Image.fromarray(data, "RGB").save(OUT / name, quality=quality, method=6)
    print(name, data.shape, (OUT / name).stat().st_size // 1024, "KiB")


def asphalt_detail(rng):
    size = 512
    fine = periodic_noise(size, 0.55, rng)
    height = np.zeros((size, size))
    tone = np.full((size, size), 0.36) + (fine - 0.5) * 0.22
    # Three sizes of crushed stone, the large ones lying highest.
    for cells, reach, lift in ((96, 0.50, 0.45), (58, 0.54, 0.75), (34, 0.50, 1.0)):
        f1, f2, ident = worley(size, cells, rng)
        n = cells * cells
        present = rng.random(n) < (0.80 if cells > 40 else 0.62)
        shade = rng.normal(0.56, 0.13, n)
        rise = rng.uniform(0.55, 1.0, n)
        radius = reach * rng.uniform(0.75, 1.0, n)
        edge = np.minimum(1.0 - f1 / radius[ident], (f2 - f1) * 2.6)
        stone = smooth(0.0, 0.32, edge) * present[ident]
        crown = stone * lift * rise[ident] * (0.75 + 0.25 * fine)
        top = crown > height
        height = np.where(top, crown, height)
        rim = 0.72 + 0.28 * smooth(0.05, 0.4, edge)
        tone = np.where(top, tone * (1 - stone) + shade[ident] * rim * stone, tone)
    r, g = normal_rg(height + fine * 0.10, 2.3)
    save("asphalt_detail.webp", [r, g, tone], 93)


def crack_field(size, cells, rng, width):
    """Thin broken lines along warped cell borders."""
    warp_x = (periodic_noise(size, 1.5, rng) - 0.5) * size * 0.16
    warp_y = (periodic_noise(size, 1.5, rng) - 0.5) * size * 0.16
    f1, f2, _ = worley(size, cells, rng, 0.98)
    y, x = np.mgrid[0:size, 0:size]
    xi = (x + warp_x).astype(int) % size
    yi = (y + warp_y).astype(int) % size
    border = (f2 - f1)[yi, xi]
    keep = smooth(0.50, 0.66, periodic_noise(size, 1.6, rng))
    return (1.0 - smooth(0.0, width, border)) * keep


def asphalt_macro(rng):
    size = 1024
    broad = periodic_noise(size, 1.15, rng)
    mid = periodic_noise(size, 0.8, rng)
    tone = np.clip(0.5 + (broad - broad.mean()) * 1.0 + (mid - mid.mean()) * 0.9, 0, 1)
    cracks = np.maximum(crack_field(size, 7, rng, 0.020), 0.65 * crack_field(size, 19, rng, 0.035))
    # Drips and wiped-out fluids: soft discs in small groups.
    stains = np.zeros((size, size))
    y, x = np.mgrid[0:size, 0:size]
    for _ in range(46):
        cx, cy = rng.random(2) * size
        for _ in range(rng.integers(1, 6)):
            r = rng.uniform(3, 17)
            ox, oy = cx + rng.normal(0, 22), cy + rng.normal(0, 22)
            dx = (x - ox + size / 2) % size - size / 2
            dy = (y - oy + size / 2) % size - size / 2
            d = np.hypot(dx, dy * rng.uniform(0.6, 1.5))
            stains = np.maximum(stains, (1 - smooth(r * 0.35, r, d)) * rng.uniform(0.35, 0.95))
    stains = np.clip(stains * (0.6 + 0.8 * mid), 0, 1)
    save("asphalt_macro.webp", [tone, cracks, stains], 90)


def grass_detail(rng):
    size = 1024
    broad = periodic_noise(size, 1.3, rng)
    clump = periodic_noise(size, 0.9, rng)
    soil = np.array([0.130, 0.155, 0.065])
    img = soil[None, None, :] * (0.55 + 0.9 * clump[..., None])
    depth = np.zeros((size, size))
    palette = np.array([[0.21, 0.32, 0.10], [0.28, 0.40, 0.13], [0.36, 0.46, 0.17],
                        [0.43, 0.49, 0.22], [0.52, 0.50, 0.29]])
    weights = np.array([0.30, 0.34, 0.22, 0.10, 0.04])
    layers = ((42000, 0.55, 15), (46000, 0.78, 18), (36000, 1.0, 20))
    for level, (count, light, reach) in enumerate(layers):
        x = rng.random(count) * size
        y = rng.random(count) * size
        # Blades lean with the clump they grow in, so the turf has a grain.
        lean = broad[y.astype(int), x.astype(int)] * 9.0 + rng.normal(0, 0.95, count)
        length = rng.uniform(0.45, 1.0, count) * reach
        bend = rng.normal(0, 0.05, count)
        colour = palette[rng.choice(len(palette), count, p=weights)] * rng.uniform(0.78, 1.18, count)[:, None]
        for step in range(reach):
            alive = step < length
            t = step / length
            a = lean + bend * step
            x = x + np.cos(a)
            y = y + np.sin(a)
            shade = light * (0.52 + 0.58 * np.clip(t, 0, 1))
            for side in ((0, 0), (1, 0)) if level else ((0, 0),):
                on = alive & ((t < 0.7) | (side == (0, 0)))
                xi = (x[on] + side[0]).astype(int) % size
                yi = (y[on] + side[1]).astype(int) % size
                img[yi, xi] = colour[on] * shade[on, None]
                depth[yi, xi] = level + t[on]
    # Clover and tiny pale flowers, kept rare: they repeat with the tile.
    for _ in range(300):
        cx, cy = rng.integers(0, size, 2)
        for leaf in range(3):
            a = rng.random() * 6.28 + leaf * 2.09
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    if dx * dx + dy * dy <= 7:
                        px = int(cx + np.cos(a) * 4 + dx) % size
                        py = int(cy + np.sin(a) * 4 + dy) % size
                        img[py, px] = np.array([0.20, 0.36, 0.15]) * (1.0 + 0.05 * (dx - dy))
    img = img * (0.86 + 0.28 * broad[..., None])
    save("grass_detail.webp", img, 88)


def gravel_detail(rng):
    size = 512
    broad = periodic_noise(size, 1.3, rng)
    fine = periodic_noise(size, 0.45, rng)
    earth = np.array([0.40, 0.31, 0.22])
    img = earth * (0.62 + 0.42 * broad + 0.38 * (fine - 0.5))[..., None]
    height = fine * 0.2
    tints = np.array([[0.62, 0.57, 0.50], [0.52, 0.47, 0.41], [0.70, 0.66, 0.60], [0.45, 0.36, 0.28]])
    for cells, share, lift in ((70, 0.55, 0.45), (40, 0.42, 0.75), (22, 0.26, 1.0)):
        f1, f2, ident = worley(size, cells, rng)
        n = cells * cells
        present = rng.random(n) < share
        edge = np.minimum(1.0 - f1 / (0.52 * rng.uniform(0.6, 1.0, n)[ident]), (f2 - f1) * 2.2)
        stone = smooth(0.0, 0.25, edge) * present[ident]
        colour = (tints[rng.integers(0, len(tints), n)] * rng.uniform(0.72, 1.14, n)[:, None])[ident]
        crown = stone * lift
        shade = (0.62 + 0.50 * smooth(0.0, 0.7, edge))[..., None]
        img = img * (1 - stone[..., None]) + colour * shade * stone[..., None]
        height = np.maximum(height, crown)
    # Light from the upper left is baked weakly: enough to lift the stones.
    relief = np.roll(height, (1, 1), (0, 1)) - np.roll(height, (-1, -1), (0, 1))
    img = img * np.clip(1.0 - relief * 0.42, 0.62, 1.35)[..., None]
    save("gravel_detail.webp", img, 88)


def concrete_detail(rng):
    size = 512
    broad = periodic_noise(size, 1.5, rng)
    mid = periodic_noise(size, 0.95, rng)
    fine = periodic_noise(size, 0.4, rng)
    f1, _, ident = worley(size, 46, rng)
    n = 46 * 46
    pores = (1 - smooth(0.0, 0.22, f1 / rng.uniform(0.5, 1.4, n)[ident])) * (rng.random(n) < 0.24)[ident]
    height = 0.5 * mid + 0.25 * fine - 1.1 * pores
    r, g = normal_rg(height, 1.9)
    tone = 0.62 + (broad - 0.5) * 0.36 + (mid - 0.5) * 0.24 + (fine - 0.5) * 0.12 - 0.34 * pores
    save("concrete_detail.webp", [r, g, tone], 92)


def rock_detail(rng):
    size = 512
    warp = (periodic_noise(size, 1.4, rng) - 0.5) * 90
    y, x = np.mgrid[0:size, 0:size]
    fine = periodic_noise(size, 0.75, rng)
    height = np.zeros((size, size))
    joints = np.zeros((size, size))
    # Blocks of three sizes, stretched along the bedding.
    for cells, weight, width in ((5, 1.0, 0.055), (11, 0.55, 0.075), (23, 0.28, 0.10)):
        f1, f2, ident = worley(size, cells, rng, 0.95)
        xi = (x + warp).astype(int) % size
        yi = (y * 2 + warp * 0.6).astype(int) % size
        face = rng.random(cells * cells)[ident[yi, xi]]
        lean = (rng.random(cells * cells)[ident[yi, xi]] - 0.5) * (f1[yi, xi])
        height += weight * (face * 0.8 + lean * 0.7)
        joints = np.maximum(joints, (1 - smooth(0.0, width, (f2 - f1)[yi, xi])) * weight ** 0.35)
    height = height / 1.8 + 0.22 * fine - 0.35 * joints
    r, g = normal_rg(height, 3.4)
    tone = 0.30 + 0.42 * (height - height.min()) / np.ptp(height) + 0.26 * (fine - 0.5) - 0.24 * joints
    save("rock_detail.webp", [r, g, tone], 90)


def main():
    asphalt_detail(np.random.default_rng(20261227))
    asphalt_macro(np.random.default_rng(20261228))
    grass_detail(np.random.default_rng(20261229))
    gravel_detail(np.random.default_rng(20261230))
    concrete_detail(np.random.default_rng(20261231))
    rock_detail(np.random.default_rng(20270101))


if __name__ == "__main__":
    main()
