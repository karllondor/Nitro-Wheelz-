#!/usr/bin/env python3
"""UI/UX 2.0 Task 01 evidence packager (v0.1.65).

Takes the real runtime captures written by game/tests/capture_ui_v2.gd and
  * stores them as JPEG (quality 86, native resolution) under <out>/runtime/<WxH>/<page>.jpg,
  * builds labelled side-by-side comparisons <out>/comparisons/<name>.jpg: approved reference / concept (left) next to
    the runtime capture (right), both scaled to the same height (no other processing),
  * writes <out>/SHA256SUMS.txt for every file it produced.
Usage: python3 tools/ui_v2_evidence.py <capture_dir> <references_dir (docs/design/ui-ux-v2)> <out_dir>
       [<before_runtime_dir> [<owner_review_dir>]]
Optional (owner polish 2026-12-01): <before_runtime_dir> = an earlier evidence runtime/ folder (<WxH>/<page>.jpg): adds
labelled BEFORE / AFTER sheets <out>/comparisons/BA_<size>_<page>.jpg for every page captured in both; <owner_review_dir> =
the owner review package: adds the approved hero direction next to the desktop main menu.
Requires Pillow. The references are the owner's transfer-package PNGs (TRANSFER_MANIFEST.json); they are only scaled.
"""
import hashlib
import os
import re
import sys

from PIL import Image, ImageDraw, ImageFont

PAIRS = [
    # (name, reference relative path, runtime size, runtime page)
    ("A1_main_desktop", "references/pc-main.png", "1920x1080", "menu_main"),
    ("A2_main_phone", "references/mobile-main-portrait.png", "1080x1920", "menu_main"),
    ("B1_track_select_desktop", "references/pc-track-select.png", "1920x1080", "menu_drive"),
    ("B2_track_select_phone", "references/mobile-track-select-portrait.png", "1080x1920", "menu_drive"),
    ("B3_garage_desktop", "references/pc-garage.png", "1920x1080", "garage"),
    ("B4_garage_phone", "references/mobile-garage-portrait.png", "1080x1920", "garage"),
    ("B5_my_tracks_desktop", "sprint-02/05-pc-my-tracks.png", "1920x1080", "menu_drive"),
    ("C1_pause_desktop", "sprint-01/01-pc-pause.png", "1920x1080", "race_pause"),
    ("C2_settings_desktop", "sprint-01/03-pc-settings.png", "1920x1080", "menu_settings_graphics"),
    ("C3_loading_desktop", "sprint-01/05-pc-loading.png", "1920x1080", "loading"),
    ("C4_profile_desktop", "sprint-01/07-pc-profile.png", "1920x1080", "menu_profile"),
    ("C5_leaderboards_desktop", "sprint-02/01-pc-leaderboards.png", "1920x1080", "menu_records"),
    ("C6_results_desktop", "references/pc-results.png", "1920x1080", "race_results"),
    ("C7_results_phone", "references/mobile-results-portrait.png", "1080x1920", "race_results"),
    ("D1_lobby_desktop", "sprint-02/03-pc-multiplayer-lobby.png", "1920x1080", "lobby"),
]


def font(size):
    for path in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
                 "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


# BEFORE / AFTER sheets (owner polish): the screens the owner reviewed
BEFORE_AFTER = [("1920x1080", "menu_main"), ("1080x1920", "menu_main"), ("800x600", "menu_main"),
                ("1920x1080", "menu_drive"), ("1080x1920", "menu_drive"), ("800x600", "menu_drive"),
                ("1920x1080", "garage"), ("1080x1920", "garage"), ("1920x1080", "race_pause"), ("1080x1920", "race_pause"),
                ("1920x1080", "menu_settings"), ("1920x1080", "menu_settings_graphics"), ("1080x1920", "menu_settings"),
                ("1920x1080", "race_results"), ("1080x1920", "race_results"), ("1080x2400", "race_results"),
                ("1920x1080", "menu_records"), ("1920x1080", "menu_profile"), ("3440x1440", "menu_main"),
                ("720x1280", "menu_main")]


def side_by_side(left, right, left_label, right_label, dst):
    h = 900 if left.height <= left.width else 1400
    left = left.resize((round(left.width * h / left.height), h), Image.LANCZOS)
    right = right.resize((round(right.width * h / right.height), h), Image.LANCZOS)
    bar = 56
    sheet = Image.new("RGB", (left.width + right.width + 24, h + bar), (16, 18, 27))
    sheet.paste(left, (0, bar))
    sheet.paste(right, (left.width + 24, bar))
    d = ImageDraw.Draw(sheet)
    d.text((12, 14), left_label, fill=(192, 198, 210), font=fitted(d, left_label, left.width - 24))
    d.text((left.width + 36, 14), right_label, fill=(255, 166, 64), font=fitted(d, right_label, right.width - 24))
    sheet.save(dst, quality=84, optimize=True)


def fitted(draw, text, width):
    """The largest label font (24 down to 12 px) whose text fits its own panel (portrait panels are narrow)."""
    for size in range(24, 11, -1):
        f = font(size)
        if draw.textlength(text, font=f) <= width:
            return f
    return font(12)


def sha(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def main():
    cap, refs, out = sys.argv[1], sys.argv[2], sys.argv[3]
    produced = []
    rx = re.compile(r"^v2_(\d+x\d+)_(.+)\.png$")
    for name in sorted(os.listdir(cap)):
        m = rx.match(name)
        if not m:
            continue
        size, page = m.groups()
        dst_dir = os.path.join(out, "runtime", size)
        os.makedirs(dst_dir, exist_ok=True)
        dst = os.path.join(dst_dir, page + ".jpg")
        Image.open(os.path.join(cap, name)).convert("RGB").save(dst, quality=86, optimize=True)
        produced.append(dst)
    comp_dir = os.path.join(out, "comparisons")
    os.makedirs(comp_dir, exist_ok=True)
    for name, ref_rel, size, page in PAIRS:
        ref_path = os.path.join(refs, ref_rel)
        run_path = os.path.join(cap, "v2_%s_%s.png" % (size, page))
        if not (os.path.exists(ref_path) and os.path.exists(run_path)):
            print("SKIP", name)
            continue
        dst = os.path.join(comp_dir, name + ".jpg")
        side_by_side(Image.open(ref_path).convert("RGB"), Image.open(run_path).convert("RGB"),
                     "REFERENCE / CONCEPT  " + ref_rel, "RUNTIME CAPTURE  Godot 4.7.2  %s  %s" % (size, page), dst)
        produced.append(dst)
    before = sys.argv[4] if len(sys.argv) > 4 else ""
    for size, page in (BEFORE_AFTER if before else []):
        old = os.path.join(before, size, page + ".jpg")
        new = os.path.join(cap, "v2_%s_%s.png" % (size, page))
        if not (os.path.exists(old) and os.path.exists(new)):
            print("SKIP BA", size, page)
            continue
        dst = os.path.join(comp_dir, "BA_%s_%s.jpg" % (size, page))
        side_by_side(Image.open(old).convert("RGB"), Image.open(new).convert("RGB"),
                     "BEFORE (committed evidence bdf2f26, the look the owner reviewed)  %s  %s" % (size, page),
                     "AFTER (owner polish)  Godot 4.7.2  %s  %s" % (size, page), dst)
        produced.append(dst)
    owner = sys.argv[5] if len(sys.argv) > 5 else ""
    direction = os.path.join(owner, "art", "garage-hero-direction.png")
    main_run = os.path.join(cap, "v2_1920x1080_menu_main.png")
    if owner and os.path.exists(direction) and os.path.exists(main_run):
        dst = os.path.join(comp_dir, "O1_hero_direction_vs_main_desktop.jpg")
        side_by_side(Image.open(direction).convert("RGB"), Image.open(main_run).convert("RGB"),
                     "OWNER DIRECTION (concept, not shipped)  garage-hero-direction.png",
                     "RUNTIME CAPTURE  Godot 4.7.2  1920x1080  menu_main", dst)
        produced.append(dst)
    with open(os.path.join(out, "SHA256SUMS.txt"), "w") as f:
        for p in sorted(produced):
            f.write("%s  %s\n" % (sha(p), os.path.relpath(p, out)))
    print("PASS: %d files" % len(produced))


if __name__ == "__main__":
    main()
