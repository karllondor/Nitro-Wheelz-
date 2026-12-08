#!/usr/bin/env python3
"""Negative controls for the exported-runtime validators (OCR matcher and layout metrics).

Needs Pillow and tesseract, so it runs in the desktop export job next to the runtime check:
    python3 tools/test_qa_runtime_ocr.py
"""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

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
        draw.rounded_rectangle((8, 8, 140, 40), 8, fill=(81, 60, 43), outline=(255, 70, 160), width=2)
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
        ImageDraw.Draw(image).rectangle((10, 10, 140, 50), fill=(81, 60, 43))
        self.assertGreater(qa.warm_selection_fraction(image, (20, 20, 130, 40)), .9)
        self.assertLess(qa.warm_selection_fraction(image, (160, 20, 290, 40)), .05)


class LayoutMetricTests(unittest.TestCase):
    def test_buttons_match_the_measured_1280x720_layout(self):
        self.assertEqual(qa.desktop_buttons(1280, 720, "pc"), {})
        buttons = qa.desktop_buttons(1280, 720, "web")
        self.assertEqual(buttons["pause"][:2], (1174.1, 83.9))
        self.assertEqual(buttons["camera"][:2], (1061.4, 83.9))
        for x, y, w, h in buttons.values():
            self.assertTrue(0 <= x and x + w <= 1280 and 0 <= y and y + h <= 720)

    def test_web_profile_insets_small_windows(self):
        web = qa.desktop_buttons(800, 600, "web")
        self.assertEqual(web["pause"][1], 83.6)
        self.assertLess(web["camera"][0] + web["camera"][2], web["pause"][0])

    def test_constants_still_match_the_game_source(self):
        # A drift guard: the Python port must use the numbers of NitroHudStyle.desktop_metrics.
        source = (ROOT / "game/scripts/ui/hud_style.gd").read_text()
        for line in ("var button_w: float = 104.0", "var button_h: float = 44.0", "var camera_w: float = 118.0",
                     "var gap: float = 10.0", "var edge: float = clampf(minf(w,h)*0.020,12.0,26.0)",
                     "edge = maxf(edge,16.0)", "return clampf(window_px.y/1080.0,0.88,1.6)",
                     "var bank_h: float = 76.0", "var row_y := bank_r.end.y+3.0",
                     "pause_r = Rect2(bank_r.end.x-button_w,row_y,button_w,button_h)",
                     "camera_r = Rect2(pause_r.position.x-gap-camera_w,row_y,camera_w,button_h)"):
            self.assertIn(line, source, f"hud_style.gd changed: {line}")


class CameraFramesTests(unittest.TestCase):
    def test_one_input_per_view_even_when_the_first_frame_is_stale(self):
        class Driver:
            mode = 0
            shown = 0
            presses = 0
            def image(self):
                frame = Image.new("RGB", (100, 72), (self.shown * 95,) * 3)
                self.shown = self.mode
                return frame

            def key(self, name, down):
                if down:
                    self.presses += 1
                    self.mode = (self.mode + 1) % 3

            def camera_mode(self):
                return self.mode

        with tempfile.TemporaryDirectory() as directory, patch.object(qa.time, "sleep"):
            driver = Driver()
            qa.RuntimeChecks(driver, Path(directory), "pc").cycle_cameras()
            self.assertEqual(driver.presses, 6)

    def test_waits_for_the_original_framing_after_mode_is_saved(self):
        class Driver:
            mode = 0
            presses = 0
            returning_frames = 0

            def image(self):
                value = self.mode * 95
                if self.mode == 0 and self.returning_frames:
                    value = 100
                    self.returning_frames -= 1
                return Image.new("RGB", (100, 72), (value,) * 3)

            def key(self, name, down):
                if down:
                    self.presses += 1
                    self.mode = (self.mode + 1) % 3
                    if self.mode == 0:
                        self.returning_frames = 2

            def camera_mode(self):
                return self.mode

        with tempfile.TemporaryDirectory() as directory, patch.object(qa.time, "sleep"):
            driver = Driver()
            runtime = qa.RuntimeChecks(driver, Path(directory), "pc")
            runtime.cycle_cameras()
            self.assertEqual(driver.presses, 6)
            self.assertEqual(runtime.verdict["camera_top_down_return_deltas"], [0.0, 0.0])

    def test_unchanged_view_still_fails(self):
        class Driver:
            def image(self):
                return Image.new("RGB", (100, 72))

            def key(self, name, down):
                pass

        with tempfile.TemporaryDirectory() as directory, patch.object(qa.time, "sleep"), \
                patch.object(qa.time, "monotonic", side_effect=[0, 0, 8]):
            with self.assertRaisesRegex(AssertionError, "frame delta 0"):
                qa.RuntimeChecks(Driver(), Path(directory), "pc").cycle_cameras()


class BrakeObservationTests(unittest.TestCase):
    class Driver:
        def __init__(self, light):
            self.light = light
            self.keys = set()
            self.pending = None

        def key(self, name, down):
            if down:
                self.keys.add(name)
            else:
                self.keys.remove(name)

        def image(self):
            # One old frame remains on screen after a key state change.
            current = frozenset(self.keys)
            observed = self.pending if self.pending is not None else current
            self.pending = current
            red_left, red_right = self.light(observed)
            image = Image.new("RGB", (2, 1))
            image.putdata([(red_left, 0, 0), (red_right, 0, 0)])
            return image

    def check(self, light, failure=None):
        driver = self.Driver(light)
        with tempfile.TemporaryDirectory() as output, \
                patch.object(qa, "rear_lens_signal", side_effect=lambda im: [im.getpixel((x, 0))[0] for x in range(2)]), \
                patch.object(qa, "red_pixels", return_value=0):
            runtime = qa.RuntimeChecks(driver, Path(output), "linux")
            if failure:
                with self.assertRaisesRegex(AssertionError, failure):
                    runtime.check_brake_lenses(timeout=.2)
            else:
                runtime.check_brake_lenses(timeout=.4)
        self.assertFalse(driver.keys)
        return runtime.verdict

    def test_waits_for_fresh_brake_and_release_frames_for_each_key_state(self):
        def light(keys):
            value = {frozenset(): 48, frozenset({"Space"}): 114,
                     frozenset({"Space", "s"}): 125, frozenset({"s"}): 120}[keys]
            return value, value

        result = self.check(light)
        self.assertEqual(result["rear_lens_red_excess"], [[48, 48], [114, 114], [125, 125], [120, 120]])
        self.assertTrue(all(x["polls"] == 2 for x in result["rear_lens_observations"].values()))

    def test_small_changes_in_the_released_view_use_the_last_confirmed_baseline(self):
        prior = frozenset()
        resting = 45

        def light(keys):
            nonlocal prior, resting
            if not keys and prior:
                resting += 4
            prior = keys
            return (125, 125) if keys else (resting, resting)

        result = self.check(light)
        self.assertEqual(result["rear_lens_observations"]["15-day-brake-off-released"]["red_excess"], [57, 57])

    def test_one_dark_cluster_fails_even_when_other_input_cases_work(self):
        def light(keys):
            if not keys:
                return 48, 48
            if keys == {"s"}:
                return 96, 48
            return 96, 96

        self.check(light, "Both brake lamp clusters must stand out")

    def test_permanently_stale_frames_fail(self):
        self.check(lambda _keys: (48, 48), "Both brake lamp clusters must stand out")

    def test_stuck_bright_after_release_cannot_qualify_another_input(self):
        seen_press = False

        def light(keys):
            nonlocal seen_press
            seen_press = seen_press or bool(keys)
            return (96, 96) if seen_press else (48, 48)

        self.check(light, "Both brake lamp clusters must clear")


class PauseObservationTests(unittest.TestCase):
    def test_slow_modal_is_observed_after_one_toggle(self):
        with tempfile.TemporaryDirectory() as directory:
            runtime = qa.RuntimeChecks(None, Path(directory), "linux")
            frame = Image.new("RGB",(1280,720))
            with patch.object(runtime,"action") as toggle, patch.object(runtime,"capture",return_value=frame), \
                    patch.object(qa,"text_points",side_effect=[[],[],[(130,246)]]), patch.object(qa.time,"sleep"):
                runtime.pause()
                toggle.assert_called_once_with(camera=False)


class ConfirmationTests(unittest.TestCase):
    """Two-press UI contract with dropped input and a real expiry deadline.

    Image matching is separately covered above. This fixture models the UI's
    response, including a HUD label visible through pause, without a browser or
    real sleeps. Pointer acceptance, not the helper's loop, drives navigation.
    """

    def run_confirmation(self, *, drops=(), expire_once=False, broken=False,
                         moved_prompt=False, destination="NITRO WHEELZ PARK",
                         miss_pause_heading=False, always_expire=False, observation_s=.06, single=False,
                         exit_during_retry=False, scene_load_s=0):
        clock = [0.0]

        def advance(seconds):
            clock[0] += seconds

        class Driver:
            armed = None
            left = False
            transition_at = None
            clicks = 0
            expired = False

            def image(self):
                advance(observation_s)
                if self.transition_at is not None and clock[0] >= self.transition_at:
                    self.left = True
                if self.armed is not None and expire_once and not self.expired:
                    advance(2.6)
                    self.expired = True
                if self.armed is not None and clock[0]-self.armed >= 2.5:
                    self.armed = None
                image = Image.new("RGB", (1280, 720), "white" if self.left else "black")
                image.info["state"] = "arrived" if self.left else "armed" if self.armed is not None else "unarmed"
                return image

            def click(self, x, y):
                advance(2.6 if always_expire else .05)
                self.clicks += 1
                if self.clicks in drops:
                    return
                expected_x = 690 if moved_prompt and self.armed is not None else 640
                if (x, y) != (expected_x, 378):
                    return  # a stale coordinate cannot press the moved control
                if single:
                    if not broken and not exit_during_retry and self.transition_at is None:
                        self.transition_at = clock[0] + scene_load_s
                    return
                if self.armed is not None and clock[0]-self.armed < 2.5:
                    self.armed = None
                    if not broken:
                        self.left = True
                else:
                    self.armed = clock[0]

        def readings(image, target, area=None):
            advance(.04)
            state = image.info["state"]
            if target == "PAUSED":
                if miss_pause_heading and area is not None:
                    return []
                return [(640, 238)] if state != "arrived" else []
            if target == "GARAGE MENU":
                if exit_during_retry and driver.clicks == 1:
                    driver.left = True
                return [(640, 378)] if state == "unarmed" else []
            if target == "TAP AGAIN TO LEAVE THE RUN":
                return [(690 if moved_prompt else 640, 378)] if state == "armed" else []
            if target == destination:
                # LAP is already in the HUD behind the pause overlay.
                return [(40, 60)] if state == "arrived" or destination == "LAP" else []
            return []

        driver = Driver()
        with tempfile.TemporaryDirectory() as directory, \
                patch.object(qa.time, "monotonic", side_effect=lambda: clock[0]), \
                patch.object(qa.time, "sleep", side_effect=advance), \
                patch.object(qa, "text_points", side_effect=readings):
            checks = qa.RuntimeChecks(driver, Path(directory), "web")
            if destination == "LAP":
                with self.assertRaisesRegex(AssertionError, "already visible behind pause"):
                    checks.confirm("GARAGE MENU", None if single else "TAP AGAIN TO LEAVE THE RUN", destination, timeout=5)
                self.assertEqual(driver.clicks, 0)
            elif broken or always_expire:
                with self.assertRaisesRegex(AssertionError, "with pause closed"):
                    checks.confirm("GARAGE MENU", None if single else "TAP AGAIN TO LEAVE THE RUN", destination, timeout=5)
                self.assertFalse(driver.left)
                self.assertEqual(checks.verdict["confirmations"][0]["status"], "FAIL")
                self.assertLess(clock[0], 9 if always_expire else 6,
                                "broken navigation must fail within the deadline plus one slow observation")
                self.assertTrue((Path(directory) / "qa_summary.json").exists())
            else:
                checks.confirm("GARAGE MENU", None if single else "TAP AGAIN TO LEAVE THE RUN", destination,
                               timeout=30 if observation_s > 1 else 8)
                self.assertTrue(driver.left)
                self.assertEqual(checks.verdict["confirmations"][0]["status"], "PASS")
                self.assertTrue((Path(directory) / "confirm-garage-menu-arrived.png").exists())
            return driver.clicks, checks.verdict

    def test_single_press_pause_navigation(self):
        clicks, report = self.run_confirmation(single=True)
        self.assertEqual(clicks, 1)
        self.assertEqual(report["confirmations"][0]["events"][0]["presses"], 1)

    def test_retry_cannot_click_through_to_the_destination(self):
        clicks, report = self.run_confirmation(single=True, exit_during_retry=True)
        self.assertEqual(clicks, 1)
        self.assertEqual(report["confirmations"][0]["status"], "PASS")

    def test_single_press_does_not_click_through_a_loading_pause_frame(self):
        clicks, _ = self.run_confirmation(single=True, scene_load_s=2)
        self.assertEqual(clicks, 1)

    def test_single_press_retries_and_requires_real_navigation(self):
        clicks, _ = self.run_confirmation(single=True, drops=(1,))
        self.assertEqual(clicks, 2)
        self.run_confirmation(single=True, broken=True)
        self.run_confirmation(single=True, broken=True, destination="LAP")

    def test_recovers_when_first_click_is_dropped(self):
        clicks, _ = self.run_confirmation(drops=(1,))
        self.assertEqual(clicks, 3)

    def test_recovers_when_confirmation_click_is_dropped(self):
        clicks, _ = self.run_confirmation(drops=(2,))
        self.assertEqual(clicks, 3)

    def test_rearms_after_confirmation_expires(self):
        clicks, report = self.run_confirmation(drops=(2,), expire_once=True)
        self.assertEqual(clicks, 4)
        self.assertEqual([e["state"] for e in report["confirmations"][0]["events"]],
                         ["unarmed", "unarmed"])

    def test_reacquires_the_changed_prompt_position(self):
        clicks, _ = self.run_confirmation(moved_prompt=True)
        self.assertEqual(clicks, 3)  # recover the second press when the control moved

    def test_broken_navigation_cannot_pass(self):
        self.run_confirmation(broken=True)

    def test_hud_behind_pause_cannot_satisfy_arrival(self):
        self.run_confirmation(broken=True, destination="LAP")

    def test_missed_pause_heading_cannot_satisfy_arrival(self):
        self.run_confirmation(broken=True, miss_pause_heading=True)

    def test_ambiguous_hud_arrival_is_rejected_even_if_heading_will_be_missed(self):
        self.run_confirmation(destination="LAP", miss_pause_heading=True)

    def test_persistently_slow_input_fails_instead_of_claiming_recovery(self):
        self.run_confirmation(always_expire=True)

    def test_slow_observation_is_kept_outside_the_confirmation_pair(self):
        clicks, report = self.run_confirmation(observation_s=3.3)
        self.assertEqual(clicks, 2)
        self.assertEqual(report["confirmations"][0]["events"][0]["presses"], 2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
