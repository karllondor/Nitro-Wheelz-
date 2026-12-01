extends RefCounted
## Small native component constructors; reusable without gameplay dependencies.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const TH = preload("res://scripts/ui/v2/nw_theme.gd")
const ICONS = preload("res://scripts/ui/ui_icons.gd")

static func label(caption: String, variant: StringName = &"", wrap: bool = true) -> Label:
    var l := Label.new()
    l.text = caption
    if not variant.is_empty():
        l.theme_type_variation = variant
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if wrap:
        l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    else:
        l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l

static func button(caption: String, role: String = "default", icon_name: String = "",
        disabled_reason: String = "") -> Button:
    var b := Button.new()
    b.text = caption
    b.focus_mode = Control.FOCUS_ALL
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
    if role == "primary":
        b.theme_type_variation = TH.PRIMARY
    elif role == "danger":
        b.theme_type_variation = TH.DANGER
    if not icon_name.is_empty():
        b.set_meta("nw_icon",icon_name)
    b.disabled = not disabled_reason.is_empty()
    b.tooltip_text = disabled_reason
    return b

static func card(parent: Control, title: String) -> VBoxContainer:
    var p := PanelContainer.new()
    p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    p.size_flags_vertical = Control.SIZE_EXPAND_FILL
    parent.add_child(p)
    var stack := VBoxContainer.new()
    p.add_child(stack)
    var header := HBoxContainer.new()
    stack.add_child(header)
    var marker := ColorRect.new()
    marker.color = T.BRAND
    marker.custom_minimum_size = Vector2(4,0)
    marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
    header.add_child(marker)
    header.add_child(label(title,TH.SECTION))
    return stack

static func fit_action(c: Control, metrics: Dictionary) -> void:
    c.custom_minimum_size.y = float(metrics["row"])
    if c is Button and c.has_meta("nw_icon"):
        ICONS.apply(c as Button,str(c.get_meta("nw_icon")),18.0*float(metrics["unit"]),float(metrics["stretch"]))

## Native arrow movement uses Godot's geometry; explicit Tab/Shift+Tab order.
## Skip disabled controls; call after adding controls to scene tree.
static func tab_order(controls: Array[Control]) -> void:
    var active: Array[Control] = []
    for c in controls:
        if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree() and c.focus_mode != Control.FOCUS_NONE:
            if c is BaseButton and (c as BaseButton).disabled:
                continue
            active.append(c)
    for i in range(active.size()):
        active[i].focus_previous = active[i].get_path_to(active[(i-1+active.size())%active.size()])
        active[i].focus_next = active[i].get_path_to(active[(i+1)%active.size()])

## Local panel animation only, no changed hit areas or per-frame processing.
## Caller can cancel the previous tween before reusing this component.
static func reveal(panel: Control, reduced_motion: bool = false) -> Tween:
    if reduced_motion:
        panel.modulate.a = 1.0
        return null
    panel.modulate.a = 0.6
    var tween := panel.create_tween()
    tween.tween_property(panel,"modulate:a",1.0,T.TRANSITION_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    return tween
