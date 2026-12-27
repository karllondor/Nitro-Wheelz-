extends RefCounted
## Player-track SAVE / SAVE AS / RENAME / DELETE confirmation (boot My Tracks, node editor, terrain builder).
## v0.1.52 (issue #65): a portrait-readable in-scene card (mobile_modal.gd) instead of the native ConfirmationDialog
## that opened as a tiny window on phones. Same call, same protection: the callback runs the guarded store operation
## and returns an error to keep the card open with that error; CANCEL never touches files.
const MODAL = preload("res://scripts/ui/mobile_modal.gd")

static func show(parent: Node, title: String, message: String, action: String,
        callback: Callable, initial_name: Variant = null) -> NitroMobileModal:
    return MODAL.open(parent,"Track file dialog",title,message,action,callback,initial_name)


const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const WORK = preload("res://scripts/ui/v2/creative/workspace.gd")

class EditorList extends CanvasLayer:
    var last_focus: Control
    var previous_focus_hidden := true
    var focus_modes: Dictionary = {}

    func cancel() -> void:
        if is_queued_for_deletion():
            return
        hide()
        for control in focus_modes:
            if is_instance_valid(control):
                control.focus_mode = focus_modes[control]
        if is_instance_valid(last_focus):
            last_focus.grab_focus(previous_focus_hidden)
        queue_free()

    func _unhandled_input(event: InputEvent) -> void:
        if event.is_action_pressed("ui_cancel"):
            get_viewport().set_input_as_handled()
            cancel()

static func editor_list(parent: Node, workspace: Control, heading: String, message: String,
        choices: Array = []) -> EditorList:
    var layout := WORK.editor_layout(parent.get_viewport())
    var safe := WORK.edit_bounds(layout)
    var dialog := EditorList.new()
    dialog.name = "Editor list dialog"
    dialog.layer = 108
    dialog.add_to_group("nitro_modal")
    dialog.last_focus = parent.get_viewport().gui_get_focus_owner()
    dialog.previous_focus_hidden = dialog.last_focus == null or not dialog.last_focus.has_focus(true)
    for control in workspace.find_children("*", "Button", true, false):
        dialog.focus_modes[control] = control.focus_mode
        control.focus_mode = Control.FOCUS_NONE
    parent.add_child(dialog)
    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.76)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    shade.theme = WORK.editor_theme(layout)
    dialog.add_child(shade)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var card := UI.card(heading, layout, "", "NWModal", "Editor dialog")
    var width := minf(safe.size.x * 0.93, 670.0 * float(layout.u))
    WORK.place(shade, card, Rect2(safe.get_center().x - width * 0.5, safe.position.y + safe.size.y * 0.08,
        width, safe.size.y * 0.84))
    var body := UI.body(card)
    var scroll := NitroTouchScroll.new()
    scroll.name = "Editor dialog scroll"
    scroll.unit = layout.u
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_child(scroll)
    var list := UI.vbox(float(layout.gap))
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(list)
    list.add_child(UI.label(message, "NWBody", true))
    for choice in choices:
        var action: Callable = choice[1]
        var row := UI.button(choice[0], func():
            dialog.cancel()
            action.call_deferred(), layout)
        row.clip_text = true
        list.add_child(row)
    var close := UI.button("CLOSE", dialog.cancel, layout)
    body.add_child(close)
    close.grab_focus(dialog.previous_focus_hidden)
    return dialog
