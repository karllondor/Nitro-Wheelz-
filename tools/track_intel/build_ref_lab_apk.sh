#!/usr/bin/env bash
# NITRO REFERENCE DRIFT PACK 1.0 (#164) · standalone Android REFERENCE LAB APK (Owner feasibility gate).
# The seven official 2026 reference tracks driven in the UNCHANGED production race (cars, physics, cameras,
# scoring, replay), plus the reference overlay, the experimental NITRO PRO SCORE and the Owner Training
# Recorder, behind the REF LAB start screen. Built from the CURRENT tree in a throw-away staging copy:
# game/project.godot and game/export_presets.cfg are never modified, so the production game, QA70, the
# Phase B NTI LAB and every release channel are untouched.
#
#   GODOT_BIN=/path/to/Godot  ANDROID_SDK=/path/to/sdk  tools/track_intel/build_ref_lab_apk.sh /abs/out/dir
#   STAGE_ONLY=1 ... build_ref_lab_apk.sh /abs/out/dir   only writes the staging project (tests)
#
# Identity (RELEASE_CHANNELS "Controlled LAB delivery"): package com.karllondor.nitrowheelz.lab.ref, label
# "NITRO REF LAB", its OWN versionCode (REF_LAB_VERSION_CODE, default 1; raise it for every new build).
# Never the QA / STABLE / NTI LAB package. Signing: LAB_KEYSTORE (+ LAB_KEY_ALIAS / LAB_KEY_PASS) or a
# throw-away key generated next to the APK. No credential is read from or written to the repository.
# Staging differences from production (all in the copy): main scene = REF LAB hub; scenes/boot.tscn = the
# hub (every production "back to menu" returns to the LAB); autoload Music removed (no music); BlackBox and
# AndroidBack kept (the race's developer panel and BACK handling need them). Display settings unchanged.
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="${1:?usage: build_ref_lab_apk.sh /abs/out/dir}"
GODOT_BIN="${GODOT_BIN:-godot}"
SDK="${ANDROID_SDK:-}"
if [ -z "${STAGE_ONLY:-}" ] && [ -z "$SDK" ]; then echo "set ANDROID_SDK to the Android SDK root (or STAGE_ONLY=1)" >&2; exit 2; fi
PACKAGE="com.karllondor.nitrowheelz.lab.ref"
LABEL="NITRO REF LAB"
CODE="${REF_LAB_VERSION_CODE:-1}"
COMMIT="${LAB_COMMIT:-$(git rev-parse HEAD)}"
SHORT="${COMMIT:0:7}"
NAME="0.1.70-lab-ref.${CODE}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
STAGE="$OUT/stage"
APK="$OUT/NITRO-REF-LAB_v${NAME}_code${CODE}_${SHORT}.apk"
if [ -z "${KEEP_STAGE:-}" ]; then rm -rf "$STAGE"; fi
mkdir -p "$STAGE"
tar -C game --exclude=.godot --exclude=builds --exclude='*.apk' -cf - . | tar -C "$STAGE" -xf -
python3 - "$STAGE" "$PACKAGE" "$LABEL" "$CODE" "$NAME" "$COMMIT" <<'PY'
import json, re, sys
stage, package, label, code, name, commit = sys.argv[1:7]
p = stage + "/project.godot"
s = open(p).read()
assert 'run/main_scene="res://scenes/boot.tscn"' in s
s = s.replace('run/main_scene="res://scenes/boot.tscn"', 'run/main_scene="res://scenes/labs/nti_ref_lab_hub.tscn"')
s = s.replace('config/name="Nitro Wheelz"', 'config/name="%s"' % label)
s = re.sub(r'config/version="[^"]*"', 'config/version="%s"' % name, s)
# no music in the reference LAB; the race keeps its black box and Android BACK handling
s2 = re.sub(r'(?m)^Music="[^"]*"\n', "", s)
assert s2 != s, "Music autoload not found"
assert 'BlackBox="' in s2 and 'AndroidBack="' in s2
open(p, "w").write(s2)
# every production "back to menu" (change_scene_to_file("res://scenes/boot.tscn")) lands on the LAB hub
open(stage + "/scenes/boot.tscn", "w").write(open(stage + "/scenes/labs/nti_ref_lab_hub.tscn").read())
e = open(stage + "/export_presets.cfg").read()
blocks = re.split(r"(?m)^(?=\[preset\.\d+\]$)", e)
keep = [b for b in blocks if 'platform="Android"' in b][0]
keep += "\n" if not keep.endswith("\n") else ""
keep = re.sub(r"\[preset\.\d+\]", "[preset.0]", keep)
keep = re.sub(r"\[preset\.\d+\.options\]", "[preset.0.options]", keep)
keep = re.sub(r'version/code=\d+', 'version/code=%s' % code, keep)
keep = re.sub(r'version/name="[^"]*"', 'version/name="%s"' % name, keep)
keep = re.sub(r'package/unique_name="[^"]*"', 'package/unique_name="%s"' % package, keep)
keep = re.sub(r'package/name="[^"]*"', 'package/name="%s"' % label, keep)
keep = re.sub(r'(?m)^name="[^"]*"', 'name="NITRO REF LAB"', keep, count=1)
open(stage + "/export_presets.cfg", "w").write(keep)
json.dump({"label": label, "package": package, "version_name": name, "version_code": int(code), "commit": commit,
           "issue": 164, "kind": "reference LAB (owner feasibility gate, not a release)"},
          open(stage + "/nti_lab_build.json", "w"), indent=1)
PY
# distinguishable launcher icons ("REF" band over the production icon)
python3 - "$STAGE" <<'PY' || echo "icon badge skipped"
import sys
from PIL import Image, ImageDraw, ImageFont
stage = sys.argv[1]
for f in ["app_icon_192.png", "app_icon_fg_432.png", "app_icon_bg_432.png", "android_splash_icon.png", "app_icon.png"]:
    p = stage + "/assets/brand/" + f
    im = Image.open(p).convert("RGBA")
    w, h = im.size
    d = ImageDraw.Draw(im)
    if "bg" in f:
        d.rectangle([0, 0, w, h], fill=(120, 20, 40, 255))
    else:
        band = int(h * 0.26)
        y0 = int(h * 0.60)
        d.rectangle([w * 0.10, y0, w * 0.90, y0 + band], fill=(24, 224, 255, 255))
        try:
            font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", int(band * 0.8))
        except Exception:
            font = ImageFont.load_default()
        d.text((w * 0.5, y0 + band / 2), "REF", fill=(10, 10, 20, 255), font=font, anchor="mm")
    im.save(p)
PY
if [ -n "${STAGE_ONLY:-}" ]; then echo "STAGE $STAGE"; exit 0; fi
KS="${LAB_KEYSTORE:-$OUT/ref-lab-throwaway.keystore}"
ALIAS="${LAB_KEY_ALIAS:-reflab}"
PASS="${LAB_KEY_PASS:-reflab-throwaway}"
if [ ! -f "$KS" ]; then
    keytool -genkeypair -v -keystore "$KS" -alias "$ALIAS" -keyalg RSA -keysize 2048 -validity 10000 \
        -storepass "$PASS" -keypass "$PASS" -dname "CN=NITRO REF LAB throwaway,O=Nitro Wheelz LAB" >/dev/null 2>&1
fi
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$KS"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER="$ALIAS"
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="$PASS"
SETTINGS="$HOME/.config/godot/editor_settings-4.7.tres"
if ! grep -q android_sdk_path "$SETTINGS" 2>/dev/null; then
    mkdir -p "$(dirname "$SETTINGS")"
    printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/android_sdk_path = "%s"\nexport/android/java_sdk_path = "%s"\n' \
        "$SDK" "${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}" > "$SETTINGS"
fi
"$GODOT_BIN" --headless --editor --path "$STAGE" --import > "$OUT/import.log" 2>&1 || true
"$GODOT_BIN" --headless --verbose --path "$STAGE" --export-debug "NITRO REF LAB" "$APK" > "$OUT/export.log" 2>&1
test -s "$APK"
echo "APK $APK"
echo "COMMIT $COMMIT"
