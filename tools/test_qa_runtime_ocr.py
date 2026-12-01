#!/usr/bin/env python3
"""Negative controls for the exported-runtime validators (OCR matcher and layout metrics).

Needs Pillow and tesseract, so it runs in the desktop export job next to the runtime check:
    python3 tools/test_qa_runtime_ocr.py
"""
from pathlib import Path
import sys
import unittest

from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import qa_platform_runtime as qa  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
FONT = ROOT / "game/assets/fonts/Exo2-ItalicVF.ttf"


def screen(text, size=26, fill=(255, 255, 255), background=(4, 4, 8), glow=None, at=(640, 258), canvas=(1280, 720)):
    """White Exo 2 text on near-black glass, like the shipped interface."""
    image = Image.new("RGB", canvas, background)
    font = ImageFont.truetype(str(FONT), size)
    if glow:
        halo = Image.new("RGB", canvas, background)
        ImageDraw.Draw(halo).text(at, text, font=font, fill=glow, anchor="mm")
        image = Image.blend(image, halo.filter(ImageFilter.GaussianBlur(5)), .6)
    ImageDraw.Draw(image).text(at, text, font=font, fill=fill, anchor="mm")
    return image


class MatcherTests(unittest.TestCase):
    def test_finds_exact_label_near_its_true_position(self):
        hits = qa.find_text(screen("YOUR RACE"), "YOUR RACE")
        self.assertTrue(hits, "exact white-on-black heading was not found")
        self.assertLess(abs(hits[0][0] - 640), 12)
        self.assertLess(abs(hits[0][1] - 258), 12)

    def test_finds_selected_accent_button_text(self):
        # Light text on the dark magenta fill of a selected pause option, inside a crop of its row.
        image = Image.new("RGB", (480, 62), (11, 11, 15))
        draw = ImageDraw.Draw(image)
        draw.rounded_rectangle((8, 8, 140, 40), 8, fill=(78, 10, 44), outline=(255, 70, 160), width=2)
        font = ImageFont.truetype(str(FONT), 16)
        draw.text((74, 24), "AUTO", font=font, fill=(255, 215, 235), anchor="mm")
        draw.text((210, 24), "ON", font=font, fill=(255, 255, 255), anchor="mm")
        self.assertTrue(qa.find_text(image, "AUTO"))
        self.assertTrue(qa.find_text(image, "ON"))

    def test_rejects_misread_and_similar_text(self):
        for wrong in ("YGUR RACE", "YOUR RACING", "YOUR RACER", "YOURRACE X", "TOUR RACE"):
            self.assertFalse(qa.find_text(screen(wrong), "YOUR RACE"), f"{wrong!r} must not satisfy 'YOUR RACE'")

    def test_rejects_partial_blank_and_different_screens(self):
        self.assertFalse(qa.find_text(screen("RACE"), "YOUR RACE"))
        self.assertFalse(qa.find_text(screen("YOUR"), "YOUR RACE"))
        self.assertFalse(qa.find_text(Image.new("RGB", (1280, 720), (4, 4, 8)), "YOUR RACE"))
        self.assertFalse(qa.find_text(screen("PAUSED"), "RESUME"))

    def test_words_must_share_one_line_in_order(self):
        image = screen("RACE", at=(640, 200))
        ImageDraw.Draw(image).text((640, 400), "YOUR", font=ImageFont.truetype(str(FONT), 26), fill="white", anchor="mm")
        self.assertFalse(qa.find_text(image, "YOUR RACE"))
        self.assertFalse(qa.find_text(screen("RACE YOUR"), "YOUR RACE"))

    def test_area_limits_the_search(self):
        image = screen("NIGHT", at=(805, 374))
        self.assertTrue(qa.find_text(image, "NIGHT", (700, 340, 900, 410)))
        self.assertFalse(qa.find_text(image, "NIGHT", (0, 0, 400, 300)))

    def test_selected_option_is_measured_by_its_accent_fill(self):
        image = Image.new("RGB", (300, 60), (11, 11, 15))
        ImageDraw.Draw(image).rectangle((10, 10, 140, 50), fill=(78, 10, 44))
        self.assertGreater(qa.pink_fraction(image, (20, 20, 130, 40)), .9)
        self.assertLess(qa.pink_fraction(image, (160, 20, 290, 40)), .05)


class LayoutMetricTests(unittest.TestCase):
    def test_buttons_match_the_measured_1280x720_layout(self):
        # Rectangles measured on the exported Linux and Web builds at 1280x720.
        buttons = qa.desktop_buttons(1280, 720, "pc")
        self.assertEqual(buttons["pause"][:2], (1174.1, 14.4))
        self.assertEqual(buttons["camera"][:2], (1061.4, 14.4))
        for x, y, w, h in buttons.values():
            self.assertTrue(0 <= x and x + w <= 1280 and 0 <= y and y + h <= 720)

    def test_web_profile_insets_small_windows(self):
        pc, web = qa.desktop_buttons(800, 600, "pc"), qa.desktop_buttons(800, 600, "web")
        self.assertGreater(web["pause"][1], pc["pause"][1])
        self.assertLess(web["camera"][0] + web["camera"][2], web["pause"][0])

    def test_constants_still_match_the_game_source(self):
        # A drift guard: the Python port must use the numbers of NitroHudStyle.desktop_metrics.
        source = (ROOT / "game/scripts/ui/hud_style.gd").read_text()
        for line in ("var button_w: float = 104.0", "var button_h: float = 44.0", "var camera_w: float = 118.0",
                     "var gap: float = 10.0", "var edge: float = clampf(minf(w,h)*0.020,12.0,26.0)",
                     "edge = maxf(edge,16.0)", "return clampf(window_px.y/1080.0,0.88,1.6)",
                     "var pause_r := Rect2(w-edge-button_w,edge,button_w,button_h)",
                     "var camera_r := Rect2(pause_r.position.x-gap-camera_w,edge,camera_w,button_h)"):
            self.assertIn(line, source, f"hud_style.gd changed: {line}")


if __name__ == "__main__":
    unittest.main(verbosity=2)
