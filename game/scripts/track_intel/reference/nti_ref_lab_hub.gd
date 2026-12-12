extends Node
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · start screen of the standalone REFERENCE LAB app.
##
##   REFERENCE PACK   choose one of the seven official 2026 layouts, any car, PRACTICE or REFERENCE EVENT,
##                    guide toggles, recorder on/off, camera; DRIVE opens the unchanged production race on it
##   VALIDATOR        per track: layout validator (order, zones on road, reference line) + the existing
##                    Phase B Event Validator on the official zones against the Phase A five-zone geometry
##   RUNS & EXPORT    recorded runs, GOOD / RETRY / DIFFICULT + note, EXPORT RUN / EXPORT ALL (ZIP through
##                    the Android storage chooser), delete
##   PHASE A / B      the existing read-only TRACK ZONES and EVENT INTELLIGENCE labs
## Android BACK: a page returns to the menu; on the menu a second BACK within 2 s closes the app.
## Every production "back to menu" lands here (the LAB build redirects res://scenes/boot.tscn).

const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const EVENT_SCENE := "res://scenes/labs/event_intel_lab.tscn"
const ZONES_MOBILE := "res://scripts/track_intel/lab/nti_zones_lab_mobile.gd"
const BUILD_FILE := "res://nti_lab_build.json"
const REF_TRACK = preload("res://scripts/track_intel/reference/nti_reference_track.gd")
const RUNS = preload("res://scripts/track_intel/reference/nti_run_store.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const GEOM_ADAPTERS = preload("res://scripts/track_intel/nti_adapters.gd")
const CAMERA_PATH := "user://nitro_camera.cfg"
const CAMERA_NAMES := ["TOP-DOWN", "CHASE", "CHASE CLOSE"]   # race.gd CAMERA_NAMES (unchanged)
## The seven official layouts in season order (Round 1..7).
const TRACKS := [
    {"ref": "REF-03", "round": 1, "name": "VALLELUNGA", "country": "ITALY", "path": "res://tracks/reference/ref03_vallelunga.json"},
    {"ref": "REF-02", "round": 2, "name": "JARAMA", "country": "SPAIN", "path": "res://tracks/reference/ref02_jarama.json"},
    {"ref": "REF-04", "round": 3, "name": "MONDELLO PARK", "country": "IRELAND", "path": "res://tracks/reference/ref04_mondello.json"},
    {"ref": "REF-06", "round": 4, "name": "AHVENISTO", "country": "FINLAND", "path": "res://tracks/reference/ref06_ahvenisto.json"},
    {"ref": "REF-07", "round": 5, "name": "BIKERNIEKI", "country": "LATVIA", "path": "res://tracks/reference/ref07_bikernieki.json"},
    {"ref": "REF-01", "round": 6, "name": "FERROPOLIS", "country": "GERMANY", "path": "res://tracks/reference/ref01_ferropolis.json"},
    {"ref": "REF-05", "round": 7, "name": "WARSAW NARODOWY", "country": "POLAND", "path": "res://tracks/reference/ref05_warsaw.json"},
]
const BACK_DEBOUNCE_MS := 700
const QUIT_CONFIRM_MS := 2000

var build := {}
var layer: CanvasLayer
var panel: PanelContainer
var scroll: ScrollContainer
var content: VBoxContainer
var page := "menu"
var lab: Node = null
var status: Label
var cfg := {"track": 0, "car": "a86_kitsune", "mode": "event", "recorder": true, "line": true, "zones": true,
    "bands": false, "debug": false, "score": true, "camera": 1}
var _last_back_ms := -100000
var _quit_armed_ms := -100000
var _fpx := 18

func _ready() -> void:
    name = "NitroRefLabHub"
    add_to_group("own_go_back")
    get_tree().set_auto_accept_quit(false)
    build = _read_build()
    _load_cfg()
    _build_frame()
    get_viewport().size_changed.connect(_layout)
    show_menu()
    var a := OS.get_cmdline_user_args()
    var i := a.find("--page")
    if i >= 0 and i + 1 < a.size():
        match a[i + 1]:
            "pack": show_pack()
            "runs": show_runs()
            "validator": show_validator(0)

func _read_build() -> Dictionary:
    if FileAccess.file_exists(BUILD_FILE):
        var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUILD_FILE))
        if d is Dictionary:
            return d
    return {"commit": "development tree", "version_name": "dev", "version_code": 0, "package": "", "label": "REF LAB"}

# ------------------------------------------------------------------ settings (LAB package only)

func _load_cfg() -> void:
    cfg["car"] = CARS.selected()
    for k in ["mode", "recorder"]:
        cfg[k] = ProjectSettings.get_setting("nitro/ref_lab/" + k, cfg[k])
    for k in ["line", "zones", "bands", "debug", "score"]:
        cfg[k] = ProjectSettings.get_setting("nitro/ref_lab/show_" + k, cfg[k])
    cfg["track"] = int(ProjectSettings.get_setting("nitro/ref_lab/track_index", 0))
    var c := ConfigFile.new()
    if c.load(CAMERA_PATH) == OK:
        cfg["camera"] = clampi(int(c.get_value("camera", "mode", 1)), 0, 2)

func _apply_cfg() -> void:
    var t: Dictionary = TRACKS[int(cfg["track"])]
    ProjectSettings.set_setting("nitro/selected_track", t["path"])
    ProjectSettings.set_setting("nitro/ref_lab/track_index", int(cfg["track"]))
    CARS.select(str(cfg["car"]))
    for k in ["mode", "recorder"]:
        ProjectSettings.set_setting("nitro/ref_lab/" + k, cfg[k])
    for k in ["line", "zones", "bands", "debug", "score"]:
        ProjectSettings.set_setting("nitro/ref_lab/show_" + k, cfg[k])
    var c := ConfigFile.new()
    c.set_value("camera", "mode", int(cfg["camera"]))
    c.save(CAMERA_PATH)

# ------------------------------------------------------------------ frame

func _build_frame() -> void:
    layer = CanvasLayer.new()
    layer.layer = 60
    add_child(layer)
    var bg := ColorRect.new()
    bg.color = Color(0.04, 0.05, 0.07)
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    layer.add_child(bg)
    panel = PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.07, 0.08, 0.10)
    sb.set_content_margin_all(14)
    panel.add_theme_stylebox_override("panel", sb)
    layer.add_child(panel)
    scroll = ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    panel.add_child(scroll)
    content = VBoxContainer.new()
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation", 12)
    scroll.add_child(content)
    _layout()

func _layout() -> void:
    if panel == null:
        return
    var vp := get_viewport().get_visible_rect().size
    var portrait := vp.y > vp.x
    _fpx = clampi(int(vp.x / 30.0), 15, 42) if portrait else clampi(int(vp.y / 40.0), 15, 28)
    var th := Theme.new()
    th.default_font_size = _fpx
    panel.theme = th
    var w := vp.x if portrait else minf(vp.x, _fpx * 46.0)
    panel.position = Vector2((vp.x - w) * 0.5, 0)
    panel.custom_minimum_size = Vector2(w, vp.y)
    panel.size = Vector2(w, vp.y)
    scroll.custom_minimum_size = Vector2(w - 28, vp.y - 28)

func _clear() -> void:
    for c in content.get_children():
        content.remove_child(c)
        c.queue_free()
    status = null

func _title(text: String, col := Color("#ffe14d")) -> Label:
    var t := Label.new()
    t.text = text
    t.add_theme_color_override("font_color", col)
    t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content.add_child(t)
    return t

func _text(text: String, col := Color("#c9ced8"), parent: Node = null) -> Label:
    var t := Label.new()
    t.text = text
    t.add_theme_color_override("font_color", col)
    t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    (parent if parent != null else content).add_child(t)
    return t

func _button(text: String, cb: Callable, nm := "", h := 2.4, parent: Node = null) -> Button:
    var b := Button.new()
    b.text = text
    if nm != "":
        b.name = nm
    b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.custom_minimum_size = Vector2(0, _fpx * h)
    b.focus_mode = Control.FOCUS_NONE
    b.pressed.connect(cb)
    (parent if parent != null else content).add_child(b)
    return b

func _choice_row(label: String, options: Array, current: int, cb: Callable, nm: String) -> HFlowContainer:
    _text(label, Color("#8d94a3"))
    var row := HFlowContainer.new()
    row.name = nm
    row.add_theme_constant_override("h_separation", 6)
    row.add_theme_constant_override("v_separation", 6)
    content.add_child(row)
    var group := ButtonGroup.new()
    for i in options.size():
        var b := Button.new()
        b.text = str(options[i])
        b.toggle_mode = true
        b.button_group = group
        b.button_pressed = i == current
        b.focus_mode = Control.FOCUS_NONE
        b.custom_minimum_size = Vector2(0, _fpx * 2.1)
        var idx: int = i
        b.pressed.connect(func(): cb.call(idx))
        row.add_child(b)
    return row

func _toggle_row(items: Array) -> void:
    var row := HFlowContainer.new()
    row.name = "Toggles"
    row.add_theme_constant_override("h_separation", 6)
    content.add_child(row)
    for it in items:
        var b := CheckButton.new()
        b.text = it[1]
        b.button_pressed = bool(cfg[it[0]])
        b.focus_mode = Control.FOCUS_NONE
        var key: String = it[0]
        b.toggled.connect(func(on: bool): cfg[key] = on)
        row.add_child(b)

# ------------------------------------------------------------------ pages

func show_menu() -> void:
    page = "menu"
    _clear()
    _title("NITRO REFERENCE DRIFT PACK 1.0 · REF LAB")
    _text("Owner feasibility build: the seven official Drift Masters 2026 layouts reconstructed from the technical maps (APPROXIMATE scale, no 1:1 claim), driven with the unchanged production cars, physics, cameras and scoring. Diagnostic only: not a game release, not a production PASS, no autonomous training.")
    _button("1  REFERENCE PACK · DRIVE\nSeven tracks, all cars, PRACTICE or REFERENCE EVENT, reference line, zones, recorder.", show_pack, "PackButton", 4.2)
    _button("2  RUNS & EXPORT\nRecorded runs, GOOD / RETRY / DIFFICULT, notes, EXPORT RUN / EXPORT ALL as ZIP.", show_runs, "RunsButton", 4.2)
    _button("3  VALIDATOR & DEBUG\nLayout checks and the Phase B Event Validator on the official zones.", func(): show_validator(int(cfg["track"])), "ValidatorButton", 4.2)
    _button("4  PHASE A · TRACK ZONES LAB\nFive lateral bands (read-only).", open_zones, "ZonesButton", 3.4)
    _button("5  PHASE B · EVENT INTELLIGENCE LAB\nScored zones, candidates, validator (read-only).", open_event, "EventButton", 3.4)
    var q: Dictionary = RUNS.quota()
    _text("Recorder storage: %.1f MB of %.0f MB%s" % [q["used_mb"], q["quota_mb"], " · EXPORT AND DELETE RUNS SOON" if bool(q["warn"]) else ""],
        Color("#ff9d2e") if bool(q["warn"]) else Color("#8d94a3"))
    _button("CLOSE APP", func(): get_tree().quit(), "QuitButton", 2.2)
    _text("build %s · v%s (code %s)\n%s\nsource %s" % [str(build.get("label", "REF LAB")), str(build.get("version_name", "")), str(int(build.get("version_code", 0))),
        str(build.get("package", "")), str(build.get("commit", ""))], Color("#8d94a3"))

func show_pack() -> void:
    page = "pack"
    _clear()
    _title("REFERENCE PACK · choose and DRIVE")
    var names: Array = []
    for t in TRACKS:
        names.append("R%d %s" % [t["round"], t["name"]])
    _choice_row("TRACK (official 2026 layout, start → finish as drawn)", names, int(cfg["track"]), func(i: int):
        cfg["track"] = i
        show_pack(), "TrackRow")
    var t: Dictionary = TRACKS[int(cfg["track"])]
    var lay := _layout_meta(t["path"])
    _text("%s · %s · %s\nscale %s, %s · zones %s · %s" % [t["ref"], t["name"], t["country"], str(lay.get("m_per_px", "?")),
        str(lay.get("uncertainty", "")), " > ".join(PackedStringArray(lay.get("zone_order", []))), str(lay.get("status", ""))], Color("#c9ced8"))
    var car_names: Array = []
    var cur := 0
    for i in CARS.ORDER.size():
        var v: String = CARS.ORDER[i]
        car_names.append(str(CARS.info(v).get("short", v)))
        if v == cfg["car"]:
            cur = i
    _choice_row("CAR (production handling, unchanged)", car_names, cur, func(i: int): cfg["car"] = CARS.ORDER[i], "CarRow")
    _choice_row("MODE", ["REFERENCE EVENT", "PRACTICE"], 0 if cfg["mode"] == "event" else 1, func(i: int): cfg["mode"] = "event" if i == 0 else "practice", "ModeRow")
    _choice_row("CAMERA (production race cameras)", CAMERA_NAMES, int(cfg["camera"]), func(i: int): cfg["camera"] = i, "CameraRow")
    _text("GUIDES AND RECORDER", Color("#8d94a3"))
    _toggle_row([["line", "Reference line"], ["zones", "Zones & targets"], ["bands", "Phase A bands"], ["score", "Live score"], ["debug", "Debug view"], ["recorder", "Training recorder"]])
    _text("The recorder arms itself on every run when on: inputs + telemetry at 120 Hz, the genuine NWR replay, zones, contacts and scores. FINISH, RETRY or leaving the race saves the run with its reason; nothing is overwritten or uploaded.", Color("#8d94a3"))
    _button("DRIVE  ▶", drive, "DriveButton", 3.0)
    _button("◀ MENU", show_menu, "BackButton", 2.2)

func _layout_meta(track_path: String) -> Dictionary:
    var p := track_path.get_basename() + ".layout.json"
    var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
    if not (d is Dictionary):
        return {}
    var s: Dictionary = d.get("scale", {})
    return {"m_per_px": s.get("m_per_px"), "uncertainty": s.get("uncertainty", ""), "status": s.get("status", ""), "zone_order": d.get("zone_order", [])}

func drive() -> void:
    _apply_cfg()
    get_tree().change_scene_to_file(RACE_SCENE)

func show_validator(index: int) -> void:
    page = "validator"
    _clear()
    _title("VALIDATOR & DEBUG")
    var names: Array = []
    for t in TRACKS:
        names.append(str(t["ref"]))
    _choice_row("TRACK", names, index, func(i: int): show_validator(i), "ValidatorTrackRow")
    var t: Dictionary = TRACKS[index]
    var rep := validate_track(t["path"])
    _text(rep["text"], Color("#eef2f8"))
    _button("◀ MENU", show_menu, "BackButton", 2.2)

## Build the reference track off-screen and run both validators. Returns {ok, text, layout_checks, phase_b}.
static func validate_track(track_path: String) -> Dictionary:
    var tr = REF_TRACK.new()
    tr.track_data_path = track_path
    tr.with_props = false
    tr.with_environment = false
    tr.build()
    var lines: PackedStringArray = []
    var out := {"ok": false}
    if not tr.track_valid or tr.layout == null:
        lines.append("TRACK INVALID: " + ", ".join(tr.validation_errors))
        out["text"] = "\n".join(lines)
        tr.free()
        return out
    lines.append("%s · %s · %.1f m route · DNA %s%s" % [tr.layout.ref_id, tr.display_name, tr.length_metres, tr.dna_report.get("dna", ""),
        (" (" + "; ".join(PackedStringArray(tr.dna_report.get("errors", []))) + ")") if not (tr.dna_report.get("errors", []) as Array).is_empty() else ""])
    var checks: Array[Dictionary] = tr.layout.validate()
    var all_ok := true
    for c in checks:
        all_ok = all_ok and bool(c["pass"])
        lines.append("%s  %s · %s" % ["PASS" if c["pass"] else "FAIL", c["check"], c["detail"]])
    var g = GEOM_ADAPTERS.from_track(tr)
    var pb: Dictionary = tr.layout.validate_phase_b(g) if g != null else {}
    if not pb.is_empty():
        lines.append("Phase B Event Validator (pro rules, structural): %s · FAIL %d · WARN %d · INFO %d · dynamic %s" % [pb["structural"],
            int(pb["counts"]["FAIL"]), int(pb["counts"]["WARN"]), int(pb["counts"]["INFO"]), pb["dynamic"]])
        for it in pb["issues"]:
            if it["severity"] != "INFO":
                lines.append("  %s %s %s @ %.0f m: %s" % [it["severity"], it["code"], it["zone_id"], float(it["s_m"]), it["reason"]])
    if tr.has_method("sequence_counters"):
        lines.append("walls: %d built, %d skipped inside shared asphalt" % [int(tr.walls_built), int(tr.walls_skipped)])
    for z in tr.layout.zones:
        lines.append("%s #%d %s · s %.1f m · lateral %+.2f m (%s) · anchor %s%s" % [z["id"], int(z["order"]), z["kind"], float(z["s"]), float(z["lateral"]),
            "RIGHT" if int(z["side"]) > 0 else "LEFT", z["anchor_point"], " · length estimated" if bool(z.get("length_estimated", false)) else ""])
    out = {"ok": all_ok, "text": "\n".join(lines), "layout_checks": checks, "phase_b": pb}
    tr.free()
    return out

func show_runs() -> void:
    page = "runs"
    _clear()
    _title("RUNS & EXPORT")
    var runs := RUNS.list_runs()
    var q: Dictionary = RUNS.quota()
    _text("%d runs · %.1f MB of %.0f MB" % [runs.size(), q["used_mb"], q["quota_mb"]], Color("#ff9d2e") if bool(q["warn"]) else Color("#8d94a3"))
    status = _text("", Color("#ffe14d"))
    status.name = "ExportStatus"
    if not runs.is_empty():
        _button("EXPORT ALL (%d runs, ZIP)" % runs.size(), export_all, "ExportAllButton", 2.4)
    for r in runs:
        var box := VBoxContainer.new()
        box.add_theme_constant_override("separation", 4)
        content.add_child(box)
        _text("%s\n%s · %s · %s · end %s · ref %s · PRO %.1f · CLASSIC %d · %.1f s · [%s]%s" % [r["run_id"], r["ref_id"], r["car"], r["mode"],
            r["status"], r["reference_status"], float(r["reference"]), int(r["classic"]), float(r["time_s"]), r["classification"],
            (" · " + str(r["note"])) if str(r["note"]) != "" else ""], Color("#eef2f8"), box)
        var row := HFlowContainer.new()
        row.add_theme_constant_override("h_separation", 6)
        box.add_child(row)
        var note := LineEdit.new()
        note.text = str(r["note"])
        note.placeholder_text = "note"
        note.custom_minimum_size = Vector2(_fpx * 14, _fpx * 2.0)
        var id: String = r["run_id"]
        for cls in ["GOOD", "RETRY", "DIFFICULT"]:
            var c: String = cls
            var b := _button(cls, func():
                RUNS.set_owner(id, c, note.text)
                show_runs(), "", 2.0, row)
            b.alignment = HORIZONTAL_ALIGNMENT_CENTER
        row.add_child(note)
        var ex := _button("EXPORT RUN", func(): export_runs([id]), "", 2.0, row)
        ex.alignment = HORIZONTAL_ALIGNMENT_CENTER
        var del := _button("DELETE", func(): _confirm_delete(id), "", 2.0, row)
        del.alignment = HORIZONTAL_ALIGNMENT_CENTER
    if runs.is_empty():
        _text("No runs yet. Turn the Training recorder on in REFERENCE PACK and drive.", Color("#8d94a3"))
    _button("◀ MENU", show_menu, "BackButton", 2.2)

func _confirm_delete(id: String) -> void:
    var d := ConfirmationDialog.new()
    d.dialog_text = "Delete run %s from this phone? Export it first if you need it." % id
    d.confirmed.connect(func():
        RUNS.delete_run(id)
        show_runs())
    add_child(d)
    d.popup_centered()

func export_all() -> Dictionary:
    var z := RUNS.export_all()
    _deliver(z)
    return z

func export_runs(ids: Array) -> Dictionary:
    var z := RUNS.export_zip(ids)
    _deliver(z)
    return z

func _deliver(z: Dictionary) -> void:
    if status == null:
        return
    if not bool(z.get("ok", false)):
        status.text = "EXPORT FAILED: %s" % z.get("error", "")
        return
    status.text = "ZIP ready: %s (%d bytes) · choose where to save" % [z["name"], int(z["bytes"])]
    RUNS.deliver(z["path"], func(r: Dictionary):
        if status == null or not is_instance_valid(status):
            return
        if bool(r.get("ok", false)):
            status.text = "EXPORTED %s · %d bytes · sha256 %s · %s" % [z["name"], int(z["bytes"]), z["sha256"], "read back OK" if bool(r.get("verified", false)) else str(r.get("note", ""))]
        else:
            status.text = "%s · %s" % [r.get("error", ""), r.get("absolute", r.get("path", ""))])

# ------------------------------------------------------------------ Phase A / B labs (unchanged)

func open_zones() -> void:
    var n := Node3D.new()
    n.set_script(load(ZONES_MOBILE))
    n.set("on_menu", Callable(self, "close_lab"))
    _open(n)

func open_event() -> void:
    var n := (load(EVENT_SCENE) as PackedScene).instantiate()
    n.on_menu = Callable(self, "close_lab")
    _open(n)

func _open(n: Node) -> void:
    close_lab()
    lab = n
    add_child(lab)
    layer.visible = false

func close_lab() -> void:
    if lab != null:
        remove_child(lab)
        lab.queue_free()
        lab = null
    if layer != null:
        layer.visible = true

# ------------------------------------------------------------------ BACK

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        back()
    elif what == NOTIFICATION_WM_CLOSE_REQUEST:
        get_tree().quit()

func back() -> String:
    var now := Time.get_ticks_msec()
    if now - _last_back_ms < BACK_DEBOUNCE_MS:
        return "ignored"
    _last_back_ms = now
    if lab != null:
        close_lab()
        return "menu"
    if page != "menu":
        show_menu()
        return "menu"
    if now - _quit_armed_ms < QUIT_CONFIRM_MS:
        get_tree().quit()
        return "quit"
    _quit_armed_ms = now
    if content != null:
        _text("Press BACK again to close the app.", Color("#ff9d2e"))
    return "armed"

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        back()
