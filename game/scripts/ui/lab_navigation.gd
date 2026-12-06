extends CanvasLayer
## Return route shared by opt-in driving labs. No player or track data is saved.

const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME = preload("res://scripts/ui/v2/nw_theme.gd")
const BOOT_SCENE := "res://scenes/boot.tscn"

signal return_requested

var navigate_enabled := true
var last_scene := ""
var status_label: Label
var back_button: Button
var _surface := Control.new()
var _return_pending := false
var _owns_back := false


func _enter_tree() -> void:
    # AndroidBack checks the scene root, rather than this CanvasLayer.
    var scene := get_parent()
    if scene != null and not scene.is_in_group("own_go_back"):
        scene.add_to_group("own_go_back")
        _owns_back = true


func _ready() -> void:
    layer = 20
    process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(_surface)
    _surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var layout: Dictionary = T.layout(get_viewport())
    _surface.theme = THEME.build(float(layout.u), bool(layout.mobile))
    back_button = UI.button("BACK", back, layout, "", "back", "Lab back")
    back_button.tooltip_text = "Return to Developer"
    _surface.add_child(back_button)
    get_viewport().size_changed.connect(_layout_navigation)
    _layout_navigation()


func _exit_tree() -> void:
    if _owns_back and get_parent() != null:
        get_parent().remove_from_group("own_go_back")


func _layout_navigation() -> void:
    var layout: Dictionary = T.layout(get_viewport())
    var unit := float(layout.u)
    _surface.theme = THEME.build(unit, bool(layout.mobile))
    back_button.position = Vector2(layout.margin_l, layout.margin_t)
    back_button.custom_minimum_size = Vector2(144.0 * unit, layout.target)
    back_button.size = back_button.get_combined_minimum_size()
    if is_instance_valid(status_label):
        status_label.theme = _surface.theme
        status_label.theme_type_variation = &"NWSmall"
        status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        status_label.position = Vector2(layout.margin_l,
            back_button.position.y + back_button.size.y + 10.0 * unit)
        status_label.size.x = maxf(1.0, float(layout.size.x) - float(layout.margin_l) - float(layout.margin_r))


func back() -> void:
    if _return_pending:
        return
    _return_pending = true
    last_scene = BOOT_SCENE
    ProjectSettings.set_setting("nitro/boot_page", "dev")
    return_requested.emit()
    if navigate_enabled:
        # A button or Android notification may still be traversing this scene.
        get_tree().change_scene_to_file.call_deferred(BOOT_SCENE)


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel") and not event.is_echo():
        get_viewport().set_input_as_handled()
        back()


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        back()
