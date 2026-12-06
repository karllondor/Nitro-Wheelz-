#!/usr/bin/env python3
"""Unit tests for tools/release_channel.py (run: python3 tools/test_release_channel.py)."""
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import release_channel as rc  # noqa: E402

CFG = rc.load_env()
PRESETS = rc.PRESETS.read_text()
VERSION = rc.VERSION_FILE.read_text().strip()


class Resolve(unittest.TestCase):
    def r(self, **env):
        return rc.resolve(env)

    def test_qa_push_uploads(self):
        r = self.r(GITHUB_EVENT_NAME="push", GITHUB_REF="refs/heads/" + CFG["QA_BRANCH"])
        self.assertEqual((r["channel"], r["upload"]), ("qa", True))
        self.assertFalse(self.r(GITHUB_EVENT_NAME="push", GITHUB_REF="refs/heads/qa/linux-web-v0143")["upload"])

    def test_tag_is_stable_upload(self):
        r = self.r(GITHUB_EVENT_NAME="push", GITHUB_REF="refs/tags/v0.2.0")
        self.assertEqual((r["channel"], r["upload"]), ("stable", True))

    def test_main_push_never_uploads(self):
        r = self.r(GITHUB_EVENT_NAME="push", GITHUB_REF="refs/heads/main")
        self.assertEqual((r["channel"], r["upload"]), ("stable", False))

    def test_pull_requests_never_upload(self):
        for base, ch in ((CFG["QA_BRANCH"], "qa"), ("main", "stable"), ("feature/x", "check"), ("integration/stable-mobile-qa", "check")):
            r = self.r(GITHUB_EVENT_NAME="pull_request", GITHUB_BASE_REF=base, GITHUB_REF="refs/pull/9/merge")
            self.assertEqual((r["channel"], r["upload"]), (ch, False), base)

    def test_other_branches_and_dispatch_never_upload(self):
        self.assertFalse(self.r(GITHUB_EVENT_NAME="push", GITHUB_REF="refs/heads/feature/x")["upload"])
        r = self.r(GITHUB_EVENT_NAME="workflow_dispatch", GITHUB_REF="refs/heads/" + CFG["QA_BRANCH"], INPUT_CHANNEL="stable")
        self.assertEqual((r["channel"], r["upload"]), ("stable", False))

    def test_nested_signed_preflight_updates_qa_without_uploading(self):
        event = {"GITHUB_EVENT_NAME": "pull_request",
                 "GITHUB_BASE_REF": "agent/nitro-v0168-merge-prep",
                 "GITHUB_REF": "refs/pull/125/merge"}
        r = rc.resolve({**event, "QA_PREFLIGHT": "true"})
        self.assertEqual((r["channel"], r["upload"]), ("qa", False))
        text, _ = rc.configure(r["channel"], r["upload"], PRESETS, VERSION, "", CFG)
        self.assertIn('package/unique_name="%s"' % CFG["QA_PACKAGE"], text)
        for flag in ("false", "", "TRUE"):
            ordinary = rc.resolve({**event, "QA_PREFLIGHT": flag})
            self.assertEqual((ordinary["channel"], ordinary["upload"]), ("check", False))
        # The flag does not promote a feature push into a QA delivery.
        other = self.r(GITHUB_EVENT_NAME="push", GITHUB_REF="refs/heads/feature/x", QA_PREFLIGHT="true")
        self.assertEqual((other["channel"], other["upload"]), ("check", False))


class Configure(unittest.TestCase):
    def test_qa_identity(self):
        text, _ = rc.configure("qa", False, PRESETS, VERSION, "", CFG)
        self.assertIn('package/unique_name="%s"' % CFG["QA_PACKAGE"], text)
        self.assertIn('package/name="%s"' % CFG["QA_LABEL"], text)

    def test_stable_identity(self):
        text, _ = rc.configure("stable", False, PRESETS, VERSION, "", CFG)
        self.assertIn('package/unique_name="%s"' % CFG["STABLE_PACKAGE"], text)
        self.assertIn('package/name="%s"' % CFG["STABLE_LABEL"], text)

    def test_current_code_is_installable_on_qa(self):
        self.assertGreater(rc.read_code(PRESETS), int(CFG["QA_LAST_VERSION_CODE"]))
        rc.configure("qa", True, PRESETS, VERSION, "", CFG)

    def test_rollback_refused(self):
        low = PRESETS.replace("version/code=%d" % rc.read_code(PRESETS), "version/code=53")
        with self.assertRaises(ValueError):
            rc.configure("qa", False, low, VERSION, "", CFG)

    def test_same_code_not_installable(self):
        same = PRESETS.replace("version/code=%d" % rc.read_code(PRESETS), "version/code=%s" % CFG["QA_LAST_VERSION_CODE"])
        rc.configure("qa", False, same, VERSION, "", CFG)          # a build check is fine
        with self.assertRaises(ValueError):
            rc.configure("qa", True, same, VERSION, "", CFG)       # an owner APK is not

    def test_stable_release_needs_matching_tag(self):
        with self.assertRaises(ValueError):
            rc.configure("stable", True, PRESETS, VERSION, "v9.9.9", CFG)
        rc.configure("stable", True, PRESETS, VERSION, "v" + VERSION, CFG)

    def test_version_name_must_match(self):
        with self.assertRaises(ValueError):
            rc.configure("qa", False, PRESETS, "9.9.9", "", CFG)


class Audit(unittest.TestCase):
    def test_repository_has_only_two_packages(self):
        self.assertEqual(rc.audit(), [])

    def test_third_package_is_caught(self):
        tmp = Path(tempfile.mkdtemp())
        try:
            for rel in ("game/export_presets.cfg", "tools/channels.env"):
                (tmp / rel).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy(rc.ROOT / rel, tmp / rel)
            (tmp / ".github/workflows").mkdir(parents=True)
            (tmp / ".github/workflows/x.yml").write_text('run: sed s/x/com.karllondor.nitrowheelz.extra/\n')
            problems = rc.audit(tmp)
            self.assertTrue(any("nitrowheelz.extra" in p for p in problems), problems)
        finally:
            shutil.rmtree(tmp)


if __name__ == "__main__":
    unittest.main(verbosity=1)
