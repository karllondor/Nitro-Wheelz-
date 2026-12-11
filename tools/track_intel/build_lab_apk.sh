#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE · standalone Android LAB APK (Owner QA). Builds an APK of the two read-only labs
# (Phase A TRACK ZONES LAB + Phase B EVENT INTELLIGENCE LAB behind a small start screen) from the CURRENT
# tree, in a throw-away staging copy: game/project.godot and game/export_presets.cfg are never modified, so
# the production game, QA70 and every release channel are untouched.
#
#   GODOT_BIN=/path/to/Godot  ANDROID_SDK=/path/to/sdk  tools/track_intel/build_lab_apk.sh /abs/out/dir
#   STAGE_ONLY=1 ... build_lab_apk.sh /abs/out/dir   only writes the staging project (used by lab_app_test.sh)
#
# Identity (RELEASE_CHANNELS "Controlled LAB delivery"): package com.karllondor.nitrowheelz.lab.nti, label
# "NTI LAB", its OWN versionCode (LAB_VERSION_CODE, default 1; raise it for every new LAB build).
# Never uses the QA / STABLE package or signer. Signing: LAB_KEYSTORE (+ LAB_KEY_ALIAS / LAB_KEY_PASS) or,
# when absent, a throw-away key is generated next to the APK (a debug-grade key; the report states the real
# certificate fingerprint). No credential is read from or written to the repository.
# Needs: Godot 4.7.2 with its Android export templates, JDK + keytool, Android SDK (build-tools, platform).
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="${1:?usage: build_lab_apk.sh /abs/out/dir}"
GODOT_BIN="${GODOT_BIN:-godot}"
SDK="${ANDROID_SDK:-}"
if [ -z "${STAGE_ONLY:-}" ] && [ -z "$SDK" ]; then echo "set ANDROID_SDK to the Android SDK root (or STAGE_ONLY=1)" >&2; exit 2; fi
PACKAGE="com.karllondor.nitrowheelz.lab.nti"
LABEL="NTI LAB"
CODE="${LAB_VERSION_CODE:-1}"
COMMIT="${LAB_COMMIT:-$(git rev-parse HEAD)}"   # LAB_COMMIT: the source commit whose game/ tree this is (CI pins it)
SHORT="${COMMIT:0:7}"
NAME="0.1.70-lab-nti.${CODE}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
STAGE="$OUT/stage"
APK="$OUT/NTI-LAB_v${NAME}_code${CODE}_${SHORT}.apk"
if [ -z "${KEEP_STAGE:-}" ]; then rm -rf "$STAGE"; fi   # KEEP_STAGE=1 keeps the import cache (faster test loops)
mkdir -p "$STAGE"
tar -C game --exclude=.godot --exclude=builds --exclude='*.apk' -cf - . | tar -C "$STAGE" -xf -
python3 - "$STAGE" "$PACKAGE" "$LABEL" "$CODE" "$NAME" "$COMMIT" <<'PY'
import json, re, sys
stage, package, label, code, name, commit = sys.argv[1:7]
p = stage + "/project.godot"
s = open(p).read()
s = s.replace('run/main_scene="res://scenes/boot.tscn"', 'run/main_scene="res://scenes/labs/nti_lab_hub.tscn"')
s = s.replace('config/name="Nitro Wheelz"', 'config/name="%s"' % label)
s = re.sub(r'config/version="[^"]*"', 'config/version="%s"' % name, s)
s = s.replace("window/size/viewport_width=1280", "window/size/viewport_width=720").replace("window/size/viewport_height=720", "window/size/viewport_height=1280")
# the LAB writes nothing: no black box, no music, no AndroidBack log (the hub handles BACK itself)
s = re.sub(r"\[autoload\]\n.*?\n\n", "", s, flags=re.S)
open(p, "w").write(s)
# Android preset only, same options as the production "Android Debug" preset, LAB identity
e = open(stage + "/export_presets.cfg").read()
blocks = re.split(r"(?m)^(?=\[preset\.\d+\]$)", e)
keep = [b for b in blocks if 'platform="Android"' in b][0]
keep += "\n" if not keep.endswith("\n") else ""
sub = re.split(r"(?m)^(?=\[preset\.\d+\.options\]$)", keep)
head = sub[0]
keep = keep.replace("[preset.1]", "[preset.0]").replace("[preset.1.options]", "[preset.0.options]")
keep = re.sub(r'version/code=\d+', 'version/code=%s' % code, keep)
keep = re.sub(r'version/name="[^"]*"', 'version/name="%s"' % name, keep)
keep = re.sub(r'package/unique_name="[^"]*"', 'package/unique_name="%s"' % package, keep)
keep = re.sub(r'package/name="[^"]*"', 'package/name="%s"' % label, keep)
keep = keep.replace('name="Android Debug"', 'name="NTI LAB"')
open(stage + "/export_presets.cfg", "w").write(keep)
json.dump({"label": "NTI LAB", "package": package, "version_name": name, "version_code": int(code), "commit": commit}, open(stage + "/nti_lab_build.json", "w"), indent=1)
PY
# distinguishable launcher icons (a "LAB" band over the production icon); falls back to the plain icon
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
        d.rectangle([0, 0, w, h], fill=(20, 60, 120, 255))
    else:
        band = int(h * 0.26)
        y0 = int(h * 0.60)
        d.rectangle([w * 0.10, y0, w * 0.90, y0 + band], fill=(255, 225, 77, 255))
        try:
            font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", int(band * 0.8))
        except Exception:
            font = ImageFont.load_default()
        d.text((w * 0.5, y0 + band / 2), "LAB", fill=(10, 10, 20, 255), font=font, anchor="mm")
    im.save(p)
PY
if [ -n "${STAGE_ONLY:-}" ]; then echo "STAGE $STAGE"; exit 0; fi
# signing
KS="${LAB_KEYSTORE:-$OUT/nti-lab-throwaway.keystore}"
ALIAS="${LAB_KEY_ALIAS:-ntilab}"
PASS="${LAB_KEY_PASS:-ntilab-throwaway}"
if [ ! -f "$KS" ]; then
    keytool -genkeypair -v -keystore "$KS" -alias "$ALIAS" -keyalg RSA -keysize 2048 -validity 10000 \
        -storepass "$PASS" -keypass "$PASS" -dname "CN=NTI LAB throwaway,O=Nitro Wheelz LAB" >/dev/null 2>&1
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
"$GODOT_BIN" --headless --verbose --path "$STAGE" --export-debug "NTI LAB" "$APK" > "$OUT/export.log" 2>&1
test -s "$APK"
echo "APK $APK"
echo "COMMIT $COMMIT"
