extends CanvasLayer
## One modal over the live scene. The recorder continues sampling while paused.
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")
const ThemeFactory = preload("res://scripts/ui/v2/nw_theme.gd")
const Scroll = preload("res://scripts/ui/touch_scroll.gd")
const Reports = preload("res://addons/black_box/reports.gd")
const Journal = preload("res://addons/black_box/journal.gd")
const TABS := ["LIVE MONITOR", "EVENT LOG", "SYSTEM INFO", "RECOVERY"]
const PER_PAGE := 16
var box
var surface: ColorRect
var body: VBoxContainer
var status: Label
var title: Label
var tabs: GridContainer
var tab_buttons := {}
var report_action: Button
var center_action: Button
var layout: Dictionary
var initial_tab := "LIVE MONITOR"
var page := ""
var was_paused := false
var previous_focus: WeakRef
var selected_report := ""
var candidate: Image
var include_frame: Button
var note_field: LineEdit
var preview_note: Label
var confirmation: ConfirmationDialog
var file_picker: FileDialog
var detail: Label
var events: ItemList
var severity := "ALL LEVELS"
var category := "ALL CATEGORIES"
var search := ""
var frozen := false
var last_refresh := 0
var report_page := 0

func _ready() -> void:
    box = get_parent()
    box.hold_replay()
    layer = 140
    process_mode = Node.PROCESS_MODE_ALWAYS
    add_to_group("nitro_modal")
    was_paused = get_tree().paused
    get_tree().paused = true
    var focus := get_viewport().gui_get_focus_owner()
    if focus != null:
        previous_focus = weakref(focus)
    surface = ColorRect.new()
    surface.color = Color("#11131d")
    add_child(surface)
    surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layout = Tokens.layout(get_viewport())
    surface.theme = ThemeFactory.build(layout.u, layout.mobile)
    var margin := MarginContainer.new()
    surface.add_child(margin)
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left","right","top","bottom"]:
        margin.add_theme_constant_override("margin_" + side, roundi(layout["margin_" + side[0]]))
    var stack := UI.vbox(10 * float(layout.u))
    margin.add_child(stack)
    var header := UI.hbox(12 * float(layout.u))
    stack.add_child(header)
    title = UI.label("DIAGNOSTICS CENTER", "NWTitle", true)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var close_button := _button(header, "CLOSE", cancel)
    close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
    tabs = GridContainer.new()
    tabs.columns = 2 if layout.mobile else 4
    stack.add_child(tabs)
    for tab: String in TABS:
        tab_buttons[tab] = _button(tabs, tab, _show.bind(tab))
    var scroll := Scroll.new()
    scroll.unit = layout.u
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.follow_focus = true
    stack.add_child(scroll)
    body = UI.vbox(10 * float(layout.u))
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(body)
    status = UI.label("", "NWSmall", true)
    stack.add_child(status)
    var footer := UI.hbox(10 * float(layout.u))
    stack.add_child(footer)
    report_action = _button(footer, "REPORT BUG", func(): box.report_bug())
    center_action = _button(footer, "DIAGNOSTICS CENTER", _show.bind("LIVE MONITOR"))
    _button(footer, "SAVED REPORTS", _show.bind("SAVED REPORTS"))
    _show(initial_tab if initial_tab in TABS else TABS[0])
    close_button.grab_focus()

func _button(parent: Container, caption: String, callback: Callable) -> Button:
    var button := UI.button(caption, callback, layout)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(button)
    return button

func _label(text: String, style: String = "NWBody") -> Label:
    var label := UI.label(text, style, true)
    body.add_child(label)
    return label

func _clear() -> void:
    for child in body.get_children():
        body.remove_child(child)
        child.queue_free()
    detail = null
    events = null
    status.text = ""

func _navigation(inspecting_report: bool) -> void:
    tabs.visible = not inspecting_report
    report_action.visible = not inspecting_report
    center_action.visible = inspecting_report

func _show(tab: String) -> void:
    page = tab
    for id in tab_buttons:
        UI.set_selected(tab_buttons[id], id == tab, "NWTab")
    _navigation(tab == "SAVED REPORTS")
    candidate = null
    selected_report = ""
    title.text = "DIAGNOSTICS CENTER"
    _clear()
    _label(tab, "NWSection")
    match tab:
        "LIVE MONITOR":
            var ids := Journal.sessions()
            ids.erase(box.journal.session)
            if not ids.is_empty() and Journal.read_meta(ids[0]).get("termination") == "interrupted/unknown":
                _label("The previous session ended without a shutdown record.", "NWSmall")
                _button(body, "RECOVER PREVIOUS SESSION", _previous.bind(ids[0]))
            detail = _label("")
            _live()
        "EVENT LOG":
            _log_controls()
        "SYSTEM INFO":
            _label("Build " + str(box.journal.metadata.get("build",{}).get("version","unknown")))
            _label(_fields(box.system))
            _label("Channel  " + str(box.build_identity().channel))
            _label("Source commit  " + str(box.build_identity().get("commit") if box.build_identity().get("commit") != null else "unavailable"))
            var touch_on: bool = preload("res://scripts/ui/touch_diagnostics.gd").enabled()
            _label("Touch Diagnostics  " + ("ON" if touch_on else "OFF"))
            var nav := get_node_or_null("/root/AndroidBack")
            if nav != null:
                _label("System Back Log", "NWSection")
                _label("\n".join(nav.log_lines(3)), "NWSmall")
            _button(body,"EXPORT DEVELOPER PRESET",_export_preset)
        "RECOVERY":
            if box.can_restart_process():
                _button(body, "RESTART GAME PROCESS", _confirm_recovery.bind("restart"))
            for pair in [["RESET ACTIVE CAMERA","camera"], ["RESTORE REQUESTED PROFILE" if box.safe_profile else "USE SAFE GRAPHICS PROFILE","profile"],
                    ["RELOAD CURRENT SCENE","reload"], ["RESTORE DEVELOPER DEFAULTS","defaults"], ["CLOSE GAME TO RELAUNCH","close"]]:
                _button(body, pair[0], _confirm_recovery.bind(pair[1]))
        "SAVED REPORTS":
            _browser()

func _export_preset() -> void:
    var dest := preload("res://scripts/dev_settings.gd").export_preset()
    status.text = "Developer preset saved separately · " + dest if FileAccess.file_exists(dest) else "Preset export failed."

static func _fields(fields: Dictionary) -> String:
    var lines := PackedStringArray()
    for key in fields:
        var value: Variant = fields[key]
        if value is float:
            value = snappedf(value, 0.01)
        lines.append("%s    %s" % [str(key).replace("_"," ").capitalize(), str(value) if value != null else "unavailable"])
    return "\n".join(lines)

func _live() -> void:
    detail.text = _fields(box.latest_metrics)
    var latest: String = box.reports.latest
    if latest.is_empty():
        var saved := Reports.files()
        latest = saved[0] if not saved.is_empty() else ""
        box.reports.latest = latest
    status.text = "Latest incident  " + (latest if not latest.is_empty() else "none")
    if box.journal.storage_error != OK:
        status.text = "History write failed · " + error_string(box.journal.storage_error)

func _process(_delta: float) -> void:
    if Time.get_ticks_msec() < last_refresh + 1000:
        return
    last_refresh = Time.get_ticks_msec()
    if page == "LIVE MONITOR":
        _live()
    elif page == "EVENT LOG" and not frozen:
        _refresh_log()

func _choice(items: Array, initial: String, apply: Callable) -> void:
    var pick := OptionButton.new()
    pick.custom_minimum_size.y = layout.target
    for item in items:
        pick.add_item(item)
    pick.select(maxi(0,items.find(initial)))
    pick.item_selected.connect(func(i: int): apply.call(items[i]))
    body.add_child(pick)

func _log_controls() -> void:
    _choice(["ALL LEVELS","DEBUG","INFO","WARN","ERROR","FATAL"], severity, func(value): severity = value; _refresh_log())
    var categories := ["ALL CATEGORIES","session","scene","game","camera","engine","script","shader","warning","overflow","lifecycle","incident"]
    _choice(categories, category, func(value): category = value; _refresh_log())
    var query := LineEdit.new()
    query.placeholder_text = "Search events"
    query.max_length = 64
    query.text = search
    query.text_changed.connect(func(value): search = value; _refresh_log())
    body.add_child(query)
    events = ItemList.new()
    events.custom_minimum_size.y = 240 * float(layout.u)
    events.allow_reselect = true
    body.add_child(events)
    var pause_scroll := CheckButton.new()
    pause_scroll.custom_minimum_size.y = layout.target
    pause_scroll.text = "Pause scrolling"
    pause_scroll.button_pressed = frozen
    pause_scroll.toggled.connect(func(value): frozen = value)
    body.add_child(pause_scroll)
    _button(body, "COPY SELECTED EVENT", _copy_event)
    _refresh_log()

static func matches(row: Dictionary, level: String, group: String, term: String) -> bool:
    return (level == "ALL LEVELS" or row.level == level) and (group == "ALL CATEGORIES" or row.category == group) and (term.is_empty() or term.to_lower() in JSON.stringify(row).to_lower())

func _refresh_log() -> void:
    if events == null:
        return
    var selected := events.get_selected_items()
    var selected_seq: int = events.get_item_metadata(selected[0]).seq if not selected.is_empty() else -1
    events.clear()
    var recent: Array[Dictionary] = box.recent_events()
    var filtered: Array = recent.filter(func(row): return matches(row,severity,category,search))
    for row: Dictionary in filtered.slice(maxi(0, filtered.size()-80)):
        var idx := events.add_item("%d  %s  %s · %s" % [row.seq, row.level, row.category, row.message])
        events.set_item_metadata(idx, row)
        if selected_seq == int(row.seq):
            events.select(idx)
    if not frozen and events.item_count and selected_seq == -1:
        events.ensure_current_is_visible()
        events.get_v_scroll_bar().value = events.get_v_scroll_bar().max_value
    status.text = "%d shown · %d matching · %d recent" % [events.item_count,filtered.size(),recent.size()]

func _copy_event() -> void:
    var selected := events.get_selected_items()
    if selected.is_empty():
        status.text = "Select an event first."
    elif DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
        DisplayServer.clipboard_set(JSON.stringify(events.get_item_metadata(selected[0])))
        status.text = "Sanitized event copied."
    else:
        status.text = "Clipboard unavailable."

func _browser() -> void:
    _label("Session history", "NWBody")
    for id in Journal.sessions():
        var meta := Journal.read_meta(id)
        var state: String = "current" if id == box.journal.session else str(meta.termination)
        var button := _button(body, "%s · %s" % [meta.get("started_utc",id.left(13)), state], _previous.bind(id))
        button.tooltip_text = "Create a local report from this session"
    var saved := Reports.files()
    _label("Saved ZIPs · %d" % saved.size(), "NWBody")
    report_page = clampi(report_page, 0, maxi(0,(saved.size()-1)/PER_PAGE))
    for name_saved in saved.slice(report_page*PER_PAGE,(report_page+1)*PER_PAGE):
        var manifest := Reports.read_manifest(name_saved)
        _button(body, "%s · %s" % [manifest.get("incident_utc","unreadable"),String.humanize_size(FileAccess.get_size(Reports.path(name_saved)))], _saved.bind(name_saved))
    if report_page > 0:
        _button(body, "NEWER", _turn_page.bind(-1))
    if (report_page+1)*PER_PAGE < saved.size():
        _button(body, "OLDER", _turn_page.bind(1))

func _turn_page(step: int) -> void:
    report_page += step
    _show("SAVED REPORTS")

func _previous(id: String) -> void:
    if id == box.journal.session:
        box.report_bug()
    else:
        review(box.mark(id), null)

func review(name_saved: String, frame: Image) -> void:
    _clear()
    page = "review"
    _navigation(true)
    selected_report = name_saved
    candidate = frame
    title.text = "REPORT BUG"
    if name_saved.is_empty():
        _label(box.reports.problem if not box.reports.problem.is_empty() else "Session capture unavailable.", "NWError")
        return
    _label("LOCAL REPORT SAVED", "NWSection")
    _summary(name_saved)
    if frame != null and not frame.is_empty():
        var preview := TextureRect.new()
        preview.texture = ImageTexture.create_from_image(frame)
        preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        preview.custom_minimum_size.y = minf(layout.size.y * 0.3, 380 * float(layout.u))
        body.add_child(preview)
        include_frame = _button(body,"INCLUDE SCREENSHOT · OFF",Callable())
        include_frame.toggle_mode = true
        include_frame.toggled.connect(func(on: bool):
            include_frame.text = "INCLUDE SCREENSHOT · ON" if on else "INCLUDE SCREENSHOT · OFF"
            UI.set_selected(include_frame,on))
    else:
        include_frame = null
        _label("Game viewport unavailable for this capture. The report contains the recorded history.", "NWSmall")
    _label("Optional note · only diagnostic words are saved.", "NWSmall")
    note_field = LineEdit.new()
    note_field.placeholder_text = "e.g. gray road after camera switch"
    note_field.max_length = 240
    body.add_child(note_field)
    preview_note = _label("", "NWSmall")
    note_field.text_changed.connect(func(value): preview_note.text = "Exported note  " + Reports.note(value))
    _button(body, "EXPORT ZIP", _export_review)
    _button(body, "EMERGENCY RECOVERY", _show.bind("RECOVERY"))

func _summary(name_saved: String) -> void:
    var m := Reports.read_manifest(name_saved)
    _label("Partial history" if m.get("history_partial", true) else "Recorded history", "NWBody")
    _label("%s · %s\n%s" % [m.get("incident_utc","unavailable"),String.humanize_size(FileAccess.get_size(Reports.path(name_saved))),Reports.path(name_saved)], "NWSmall")

func _saved(name_saved: String) -> void:
    _clear()
    page = "saved"
    _navigation(true)
    title.text = "SAVED REPORT"
    selected_report = name_saved
    if Reports.verify(Reports.path(name_saved)):
        _summary(name_saved)
        var manifest := Reports.read_manifest(name_saved)
        _label("Screenshot  " + str(manifest.get("screenshot_status", "unavailable")), "NWSmall")
        _label("Note  " + ("included" if manifest.files.has("user_note.txt") else "none"), "NWSmall")
        _button(body, "EXPORT ZIP", _export.bind(name_saved))
        if OS.get_name() not in ["Android","Web","iOS"]:
            _button(body, "OPEN LOCAL FOLDER", func(): OS.shell_show_in_file_manager(ProjectSettings.globalize_path(Reports.path(name_saved))))
    else:
        _label("This local ZIP failed verification. You can keep it or delete it.", "NWError")
    _button(body, "DELETE REPORT", _ask.bind("Delete the local copy of this incident?", _delete.bind(name_saved)))

func _delete(name_saved: String) -> void:
    var err := Reports.remove(name_saved)
    box.reports.latest = ""
    _show("SAVED REPORTS")
    status.text = "Deleted local report." if err == OK else error_string(err)

func _export_review() -> void:
    var png := PackedByteArray()
    if include_frame != null and include_frame.button_pressed and candidate != null:
        png = candidate.save_png_to_buffer()
        if png.is_empty():
            status.text = "Screenshot encoding failed. Uncheck the screenshot to export history."
            return
    if not box.reports.attach(selected_report,png,note_field.text):
        status.text = box.reports.problem
        return
    _export(selected_report)

func _export(name_saved: String) -> void:
    if OS.has_feature("web"):
        status.text = "Browser ZIP delivery is unavailable in this build."
        return
    var callback := func(ok: bool, paths: PackedStringArray, _index: int):
        if not ok or paths.is_empty():
            status.text = "Export canceled. The local report is saved."
            return
        var err := Reports.copy_verified(name_saved, paths[0])
        status.text = ("Export verified · " + paths[0]) if err == OK else "Export failed · " + error_string(err)
    if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
        var err := DisplayServer.file_dialog_show("Export diagnostic ZIP","", "Nitro-" + name_saved, false,
            DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["application/zip" if OS.get_name() == "Android" else "*.zip"]),callback)
        if err == OK:
            return
        if OS.get_name() == "Android":
            status.text = "Document picker unavailable · " + error_string(err)
            return
    if OS.get_name() != "Android":
        file_picker = FileDialog.new()
        file_picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE
        file_picker.access = FileDialog.ACCESS_FILESYSTEM
        file_picker.filters = PackedStringArray(["*.zip ; Diagnostic ZIP"])
        file_picker.current_file = "Nitro-" + name_saved
        file_picker.file_selected.connect(func(p): callback.call(true,PackedStringArray([p]),0); file_picker.queue_free())
        file_picker.canceled.connect(file_picker.queue_free)
        surface.add_child(file_picker)
        file_picker.popup_centered_ratio(0.8)
    else:
        status.text = "Android document picker unavailable. The report is saved locally."

func _ask(prompt: String, action: Callable) -> void:
    confirmation = ConfirmationDialog.new()
    confirmation.title = "Diagnostics Center"
    confirmation.dialog_text = prompt
    confirmation.confirmed.connect(action)
    confirmation.confirmed.connect(confirmation.queue_free)
    confirmation.canceled.connect(confirmation.queue_free)
    surface.add_child(confirmation)
    confirmation.popup_centered()

func _confirm_recovery(action: String) -> void:
    var text := "Save an incident snapshot and apply this action?"
    if action in ["reload","close","restart"]:
        text = "Save an incident first? Continuing discards current run progress, unsaved Builder edits or the current replay view."
    if action == "restart":
        text += " Android will start a new game process."
    if action == "close":
        text += " Reopen Nitro Wheelz from the launcher."
    if action == "defaults":
        text += " This resets developer preferences."
    if action == "profile":
        text += " The LOW override lasts for this process. Your requested profile stays saved."
    _ask(text, _recover.bind(action))

func _recover(action: String) -> void:
    var name_saved: String = box.mark()
    if name_saved.is_empty():
        status.text = "Recovery stopped · " + box.reports.problem
        return
    var err: Error = box.recover(action)
    if err != OK:
        status.text = "Snapshot saved. Action unavailable here · " + error_string(err)
    elif action == "restart":
        status.text = "Restart requested. If the game closes, reopen it from the launcher."
    elif action == "reload":
        cancel()
    else:
        _show("RECOVERY")
        status.text = "Snapshot saved · recovery applied."

func _input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        cancel()

func cancel() -> void:
    if is_instance_valid(confirmation) and confirmation.visible:
        confirmation.hide()
        confirmation.queue_free()
        return
    if is_instance_valid(file_picker) and file_picker.visible:
        file_picker.hide()
        file_picker.queue_free()
        return
    box.release_replay()
    get_tree().paused = was_paused
    box.panel = null
    queue_free()
    if previous_focus != null:
        var focus = previous_focus.get_ref()
        if is_instance_valid(focus) and focus.is_visible_in_tree():
            focus.grab_focus()
