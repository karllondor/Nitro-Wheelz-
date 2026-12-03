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
## Native focus visibility and selection are independent. All button variations use the same face factory.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const SLANT = preload("res://scripts/ui/v2/nw_slant_box.gd")

## Built per screen (cheap: a few dozen StyleBoxFlat); deliberately not cached in a static, which would keep fonts
## alive past engine shutdown.
const PRIMARY_LABELS := ["DRIFT NOW", "DRIFT", "RESUME"]
const STATES := ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]

static func build(u: float, mobile: bool, compact: bool = false) -> Theme:
    var th := Theme.new()
    var type_k: float = 1.0 if not mobile else 1.35
    th.default_font = T.FONT_SEMI
    th.default_font_size = roundi(T.BODY * u * type_k)
    # ---------------------------------------------------------- buttons
    # Button faces stay inside their Control rect and use the same opacity in every menu.
    var row_h: float = (T.DESKTOP_ROW if not mobile else T.MOBILE_TARGET) * u
    var nav_h: float = (58.0 if not mobile else 88.0) * u
    var hero_h: float = (76.0 if not mobile else 120.0) * u
    var card_h: float = (176.0 if not mobile else 150.0) * u
    _button(th, "Button", u, "plain", T.TEXT, T.BUTTON * u * type_k, T.LEAN, row_h)
    _button(th, "NWNav", u, "nav", T.TEXT, (T.DATA if not mobile else 34.0) * u, T.LEAN_NAV, nav_h)
    _button(th, "NWNavPrimary", u, "primary", T.TEXT, (30.0 if not mobile else 49.0) * u, T.LEAN_NAV, hero_h, 1)
    # DRIFT NOW: a wider word space (0.35 em) keeps the two words apart for the exported-build OCR check
    # (tools/qa_platform_runtime.py); with the tight bold-italic default it read "DRIFTNOW" or nothing at 1280x720
    var hero_font := FontVariation.new()
    hero_font.base_font = T.FONT_BOLD
    hero_font.spacing_space = roundi(0.35 * float(th.get_font_size("font_size", "NWNavPrimary")))
    th.set_font("font", "NWNavPrimary", hero_font)
    _button(th, "NWPrimary", u, "primary", T.TEXT, T.BUTTON * u * type_k, T.LEAN, row_h)
    _button(th, "NWSelected", u, "selected", T.TEXT, T.BUTTON * u * type_k, T.LEAN, row_h)
    _button(th, "NWGhost", u, "plain", T.TEXT, T.LABEL * u * type_k * 1.1, T.LEAN, row_h)
    _button(th, "NWDanger", u, "danger", Color("#FF9999"), T.BUTTON * u * type_k, T.LEAN, row_h)
    _button(th, "NWChip", u, "plain", T.TEXT, T.BODY * u * type_k, T.LEAN, row_h)
    _button(th, "NWTab", u, "plain", T.TEXT, T.LABEL * u * type_k * 1.15, T.LEAN, row_h)
    _button(th, "NWTabOn", u, "selected", T.TEXT, T.LABEL * u * type_k * 1.15, T.LEAN, row_h)
    # segmented pickers (time of day, vehicle lights: 3-4 toggles in one narrow row): same faces and states, a gentler
    # lean and tighter side padding so the row fits the pause side column at 800 x 600
    _button(th, "NWSegment", u, "plain", T.TEXT, T.BUTTON * u * type_k, T.LEAN_CARD, row_h)
    _button(th, "NWSegmentOn", u, "selected", T.TEXT, T.BUTTON * u * type_k, T.LEAN_CARD, row_h)
    for seg in ["NWSegment", "NWSegmentOn"]:
        # hover_pressed shares the pressed box: narrowed once through "pressed"
        for st in ["normal", "hover", "pressed", "disabled", "focus"]:
            if th.has_stylebox(st, seg):
                var sb: StyleBox = th.get_stylebox(st, seg)
                sb.content_margin_left = maxf(sb.content_margin_left - 10.0 * u, 0.0)
                sb.content_margin_right = maxf(sb.content_margin_right - 10.0 * u, 0.0)
    _button(th, "NWCardButton", u, "card", T.TEXT, T.BODY * u * type_k, T.LEAN_CARD, card_h)
    _button(th, "NWCardSelected", u, "card_on", T.TEXT, T.BODY * u * type_k, T.LEAN_CARD, card_h)
    th.set_constant("h_separation", "Button", roundi(12.0 * u))
    th.set_constant("icon_max_width", "Button", roundi((22.0 if not mobile else 30.0) * u))
    for v in ["NWNav", "NWNavPrimary"]:
        var icon_size: float = 34.0 if not mobile else (62.0 if v == "NWNavPrimary" else 54.0)
        th.set_constant("icon_max_width", v, roundi(icon_size * u))
        th.set_constant("h_separation", v, roundi(34.0 * u))
    th.set_type_variation("NWNav", "Button")
    for v in ["NWNavPrimary", "NWPrimary", "NWSelected", "NWGhost", "NWDanger", "NWChip", "NWTab", "NWTabOn", "NWSegment", "NWSegmentOn",
            "NWCardButton", "NWCardSelected"]:
        th.set_type_variation(v, "Button")
    th.set_font("font", "Button", T.FONT_BOLD)
    th.set_font("font", "OptionButton", T.FONT_BOLD)
    _button(th, "OptionButton", u, "plain", T.TEXT, T.BODY * u * type_k, T.LEAN, row_h)
    _button(th, "CheckButton", u, "plain", T.TEXT, T.BODY * u * type_k, T.LEAN, row_h)
    _button(th, "CheckBox", u, "plain", T.TEXT, T.BODY * u * type_k, T.LEAN, row_h)
    th.set_icon("arrow", "OptionButton", NitroUiIcons.texture("chevron-down", 18.0 * u))
    th.set_constant("arrow_margin", "OptionButton", roundi(13.0 * u))
    if compact:
        for type in ["Button", "NWSelected", "NWDanger", "CheckBox"]:
            for state in STATES:
                compact_face(th.get_stylebox(state, type) as SLANT, u)
    # ---------------------------------------------------------- panels
    th.set_stylebox("panel", "PanelContainer", _panel(u, Color(T.PANEL, 0.94), Color(T.BORDER, 0.75), T.RADIUS_PANEL, 0.0, 16.0))
    th.set_stylebox("panel", "NWCard", card_box(u, false))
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
    var menu: StyleBoxFlat = th.get_stylebox("panel", "NWInset").duplicate()
    menu.bg_color = Color("#191B28")
    th.set_stylebox("panel", "PopupMenu", menu)
    var hover: StyleBoxFlat = menu.duplicate()
    hover.bg_color = T.GRAPHITE.lightened(0.10)
    hover.set_border_width_all(0)
    th.set_stylebox("hover", "PopupMenu", hover)
    th.set_color("font_color", "PopupMenu", T.TEXT)
    th.set_color("font_hover_color", "PopupMenu", T.TEXT)
    th.set_font("font", "PopupMenu", T.FONT_SEMI)
    # An unfilled popup row retains a single non-redundant current-value tick.
    var tick := NitroUiIcons.texture("check", 18.0 * u)
    var empty_icon := ImageTexture.create_from_image(Image.create_empty(tick.get_width(), tick.get_height(), false, Image.FORMAT_RGBA8))
    for icon_name in ["checked", "radio_checked", "checked_disabled", "radio_checked_disabled"]:
        th.set_icon(icon_name, "PopupMenu", tick)
    for icon_name in ["unchecked", "radio_unchecked", "unchecked_disabled", "radio_unchecked_disabled"]:
        th.set_icon(icon_name, "PopupMenu", empty_icon)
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

## Face colours of a button recipe: [top, mid, bottom, edge, edge_w (units), glow alpha, lip colour, sheen alpha].
static func recipe(kind: String, state: String) -> Dictionary:
    var r: Dictionary = {}
    match kind:
        "primary":
            r = {"top": T.PRIMARY_TOP, "mid": T.PRIMARY_MID, "bottom": T.PRIMARY_BOTTOM, "edge": T.SELECTED_EDGE, "w": 2.0,
                "glow": 0.0, "lip": T.SELECTED_ACCENT, "sheen": 0.12}
            if state == "hover":
                r.merge({"top": T.PRIMARY_HOVER_TOP, "mid": T.PRIMARY_HOVER_MID, "bottom": T.PRIMARY_HOVER_BOTTOM,
                    "lip": T.SELECTED_ACCENT.lightened(0.13)}, true)
            elif state == "pressed":
                r.merge({"top": T.PRIMARY_PRESSED_TOP, "mid": T.PRIMARY_PRESSED_MID, "bottom": T.PRIMARY_PRESSED_BOTTOM,
                    "sheen": 0.06}, true)
        "selected", "card_on":
            r = {"top": T.SELECTED_TOP, "mid": T.SELECTED_MID, "bottom": T.SELECTED_BOTTOM, "edge": T.SELECTED_EDGE, "w": 2.0,
                "glow": 0.0, "lip": T.SELECTED_ACCENT, "sheen": 0.10}
            if state == "hover":
                r.merge({"top": T.SELECTED_TOP.lightened(0.06), "lip": T.SELECTED_ACCENT.lightened(0.13)}, true)
            elif state == "pressed":
                r.merge({"top": T.SELECTED_BOTTOM, "mid": T.SELECTED_BOTTOM}, true)
        "nav":
            r = {"top": Color("#2E3445", 0.92), "mid": Color(T.FACE, 0.90), "bottom": Color("#191C26", 0.92),
                "edge": Color(T.EDGE, 0.85), "w": 1.0, "glow": 0.0, "lip": Color(T.BRAND, 0.55), "sheen": 0.10}
        _:
            r = {"top": Color("#2B323E"), "mid": Color("#212631"), "bottom": Color("#171A24"), "edge": T.EDGE, "w": 1.0,
                "glow": 0.0, "lip": Color.TRANSPARENT, "sheen": 0.10}
    if state == "hover" and kind not in ["primary", "selected", "card_on"]:
        r.merge({"top": (r.top as Color).lightened(0.10), "mid": (r.mid as Color).lightened(0.08),
            "edge": (r.edge as Color).lightened(0.17)}, true)
    elif state == "pressed" and kind not in ["primary", "selected", "card_on"]:
        r.merge({"top": r.mid, "mid": r.bottom, "bottom": (r.bottom as Color).darkened(0.10)}, true)
    elif state == "disabled":
        r = {"top": Color("#242833"), "mid": Color("#20232C"), "bottom": Color("#1B1D26"),
            "edge": T.DISABLED_EDGE, "w": 1.0, "glow": 0.0, "lip": Color.TRANSPARENT, "sheen": 0.0}
    for stop in ["top", "mid", "bottom"]:
        r[stop] = Color(r[stop], T.BUTTON_OPACITY)
    return r

## One face of a recipe. `lean` = horizontal run per px of height; `nominal_h` sizes the text margins for the lean.
## `wide`: 1 = the wider glow inset (standalone primary actions), 0 = the normal inset, -1 = by kind (primary only).
## Faces that share a row with an unselected twin (selected chips, the active tab) keep the normal inset, so selecting
## one never changes its height or nudges the row; their restrained glow lives in the normal inset.
static func face(u: float, kind: String, state: String, lean: float, nominal_h: float, wide: int = -1) -> SLANT:
    var r: Dictionary = recipe(kind, state)
    var b := SLANT.new()
    b.fill_top = r.top
    b.fill_mid = r.mid
    b.fill_bottom = r.bottom
    b.edge = r.edge
    b.edge_w = maxf(1.0, float(r.w) * maxf(u, 1.0)) if float(r.w) > 0.0 else 0.0
    b.lip = r.lip
    b.lip_w = maxf(2.0, 3.0 * u)
    b.sheen = Color(1, 1, 1, float(r.sheen))
    b.sheen_w = maxf(1.0, 1.2 * u)
    b.glow = Color(T.ACTION, float(r.glow))
    b.glow_w = T.GLOW * u
    b.slant = lean
    b.slant_max = (T.LEAN_MAX_CARD if kind.begins_with("card") else T.LEAN_MAX) * u
    b.corner_radius = (12.0 if wide == 1 else T.RADIUS_CONTROL) * u
    var glow_inset: bool = wide == 1
    b.inset = maxf(3.0, (T.INSET_GLOW if glow_inset else T.INSET) * u)
    var run: float = minf(lean * maxf(nominal_h - 2.0 * b.inset, 0.0), b.slant_max)
    var pad_x: float = (14.0 if lean > 0.0 else 12.0) * u
    # at mid height the lean has moved each side in by run / 2: text keeps pad_x clear of the slanted edges
    b.content_margin_left = b.inset + run * 0.55 + pad_x
    b.content_margin_right = b.inset + run * 0.5 + pad_x
    b.content_margin_top = b.inset + 4.0 * u
    b.content_margin_bottom = b.inset + 4.0 * u
    return b

## Dashed focus goes inside the face and leaves its role border visible.
static func focus_ring(u: float, normal: SLANT) -> SLANT:
    var f: SLANT = normal.duplicate()
    f.draw_face = false
    f.glow = Color(0, 0, 0, 0)
    f.lip = Color(0, 0, 0, 0)
    f.sheen = Color(0, 0, 0, 0)
    f.edge = T.BUTTON_FOCUS
    f.edge_w = maxf(2.0, 1.2 * u)
    f.dash_length = 4.0 * u
    f.dash_gap = 3.0 * u
    var inner := 3.0 * u
    f.vertical_inset = (normal.inset if normal.vertical_inset < 0.0 else normal.vertical_inset) + inner
    f.inset += inner
    return f

## A button family: normal / hover / pressed / focus / disabled styleboxes and font colours.
static func _button(th: Theme, type: String, u: float, kind: String, font: Color, size: float, lean: float,
        nominal_h: float, wide: int = -1) -> void:
    if kind in ["primary", "selected", "card_on"]:
        font = T.SELECTED_TEXT
    var normal: SLANT = face(u, kind, "normal", lean, nominal_h, wide)
    var hover: SLANT = face(u, kind, "hover", lean, nominal_h, wide)
    var pressed: SLANT = face(u, kind, "pressed", lean, nominal_h, wide)
    var disabled: SLANT = face(u, kind, "disabled", lean, nominal_h, wide)
    th.set_stylebox("normal", type, normal)
    th.set_stylebox("hover", type, hover)
    th.set_stylebox("pressed", type, pressed)
    th.set_stylebox("hover_pressed", type, pressed)
    th.set_stylebox("disabled", type, disabled)
    th.set_stylebox("focus", type, focus_ring(u, normal))
    th.set_color("font_color", type, font)
    th.set_color("font_hover_color", type, font)
    th.set_color("font_pressed_color", type, font)
    th.set_color("font_hover_pressed_color", type, font)
    th.set_color("font_focus_color", type, font)
    th.set_color("font_disabled_color", type, T.DISABLED)
    th.set_color("icon_normal_color", type, font)
    th.set_color("icon_hover_color", type, font)
    th.set_color("icon_pressed_color", type, font)
    th.set_color("icon_hover_pressed_color", type, font)
    th.set_color("icon_focus_color", type, font)
    th.set_color("icon_disabled_color", type, Color(T.DISABLED, 0.7))
    th.set_font("font", type, T.FONT_BOLD)
    th.set_font_size("font_size", type, roundi(size))

## Tight cells and compact visible faces retain the standard slant and rounded corners.
static func compact_face(box: SLANT, u: float, inset_y: float = -1.0, side_margin: float = 10.0) -> void:
    var focus := not box.draw_face
    box.inset = (5.0 if focus else 2.0) * u
    var y := 2.0 * u if inset_y < 0.0 else inset_y
    box.vertical_inset = y + (3.0 * u if focus else 0.0)
    box.slant = 0.10
    box.slant_max = 9.0 * u
    box.corner_radius = 6.0 * u
    box.content_margin_left = side_margin * u
    box.content_margin_right = side_margin * u
    box.content_margin_top = y
    box.content_margin_bottom = y

## Apply the same family to standalone legacy controls without replacing their containing theme.
static func style_button(button: Button, u: float, variation: String = "", font_size: int = 0,
        compact: bool = false) -> void:
    var kind := "plain"
    var foreground := T.TEXT
    match variation:
        "NWSelected": kind = "selected"
        "NWDanger":
            kind = "danger"
            foreground = Color("#FF9999")
    var local := Theme.new()
    _button(local, "Button", u, kind, foreground, font_size if font_size > 0 else 20.0 * u, T.LEAN, T.DESKTOP_ROW * u)
    for state in STATES:
        var box := local.get_stylebox(state, "Button") as SLANT
        if compact and state != "hover_pressed": # same resource as pressed
            compact_face(box, u)
        button.add_theme_stylebox_override(state, box)
    button.add_theme_font_override("font", T.FONT_BOLD)
    for colour in local.get_color_list("Button"):
        button.add_theme_color_override(colour, local.get_color(colour, "Button"))
    if font_size > 0:
        button.add_theme_font_size_override("font_size", font_size)

## Angular information card (chamfered corners, graphite gradient); `hot` = orange-edged highlight card.
static func card_box(u: float, hot: bool, pad: float = 14.0) -> SLANT:
    var b := SLANT.new()
    b.shape = SLANT.Shape.CHAMFER
    b.cut = 16.0 * u
    b.fill_top = Color(T.GRAPHITE, 0.90)
    b.fill_mid = Color(T.PANEL, 0.90)
    b.fill_bottom = Color("#13151E", 0.92)
    b.edge = Color(T.ACTION, 0.9) if hot else Color(T.BORDER, 0.8)
    b.edge_w = maxf(1.0, (2.0 if hot else 1.0) * maxf(u, 1.0))
    b.sheen = Color(1, 1, 1, 0.06)
    b.inset = maxf(2.0, 2.0 * u)
    b.set_content_margin_all(b.inset + pad * u)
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
