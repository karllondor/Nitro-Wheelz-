extends VBoxContainer

const Lens = preload("replay_photo_lens.gd")
var studio
var lock := Button.new()
var time := OptionButton.new()
var exposure := HSlider.new()
var focus: HSlider
var depth: HSlider
var timeline := HSlider.new()
var values := {}
var collection := AcceptDialog.new()
var items := ItemList.new()
var title := LineEdit.new()
var feedback := Label.new()
var operations := {}
var delete_confirm := ConfirmationDialog.new()

func build(host) -> void:
    studio = host
    var settings := HBoxContainer.new()
    add_child(settings)
    lock.text = "FRAME LOCK"
    lock.toggle_mode = true
    lock.tooltip_text = "Keep camera position, orientation and lens framing fixed"
    lock.toggled.connect(studio.toggle_frame_lock)
    settings.add_child(lock)
    time.add_item("Recorded light")
    for label in Lens.TimeOfDay.LABELS:
        time.add_item(label.capitalize())
    time.item_selected.connect(func(index):
        studio.stage.photo_lens.time_override = index - 1
        studio.refresh_photo())
    settings.add_child(time)

    _slider("Exposure", exposure,-2.0,2.0,0.1,func(value):
        studio.stage.photo_lens.exposure_ev = value
        studio.refresh_photo())
    if Lens.native_depth() and not studio.get_viewport().transparent_bg:
        focus = HSlider.new()
        depth = HSlider.new()
        _slider("Focus", focus,0.5,60.0,0.1,func(value):
            studio.stage.photo_lens.focus_m = value
            studio.refresh_photo())
        _slider("Depth of field", depth,0.0,0.35,0.01,func(value):
            studio.stage.photo_lens.depth = value
            studio.refresh_photo())
    else:
        var note := Label.new()
        note.text = ("Depth of field unavailable in Compatibility."
            if not Lens.native_depth() else "Depth of field unavailable on a transparent viewport.")
        note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        add_child(note)

    var actions := HBoxContainer.new()
    add_child(actions)
    _button(actions,"My camera presets",_open_collection)
    _button(actions,"Swap car",studio.cycle_car)
    var season: String = studio.current_take.meta.get("conditions",{}).get("season","SUMMER")
    var season_label := Label.new()
    season_label.text = season.capitalize()
    season_label.tooltip_text = "Recorded season"
    actions.add_child(season_label)
    timeline.max_value = studio.current_take.duration()
    timeline.step = 0.001
    timeline.accessibility_name = "Photo playhead"
    timeline.value_changed.connect(studio.seek_photo)
    add_child(timeline)
    _build_collection()

func _slider(label: String, slider: HSlider, low: float, high: float, step: float, changed: Callable) -> void:
    var row := HBoxContainer.new()
    add_child(row)
    var name_label := Label.new()
    name_label.text = label
    row.add_child(name_label)
    slider.min_value = low
    slider.max_value = high
    slider.step = step
    slider.accessibility_name = label
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(slider)
    var value := Label.new()
    values[slider] = value
    value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    value.custom_minimum_size.x = 42
    row.add_child(value)
    slider.value_changed.connect(func(number):
        _readout(slider,number)
        changed.call(number))

func _readout(slider: HSlider, value: float) -> void:
    values[slider].text = ("%+.1f EV" % value if slider == exposure
        else "%.1f m" % value if slider == focus else "%d%%" % roundi(value/0.35*100.0))

func _button(parent: Control, caption: String, action: Callable) -> Button:
    var button := Button.new()
    button.text = caption
    button.pressed.connect(action)
    parent.add_child(button)
    return button

func sync() -> void:
    var lens = studio.stage.photo_lens
    lock.set_pressed_no_signal(studio.stage.director.frame_locked)
    time.select(lens.time_override+1)
    timeline.set_value_no_signal(studio.seconds)
    for entry in [[exposure,lens.exposure_ev],[focus,lens.focus_m],[depth,lens.depth]]:
        var slider: HSlider = entry[0]
        if values.has(slider):
            slider.set_value_no_signal(entry[1])
            _readout(slider,entry[1])

func _build_collection() -> void:
    collection.title = "My camera presets"
    collection.ok_button_text = "Done"
    add_child(collection)
    var box := VBoxContainer.new()
    collection.add_child(box)
    items.custom_minimum_size.y = 145
    items.size_flags_vertical = Control.SIZE_EXPAND_FILL
    items.item_selected.connect(_selected)
    items.item_activated.connect(func(_index): _load_selected())
    box.add_child(items)
    title.max_length = 40
    title.placeholder_text = "Camera name"
    title.accessibility_name = "Camera preset name"
    box.add_child(title)
    var grid := GridContainer.new()
    grid.columns = 3
    box.add_child(grid)
    operations.load = _button(grid,"Use",_load_selected)
    operations.update = _button(grid,"Update",func(): _save(_index(),studio.photo_snapshot()))
    operations.new = _button(grid,"Save new",func(): _save(-1,studio.photo_snapshot()))
    operations.rename = _button(grid,"Rename",func():
        var index := _index()
        if index >= 0:
            _save(index,studio.presets.entries[index]))
    operations.copy = _button(grid,"Duplicate",func():
        var index := _index()
        if index >= 0:
            # Keep the original name unless the user supplied a new one.
            if title.text == studio.presets.entries[index].name:
                title.text = title.text.left(33) + " copy"
            _save(-1,studio.presets.entries[index]))
    operations.delete = _button(grid,"Delete",func():
        if _index() >= 0:
            delete_confirm.popup_centered())
    feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(feedback)
    delete_confirm.title = "Delete camera preset"
    delete_confirm.dialog_text = "Delete the selected camera preset?"
    collection.add_child(delete_confirm)
    delete_confirm.confirmed.connect(func():
        var error: Error = studio.presets.remove(_index())
        _show_result(error)
        if error == OK:
            _fill())

func _open_collection() -> void:
    feedback.text = ""
    _fill()
    var viewport := get_viewport_rect().size
    collection.popup_centered(Vector2i(minf(360.0,viewport.x-24.0),minf(345.0,viewport.y-24.0)))

func _fill(select_index := -1) -> void:
    items.clear()
    title.text = ""
    for item in studio.presets.entries:
        items.add_item(item.name)
    if select_index >= 0:
        items.select(select_index)
        _selected(select_index)
    else:
        _enable(false)

func _enable(selected: bool) -> void:
    for key in ["load","update","rename","copy","delete"]:
        operations[key].disabled = not selected
    if studio.presets.read_only:
        for key in ["update","rename","copy","delete","new"]:
            operations[key].disabled = true

func _selected(index: int) -> void:
    title.text = studio.presets.entries[index].name
    _enable(true)

func _index() -> int:
    var selected := items.get_selected_items()
    return -1 if selected.is_empty() else selected[0]

func _load_selected() -> void:
    var index := _index()
    if index >= 0:
        studio.use_preset(studio.presets.entries[index])
        collection.hide()

func _save(index: int, frame: Dictionary) -> void:
    var error: Error = studio.presets.save(index,title.text,frame)
    _show_result(error)
    if error == OK:
        _fill(index if index >= 0 else items.item_count)

func _show_result(error: Error) -> void:
    feedback.text = "" if error == OK else ("Enter a camera name." if title.text.strip_edges().is_empty()
        else "Preset could not be saved · " + error_string(error))
