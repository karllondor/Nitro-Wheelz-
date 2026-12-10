extends Control
const Store = preload("replay_store.gd")
const Studio = preload("res://scenes/replay/studio.tscn")
const Stage = preload("replay_stage.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const ThemeV2 = preload("res://scripts/ui/v2/nw_theme.gd")
var panel := VBoxContainer.new()
var list := ItemList.new()
var details := Label.new()
var open := Button.new()
var remove := Button.new()
var confirm := ConfirmationDialog.new()
var pending_delete := ""
var playing := false

func _ready() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#141820")
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(panel)
    var title := Label.new()
    title.text = "Replay library"
    title.theme_type_variation = &"NWTitle"
    panel.add_child(title)
    panel.add_child(list)
    list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    list.item_selected.connect(_select)
    list.item_activated.connect(func(_index): _open())
    panel.add_child(details)
    details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var actions := HBoxContainer.new()
    panel.add_child(actions)
    var back := Button.new()
    for pair in [[back,"Back",_back],[remove,"Delete",_confirm],[open,"Watch replay",_open]]:
        var button: Button = pair[0]
        button.text = pair[1]
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(pair[2])
        actions.add_child(button)
    open.theme_type_variation = &"NWPrimary"
    add_child(confirm)
    confirm.title = "Delete saved replay?"
    confirm.ok_button_text = "Delete"
    confirm.confirmed.connect(_delete)
    resized.connect(_layout)
    _layout()
    _refresh()

func _layout() -> void:
    var safe := Style.safe_play_rect(get_viewport())
    var portrait := safe.size.y > safe.size.x
    var unit := clampf(safe.size.x/(720.0 if portrait else 1280.0),0.55,2.0)
    theme = ThemeV2.build(unit,portrait)
    var area := safe.grow(-20.0*unit)
    panel.position = area.position
    panel.size = area.size
    list.add_theme_constant_override("v_separation",roundi(18*unit))
    open.custom_minimum_size.y = (88 if portrait else 48)*unit

func _refresh() -> void:
    list.clear()
    var files := Store.saved()
    if FileAccess.file_exists(Store.DIR.path_join(Store.LAST)):
        files.insert(0,Store.LAST)
    for file in files:
        var info := Store.summary(file)
        var title := str(info.get("title","Unavailable recording"))
        var label := ("Last run   ·   " if file == Store.LAST else "")+title
        var index := list.add_item(label)
        list.set_item_metadata(index,file)
    open.disabled = files.is_empty()
    remove.disabled = true
    if files.is_empty():
        details.text = "Complete a solo run to watch it here."
    else:
        list.select(0)
        _select(0)

func _select(index: int) -> void:
    var file: String = list.get_item_metadata(index)
    var info := Store.summary(file)
    details.text = "%s   ·   %s" % [str(info.get("car","")).to_upper(),str(info.get("created","")).replace("T"," ")]
    open.disabled = false
    remove.disabled = file == Store.LAST

func _open() -> void:
    if playing or list.get_selected_items().is_empty():
        return
    var file: String = list.get_item_metadata(list.get_selected_items()[0])
    playing = true
    var loading: NitroBusy
    if get_tree().get_script() == null and DisplayServer.get_name() != "headless":
        loading = NitroBusy.open(self,"LOADING REPLAY",false,true)
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var data := Store.read(file)
    if loading:
        loading.close()
    var reason := Stage.availability(data) if data else Store.last_error
    if not reason.is_empty():
        playing = false
        details.text = reason
        return
    var studio := Studio.instantiate()
    studio.current_take = data
    studio.saved_file = file if file != Store.LAST else ""
    studio.returned.connect(func():
        playing = false
        show()
        _refresh())
    hide()
    add_child(studio)

func _confirm() -> void:
    if list.get_selected_items().is_empty():
        return
    pending_delete = list.get_item_metadata(list.get_selected_items()[0])
    if pending_delete != Store.LAST:
        confirm.dialog_text = "Delete “%s” from this device?" % list.get_item_text(list.get_selected_items()[0])
        confirm.popup_centered()

func _delete() -> void:
    var result := Store.erase_saved(pending_delete)
    pending_delete = ""
    _refresh()
    if result != OK:
        details.text = "Could not delete this replay."

func _back() -> void:
    get_tree().change_scene_to_file("res://scenes/boot.tscn")

func _unhandled_input(event: InputEvent) -> void:
    if not playing and event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        if confirm.visible:
            confirm.hide()
        else:
            _back()
