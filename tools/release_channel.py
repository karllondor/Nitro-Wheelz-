#!/usr/bin/env python3
"""Two-channel Android release logic for Nitro Wheelz (issue #68). Standard library only.

    python3 tools/release_channel.py resolve            # which channel this CI event builds, and whether it may upload
    python3 tools/release_channel.py configure CHANNEL  # set package + label in game/export_presets.cfg, check versionCode / tag
    python3 tools/release_channel.py audit              # no package ID other than STABLE / QA anywhere in the build config

Rules (docs/dev/RELEASE_CHANNELS.md):
  push to QA_BRANCH (qa-channel) -> QA    upload  (the one owner test app)
  push of tag v<VERSION>       -> STABLE  upload  (only an approved release; the tag must sit on main)
  push to `main`               -> STABLE  build check, NO installable artifact
  pull request into QA_BRANCH / main -> that channel's config, build check, NO installable artifact
  workflow_dispatch            -> chosen channel, dry run, NO installable artifact
  anything else                -> check only
"""
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ENV_FILE = ROOT / "tools" / "channels.env"
PRESETS = ROOT / "game" / "export_presets.cfg"
VERSION_FILE = ROOT / "VERSION"
PKG_RE = re.compile(r"com\.karllondor\.nitrowheelz[A-Za-z0-9_.]*")


def load_env(path=ENV_FILE):
    out = {}
    for line in Path(path).read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        out[key.strip()] = value.split("#", 1)[0].strip().strip('"')
    return out


def resolve(env, qa_branch=None):
    """Returns {"channel": "qa"|"stable"|"check", "upload": bool, "reason": str}."""
    qa_branch = qa_branch or load_env().get("QA_BRANCH", "qa-channel")
    event = env.get("GITHUB_EVENT_NAME", "")
    ref = env.get("GITHUB_REF", "")
    if event == "push" and ref == "refs/heads/" + qa_branch:
        return {"channel": "qa", "upload": True, "reason": "push to %s: the owner QA app" % qa_branch}
    if event == "push" and ref.startswith("refs/tags/v"):
        return {"channel": "stable", "upload": True, "reason": "release tag %s" % ref[len("refs/tags/"):]}
    if event == "push" and ref == "refs/heads/main":
        return {"channel": "stable", "upload": False, "reason": "push to main: build check only (release = tag)"}
    if event == "pull_request":
        base = env.get("GITHUB_BASE_REF", "")
        # The workflow sets this only for its explicitly allowed same-repository
        # preflight pairs. Nested integration PRs must exercise an actual QA
        # update, rather than installing the default STABLE package alongside it.
        # A preflight is still a dry run; it never authorizes an APK upload.
        if env.get("QA_PREFLIGHT", "false") == "true":
            return {"channel": "qa", "upload": False,
                    "reason": "signed QA upgrade preflight into %s: build check only" % (base or "?")}
        if base in (qa_branch, "main"):
            return {"channel": "qa" if base == qa_branch else "stable", "upload": False,
                    "reason": "pull request into %s: build check only" % base}
        return {"channel": "check", "upload": False, "reason": "pull request into %s: build check only" % (base or "?")}
    if event == "workflow_dispatch":
        wanted = env.get("INPUT_CHANNEL", "qa")
        return {"channel": wanted if wanted in ("qa", "stable") else "check", "upload": False,
                "reason": "manual dry run of the %s channel" % wanted}
    return {"channel": "check", "upload": False, "reason": "%s %s: build check only" % (event or "?", ref or "?")}


def channel_identity(channel, cfg):
    if channel == "qa":
        return cfg["QA_PACKAGE"], cfg["QA_LABEL"], int(cfg["QA_LAST_VERSION_CODE"])
    if channel == "stable":
        return cfg["STABLE_PACKAGE"], cfg["STABLE_LABEL"], int(cfg["STABLE_LAST_VERSION_CODE"])
    return cfg["STABLE_PACKAGE"], cfg["STABLE_LABEL"], 0      # "check" builds the repository default, never uploaded


def read_code(text):
    m = re.search(r"^version/code=(\d+)", text, re.M)
    if not m:
        raise ValueError("version/code missing in export_presets.cfg")
    return int(m.group(1))


def configure(channel, upload, presets_text, version, tag, cfg):
    """Returns (new presets text, notes). Raises ValueError on a rule violation."""
    package, label, last = channel_identity(channel, cfg)
    code = read_code(presets_text)
    name = re.search(r'^version/name="([^"]*)"', presets_text, re.M)
    if name is None or name.group(1) != version:
        raise ValueError("version/name %s does not match VERSION %s" % (name.group(1) if name else "?", version))
    if code < last:
        raise ValueError("versionCode %d is below the last %s delivery %d (rollback: Android refuses the update)" % (code, channel, last))
    if upload and code <= last:
        raise ValueError("versionCode %d must be above the last %s delivery %d for an installable build" % (code, channel, last))
    if channel == "stable" and upload and tag != "v" + version:
        raise ValueError("release tag %s does not match VERSION v%s" % (tag, version))
    text = re.sub(r'^package/unique_name=.*$', 'package/unique_name="%s"' % package, presets_text, flags=re.M)
    text = re.sub(r'^package/name=.*$', 'package/name="%s"' % label, text, flags=re.M)
    return text, "%s package=%s label=%s versionCode=%d (last delivered %d)" % (channel.upper(), package, label, code, last)


def audit(root=ROOT, cfg=None):
    """Every package ID in the build configuration must be STABLE or QA. Returns a list of problems."""
    cfg = cfg or load_env(Path(root) / "tools" / "channels.env")
    allowed = {cfg["STABLE_PACKAGE"], cfg["QA_PACKAGE"]}
    files = [Path(root) / "game" / "export_presets.cfg", Path(root) / "tools" / "channels.env"]
    files += sorted((Path(root) / ".github" / "workflows").glob("*.yml"))
    files += sorted((Path(root) / "tools").glob("*.sh"))
    problems = []
    for f in files:
        for i, line in enumerate(f.read_text().splitlines(), 1):
            for pkg in PKG_RE.findall(line):
                if pkg.rstrip(".") not in allowed:
                    problems.append("%s:%d unknown package ID %s" % (f.relative_to(root), i, pkg))
    default = re.search(r'^package/unique_name="([^"]*)"', (Path(root) / "game" / "export_presets.cfg").read_text(), re.M)
    if default is None or default.group(1) != cfg["STABLE_PACKAGE"]:
        problems.append("game/export_presets.cfg default package must stay %s" % cfg["STABLE_PACKAGE"])
    return problems


def main(argv):
    cfg = load_env()
    if len(argv) < 2:
        print(__doc__)
        return 2
    cmd = argv[1]
    if cmd == "resolve":
        r = resolve(dict(os.environ))
        print("channel=%s" % r["channel"])
        print("upload=%s" % ("true" if r["upload"] else "false"))
        print("reason=%s" % r["reason"])
        return 0
    if cmd == "configure":
        channel = argv[2]
        upload = os.environ.get("CHANNEL_UPLOAD", "false") == "true"
        tag = os.environ.get("GITHUB_REF_NAME", "") if os.environ.get("GITHUB_REF", "").startswith("refs/tags/") else ""
        try:
            text, note = configure(channel, upload, PRESETS.read_text(), VERSION_FILE.read_text().strip(), tag, cfg)
        except ValueError as e:
            print("FAIL: " + str(e))
            return 1
        PRESETS.write_text(text)
        print("CONFIGURED: " + note)
        return 0
    if cmd == "audit":
        problems = audit()
        for p in problems:
            print("FAIL: " + p)
        if problems:
            return 1
        print("PASS: only the STABLE and QA package IDs appear in the build configuration")
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
