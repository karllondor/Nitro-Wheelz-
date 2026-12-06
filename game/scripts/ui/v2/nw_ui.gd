extends RefCounted
class_name NWUI
## UI/UX 2.0 reusable native components (v0.1.65 Task 01). Static factories that return ordinary Godot Controls styled
## by NWTheme variations; screens compose them with Containers. `L` is NWTokens.layout(viewport).
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const ICONS = preload("res://scripts/ui/ui_icons.gd")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")
const AVATAR = preload("res://scripts/ui/avatar.gd")
const AVATAR_CIRCLE = preload("res://scripts/ui/v2/avatar_circle.gdshader")
const HOME_DEVELOPER_ICON = preload("res://assets/ui/v2/developer-shortcut.svg")
const PROFILE = preload("res://scripts/player/driver_profile.gd")
const NAV = preload("res://scripts/ui/v2/nw_nav_button.gd")
const MAP = preload("res://scripts/ui/v2/nw_track_map.gd")
const SLANT = preload("res://scripts/ui/v2/nw_slant_box.gd")

static func label(text: String, variation: String = "", wrap: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
    var l := Label.new()
    l.text = text
    l.theme_type_variation = variation
    l.horizontal_alignment = align
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    if wrap:
        l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l

static func icon_px(L: Dictionary, k: float = 1.0) -> float:
    return (22.0 if not bool(L.mobile) else 30.0) * float(L.u) * k

static func icon_tex(name: String, px: float, L: Dictionary, colour: Color = Color.WHITE) -> Texture2D:
    return ICONS.texture(name, px, float(L.z), colour)

static func icon(name: String, L: Dictionary, k: float = 1.0, colour: Color = Color.WHITE) -> TextureRect:
    var px: float = icon_px(L, k)
    var r := TextureRect.new()
    r.name = "Icon " + name
    r.texture = ICONS.texture(name, px, float(L.z), colour)
    r.custom_minimum_size = Vector2(px, px)
    r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    r.mouse_filter = Control.MOUSE_FILTER_IGNORE
    r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    return r

## A themed Button. Variation "" = graphite; icon is a NitroUiIcons name.
static func button(text: String, cb: Callable, L: Dictionary, variation: String = "", icon_name: String = "",
        node_name: String = "") -> Button:
    var b := Button.new()
    b.text = text
    b.name = node_name if node_name != "" else text
    b.theme_type_variation = variation if variation != "NWPrimary" or NWTheme.PRIMARY_LABELS.has(text) else ""
    b.focus_mode = Control.FOCUS_ALL
    b.custom_minimum_size.y = float(L.target)
    # owner polish 2026-12-01: a caption is never cut; the button's minimum width includes its text
    b.clip_text = false
    if icon_name != "":
        b.icon = ICONS.texture(icon_name, icon_px(L), float(L.z))
        b.expand_icon = true
    if cb.is_valid():
        b.pressed.connect(cb)
    fit_caption(b)
    return b

## Set the actual value/category selected by the caller. Focus remains native and independent.
static func set_selected(control: Button, selected: bool, family: String = "") -> void:
    match family:
        "NWTab": control.theme_type_variation = "NWTabOn" if selected else "NWTab"
        "NWSegment": control.theme_type_variation = "NWSegmentOn" if selected else "NWSegment"
        "NWCardButton": control.theme_type_variation = "NWCardSelected" if selected else "NWCardButton"
        _: control.theme_type_variation = "NWSelected" if selected else ""

## A button whose icon is expanded does not count the icon in its minimum width: once in the tree (theme known), the
## minimum width grows to margins + icon + caption, so a caption is never cut (unless the caller wraps it instead).
static func fit_caption(b: Button) -> void:
    b.ready.connect(func() -> void:
        if not is_instance_valid(b) or b.clip_text or b.autowrap_mode != TextServer.AUTOWRAP_OFF or b.text == "":
            return
        var sb: StyleBox = b.get_theme_stylebox("normal")
        var w: float = 0.0
        for line in b.text.split("\n"):
            w = maxf(w, b.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x)
        if b.icon != null and b.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
            w += float(b.get_theme_constant("icon_max_width")) + float(b.get_theme_constant("h_separation"))
        w += sb.content_margin_left + sb.content_margin_right + 2.0
        b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, ceilf(w)), CONNECT_ONE_SHOT)

## Anchored content of a whole-card button kept inside its angled face (the theme's content margins of `variation`).
static func pad_to_face(c: Control, th: Theme, variation: String, u: float) -> void:
    var sb: StyleBox = th.get_stylebox("normal", variation) if th != null else null
    c.offset_left = sb.content_margin_left if sb != null else 22.0 * u
    c.offset_right = -(sb.content_margin_right if sb != null else 16.0 * u)
    c.offset_top = (sb.content_margin_top if sb != null else 8.0 * u) + 2.0 * u
    c.offset_bottom = -((sb.content_margin_bottom if sb != null else 8.0 * u) + 2.0 * u)

static func nav(text: String, icon_name: String, cb: Callable, L: Dictionary, primary: bool = false, node_name: String = "") -> Button:
    primary = primary and NWTheme.PRIMARY_LABELS.has(text)
    var b: Button = NAV.new(text, primary, float(L.u))
    b.name = node_name if node_name != "" else text
    if not icon_name.is_empty():
        b.icon = ICONS.texture(icon_name, icon_px(L, 1.5), float(L.z))
    var h: float = (58.0 if not bool(L.mobile) else 88.0) * float(L.u)
    if primary:
        h = (76.0 if not bool(L.mobile) else 120.0) * float(L.u)
    b.custom_minimum_size.y = h
    if cb.is_valid():
        b.pressed.connect(cb)
    return b

## Shrink the visible face independently of the native button's touch rectangle.
static func portrait_face(button: Button, L: Dictionary, height: float, font_size: float, source: Theme = null) -> void:
    var u: float = float(L.u)
    var inset_y: float = maxf(4.0 * u, (button.custom_minimum_size.y - height * u) * 0.5)
    var type: StringName = button.theme_type_variation
    if type.is_empty():
        type = button.get_class()
    for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
        var original: StyleBox = source.get_stylebox(state, type) if source != null else button.get_theme_stylebox(state)
        if not original is SLANT:
            continue
        var face: SLANT = original.duplicate()
        NWTheme.compact_face(face, u, inset_y, 16.0)
        button.add_theme_stylebox_override(state, face)
    button.add_theme_font_size_override("font_size", roundi(font_size * u))

static func panel(variation: String = "", node_name: String = "") -> PanelContainer:
    var p := PanelContainer.new()
    p.theme_type_variation = variation
    if node_name != "":
        p.name = node_name
    return p

static func vbox(sep: float, node_name: String = "") -> VBoxContainer:
    var b := VBoxContainer.new()
    b.add_theme_constant_override("separation", roundi(sep))
    if node_name != "":
        b.name = node_name
    return b

static func hbox(sep: float, node_name: String = "") -> HBoxContainer:
    var b := HBoxContainer.new()
    b.add_theme_constant_override("separation", roundi(sep))
    if node_name != "":
        b.name = node_name
    return b

static func spacer(vertical: bool = true) -> Control:
    var c := Control.new()
    c.mouse_filter = Control.MOUSE_FILTER_IGNORE
    if vertical:
        c.size_flags_vertical = Control.SIZE_EXPAND_FILL
    else:
        c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return c

## Screen / panel heading: orange slash, bold title, optional muted subtitle (reference "/ TRACK SELECT").
static func heading(title: String, subtitle: String, L: Dictionary, big: bool = true) -> HBoxContainer:
    var row := hbox(10.0 * float(L.u), "Heading " + title)
    var slash := label("/", "NWTitle" if big else "NWSection")
    slash.add_theme_color_override("font_color", T.ACTION)
    slash.vertical_alignment = VERTICAL_ALIGNMENT_TOP
    row.add_child(slash)
    var col := vbox(0.0)
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var t := label(title, "NWTitle" if big else "NWSection")
    t.name = "Title"
    t.clip_text = true
    col.add_child(t)
    if subtitle != "":
        var s := label(subtitle, "NWCaps")
        s.name = "Subtitle"
        col.add_child(s)
    row.add_child(col)
    return row

## Small uppercase panel caption with an optional icon (card headers).
static func caption(text: String, L: Dictionary, icon_name: String = "", colour: Color = T.TEXT) -> HBoxContainer:
    var row := hbox(8.0 * float(L.u), "Caption " + text)
    if icon_name != "":
        row.add_child(icon(icon_name, L, 0.9, colour))
    var l := label(text, "NWCaps")
    l.add_theme_color_override("font_color", colour)
    row.add_child(l)
    return row

static func settings_heading(caption_text: String, subtitle: String, L: Dictionary, th: Theme,
        icon_name: String = "", illustration: Texture2D = null) -> Control:
    var band := panel("NWInset", "Settings section header")
    var skin: StyleBoxFlat = th.get_stylebox("panel", "NWInset").duplicate()
    skin.bg_color = Color("#211B35", 0.93)
    skin.border_width_bottom = maxi(1, roundi(float(L.u)))
    skin.border_color = Color(T.BRAND, 0.62)
    band.add_theme_stylebox_override("panel", skin)
    var content := vbox(2.0 * float(L.u))
    var heading := caption(caption_text, L, icon_name)
    if illustration != null:
        var mark := icon("", L, 0.9)
        mark.texture = illustration
        heading.add_child(mark)
        heading.move_child(mark, 0)
    content.add_child(heading)
    content.add_child(label(subtitle, "NWSmall", true))
    band.add_child(content)
    return band

## Three-star (current authoritative system) strip as vector icons; `of` stays 3 until a five-star migration is approved.
static func stars(n: int, L: Dictionary, k: float = 1.0, of: int = 3) -> HBoxContainer:
    var row := hbox(3.0 * float(L.u), "Stars %d of %d" % [n, of])
    for i in range(of):
        row.add_child(icon("star" if i < n else "star_outline", L, k, T.REWARD if i < n else Color(T.MUTED, 0.65)))
    return row

## Label | value row with a provenance tag (PUBLISHED / ESTIMATE / GAME ...).
static func stat_row(icon_name: String, title: String, value: String, tag: String, L: Dictionary) -> HBoxContainer:
    var row := hbox(10.0 * float(L.u), "Stat " + title)
    row.add_child(icon(icon_name, L, 0.85, T.MUTED))
    # owner polish 2026-12-01: the provenance tag sits UNDER the title (intentional prioritization) so the title keeps the
    # row's width instead of being cut to "POWE" / "BODY LE..."; ellipsis + tooltip stay only as a last resort
    var words := vbox(0.0, "Stat words " + title)
    words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    words.alignment = BoxContainer.ALIGNMENT_CENTER
    var t := label(title, "NWCaps")
    t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    t.clip_text = true
    t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    t.tooltip_text = title
    words.add_child(t)
    if tag != "":
        var g := label(tag, "NWSmall")
        g.add_theme_color_override("font_color", T.REWARD if tag == "ESTIMATE" else Color(T.MUTED, 0.8))
        g.clip_text = true
        g.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        g.tooltip_text = tag
        words.add_child(g)
    row.add_child(words)
    var v := label(value, "NWData")
    v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    v.custom_minimum_size.x = 96.0 * float(L.u)
    row.add_child(v)
    return row

## Thin divider line.
static func rule(L: Dictionary, colour: Color = Color(T.BORDER, 0.6)) -> ColorRect:
    var r := ColorRect.new()
    r.color = colour
    r.custom_minimum_size.y = maxf(1.0, float(L.u))
    r.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return r

## Horizontal progress bar (real fraction only; never a fake loading bar).
static func meter(frac: float, L: Dictionary, colour: Color = T.ACTION) -> Control:
    var back := PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(T.GRAPHITE, 0.9)
    sb.set_corner_radius_all(roundi(3.0 * float(L.u)))
    back.add_theme_stylebox_override("panel", sb)
    back.custom_minimum_size.y = 8.0 * float(L.u)
    back.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var fill := ColorRect.new()
    fill.color = colour
    fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
    back.add_child(fill)
    fill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    back.resized.connect(func() -> void:
        fill.custom_minimum_size.x = back.size.x * clampf(frac, 0.0, 1.0))
    return back

static func track_map(path: String, L: Dictionary, k: float = 1.0) -> Control:
    var m: Control = MAP.new(path, 2.5 * float(L.u) * k, T.TEXT)
    m.name = "Track map"
    return m

static func avatar(px: float) -> Control:
    var av: Control = AVATAR.new()
    av.name = "Avatar"
    av.custom_minimum_size = Vector2(px, px)
    av.call("set_look", PROFILE.avatar())
    av.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return av

## Global header with an optional breadcrumb and the player's profile chip.
static func top_bar(L: Dictionary, on_profile: Callable, crumb: String = "", show_chip: bool = true,
        round_profile: bool = false) -> Control:
    var u: float = float(L.u)
    var mobile: bool = bool(L.mobile)
    var bar := hbox(18.0 * u, "Top bar")
    var profile_height := (T.MOBILE_TARGET if round_profile else 76.0) if mobile else 52.0
    bar.custom_minimum_size.y = (profile_height if show_chip else 0.0) * u
    if show_chip:
        bar.add_child(_home_profile(L, on_profile, profile_height * u) if round_profile else profile_chip(L, on_profile))
    if crumb != "":
        var c := label(crumb, "NWCaps")
        c.name = "Breadcrumb"
        c.clip_text = true
        c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        bar.add_child(c)
    elif not (show_chip and round_profile):
        bar.add_child(spacer(false))
    return bar

static func developer_shortcut(L: Dictionary, action: Callable, home: bool = false) -> Button:
    if home:
        return shortcut("DEVELOPER", "Developer", "Developer tools", HOME_DEVELOPER_ICON, action, L,
            (T.MOBILE_TARGET if L.mobile else 52.0) * float(L.u), 0.78, 0.22)
    var b := Button.new()
    b.name = "DEVELOPER"
    b.accessibility_name = "Developer"
    b.tooltip_text = "Developer tools"
    b.icon = ICONS.canonical("terminal")
    b.expand_icon = true
    b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var side: float = L.target * (0.75 if L.mobile else 1.0)
    b.custom_minimum_size = Vector2.ONE * side
    b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    b.add_theme_constant_override("icon_max_width", roundi(side * 0.44))
    NWTheme.style_button(b, float(L.u), "", 0, true)
    b.pressed.connect(action)
    return b

## Shrink the painted face within the native Button's square pointer and focus target.
static func shortcut(node_name: String, accessible_name: String, hint: String, icon: Texture2D,
        action: Callable, L: Dictionary, side: float, face_scale: float = 1.0, radius_ratio: float = 0.5) -> Button:
    var control := Button.new()
    control.name = node_name
    control.accessibility_name = accessible_name
    control.tooltip_text = hint
    control.focus_mode = Control.FOCUS_ALL
    control.custom_minimum_size = Vector2.ONE * side
    control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    var face_side := side * face_scale
    if icon != null:
        control.icon = icon
        control.expand_icon = true
        control.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
        control.add_theme_constant_override("icon_max_width", roundi(face_side * 0.50))
    var edge := maxi(1, roundi(float(L.u)))
    for state in NWTheme.STATES:
        var face := StyleBoxFlat.new()
        var focus: bool = state == "focus"
        var colours := NWTheme.recipe("plain", "pressed" if state == "hover_pressed" else state)
        face.bg_color = Color.TRANSPARENT if focus else colours.mid
        face.border_color = T.BUTTON_FOCUS if focus else colours.edge
        face.set_border_width_all(edge * (2 if focus else 1))
        face.set_corner_radius_all(ceili(face_side * radius_ratio))
        face.set_expand_margin_all((face_side - side) * 0.5)
        face.set_content_margin_all(0.0)
        control.add_theme_stylebox_override(state, face)
    if action.is_valid():
        control.pressed.connect(action)
    return control

static func _home_profile(L: Dictionary, on_profile: Callable, side: float) -> HBoxContainer:
    var u: float = L.u
    var driver_name := DATA.driver_name()
    var stars := DATA.total_stars()
    var hint := "%s · %d stars\nPlayer card and local records" % [driver_name, stars]
    var control := shortcut("PROFILE", "Player profile: " + driver_name, hint, null, on_profile, L, side)
    var picture := avatar(0.0)
    var circle := ShaderMaterial.new()
    circle.shader = AVATAR_CIRCLE
    picture.material = circle
    control.add_child(picture)
    picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var inset := 4.0 * u
    picture.offset_left = inset
    picture.offset_top = inset
    picture.offset_right = -inset
    picture.offset_bottom = -inset
    var row := hbox(9.0 * u, "Home profile")
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(control)
    var details := vbox(1.0 * u)
    details.mouse_filter = Control.MOUSE_FILTER_IGNORE
    details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    var name_label := label(driver_name.to_upper(), "NWData")
    name_label.name = "Driver name"
    name_label.add_theme_font_size_override("font_size", roundi((25.0 if L.mobile else 16.0) * u))
    name_label.clip_text = true
    name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    details.add_child(name_label)
    details.add_child(_profile_stars(L, stars))
    row.add_child(details)
    return row

static func _profile_stars(L: Dictionary, count: int) -> HBoxContainer:
    var row := hbox(6.0 * float(L.u))
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(icon("star", L, 0.75, T.REWARD))
    var stars := label("%d STARS" % count, "NWCaps")
    stars.name = "Total stars"
    stars.add_theme_color_override("font_color", T.REWARD)
    row.add_child(stars)
    return row

static func profile_chip(L: Dictionary, on_profile: Callable) -> Button:
    var u: float = float(L.u)
    var mobile: bool = bool(L.mobile)
    var h: float = (52.0 if not mobile else 76.0) * u
    var chip := Button.new()
    chip.name = "PROFILE"
    chip.theme_type_variation = "NWChip"
    chip.focus_mode = Control.FOCUS_ALL
    chip.tooltip_text = "Player card and local records"
    var row := hbox(10.0 * u)
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    row.alignment = BoxContainer.ALIGNMENT_END
    row.offset_right = -10.0 * u
    var profile_avatar := avatar(h - 10.0 * u)
    profile_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(profile_avatar)
    var col := vbox(0.0)
    col.alignment = BoxContainer.ALIGNMENT_CENTER
    var name_l := label(DATA.driver_name().to_upper(), "NWData")
    name_l.name = "Driver name"
    col.add_child(name_l)
    col.add_child(_profile_stars(L, DATA.total_stars()))
    row.add_child(col)
    chip.add_child(row)
    var font: Font = T.FONT_BOLD
    var tw: float = maxf(font.get_string_size(name_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(T.DATA * u * (1.35 if mobile else 1.0))).x,
        90.0 * u)
    chip.custom_minimum_size = Vector2(h + 10.0 * u + tw + 12.0 * u, h)
    chip.ready.connect(func() -> void:
        var face := chip.get_theme_stylebox("normal") as NWSlantBox
        var inner := face.inset if face != null else 4.0 * u
        chip.custom_minimum_size.y = maxf(h, col.get_combined_minimum_size().y + 2.0 * inner + 2.0)
        row.offset_left = inner
        row.offset_right = -inner)
    if on_profile.is_valid():
        chip.pressed.connect(on_profile)
    return chip

## Desktop key hints footer: [["ENTER","SELECT"],["ESC","BACK"]].
static func hints(items: Array, L: Dictionary) -> HBoxContainer:
    var u: float = float(L.u)
    var row := hbox(10.0 * u, "Key hints")
    row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.alignment = BoxContainer.ALIGNMENT_END
    for it in items:
        var cap := PanelContainer.new()
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(T.CARBON, 0.6)
        sb.border_color = Color(T.MUTED, 0.7)
        sb.set_border_width_all(1)
        sb.set_corner_radius_all(roundi(4.0 * u))
        sb.content_margin_left = 6.0 * u
        sb.content_margin_right = 6.0 * u
        cap.add_theme_stylebox_override("panel", sb)
        cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
        cap.add_child(label(str(it[0]), "NWSmall"))
        row.add_child(cap)
        var t := label(str(it[1]), "NWSmall")
        row.add_child(t)
    return row

## Card with an icon caption header; returns the PanelContainer, the body VBox is its "Body" child.
static func card(title: String, L: Dictionary, icon_name: String = "", variation: String = "NWCard", node_name: String = "") -> PanelContainer:
    var p := panel(variation, node_name if node_name != "" else "Card " + title)
    var body := vbox(8.0 * float(L.u), "Body")
    p.add_child(body)
    if title != "":
        body.add_child(caption(title, L, icon_name))
    return p

static func body(card_panel: Control) -> VBoxContainer:
    return card_panel.get_node("Body") as VBoxContainer

## Lightweight entry motion (modulate / offset tween, 170 ms). Skipped in headless tests.
static func enter(c: Control, delay: float = 0.0) -> void:
    if DisplayServer.get_name() == "headless" or not c.is_inside_tree():
        return
    c.modulate.a = 0.0
    var tw: Tween = c.create_tween()
    tw.tween_interval(delay)
    tw.tween_property(c, "modulate:a", 1.0, T.TRANSITION_MS / 1000.0)

## First focusable descendant (restores keyboard / controller focus after a rebuild).
static func first_focusable(root: Node) -> Control:
    for n in root.find_children("*", "Control", true, false):
        var c: Control = n
        if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled):
            return c
    return null
