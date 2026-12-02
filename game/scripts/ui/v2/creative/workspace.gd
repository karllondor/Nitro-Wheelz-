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

## Editor buttons have the same palette as the menus and a rectangular tool face.
static func editor_theme(layout: Dictionary) -> Theme:
    var result := NWTheme.build(layout.u, layout.mobile)
    for type in ["Button", "NWSelected", "NWPrimary"]:
        for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
            var face := result.get_stylebox(state, type) as NWSlantBox
            face.slant = 0.0
            face.corner_radius = 4.0 * layout.u
            face.content_margin_left = 5.0 * layout.u
            face.content_margin_right = 5.0 * layout.u
    return result

static func toolbar(bounds_rect: Rect2, layout: Dictionary, bottom: float) -> Rect2:
    var width := minf(bounds_rect.size.x, (1080.0 if layout.mobile else 850.0) * layout.u)
    return Rect2(bounds_rect.get_center().x - width * 0.5, bottom - layout.target, width, layout.target)
