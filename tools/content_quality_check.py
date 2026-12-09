#!/usr/bin/env python3
"""Validate recorded editorial reviews before editing or publishing.

This is a read-only, fail-closed report/bytes/hold validator, not a visual
collision detector. It does not connect to a publisher or start an observer.
Video/audio sources require ffprobe; still-image review uses the documented
manual policy until a separate still-image validator is implemented.

Usage: python tools/content_quality_check.py REPORT.json --stage source|final
       --holds docs/content-lab/quality/holds.json [--media-root STAGING]
Exit 0 means the supplied evidence passes; exit 2 means do not proceed.
"""

import argparse
import hashlib
import json
import math
import re
import subprocess
from datetime import datetime
from pathlib import Path

POLICY = "2.2"
PURPOSES = {"showcase_driving", "feature_demo", "bug_evidence"}
SHA = re.compile(r"^[0-9a-f]{64}$")
EPS = 0.05  # About one encoded frame, not permission to omit a scene.


def real_number(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value)


def meaningful(value):
    return isinstance(value, str) and value.strip().lower() not in {"", "todo", "unknown", "pending", "not reviewed"}


class Gate:
    def __init__(self, holds_path, media_root=None):
        self.errors = []
        self.verified_files = set()
        self.probes = {}
        self.media_root = Path(media_root).resolve() if media_root else None
        self.holds = self.read_json(Path(holds_path), "hold registry")
        if self.header(self.holds, "hold registry"):
            items = self.holds.get("holds")
            if not isinstance(items, list):
                self.fail("hold registry: holds must be an array")
            else:
                for i, item in enumerate(items):
                    if not isinstance(item, dict) or not SHA.fullmatch(str(item.get("sha256", ""))) or not isinstance(item.get("status"), str) or item.get("status") not in {"REJECTED", "REVIEW_REQUIRED"} or not meaningful(item.get("reason")):
                        self.fail(f"hold registry: invalid entry {i}")
                        continue
                    purposes = item.get("blocked_purposes")
                    if not isinstance(purposes, list) or not purposes or any(not isinstance(p, str) or p not in PURPOSES for p in purposes):
                        self.fail(f"hold registry: invalid blocked_purposes at entry {i}")
                    if "active" in item and not isinstance(item["active"], bool):
                        self.fail(f"hold registry: active must be boolean at entry {i}")

    def fail(self, message, status="REVIEW_REQUIRED"):
        self.errors.append({"status": status, "reason": message})

    def read_json(self, path, label):
        try:
            result = json.loads(path.read_text(encoding="utf-8"))
            if not isinstance(result, dict):
                raise ValueError("object required")
            return result
        except (OSError, ValueError) as exc:
            self.fail(f"{label}: cannot read JSON ({exc})")
            return {}

    def header(self, report, label, stage=None):
        valid = report.get("schema_version") == "1.0" and report.get("policy_version") == POLICY
        if stage:
            valid = valid and report.get("stage") == stage
        if not valid:
            self.fail(f"{label}: require schema_version 1.0, policy_version {POLICY}" + (f", stage {stage}" if stage else ""))
        return valid

    def blocked(self, hashes, purpose, label):
        items = self.holds.get("holds", [])
        if not isinstance(items, list):
            return
        for item in items:
            if not isinstance(item, dict) or item.get("active", True) is not True:
                continue
            purposes = item.get("blocked_purposes", [])
            if isinstance(purposes, list) and item.get("sha256") in hashes and purpose in purposes:
                self.fail(f"{label}: active hold: {item.get('reason')}", item.get("status", "REVIEW_REQUIRED"))

    def lineage(self, obj, label):
        values = obj.get("lineage_sha256")
        if not isinstance(values, list) or any(not isinstance(v, str) or not SHA.fullmatch(v) for v in values):
            self.fail(f"{label}: lineage_sha256 must list every known original/parent hash; [] only for an original")
            return []
        if not meaningful(obj.get("provenance_notes")):
            self.fail(f"{label}: concrete provenance_notes required")
        return values

    def media(self, filename, expected, base, lineage, purpose, label):
        if not isinstance(filename, str) or not filename.strip() or not isinstance(expected, str) or not SHA.fullmatch(expected):
            self.fail(f"{label}: local media file and lowercase SHA-256 required")
            return None
        path = Path(filename)
        if not path.is_absolute():
            path = (self.media_root or base) / path
        path = path.resolve()
        try:
            before = path.stat()
            digest = hashlib.sha256()
            with path.open("rb") as stream:
                for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(chunk)
            actual = digest.hexdigest()
            if actual != expected:
                self.fail(f"{label}: bytes changed; SHA-256 mismatch")
            self.blocked([actual, expected, *lineage], purpose, label)
            if path not in self.probes:
                proc = subprocess.run(["ffprobe", "-v", "error", "-show_format", "-show_streams", "-of", "json", str(path)], capture_output=True, text=True, timeout=30, check=True)
                self.probes[path] = json.loads(proc.stdout)
            probe = self.probes[path]
            after = path.stat()
            if (before.st_size, before.st_mtime_ns) != (after.st_size, after.st_mtime_ns):
                self.fail(f"{label}: file changed during validation")
            duration = float(probe.get("format", {}).get("duration", 0))
            streams = probe.get("streams", [])
            video = [s for s in streams if s.get("codec_type") == "video"]
            audio = any(s.get("codec_type") == "audio" for s in streams)
            if not math.isfinite(duration) or duration <= 0 or not (video or audio):
                self.fail(f"{label}: timed video/audio source required; stills need manual policy review")
                return None
            if video and any(s.get("width", 0) <= 0 or s.get("height", 0) <= 0 for s in video):
                self.fail(f"{label}: invalid video dimensions")
            if actual == expected:
                self.verified_files.add(str(path))
            return {"duration": duration, "video": bool(video), "audio": audio}
        except (OSError, ValueError, subprocess.SubprocessError) as exc:
            self.fail(f"{label}: media/ffprobe verification failed ({exc})")
            return None

    def review(self, obj, start, end, media, purpose, contains_driving, label, final=False):
        verdict = obj.get("verdict")
        if verdict != "APPROVED":
            self.fail(f"{label}: verdict {verdict!r} is not APPROVED", "REJECTED" if verdict == "REJECTED" else "REVIEW_REQUIRED")
            return
        review = obj.get("review", {})
        if not isinstance(review, dict):
            self.fail(f"{label}: review object required")
            return
        if review.get("method") != "full_playback":
            self.fail(f"{label}: approval requires full_playback; sampled frames can reject only")
        if not meaningful(review.get("reviewer")):
            self.fail(f"{label}: reviewer identity required")
        try:
            timestamp = datetime.fromisoformat(review.get("reviewed_at", "").replace("Z", "+00:00"))
            if timestamp.tzinfo is None:
                raise ValueError("timezone missing")
        except (ValueError, AttributeError, TypeError):
            self.fail(f"{label}: reviewed_at must be an ISO timestamp with timezone")
        a, b = review.get("coverage_start_s"), review.get("coverage_end_s")
        if not real_number(a) or not real_number(b) or a < 0 or b <= a or a > start + EPS or b < end - EPS:
            self.fail(f"{label}: review must cover the complete selected range [{start}, {end}]")
        context = obj.get("bug_context", {})
        if purpose == "bug_evidence" and (not isinstance(context, dict) or not meaningful(context.get("narrative")) or not meaningful(context.get("on_screen_label"))):
            self.fail(f"{label}: bug evidence needs narrative and on_screen_label")
        checks = review.get("checks", {})
        if not isinstance(checks, dict):
            self.fail(f"{label}: checks object required")
            return
        required = ["driving", "visual", "technical", "truthfulness", "audio"]
        if final:
            required += ["editing", "captions"]
        for name in required:
            check = checks.get(name, {})
            if not isinstance(check, dict):
                check = {}
            status = check.get("status")
            na = (name == "driving" and contains_driving is False) or (media and name in {"visual", "captions"} and not media["video"]) or (media and name == "audio" and not media["audio"])
            allowed = status == "PASS" or (status == "N/A" and na) or (status == "EXPECTED_DEFECT" and purpose == "bug_evidence" and name in {"driving", "visual"})
            if not allowed or not meaningful(check.get("notes")):
                self.fail(f"{label}: {name} needs a valid reviewed check and concrete notes (got {status!r})", "REJECTED" if status == "FAIL" else "REVIEW_REQUIRED")

    def shot(self, shot, base, label):
        if not isinstance(shot, dict):
            self.fail(f"{label}: shot object required")
            return
        if not meaningful(shot.get("asset_id")):
            self.fail(f"{label}: asset_id required, including supporting_media and ad-hoc sources")
        purpose = shot.get("purpose")
        if not isinstance(purpose, str) or purpose not in PURPOSES:
            self.fail(f"{label}: invalid purpose")
        driving = shot.get("contains_driving")
        if not isinstance(driving, bool) or (purpose == "showcase_driving" and driving is not True):
            self.fail(f"{label}: contains_driving required; showcase_driving must be true")
        lineage = self.lineage(shot, label)
        media = self.media(shot.get("source_file"), shot.get("source_sha256"), base, lineage, purpose, label)
        start, end = shot.get("in_s"), shot.get("out_s")
        if not real_number(start) or not real_number(end) or start < 0 or end <= start:
            self.fail(f"{label}: valid in_s/out_s range required")
            return
        if media and end > media["duration"] + EPS:
            self.fail(f"{label}: selected range exceeds actual duration")
        if media and driving and not media["video"]:
            self.fail(f"{label}: driving needs video")
        self.review(shot, start, end, media, purpose, driving, label)

    def source(self, report, base):
        self.header(report, "source report", "source")
        shots = report.get("shots")
        if not isinstance(shots, list) or not shots:
            self.fail("source report: non-empty shots array required")
            return
        for i, shot in enumerate(shots):
            self.shot(shot, base, f"shot[{i}]")

    def final(self, report, base):
        self.header(report, "final report", "final")
        purpose = report.get("purpose")
        if not isinstance(purpose, str) or purpose not in PURPOSES:
            self.fail("final report: valid purpose required")
        lineage = self.lineage(report, "final export")
        media = self.media(report.get("final_file"), report.get("final_sha256"), base, lineage, purpose, "final export")
        # A known rejection is useful even before audio/source review is complete.
        if report.get("verdict") == "REJECTED":
            self.fail("final export: explicit editorial rejection", "REJECTED")
            return
        selected = report.get("selected_sources")
        if not isinstance(selected, list) or not selected:
            self.fail("final report: non-empty exhaustive selected_sources required")
            selected = []
        driving = False
        contains_bug = False
        for i, item in enumerate(selected):
            label = f"selected_sources[{i}]"
            if not isinstance(item, dict) or not meaningful(item.get("source_report")):
                self.fail(f"{label}: source_report required")
                continue
            if not real_number(item.get("in_s")) or not real_number(item.get("out_s")):
                self.fail(f"{label}: numeric in_s/out_s required")
                continue
            path = (base / item["source_report"]).resolve()
            source = self.read_json(path, label)
            self.header(source, label, "source")
            keys = ("asset_id", "source_sha256", "in_s", "out_s", "purpose")
            candidates = source.get("shots", [])
            if not isinstance(candidates, list):
                candidates = []
            matches = [s for s in candidates if isinstance(s, dict) and all(k in item and s.get(k) == item[k] for k in keys)]
            if len(matches) != 1:
                self.fail(f"{label}: exact asset/hash/range/purpose must match one reviewed shot")
                continue
            shot = matches[0]
            self.shot(shot, path.parent, label)
            ancestors = shot.get("lineage_sha256", [])
            if not isinstance(ancestors, list):
                ancestors = []
            source_hashes = [shot.get("source_sha256"), *ancestors]
            # A hold can depend on the final use, not just the source's old use.
            self.blocked(source_hashes, purpose, label)
            if any(value not in lineage for value in source_hashes):
                self.fail(f"{label}: final lineage must include selected source and every known ancestor hash")
            driving = driving or shot.get("contains_driving") is True
            contains_bug = contains_bug or shot.get("purpose") == "bug_evidence"
        if contains_bug and purpose != "bug_evidence":
            self.fail("final export: bug evidence cannot be relabelled as clean showcase/feature demonstration")
        if purpose == "showcase_driving" and not driving:
            self.fail("final export: showcase_driving needs a reviewed driving source")
        duration = media["duration"] if media else 0
        self.review(report, 0, duration, media, purpose, driving, "final export", final=True)

    def result(self, stage):
        status = "REJECTED" if any(e["status"] == "REJECTED" for e in self.errors) else "REVIEW_REQUIRED" if self.errors else "PASS"
        return {"status": status, "stage": stage, "policy_version": POLICY, "verified_file_count": len(self.verified_files), "errors": self.errors}


def run(report_path, holds_path, stage=None, media_root=None):
    gate = Gate(holds_path, media_root)
    path = Path(report_path).resolve()
    report = gate.read_json(path, "report")
    actual_stage = report.get("stage")
    if stage and actual_stage != stage:
        gate.fail(f"expected stage {stage}, got {actual_stage!r}")
    if actual_stage == "source":
        gate.source(report, path.parent)
    elif actual_stage == "final":
        gate.final(report, path.parent)
    else:
        gate.fail("report: stage must be source or final")
    return gate.result(actual_stage)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("--stage", choices=["source", "final"])
    parser.add_argument("--holds", type=Path, required=True, help="Current canonical hold registry; mandatory, never silently empty")
    parser.add_argument("--media-root", type=Path, help="Base for relative media filenames, not report references")
    args = parser.parse_args()
    result = run(args.report, args.holds, args.stage, args.media_root)
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0 if result["status"] == "PASS" else 2


if __name__ == "__main__":
    raise SystemExit(main())
