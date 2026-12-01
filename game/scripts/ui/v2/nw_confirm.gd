extends Control
## Isolated native confirmation overlay. No file/save/game callbacks here;
## caller supplies action and handles error policy. AndroidBack recognizes
## the nitro_modal group and calls cancel(). Cancel always restores focus.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const TH = preload("res://scripts/ui/v2/nw_theme.gd")
const C = preload("res://scripts/ui/v2/nw_components.gd")
signal resolved(accepted: bool)
var _host: Control
var _host_mode: Node.ProcessMode
var _previous_focus: Control
var _done: bool = false
var _host_focus_modes: Dictionary = {}
var _cancel_button: Button
var _confirm_button: Button

func setup(host: Control, metrics: Dictionary, title: String, message: String, action: String) -> void:
    _host = host
    _host_mode = host.process_mode
    _previous_focus = get_viewport().gui_get_focus_owner()
    # Explicitly exclude the obscured controls from keyboard / D-pad focus,
    # as well as disabling their processing. The overlay consumes pointer input.
    for node in host.find_children("*","Control",true,false):
        var c := node as Control
        if c.focus_mode != Control.FOCUS_NONE:
            _host_focus_modes[c] = c.focus_mode
            c.focus_mode = Control.FOCUS_NONE
    host.process_mode = Node.PROCESS_MODE_DISABLED
    mouse_filter = Control.MOUSE_FILTER_STOP
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_to_group("nitro_modal")
    var dim := ColorRect.new()
    dim.color = Color(0,0,0,0.74)
    dim.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(dim)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var safe := MarginContainer.new()
    safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(safe)
    safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var e: Vector4 = metrics["edge"]
    for pair in [["left",e.x],["top",e.y],["right",e.z],["bottom",e.w]]:
        safe.add_theme_constant_override("margin_"+str(pair[0]),roundi(float(pair[1])))
    var center := CenterContainer.new()
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    safe.add_child(center)
    var panel := PanelContainer.new()
    var width: float = minf(float(metrics["usable_width"]),540.0*float(metrics["unit"]))
    panel.custom_minimum_size.x = maxf(0.0,width)
    center.add_child(panel)
    var col := VBoxContainer.new()
    panel.add_child(col)
    col.add_child(C.label(title,TH.SECTION))
    col.add_child(C.label(message))
    _cancel_button = C.button("CANCEL","default","back")
    _confirm_button = C.button(action,"danger","check")
    col.add_child(_cancel_button)
    col.add_child(_confirm_button)
    C.fit_action(_cancel_button,metrics)
    C.fit_action(_confirm_button,metrics)
    var order: Array[Control] = [_cancel_button,_confirm_button]
    C.tab_order(order)
    for b in [_cancel_button,_confirm_button]:
        var other: Button = _confirm_button if b == _cancel_button else _cancel_button
        for property in ["focus_neighbor_left","focus_neighbor_right","focus_neighbor_top","focus_neighbor_bottom"]:
            b.set(property,b.get_path_to(other))
    _cancel_button.pressed.connect(cancel)
    _confirm_button.pressed.connect(func(): _close(true))
    _cancel_button.grab_focus.call_deferred()

func cancel() -> void:
    _close(false)

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        cancel()

func _close(accepted: bool) -> void:
    if _done:
        return
    _done = true
    remove_from_group("nitro_modal")
    hide()
    _restore_host()
    resolved.emit(accepted)
    queue_free()

func _restore_host() -> void:
    if is_instance_valid(_host):
        _host.process_mode = _host_mode
    for c in _host_focus_modes:
        if is_instance_valid(c):
            c.focus_mode = _host_focus_modes[c]
    _host_focus_modes.clear()
    if is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree():
        _previous_focus.grab_focus.call_deferred()

func _exit_tree() -> void:
    # External teardown must not leave a live host disabled.
    if not _done:
        _done = true
        _restore_host()
