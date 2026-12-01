#!/usr/bin/env python3
"""UI/UX 2.0 Task 01 evidence packager (v0.1.65).

Takes the real runtime captures written by game/tests/capture_ui_v2.gd and
  * stores them as JPEG (quality 86, native resolution) under <out>/runtime/<WxH>/<page>.jpg,
  * builds labelled side-by-side comparisons <out>/comparisons/<name>.jpg: approved reference / concept (left) next to
    the runtime capture (right), both scaled to the same height (no other processing),
  * writes <out>/SHA256SUMS.txt for every file it produced.
Usage: python3 tools/ui_v2_evidence.py <capture_dir> <references_dir (docs/design/ui-ux-v2)> <out_dir>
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
        ref = Image.open(ref_path).convert("RGB")
        run = Image.open(run_path).convert("RGB")
        h = 900 if ref.height <= ref.width else 1400
        ref = ref.resize((round(ref.width * h / ref.height), h), Image.LANCZOS)
        run = run.resize((round(run.width * h / run.height), h), Image.LANCZOS)
        bar = 56
        sheet = Image.new("RGB", (ref.width + run.width + 24, h + bar), (16, 18, 27))
        sheet.paste(ref, (0, bar))
        sheet.paste(run, (ref.width + 24, bar))
        d = ImageDraw.Draw(sheet)
        d.text((12, 14), "REFERENCE / CONCEPT  " + ref_rel, fill=(192, 198, 210), font=font(24))
        d.text((ref.width + 36, 14), "RUNTIME CAPTURE  Godot 4.7.2  %s  %s" % (size, page), fill=(255, 166, 64),
               font=font(24))
        dst = os.path.join(comp_dir, name + ".jpg")
        sheet.save(dst, quality=84, optimize=True)
        produced.append(dst)
    with open(os.path.join(out, "SHA256SUMS.txt"), "w") as f:
        for p in sorted(produced):
            f.write("%s  %s\n" % (sha(p), os.path.relpath(p, out)))
    print("PASS: %d files" % len(produced))


if __name__ == "__main__":
    main()
