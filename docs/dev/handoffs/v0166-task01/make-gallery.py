"""Build matched sheets from native PNGs captured by Godot. Requires Pillow."""
import argparse
import csv
import hashlib
import math
from pathlib import Path
import shutil

from PIL import Image, ImageDraw


MENU = """home_idle home_keyboard_focus home_hover home_pressed menu_setup menu_drive menu_profile
player_card_category menu_records menu_settings settings_controls settings_graphics menu_dev
developer_diagnostics developer_vehicle developer_graphics developer_quality_popup developer_tools elevation
menu_build menu_park menu_welcome menu_track_trash loading""".split()
WORKSHOP = """garage_collection garage_livery garage_tuning tile_editor node_editor node_help node_new node_save
node_open terrain_setup terrain_build terrain_open terrain_save_file file_save file_rename file_delete file_discard
forest_designer input_monitor touch_diagnostics""".split()
RACE = "lobby lobby_host lan_results_disabled race_hud race_pause race_results".split()
PARK = ["park_1_welcome", "park_2_gas_lesson", "park_3_donut_schematic", "park_4_donut_far_topdown"]
FORMATS = "720x1280 1080x1920 1080x2400 1440x3200 1280x720 1920x1080 2560x1440 3440x1440 3840x2160".split()
HEADINGS = ["QA v0.1.65", "Task 01"]


def native_file(root, revision, resolution, page):
    if resolution not in FORMATS:
        raise ValueError(f"Unexpected resolution {resolution}")
    return root / revision / f"{revision}_{resolution}_{page}.png"


def frame(path, dimensions):
    with Image.open(path) as source:
        if source.size != dimensions:
            raise ValueError(f"{path} has size {source.size}, expected {dimensions}")
        return source.convert("RGB")


def comparison(root, shots, output):
    columns = 2
    width, height = 292, 390
    margin, header = 18, 54
    group_width = width * 2 + margin * 3
    group_height = height + header
    rows = math.ceil(len(shots) / columns)
    canvas = Image.new("RGB", (columns * group_width, rows * group_height), "#10121b")
    draw = ImageDraw.Draw(canvas)
    for index, (resolution, page) in enumerate(shots):
        col, row = index % columns, index // columns
        left = group_width * col + margin
        top = group_height * row
        pretty = page.replace("_", " ").upper()
        draw.text((left, top + 8), f"{pretty}  ·  {resolution}", fill="#f1f2f5")
        dimensions = tuple(map(int, resolution.split("x")))
        for side, revision in enumerate(("base", "candidate")):
            x = left + side * (width + margin)
            draw.text((x, top + 31), HEADINGS[side], fill="#c0c6d2")
            image = frame(native_file(root, revision, resolution, page), dimensions)
            image.thumbnail((width, height - margin), Image.Resampling.LANCZOS)
            canvas.paste(image, (x, top + header))
    canvas.save(output, quality=90, optimize=True)


def icons(source, output):
    names = sorted(p.name[:-7] for p in source.glob("*-18.png"))
    assert len(names) == 93
    sizes = [18, 24, 32, 48]
    columns = 3
    rows = math.ceil(len(names) / columns)
    width, height = 280, 77
    canvas = Image.new("RGB", (width * columns, height * rows), "#171a24")
    draw = ImageDraw.Draw(canvas)
    for index, name in enumerate(names):
        left = (index // rows) * width + 10
        top = index % rows * height + 2
        draw.text((left + 3, top), name, fill="#f1f2f5")
        for column, size in enumerate(sizes):
            with Image.open(source / f"{name}-{size}.png") as vector:
                assert vector.size == (size, size)
                x = left + column * 64 + (48 - size) // 2
                y = top + 17 + (48 - size) // 2
                canvas.paste(vector, (x, y), vector)
    canvas.save(output, optimize=True)


def run(source, rasters, target):
    target.mkdir(parents=True, exist_ok=True)
    main_pages = [page for page in MENU if page != "home_hover" and page != "home_pressed"]
    pages = dict.fromkeys(MENU + WORKSHOP + RACE)
    resolutions = {
        "720x1280": list(pages) + PARK,
        "1280x720": list(pages),
    }
    for resolution in FORMATS:
        if resolution not in resolutions:
            resolutions[resolution] = ["menu_main", "menu_settings_graphics", "menu_dev"]
    # Record unmodified full-size frames, including standard paths duplicated by supplemental views.
    for resolution in ("720x1280", "1280x720"):
        resolutions[resolution] += ["menu_main", "menu_settings_graphics", "garage"]
    with (target / "frame-index.csv").open("w", encoding="utf-8", newline="") as manifest:
        writer = csv.writer(manifest, lineterminator="\n")
        writer.writerow(["viewport", "view", "baseline png sha256", "candidate png sha256"])
        for resolution in FORMATS:
            dimensions = tuple(map(int, resolution.split("x")))
            for page in resolutions[resolution]:
                paths = [native_file(source, revision, resolution, page) for revision in ("base", "candidate")]
                for path in paths:
                    frame(path, dimensions)
                hashes = [hashlib.sha256(path.read_bytes()).hexdigest() for path in paths]
                writer.writerow([resolution, page, *hashes])
    for resolution, orientation in (("720x1280", "portrait"), ("1280x720", "desktop")):
        comparison(source, [(resolution, page) for page in main_pages], target / f"{orientation}-menus.jpg")
        comparison(source, [(resolution, page) for page in WORKSHOP], target / f"{orientation}-workshops.jpg")
        comparison(source, [(resolution, page) for page in RACE], target / f"{orientation}-race-lan.jpg")
    comparison(source, [("720x1280", page) for page in PARK], target / "park-tutorial.jpg")
    comparison(source, [(resolution, "menu_settings_graphics") for resolution in FORMATS], target / "graphics-viewports.jpg")
    comparison(source, [(size, page) for size in ("720x1280", "1280x720") for page in
                        ("home_idle", "home_hover", "home_pressed", "home_keyboard_focus",
                         "settings_graphics", "file_delete", "lan_results_disabled")], target / "button-states.jpg")
    icons(rasters, target / "icon-raster-sizes.png")
    for resolution, page in (("720x1280", "menu_settings_graphics"), ("1080x2400", "menu_settings_graphics"),
                             ("1280x720", "home_keyboard_focus"), ("720x1280", "developer_graphics")):
        for revision in ("base", "candidate"):
            file = native_file(source, revision, resolution, page)
            shutil.copyfile(file, target / file.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Parent of the base and candidate capture directories")
    parser.add_argument("rasters", type=Path, help="Output from capture-icon-rasters.gd")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    run(args.source, args.rasters, args.output)
