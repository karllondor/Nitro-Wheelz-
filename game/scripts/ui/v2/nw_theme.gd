extends RefCounted
class_name NWTheme
## ONE shared native Theme for the UI/UX 2.0 menus (v0.1.65 Task 01). Every screen asks build(u, mobile) for the
## theme of its layout scale; variations name the components (theme_type_variation):
##   Button:         (default graphite) | NWPrimary (orange action) | NWNav (angled nav tile) | NWNavPrimary (DRIFT NOW)
##                   | NWSelected (orange selection) | NWGhost (quiet secondary) | NWDanger | NWChip (header profile)
##                   | NWTab | NWTabOn | NWCardButton (whole-card hit area) | NWSwatch
##   PanelContainer: (default panel) | NWCard (angled card) | NWGlass (translucent over art) | NWBar (header strip)
##                   | NWInset (recessed well) | NWModal
##   Label:          NWTitle | NWSection | NWData | NWDataGold | NWDataOrange | NWBody | NWMuted | NWCaps | NWKicker
##                   | NWError | NWSmall   (label and button variation names never collide: a Label draws "normal")
## Focus (white 3-unit ring) is drawn separately from the selected state (orange edge + fill), as the tokens require.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")

## Built per screen (cheap: a few dozen StyleBoxFlat); deliberately not cached in a static, which would keep fonts
## alive past engine shutdown.
static func build(u: float, mobile: bool) -> Theme:
    var th := Theme.new()
    var type_k: float = 1.0 if not mobile else 1.35
    th.default_font = T.FONT_SEMI
    th.default_font_size = roundi(T.BODY * u * type_k)
    # ---------------------------------------------------------- buttons
    var bh: float = (T.DESKTOP_ROW if not mobile else T.MOBILE_TARGET) * u
    _button(th, "Button", u, T.FACE, T.EDGE, T.TEXT, T.BUTTON * u * type_k, 0.0)
    _button(th, "NWNav", u, Color(T.FACE, 0.86), Color(T.EDGE, 0.85), T.TEXT, (T.DATA if not mobile else 30.0) * u, T.SKEW)
    _button(th, "NWNavPrimary", u, Color("#E46F00"), Color("#FFB45E"), T.TEXT, (30.0 if not mobile else 40.0) * u, T.SKEW, true)
    _button(th, "NWPrimary", u, Color("#E46F00"), Color("#FFB45E"), T.TEXT, T.BUTTON * u * type_k * 1.1, T.SKEW * 0.6, true)
    _button(th, "NWSelected", u, T.ACTION_FILL, T.ACTION, T.TEXT, T.BUTTON * u * type_k, 0.0)
    _button(th, "NWGhost", u, Color(T.CARBON, 0.55), Color(T.BORDER, 0.9), T.MUTED, T.LABEL * u * type_k * 1.1, 0.0)
    _button(th, "NWDanger", u, Color("#2A1518"), T.DANGER, Color("#FF9C9C"), T.BUTTON * u * type_k, 0.0)
    _button(th, "NWChip", u, Color(T.PANEL, 0.0), Color(T.BORDER, 0.0), T.TEXT, T.BODY * u * type_k, 0.0)
    _button(th, "NWTab", u, Color(T.FACE, 0.7), Color(T.EDGE, 0.6), T.MUTED, T.LABEL * u * type_k * 1.15, T.SKEW * 0.8)
    _button(th, "NWTabOn", u, Color("#E46F00"), Color("#FFB45E"), T.TEXT, T.LABEL * u * type_k * 1.15, T.SKEW * 0.8, true)
    _button(th, "NWCardButton", u, Color(T.PANEL, 0.92), Color(T.BORDER, 0.9), T.TEXT, T.BODY * u * type_k, T.SKEW * 0.35)
    _button(th, "NWCardSelected", u, Color(T.ACTION_FILL, 0.92), T.ACTION, T.TEXT, T.BODY * u * type_k, T.SKEW * 0.35)
    th.set_constant("h_separation", "Button", roundi(12.0 * u))
    th.set_constant("icon_max_width", "Button", roundi((22.0 if not mobile else 30.0) * u))
    for v in ["NWNav", "NWNavPrimary"]:
        th.set_constant("icon_max_width", v, roundi((34.0 if not mobile else 46.0) * u))
        th.set_constant("h_separation", v, roundi(34.0 * u))
    th.set_type_variation("NWNav", "Button")
    for v in ["NWNavPrimary", "NWPrimary", "NWSelected", "NWGhost", "NWDanger", "NWChip", "NWTab", "NWTabOn",
            "NWCardButton", "NWCardSelected"]:
        th.set_type_variation(v, "Button")
    th.set_font("font", "Button", T.FONT_BOLD)
    th.set_font("font", "OptionButton", T.FONT_BOLD)
    _button(th, "OptionButton", u, T.FACE, T.EDGE, T.TEXT, T.BODY * u * type_k, 0.0)
    _button(th, "CheckButton", u, Color(T.FACE, 0.0), Color(T.EDGE, 0.0), T.TEXT, T.BODY * u * type_k, 0.0)
    th.set_font("font", "CheckButton", T.FONT_BOLD)
    # ---------------------------------------------------------- panels
    th.set_stylebox("panel", "PanelContainer", _panel(u, Color(T.PANEL, 0.94), Color(T.BORDER, 0.75), T.RADIUS_PANEL, 0.0, 16.0))
    th.set_stylebox("panel", "NWCard", _panel(u, Color(T.PANEL, 0.90), Color(T.BORDER, 0.8), 8.0, T.SKEW * 0.35, 14.0))
    th.set_stylebox("panel", "NWGlass", _panel(u, Color(T.CARBON, 0.72), Color(T.BORDER, 0.55), T.RADIUS_PANEL, 0.0, 16.0))
    th.set_stylebox("panel", "NWBar", _panel(u, Color(T.CARBON, 0.0), Color(T.BORDER, 0.0), 0.0, 0.0, 0.0))
    th.set_stylebox("panel", "NWInset", _panel(u, Color("#0B0D14", 0.9), Color(T.BORDER, 0.45), 8.0, 0.0, 10.0))
    var modal := _panel(u, Color(T.PANEL, 0.98), Color(T.BRAND, 0.9), T.RADIUS_PANEL, 0.0, 24.0)
    modal.border_width_top = maxi(2, roundi(3.0 * u))
    modal.shadow_color = Color(0, 0, 0, 0.55)
    modal.shadow_size = roundi(24.0 * u)
    th.set_stylebox("panel", "NWModal", modal)
    for v in ["NWCard", "NWGlass", "NWBar", "NWInset", "NWModal"]:
        th.set_type_variation(v, "PanelContainer")
    th.set_stylebox("panel", "Panel", _panel(u, Color(T.PANEL, 0.94), Color(T.BORDER, 0.75), T.RADIUS_PANEL, 0.0, 0.0))
    # ---------------------------------------------------------- labels
    th.set_color("font_color", "Label", T.TEXT)
    th.set_font("font", "Label", T.FONT_SEMI)
    th.set_font_size("font_size", "Label", roundi(T.BODY * u * type_k))
    _label(th, "NWTitle", T.FONT_BOLD, T.TITLE * u * type_k, T.TEXT)
    _label(th, "NWSection", T.FONT_BOLD, T.SECTION * u * type_k, T.TEXT)
    _label(th, "NWData", T.FONT_BOLD, T.DATA * u * type_k, T.TEXT)
    _label(th, "NWDataGold", T.FONT_BOLD, T.DATA * u * type_k, T.REWARD)
    _label(th, "NWDataOrange", T.FONT_BOLD, T.DATA * u * type_k, T.ACTION_HOT)
    _label(th, "NWBody", T.FONT_SEMI, T.BODY * u * type_k, T.TEXT)
    _label(th, "NWMuted", T.FONT_SEMI, T.BODY * u * type_k, T.MUTED)
    _label(th, "NWCaps", T.FONT_BOLD, T.LABEL * u * type_k, T.MUTED)
    _label(th, "NWKicker", T.FONT_BOLD, T.LABEL * u * type_k, T.ACTION_HOT)
    _label(th, "NWError", T.FONT_BOLD, T.LABEL * u * type_k, Color("#FF9C9C"))
    _label(th, "NWSmall", T.FONT_SEMI, T.MIN_SECONDARY * u * type_k, T.MUTED)
    # ---------------------------------------------------------- inputs / scroll / slider
    var le := _panel(u, Color("#0B0D14"), T.EDGE, T.RADIUS_CONTROL, 0.0, 14.0)
    le.content_margin_top = 6.0 * u
    le.content_margin_bottom = 6.0 * u
    th.set_stylebox("normal", "LineEdit", le)
    var lef: StyleBoxFlat = le.duplicate()
    lef.border_color = T.FOCUS
    lef.set_border_width_all(maxi(2, roundi(T.FOCUS_W * u * 0.8)))
    th.set_stylebox("focus", "LineEdit", lef)
    th.set_stylebox("read_only", "LineEdit", le)
    th.set_font("font", "LineEdit", T.FONT_BOLD)
    th.set_font_size("font_size", "LineEdit", roundi(T.DATA * u * type_k))
    th.set_color("font_color", "LineEdit", T.TEXT)
    th.set_color("font_placeholder_color", "LineEdit", T.DISABLED)
    th.set_color("caret_color", "LineEdit", T.ACTION)
    th.set_color("selection_color", "LineEdit", Color(T.BRAND, 0.6))
    var grab := StyleBoxFlat.new()
    grab.bg_color = Color(T.MUTED, 0.55)
    grab.set_corner_radius_all(roundi(4.0 * u))
    var grab_hi: StyleBoxFlat = grab.duplicate()
    grab_hi.bg_color = T.ACTION
    var track := StyleBoxFlat.new()
    track.bg_color = Color(T.CARBON, 0.4)
    track.set_corner_radius_all(roundi(4.0 * u))
    var bar_w: float = (6.0 if not mobile else 8.0) * u
    for sb in ["VScrollBar", "HScrollBar"]:
        var t2: StyleBoxFlat = track.duplicate()
        t2.content_margin_left = bar_w * 0.5
        t2.content_margin_right = bar_w * 0.5
        t2.content_margin_top = bar_w * 0.5
        t2.content_margin_bottom = bar_w * 0.5
        th.set_stylebox("scroll", sb, t2)
        th.set_stylebox("grabber", sb, grab)
        th.set_stylebox("grabber_highlight", sb, grab_hi)
        th.set_stylebox("grabber_pressed", sb, grab_hi)
    var sl := StyleBoxFlat.new()
    sl.bg_color = T.GRAPHITE
    sl.set_corner_radius_all(roundi(4.0 * u))
    sl.content_margin_top = 4.0 * u
    sl.content_margin_bottom = 4.0 * u
    var sla: StyleBoxFlat = sl.duplicate()
    sla.bg_color = T.ACTION
    th.set_stylebox("slider", "HSlider", sl)
    th.set_stylebox("grabber_area", "HSlider", sla)
    th.set_stylebox("grabber_area_highlight", "HSlider", sla)
    var slf := StyleBoxFlat.new()
    slf.draw_center = false
    slf.border_color = T.FOCUS
    slf.set_border_width_all(maxi(2, roundi(2.0 * u)))
    slf.set_corner_radius_all(roundi(6.0 * u))
    slf.set_expand_margin_all(6.0 * u)
    th.set_stylebox("focus", "HSlider", slf)
    var tip := _panel(u, Color(T.CARBON, 0.96), T.BORDER, 6.0, 0.0, 10.0)
    th.set_stylebox("panel", "TooltipPanel", tip)
    th.set_color("font_color", "TooltipLabel", T.TEXT)
    th.set_font_size("font_size", "TooltipLabel", roundi(T.LABEL * u * type_k))
    return th

## A button family: normal / hover / pressed / focus / disabled styleboxes and font colours.
static func _button(th: Theme, type: String, u: float, fill: Color, edge: Color, font: Color, size: float, skew: float,
        glow: bool = false) -> void:
    var pad_x: float = 16.0 * u
    var normal := _box(u, fill, edge, T.BORDER_W, skew, pad_x)
    if glow:
        normal.bg_color = fill
        normal.border_width_bottom = maxi(2, roundi(3.0 * u))
        normal.border_color = edge
        normal.shadow_color = Color(T.ACTION, 0.32)
        normal.shadow_size = roundi(10.0 * u)
    var hover: StyleBoxFlat = normal.duplicate()
    hover.bg_color = fill.lightened(0.10)
    hover.border_color = edge.lightened(0.25) if edge.a > 0.0 else Color(T.EDGE, 0.6)
    var pressed: StyleBoxFlat = normal.duplicate()
    # darker face, but keep caption contrast (white on the pressed orange stays readable for people and OCR checks)
    pressed.bg_color = fill.darkened(0.12)
    # pressed face sinks 2 units; the hit rectangle does not move
    pressed.content_margin_top = normal.content_margin_top + 2.0 * u
    pressed.content_margin_bottom = maxf(0.0, normal.content_margin_bottom - 2.0 * u)
    var disabled := _box(u, T.DISABLED_FILL, T.DISABLED_EDGE, T.BORDER_W, skew, pad_x)
    var focus := StyleBoxFlat.new()
    focus.draw_center = false
    focus.border_color = T.FOCUS
    focus.set_border_width_all(maxi(2, roundi(T.FOCUS_W * u)))
    focus.set_corner_radius_all(roundi(T.RADIUS_CONTROL * u))
    focus.skew = Vector2(skew, 0.0)
    focus.set_expand_margin_all(3.0 * u)
    th.set_stylebox("normal", type, normal)
    th.set_stylebox("hover", type, hover)
    th.set_stylebox("pressed", type, pressed)
    th.set_stylebox("hover_pressed", type, pressed)
    th.set_stylebox("disabled", type, disabled)
    th.set_stylebox("focus", type, focus)
    th.set_color("font_color", type, font)
    th.set_color("font_hover_color", type, T.TEXT)
    th.set_color("font_pressed_color", type, T.TEXT)
    th.set_color("font_hover_pressed_color", type, T.TEXT)
    th.set_color("font_focus_color", type, T.TEXT if font != T.MUTED else font.lightened(0.3))
    th.set_color("font_disabled_color", type, T.DISABLED)
    th.set_color("icon_normal_color", type, font)
    th.set_color("icon_hover_color", type, T.TEXT)
    th.set_color("icon_pressed_color", type, T.TEXT)
    th.set_color("icon_focus_color", type, T.TEXT)
    th.set_color("icon_disabled_color", type, Color(T.DISABLED, 0.7))
    th.set_font("font", type, T.FONT_BOLD)
    th.set_font_size("font_size", type, roundi(size))

static func _box(u: float, fill: Color, edge: Color, width: float, skew: float, pad_x: float) -> StyleBoxFlat:
    var b := StyleBoxFlat.new()
    b.bg_color = fill
    b.border_color = edge
    b.set_border_width_all(maxi(1, roundi(width * maxf(u, 1.0))))
    b.set_corner_radius_all(roundi(T.RADIUS_CONTROL * u))
    b.skew = Vector2(skew, 0.0)
    b.content_margin_left = pad_x
    b.content_margin_right = pad_x
    b.content_margin_top = 6.0 * u
    b.content_margin_bottom = 6.0 * u
    b.anti_aliasing = true
    return b

static func _panel(u: float, fill: Color, edge: Color, radius: float, skew: float, pad: float) -> StyleBoxFlat:
    var b := StyleBoxFlat.new()
    b.bg_color = fill
    b.border_color = edge
    b.set_border_width_all(maxi(1, roundi(T.BORDER_W * maxf(u, 1.0))) if edge.a > 0.0 else 0)
    b.set_corner_radius_all(roundi(radius * u))
    b.skew = Vector2(skew, 0.0)
    b.set_content_margin_all(pad * u)
    return b

static func _label(th: Theme, v: String, font: Font, size: float, colour: Color) -> void:
    th.set_type_variation(v, "Label")
    th.set_font("font", v, font)
    th.set_font_size("font_size", v, roundi(size))
    th.set_color("font_color", v, colour)
