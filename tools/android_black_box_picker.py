#!/usr/bin/env python3
"""Exercise REPORT BUG and the native Save button on an isolated Android emulator."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
import time
import xml.etree.ElementTree as ET
import zipfile

from build_black_box_lab import PACKAGE

PICKER = PACKAGE + ".picker"
ID = re.compile(r"[0-9]{13}-[0-9a-f]{16}\.zip")
DOWNLOADS = "/sdcard/Download/"


def verify(private, exported):
    assert private == exported and exported, "Downloads differs from the verified private ZIP"
    with zipfile.ZipFile(io.BytesIO(exported)) as archive:
        assert archive.testzip() is None
        manifest = json.loads(archive.read("manifest.json"))
        assert manifest["schema"] == "black-box/1" and manifest["build"]["channel"] == "lab"
        assert manifest["build"]["system"]["os"] == "Android"
        assert manifest["build"]["system"]["android_api"] is not None
        assert set(archive.namelist()) == set(manifest["files"]) | {"manifest.json"}
        for member, digest in manifest["files"].items():
            contents = archive.read(member)
            assert len(contents) == digest["bytes"]
            assert hashlib.sha256(contents).hexdigest() == digest["sha256"]
        assert "screenshot.png" not in archive.namelist()
        assert archive.read("user_note.txt").decode().strip() == "gray road after camera switch"
        assert json.loads(archive.read("context.json"))["state"]["scene"] == "race"
        assert any(json.loads(x).get("message") == "player marked incident"
                   for x in archive.read("events.jsonl").splitlines())
    return {"bytes":len(exported), "sha256":hashlib.sha256(exported).hexdigest(),
            "build":manifest["build"], "termination":manifest["termination_at_capture"],
            "members":sorted(manifest["files"]), "verified_public_copy":True}


def run(apk, serial, attach, out, remove_fixture):
    client = ["adb"] + (["-s", serial] if serial else [])
    def adb(*parts, check=True):
        result = subprocess.run(client + list(parts), stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=600)
        if check and result.returncode:
            details = (result.stderr or result.stdout).decode(errors="replace").strip()
            raise RuntimeError(f"ADB {parts[0]} failed: {details}")
        return result

    own = ["exec-out", "run-as", PICKER]
    if not attach:
        adb("install", "--no-streaming", "-r", str(apk))
        adb("shell", "am", "force-stop", PICKER)
        adb(*own, "mkdir", "-p", "files")
        adb(*own, "touch", "files/black-box-test-profile")
        adb(*own, "rm", "-f", *(f"files/picker-{s}" for s in ("ready", "verified", "failure")))
        adb("shell", "am", "start", "-a", "android.intent.action.MAIN", "-c",
            "android.intent.category.LAUNCHER", "-p", PICKER)
    def marker(key):
        # Android's binary exec-out service does not propagate remote exit
        # codes. The shell protocol distinguishes an absent marker from data.
        result = adb("shell", "run-as", PICKER, "cat", "files/picker-" + key, check=False)
        return result.stdout.decode().strip() if result.returncode == 0 else ""
    def wait_marker(key):
        deadline = time.monotonic() + 600
        while time.monotonic() < deadline:
            value = marker(key)
            if value:
                return value
            error = marker("failure")
            if error:
                raise RuntimeError(error)
            time.sleep(2)
        raise TimeoutError("No picker-" + key + " from the test APK")
    name = wait_marker("ready")
    assert ID.fullmatch(name), name
    # A fresh emulator initially opens Downloads. Limit input to the Android
    # DocumentsUI save button, and validate the selected filename before tapping.
    deadline = time.monotonic() + 180
    while time.monotonic() < deadline:
        if marker("verified"):
            break
        xml_path = "/data/local/tmp/nw-black-box-picker.xml"
        if adb("shell","uiautomator","dump","--compressed",xml_path,check=False).returncode:
            time.sleep(2)
            continue
        tree = ET.fromstring(adb("exec-out", "cat", xml_path).stdout)
        nodes = [n.attrib for n in tree.iter("node")
                 if n.get("package","") in ("com.android.documentsui","com.google.android.documentsui")]
        if any("Nitro-" + name in n.get("text","") for n in nodes):
            buttons = [n for n in nodes if n.get("text","").casefold() == "save" and n.get("enabled") == "true"]
            if len(buttons) == 1:
                left,top,right,bottom = map(int,re.findall(r"\d+", buttons[0]["bounds"]))
                adb("shell","input","tap",str((left+right)//2),str((top+bottom)//2))
                break
        time.sleep(2)
    else:
        raise TimeoutError("The native DocumentsUI Save control and synthetic filename were not found")
    assert wait_marker("verified") == name
    private = adb(*own, "cat", "files/black_box/incidents/" + name).stdout
    public = adb("exec-out", "cat", DOWNLOADS + "Nitro-" + name).stdout
    proof = verify(private, public)
    out.mkdir(exist_ok=True, parents=True)
    (out / "picker-verification.json").write_text(json.dumps(proof, indent=2) + "\n")
    print("PASS: Android DocumentsUI, SAVE to Downloads, CRCs, payload hashes and identical private copy")
    print(json.dumps(proof))
    if remove_fixture:
        adb("uninstall", PICKER)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--serial", help="target test emulator")
    parser.add_argument("--apk", type=Path)
    parser.add_argument("--attach", action="store_true", help="use an already launched instrumentation APK")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--remove-fixture", action="store_true",
                        help="remove only the test APK after verifying and saving the proof")
    args = parser.parse_args()
    if not args.attach and args.apk is None:
        parser.error("--apk is required unless attaching")
    run(args.apk, args.serial, args.attach, args.out, args.remove_fixture)
