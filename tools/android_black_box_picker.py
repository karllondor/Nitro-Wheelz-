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
from android_system_ui_setup import immersive_dismiss_point

PICKER = PACKAGE + ".picker"
ID = re.compile(r"[0-9]{13}-[0-9a-f]{16}\.zip")
DOWNLOADS = "/sdcard/Download/"
FILES_PACKAGES = {"com.android.documentsui", "com.google.android.documentsui"}


def ui_tree(adb):
    xml_path = "/data/local/tmp/nw-black-box-picker.xml"
    adb("shell", "rm", "-f", xml_path)
    if adb("shell", "uiautomator", "dump", "--compressed", xml_path, check=False).returncode:
        return None
    # A transition can leave UIAutomator without an accessibility root and
    # a successful process status. Only a complete XML document is usable.
    dump = adb("shell", "cat", xml_path, check=False)
    if dump.returncode:
        return None
    try:
        return ET.fromstring(dump.stdout)
    except ET.ParseError:
        return None


def ui_nodes(adb):
    tree = ui_tree(adb)
    return [] if tree is None else [node.attrib for node in tree.iter("node")]


def save_target(nodes, name):
    # Android DocumentsUI can present the name without its fixed MIME suffix.
    # Require the exact incident ID in this Files window before enabling a tap.
    expected = "Nitro-" + name
    owned = [node for node in nodes if node.get("package") in FILES_PACKAGES]
    titled = any(expected in node.get("text", "") or
                 (node.get("class") == "android.widget.EditText" and
                  node.get("text") == expected.removesuffix(".zip")) for node in owned)
    buttons = [node for node in owned if node.get("enabled") == "true" and
               (node.get("text", "").casefold() == "save" or
                node.get("resource-id", "").endswith(":id/button_save"))]
    return (buttons[0] if titled and len(buttons) == 1 else None), titled, bool(buttons)


def center(node):
    left, top, right, bottom = map(int, re.findall(r"\d+", node["bounds"]))
    return str((left + right) // 2), str((top + bottom) // 2)


def wait_node(adb, matches, label):
    deadline = time.monotonic() + 60
    observed_controls = set()
    while time.monotonic() < deadline:
        for node in ui_nodes(adb):
            if node.get("package") in FILES_PACKAGES | {"android", "com.android.intentresolver", "com.google.android.intentresolver"}:
                observed_controls.add(node.get("resource-id", "").split("/")[-1])
            if matches(node):
                return node
        time.sleep(1)
    raise TimeoutError(f"The synthetic Files test did not find {label}. Controls: {sorted(observed_controls)}")


def verify_share_chooser(adb, name, files_package):
    # Use the same Files app that saved the report. No recipient is chosen.
    target = "Nitro-" + name
    started = adb("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW_DOWNLOADS",
                  "-p", files_package, check=False)
    if started.returncode or b"Error" in started.stdout + started.stderr:
        adb("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW",
            "-d", "content://com.android.externalstorage.documents/document/primary%3ADownload",
            "-t", "vnd.android.document/directory", "-p", files_package)
    item = wait_node(adb, lambda n: n.get("package") == files_package and
                     target in (n.get("text", "") + n.get("content-desc", "")), "the exported ZIP")
    x, y = center(item)
    adb("shell", "input", "swipe", x, y, x, y, "850")
    share = wait_node(adb, lambda n: n.get("package") == files_package and
                      (n.get("content-desc", "").casefold() == "share" or
                       n.get("resource-id", "").endswith(":id/menu_share")), "Files' Share action")
    adb("shell", "input", "tap", *center(share))
    wait_node(adb, lambda n: n.get("package") in {"android", "com.android.intentresolver",
              "com.google.android.intentresolver"} and
              ("chooser" in n.get("resource-id", "").lower() or
               target in n.get("text", "") or "sharing" in n.get("text", "").lower()),
              "the Android Sharesheet")
    adb("shell", "input", "keyevent", "KEYCODE_BACK")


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
        adb(*own, "rm", "-f", *(f"files/picker-{s}" for s in ("driver", "ready", "touch", "verified", "failure", "restart-trigger", "restart-before", "restart-verified", "kill-trigger", "kill-ready", "kill-verified")))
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
        phase = marker("driver")
        if phase not in {"started", "race_ready", "opening_review", "opening_picker",
                         "positioning_export", "awaiting_export_touch", "export_touched"}:
            phase = "unknown"
        out.mkdir(exist_ok=True, parents=True)
        detail = {"missing_marker":key, "last_game_phase":phase}
        (out / "picker-marker-timeout.json").write_text(json.dumps(detail, indent=2) + "\n")
        raise TimeoutError(f"No picker-{key} from the test APK; last phase: {phase}")
    name = wait_marker("ready")
    assert ID.fullmatch(name), name
    # Older instrumentation APKs opened the picker themselves. A current APK
    # exposes the installed game's focused, scrolled button center.
    touch = marker("touch")
    if touch and marker("driver") == "awaiting_export_touch":
        if not re.fullmatch(r"[0-9]{1,5} [0-9]{1,5}", touch):
            raise ValueError("Invalid coordinate from the synthetic export button")
        adb("shell", "input", "tap", *touch.split())
    # A fresh emulator initially opens Downloads. Limit input to the Android
    # DocumentsUI save button, and validate the selected filename before tapping.
    deadline = time.monotonic() + 180
    files_package = None
    observed = {"files_window":False, "incident_name":False, "save_control":False,
                "immersive_education_dismissed":False, "app_window":False, "ui_tree_read":False}
    while time.monotonic() < deadline:
        if marker("verified"):
            break
        if marker("failure"):
            raise RuntimeError("Game reported a native export failure before the Save action")
        tree = ui_tree(adb)
        if tree is None or not tree.findall("node"):
            time.sleep(1)
            continue
        if not observed["immersive_education_dismissed"]:
            point = immersive_dismiss_point(ET.tostring(tree))
            if point is not None:
                adb("shell", "input", "tap", *(str(value) for value in point))
                observed["immersive_education_dismissed"] = True
                continue
        nodes = [node.attrib for node in tree.iter("node")]
        observed["ui_tree_read"] = True
        observed["app_window"] |= any(node.get("package") == PICKER for node in nodes)
        button, titled, save = save_target(nodes, name)
        observed["files_window"] |= any(node.get("package") in FILES_PACKAGES for node in nodes)
        observed["incident_name"] |= titled
        observed["save_control"] |= save
        if button is not None:
            files_package = button["package"]
            adb("shell", "input", "tap", *center(button))
            break
        time.sleep(2)
    else:
        out.mkdir(exist_ok=True, parents=True)
        observed["export_button_received_touch"] = marker("driver") == "export_touched"
        (out / "picker-timeout.json").write_text(json.dumps(observed, indent=2) + "\n")
        raise TimeoutError(f"Native Save control and synthetic filename were not found: {observed}")
    assert wait_marker("verified") == name
    private = adb(*own, "cat", "files/black_box/incidents/" + name).stdout
    public = adb("exec-out", "cat", DOWNLOADS + "Nitro-" + name).stdout
    proof = verify(private, public)
    if touch:
        assert marker("driver") == "export_touched", "The visible export button did not receive the tap"
        proof["game_export_button_received_touch"] = True
    out.mkdir(exist_ok=True, parents=True)
    (out / "picker-verification.json").write_text(json.dumps(proof, indent=2) + "\n")
    print("PASS: Android DocumentsUI, SAVE to Downloads, CRCs, payload hashes and identical private copy")
    if files_package:
        verify_share_chooser(adb, name, files_package)
        proof["files_share_chooser_opened"] = True
        (out / "picker-verification.json").write_text(json.dumps(proof, indent=2) + "\n")
        print("PASS: Files selected the exported ZIP and opened the Android Sharesheet")
    # Start the fixture's Recovery probe. Only the app triggers the second
    # launch. A scene or activity reload cannot satisfy the process check.
    adb("shell", "am", "force-stop", PICKER)
    adb(*own, "rm", "-f", "files/picker-restart-before", "files/picker-restart-verified")
    adb(*own, "touch", "files/picker-restart-trigger")
    adb("shell", "am", "start", "-a", "android.intent.action.MAIN", "-c",
        "android.intent.category.LAUNCHER", "-p", PICKER)
    assert wait_marker("restart-verified") == "new process and session; previous ZIP verified"
    proof["native_restart_changed_process_and_session"] = True
    proof["pre_restart_zip_verified_after_launch"] = True
    (out / "picker-verification.json").write_text(json.dumps(proof, indent=2) + "\n")
    print("PASS: confirmed Recovery restarted the app process and retained the prior incident")
    # Kill only the debuggable synthetic picker process. Its next start uses
    # Previous Session Recovery to create a new archive of the unmarked run.
    adb("shell", "am", "force-stop", PICKER)
    adb(*own, "touch", "files/picker-kill-trigger")
    def launch():
        adb("shell", "am", "start", "-a", "android.intent.action.MAIN", "-c",
            "android.intent.category.LAUNCHER", "-p", PICKER)
    launch()
    prior = wait_marker("kill-ready")
    assert re.fullmatch(r"[0-9]{13}-[0-9a-f]{16}", prior)
    pid = adb("shell", "pidof", PICKER).stdout.decode().strip()
    assert pid.isdecimal(), "Expected exactly one synthetic app process"
    adb("shell", "run-as", PICKER, "kill", "-9", pid)
    for _ in range(25):
        if not adb("shell", "pidof", PICKER, check=False).stdout.strip():
            break
        time.sleep(0.2)
    else:
        raise RuntimeError("The synthetic picker process did not terminate")
    launch()
    assert wait_marker("kill-verified") == "interrupted session recovered in a new process"
    proof["abrupt_kill_recovered_unmarked_session"] = True
    (out / "picker-verification.json").write_text(json.dumps(proof, indent=2) + "\n")
    print("PASS: new Android process recovered the interrupted unmarked session after SIGKILL")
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
