extends RefCounted

const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")

static func bounds(layout: Dictionary) -> Rect2:
    return Rect2(Vector2(layout.margin_l, layout.margin_t),
        Vector2(layout.size.x - layout.margin_l - layout.margin_r,
            layout.size.y - layout.margin_t - layout.margin_b))

static func place(parent: Control, control: Control, rect: Rect2) -> void:
    parent.add_child(control)
    control.position = rect.position
    control.size = rect.size

static func plate(parent: Control, rect: Rect2, layout: Dictionary, accent: Color = T.BRAND) -> void:
    var panel := Panel.new()
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var box := StyleBoxFlat.new()
    box.bg_color = T.PANEL
    box.border_color = T.BORDER
    box.set_border_width_all(1)
    box.set_corner_radius_all(roundi(5.0 * float(layout.u)))
    panel.add_theme_stylebox_override("panel", box)
    place(parent, panel, rect)
    var line := ColorRect.new()
    line.color = accent
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    place(parent, line, Rect2(rect.position + Vector2(8, 0) * float(layout.u), Vector2(44, 2) * float(layout.u)))

static func title(parent: Control, rect: Rect2, layout: Dictionary, text: String, subtitle: String = "") -> void:
    var labels := UI.vbox(0.0)
    var heading := UI.label(text, "NWSection")
    heading.clip_text = true
    labels.add_child(heading)
    if subtitle != "":
        labels.add_child(UI.label(subtitle, "NWSmall"))
    place(parent, labels, rect)

static func button(parent: Control, rect: Rect2, layout: Dictionary, caption: String, action: Callable,
        name_override: String = "", variation: String = "") -> Button:
    var control: Button = UI.button(caption, action, layout, variation, "", name_override)
    control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    control.clip_text = true
    control.add_theme_font_size_override("font_size", roundi((19.0 if layout.mobile else 16.0) * float(layout.u)))
    place(parent, control, rect)
    return control

static func cell(row: Rect2, gap: float, count: int, index: int) -> Rect2:
    var width: float = (row.size.x - gap * (count - 1)) / count
    return Rect2(row.position + Vector2((width + gap) * index, 0.0), Vector2(width, row.size.y))

## Use the shared compact face for the existing editor grid.
static func editor_theme(layout: Dictionary) -> Theme:
    return NWTheme.build(layout.u, layout.mobile, true)

static func edit_bounds(layout: Dictionary) -> Rect2:
    var safe: Vector4 = layout.safe
    return Rect2(Vector2(safe.x, safe.y), layout.size - Vector2(safe.x + safe.z, safe.y + safe.w))

## Keep the shell flush with the window; safe insets only constrain interactive content.
static func editor_layout(vp: Viewport) -> Dictionary:
    var layout := T.layout(vp)
    layout.target = (T.MOBILE_TARGET if layout.mobile else 48.0) * layout.u
    return layout

static func dock(parent: Control, content: Rect2, layout: Dictionary, top: bool) -> void:
    var face := content
    if layout.mobile:
        face.position.x = 0
        face.end.x = layout.size.x
        if top:
            var bottom := face.end.y
            face.position.y = 0
            face.end.y = bottom
        else:
            face.end.y = layout.size.y
    plate(parent, face, layout)

static func tool_icon(control: Button, icon_name: String, caption: String, layout: Dictionary) -> void:
    control.text = ""
    control.icon = NitroUiIcons.texture(icon_name, 26.0 * float(layout.u), float(layout.z))
    control.expand_icon = true
    control.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    control.add_theme_constant_override("icon_max_width", roundi(26 * float(layout.u)))
    control.tooltip_text = caption
    control.accessibility_name = caption


## Symmetric edge cells keep both labels centered in the safe area.
static func editor_header(parent: Control, rect: Rect2, layout: Dictionary, title_text: String,
        back: Callable, help: Callable) -> Dictionary:
    dock(parent, rect, layout, true)
    var u: float = layout.u
    var wing := minf(116.0 * u, rect.size.x * 0.23)
    var back_button := button(parent, Rect2(rect.position, Vector2(wing, rect.size.y)),
        layout, "BACK", back, "BACK")
    var help_button := button(parent, Rect2(Vector2(rect.end.x - wing, rect.position.y), Vector2(wing, rect.size.y)),
        layout, "HELP", help, "HELP")
    NitroUiIcons.apply(back_button, "back", 20.0 * u, layout.z)
    NitroUiIcons.apply(help_button, "help", 20.0 * u, layout.z)
    var labels := UI.vbox(0.0, "Editor heading")
    labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
    labels.alignment = BoxContainer.ALIGNMENT_CENTER
    var heading := UI.label(title_text, "NWSection", false, HORIZONTAL_ALIGNMENT_CENTER)
    heading.name = "Editor title"
    heading.add_theme_font_size_override("font_size", roundi(25.0 * u))
    var name_label := UI.label("", "NWSmall", false, HORIZONTAL_ALIGNMENT_CENTER)
    name_label.name = "Saved track name"
    for label in [heading, name_label]:
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.clip_text = true
        label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        labels.add_child(label)
    place(parent, labels, rect.grow_individual(-wing, 0, -wing, 0))
    return {"title": heading, "name": name_label, "back": back_button, "help": help_button}

static func editor_bottom(bounds: Rect2, layout: Dictionary) -> float:
    return bounds.end.y - 10.0 * float(layout.u)
