"""Negative controls for editorial gating; no gameplay-quality claims are made.

Fixture bytes and mocked ffprobe metadata isolate the validator. Actual video
decode/playback and whether a reviewer told the truth are outside these tests.
"""
import copy
import hashlib
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

MODULE = Path(__file__).resolve().parents[1] / "tools" / "content_quality_check.py"
SPEC = importlib.util.spec_from_file_location("content_quality_check", MODULE)
gate = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(gate)


class ContentQualityGateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.media = self.root / "source.mp4"
        self.media.write_bytes(b"synthetic fixture, not a playable media sample")
        self.digest = hashlib.sha256(self.media.read_bytes()).hexdigest()
        self.final_file = self.root / "final.mp4"
        self.final_file.write_bytes(b"different synthetic fixture for final export")
        self.final_digest = hashlib.sha256(self.final_file.read_bytes()).hexdigest()
        self.holds = {"schema_version": "1.0", "policy_version": "2.2", "holds": []}
        self.write("holds.json", self.holds)
        self.probe = {"format": {"duration": "10.0"}, "streams": [{"codec_type": "video", "width": 1080, "height": 1920}, {"codec_type": "audio"}]}
        self.mock = patch.object(gate.subprocess, "run", return_value=SimpleNamespace(stdout=json.dumps(self.probe)))
        self.mock.start()
        self.addCleanup(self.mock.stop)
        self.shot = {
            "asset_id": "test-run-original", "source_file": "source.mp4", "source_sha256": self.digest,
            "lineage_sha256": [], "provenance_notes": "Synthetic original fixture for validator testing only.",
            "in_s": 1.0, "out_s": 9.0, "purpose": "showcase_driving", "contains_driving": True,
            "verdict": "APPROVED", "review": self.review(1.0, 9.0),
        }
        self.source = {"schema_version": "1.0", "policy_version": "2.2", "stage": "source", "shots": [self.shot]}

    def review(self, start, end, final=False):
        names = ["driving", "visual", "technical", "truthfulness", "audio"]
        if final:
            names += ["editing", "captions"]
        return {"method": "full_playback", "reviewer": "validator-test-fixture", "reviewed_at": "2026-12-09T10:00:00Z", "coverage_start_s": start, "coverage_end_s": end, "checks": {n: {"status": "PASS", "notes": f"Synthetic {n} review fixture; no actual driving acceptance."} for n in names}}

    def write(self, name, value):
        path = self.root / name
        path.write_text(json.dumps(value), encoding="utf-8")
        return path

    def run_source(self):
        return gate.run(self.write("source-review.json", self.source), self.root / "holds.json", "source")

    def final_report(self):
        self.write("source-review.json", self.source)
        return {
            "schema_version": "1.0", "policy_version": "2.2", "stage": "final", "purpose": "showcase_driving",
            "final_file": "final.mp4", "final_sha256": self.final_digest, "lineage_sha256": [self.digest],
            "provenance_notes": "Synthetic final derived from the selected fixture only.",
            "selected_sources": [{"source_report": "source-review.json", **{k: self.shot[k] for k in ("asset_id", "source_sha256", "in_s", "out_s", "purpose")}}],
            "verdict": "APPROVED", "review": self.review(0.0, 10.0, final=True),
        }

    def run_final(self, report):
        return gate.run(self.write("final-review.json", report), self.root / "holds.json", "final")

    def test_complete_source_review_passes(self):
        self.assertEqual(self.run_source()["status"], "PASS")

    def test_complete_final_review_passes(self):
        self.assertEqual(self.run_final(self.final_report())["status"], "PASS")

    def test_missing_review_fails_closed(self):
        self.shot.pop("review")
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_frames_only_cannot_approve(self):
        self.shot["review"]["method"] = "sampled_frames"
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_incomplete_coverage_cannot_approve(self):
        self.shot["review"]["coverage_end_s"] = 7.0
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_collision_check_fails_even_when_overall_approved(self):
        self.shot["review"]["checks"]["driving"] = {"status": "FAIL", "notes": "The vehicle hit the wall at 3.0 seconds."}
        self.assertEqual(self.run_source()["status"], "REJECTED")

    def test_feature_demo_cannot_ignore_driving(self):
        self.shot["purpose"] = "feature_demo"
        self.shot["review"]["checks"]["driving"] = {"status": "N/A", "notes": "This is a Replay Studio feature demonstration."}
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_stale_media_bytes_invalidate_approval(self):
        self.media.write_bytes(b"a substituted run")
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_missing_file_cannot_approve_from_metadata(self):
        self.media.unlink()
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_ffprobe_failure_cannot_approve(self):
        with patch.object(gate.subprocess, "run", side_effect=FileNotFoundError("ffprobe missing")):
            self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_selected_range_must_exist_in_source_review(self):
        final = self.final_report()
        final["selected_sources"][0]["out_s"] = 9.5
        self.assertEqual(self.run_final(final)["status"], "REVIEW_REQUIRED")

    def test_unreviewed_source_substitution_is_blocked(self):
        final = self.final_report()
        final["selected_sources"][0]["asset_id"] = "ad-hoc-supporting-media"
        self.assertEqual(self.run_final(final)["status"], "REVIEW_REQUIRED")

    def test_final_must_recheck_sources_not_trust_saved_status(self):
        final = self.final_report()
        self.media.write_bytes(b"changed after editing")
        self.assertEqual(self.run_final(final)["status"], "REVIEW_REQUIRED")

    def test_final_cannot_drop_source_list(self):
        final = self.final_report()
        final["selected_sources"] = []
        self.assertEqual(self.run_final(final)["status"], "REVIEW_REQUIRED")

    def test_active_hold_beats_new_approval(self):
        self.holds["holds"] = [{"sha256": self.digest, "status": "REJECTED", "blocked_purposes": ["showcase_driving", "feature_demo"], "reason": "Owner rejected this wall-impact take."}]
        self.write("holds.json", self.holds)
        self.assertEqual(self.run_source()["status"], "REJECTED")

    def test_derivative_inherits_known_parent_hold(self):
        parent = "a" * 64
        self.shot["lineage_sha256"] = [parent]
        self.holds["holds"] = [{"sha256": parent, "status": "REVIEW_REQUIRED", "blocked_purposes": ["showcase_driving"], "reason": "Parent take requires inspection."}]
        self.write("holds.json", self.holds)
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_final_purpose_cannot_bypass_ancestor_hold(self):
        parent = "a" * 64
        self.shot["purpose"] = "feature_demo"
        self.shot["lineage_sha256"] = [parent]
        self.holds["holds"] = [{"sha256": parent, "status": "REJECTED", "blocked_purposes": ["showcase_driving"], "reason": "Ancestor cannot be used as a driving showcase."}]
        self.write("holds.json", self.holds)
        final = self.final_report()
        # The previous bug accepted this because source purpose was different
        # and final omitted the ancestor while retaining the direct source.
        self.assertEqual(self.run_final(final)["status"], "REJECTED")

    def test_final_cannot_omit_known_ancestor_without_hold(self):
        self.shot["lineage_sha256"] = ["a" * 64]
        self.assertEqual(self.run_final(self.final_report())["status"], "REVIEW_REQUIRED")

    def test_missing_registry_fails_closed(self):
        (self.root / "holds.json").unlink()
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_malformed_registry_fails_closed(self):
        self.holds["holds"] = [{"sha256": self.digest, "status": "REJECTED", "blocked_purposes": None, "reason": "Bad registry example."}]
        self.write("holds.json", self.holds)
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")

    def test_bug_evidence_requires_explicit_narrative_and_label(self):
        self.shot["purpose"] = "bug_evidence"
        self.shot["review"]["checks"]["driving"] = {"status": "EXPECTED_DEFECT", "notes": "Collision shown as the defect being fixed."}
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")
        self.shot["bug_context"] = {"narrative": "Show the collision bug before its fix.", "on_screen_label": "BUG — collision under investigation"}
        self.assertEqual(self.run_source()["status"], "PASS")

    def test_bug_evidence_cannot_become_clean_feature_demo(self):
        self.shot["purpose"] = "bug_evidence"
        self.shot["bug_context"] = {"narrative": "Show the collision bug.", "on_screen_label": "BUG — collision under investigation"}
        final = self.final_report()
        final["purpose"] = "feature_demo"
        self.assertEqual(self.run_final(final)["status"], "REVIEW_REQUIRED")

    def test_known_rejection_needs_no_claimed_audio_review(self):
        final = self.final_report()
        final["verdict"] = "REJECTED"
        final["review"] = {"method": "sampled_frames"}
        final["selected_sources"] = []
        self.assertEqual(self.run_final(final)["status"], "REJECTED")

    def test_duration_limits_real_selection(self):
        self.shot["out_s"] = 11.0
        self.shot["review"]["coverage_end_s"] = 11.0
        self.assertEqual(self.run_source()["status"], "REVIEW_REQUIRED")


if __name__ == "__main__":
    unittest.main()
