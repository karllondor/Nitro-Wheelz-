#!/usr/bin/env python3
"""Focused positive/negative controls for the emulator-only setup dismissal."""
import unittest

import android_system_ui_setup as setup


def hierarchy(package=setup.SYSTEM_UI, button_bounds="[580,249][684,321]", extra=""):
    return f'''<hierarchy rotation="0">
      <node package="{package}" bounds="[0,0][720,357]">
        <node package="{package}" text="Viewing full screen" bounds="[200,110][520,160]" />
        <node package="{package}" text="Got it" clickable="true" enabled="true"
              bounds="{button_bounds}" />{extra}
      </node>
    </hierarchy>'''


APP = '<hierarchy rotation="0"><node package="com.karllondor.nitrowheelz.qa" bounds="[0,0][720,1280]" /></hierarchy>'


class DetectorTests(unittest.TestCase):
    def test_exact_system_ui_dialog_uses_returned_bounds(self):
        self.assertEqual(setup.immersive_dismiss_point(hierarchy()), (632, 285))
        self.assertEqual(setup.immersive_dismiss_point(hierarchy(button_bounds="[10,200][90,260]")), (50, 230))

    def test_no_dialog_and_app_owned_lookalike_never_tap(self):
        self.assertIsNone(setup.immersive_dismiss_point(APP))
        self.assertIsNone(setup.immersive_dismiss_point(hierarchy(package="com.karllondor.nitrowheelz.qa")))

    def test_ambiguous_button_is_refused(self):
        other = '<node package="com.android.systemui" text="Got it" clickable="true" enabled="true" bounds="[10,200][90,260]" />'
        with self.assertRaises(setup.SetupError):
            setup.immersive_dismiss_point(hierarchy(extra=other))

    def test_malformed_empty_reversed_and_outside_bounds_are_refused(self):
        for value in ("bad", "[1,2][1,8]", "[10,200][9,260]", "[-1,200][90,260]", "[580,249][900,321]"):
            with self.subTest(bounds=value), self.assertRaises(setup.SetupError):
                setup.immersive_dismiss_point(hierarchy(button_bounds=value))

    def test_partial_or_disabled_dialog_is_refused(self):
        for xml in (hierarchy().replace('text="Got it"', 'text="Continue"'),
                    hierarchy().replace('enabled="true"', 'enabled="false"'),
                    hierarchy().replace('clickable="true"', 'clickable="false"')):
            with self.subTest(xml=xml), self.assertRaises(setup.SetupError):
                setup.immersive_dismiss_point(xml)

    def test_app_window_cannot_own_system_ui_lookalikes(self):
        xml = hierarchy().replace('package="com.android.systemui"', 'package="com.example.app"', 1)
        with self.assertRaises(setup.SetupError):
            setup.immersive_dismiss_point(xml)

    def test_button_in_another_window_is_not_a_target(self):
        xml = '''<hierarchy><node package="com.android.systemui" bounds="[0,0][720,357]">
          <node package="com.android.systemui" text="Viewing full screen" bounds="[200,110][520,160]" />
          </node><node package="com.android.systemui" bounds="[0,0][720,1280]">
          <node package="com.android.systemui" text="Got it" clickable="true" enabled="true" bounds="[580,249][684,321]" />
          </node></hierarchy>'''
        with self.assertRaises(setup.SetupError):
            setup.immersive_dismiss_point(xml)

    def test_invalid_or_empty_xml_is_setup_failure(self):
        for xml in ("", "not XML", "<hierarchy/>", "<hierarchy><wrong /></hierarchy>", "<wrong><node /></wrong>"):
            with self.subTest(xml=xml), self.assertRaises(setup.SetupError):
                setup.immersive_dismiss_point(xml)


class GuardTests(unittest.TestCase):
    def exercise(self, before, after=APP):
        captures, taps = [], []

        def capture(stage):
            captures.append(stage)
            return before if stage == "before" else after

        result = setup.prepare_input(capture, lambda x, y: taps.append((x, y)))
        return result, captures, taps

    def test_dismisses_once_and_records_before_after(self):
        result, captures, taps = self.exercise(hierarchy())
        self.assertIn("verified absent", result)
        self.assertEqual(captures, ["before", "after"])
        self.assertEqual(taps, [(632, 285)])

    def test_no_dialog_or_app_lookalike_sends_no_input(self):
        for xml in (APP, hierarchy(package="com.example.app")):
            result, captures, taps = self.exercise(xml)
            self.assertIn("no setup input sent", result)
            self.assertEqual(captures, ["before"])
            self.assertEqual(taps, [])

    def test_persisted_overlay_fails_without_second_tap(self):
        taps = []
        with self.assertRaisesRegex(setup.SetupError, "persisted"):
            setup.prepare_input(lambda stage: hierarchy(), lambda x, y: taps.append((x, y)))
        self.assertEqual(taps, [(632, 285)])


if __name__ == "__main__":
    unittest.main()
