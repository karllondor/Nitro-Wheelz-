extends RefCounted
## Shared native Godot Theme factory. One Theme instance per screen scale.
## Never writes the existing settings/config. Existing glyph fallback and SVG
## icon library remain the source of truth.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const LEGACY = preload("res://scripts/ui/hud_style.gd")
const PRIMARY: StringName = &"NWPrimaryButton"
const DANGER: StringName = &"NWDangerButton"
const TITLE: StringName = &"NWTitle"
const SECTION: StringName = &"NWSection"
const DATA: StringName = &"NWData"
const MUTED: StringName = &"NWMuted"
const REWARD: StringName = &"NWReward"
const WARNING: StringName = &"NWWarning"

static func _px(value: float, unit: float) -> int:
    return maxi(1,roundi(value*unit))

static func box(fill: Color, edge: Color, unit: float, radius: int = 8,
        width: int = 1, padding: Vector2 = Vector2(14,8)) -> StyleBoxFlat:
    var b := StyleBoxFlat.new()
    b.bg_color = fill
    b.border_color = edge
    b.set_border_width_all(_px(width,unit))
    b.set_corner_radius_all(_px(radius,unit))
    b.content_margin_left = padding.x*unit
    b.content_margin_right = padding.x*unit
    b.content_margin_top = padding.y*unit
    b.content_margin_bottom = padding.y*unit
    b.anti_aliasing = true
    # No shader, blur or expanding shadow; stable hit geometry.
    return b

static func focus_box(unit: float) -> StyleBoxFlat:
    var b := box(Color.TRANSPARENT,T.TEXT,unit,T.CONTROL_RADIUS,T.FOCUS_WIDTH)
    b.draw_center = false
    return b

static func _button_styles(theme: Theme, type: StringName, unit: float,
        role: String = "default") -> void:
    var normal_fill: Color = T.DEFAULT_FILL
    var normal_edge: Color = T.CONTROL_EDGE
    if role == "primary":
        normal_fill = T.ACTION_FILL
        normal_edge = T.ACTION
    elif role == "danger":
        normal_fill = T.DANGER_FILL
        normal_edge = T.DANGER
    var hover_fill: Color = normal_fill.lerp(T.TEXT,0.09)
    var pressed_fill: Color = T.ACTION_FILL
    if role == "primary":
        pressed_fill = T.PRESSED_FILL
    elif role == "danger":
        pressed_fill = T.DANGER_FILL.darkened(0.2)
    var pressed_edge: Color = T.DANGER if role == "danger" else T.ACTION
    var states := {
        "normal":box(normal_fill,normal_edge,unit,T.CONTROL_RADIUS,2),
        "hover":box(hover_fill,normal_edge,unit,T.CONTROL_RADIUS,2),
        "pressed":box(pressed_fill,pressed_edge,unit,T.CONTROL_RADIUS,2),
        "hover_pressed":box(pressed_fill.lightened(0.06),pressed_edge,unit,T.CONTROL_RADIUS,2),
        "disabled":box(T.DISABLED_FILL,T.DISABLED_EDGE,unit,T.CONTROL_RADIUS,2),
        "focus":focus_box(unit)
    }
    for state in states:
        theme.set_stylebox(state,type,states[state])
    for item in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
        theme.set_color(item,type,T.TEXT)
    theme.set_color("font_disabled_color",type,T.DISABLED)
    theme.set_font("font",type,LEGACY.BOLD)
    theme.set_font_size("font_size",type,_px(T.BUTTON_SIZE,unit))
    theme.set_constant("h_separation",type,_px(8,unit))

static func _label_style(theme: Theme, name: StringName, size: int, color: Color,
        unit: float, bold: bool = false) -> void:
    theme.set_type_variation(name,&"Label")
    theme.set_font("font",name,LEGACY.BOLD if bold else LEGACY.SEMI)
    theme.set_font_size("font_size",name,_px(size,unit))
    theme.set_color("font_color",name,color)

static func _knob(unit: float, color: Color) -> Texture2D:
    var side: int = _px(18,unit)
    var im := Image.create(side,side,false,Image.FORMAT_RGBA8)
    im.fill(Color.TRANSPARENT)
    var center := Vector2(side-1,side-1)*0.5
    for y in range(side):
        for x in range(side):
            var alpha: float = clampf(float(side)*0.5-Vector2(x,y).distance_to(center),0.0,1.0)
            im.set_pixel(x,y,Color(color.r,color.g,color.b,alpha))
    return ImageTexture.create_from_image(im)

static func build(unit: float = 1.0) -> Theme:
    LEGACY.ensure_fonts()
    var theme := Theme.new()
    theme.default_font = LEGACY.SEMI
    theme.default_font_size = _px(T.BODY_SIZE,unit)
    theme.set_color("font_color",&"Label",T.TEXT)
    theme.set_type_variation(PRIMARY,&"Button")
    theme.set_type_variation(DANGER,&"Button")
    _button_styles(theme,&"Button",unit)
    _button_styles(theme,PRIMARY,unit,"primary")
    _button_styles(theme,DANGER,unit,"danger")
    _button_styles(theme,&"OptionButton",unit)
    _label_style(theme,TITLE,T.TITLE_SIZE,T.TEXT,unit,true)
    _label_style(theme,SECTION,T.SECTION_SIZE,T.TEXT,unit,true)
    _label_style(theme,DATA,T.DATA_SIZE,T.TEXT,unit,true)
    _label_style(theme,MUTED,T.LABEL_SIZE,T.MUTED,unit)
    _label_style(theme,REWARD,T.DATA_SIZE,T.REWARD,unit,true)
    _label_style(theme,WARNING,T.LABEL_SIZE,T.DANGER,unit,true)
    theme.set_stylebox("panel",&"PanelContainer",box(T.PANEL,T.BORDER,unit,T.PANEL_RADIUS,1,Vector2(16,16)))
    theme.set_stylebox("panel",&"Panel",box(T.PANEL,T.BORDER,unit,T.PANEL_RADIUS,1))
    theme.set_stylebox("normal",&"LineEdit",box(T.DEFAULT_FILL,T.CONTROL_EDGE,unit,T.CONTROL_RADIUS,2))
    theme.set_stylebox("focus",&"LineEdit",focus_box(unit))
    theme.set_stylebox("read_only",&"LineEdit",box(T.DISABLED_FILL,T.DISABLED_EDGE,unit))
    theme.set_color("font_color",&"LineEdit",T.TEXT)
    theme.set_color("font_placeholder_color",&"LineEdit",T.MUTED)
    theme.set_color("font_uneditable_color",&"LineEdit",T.DISABLED)
    theme.set_color("caret_color",&"LineEdit",T.TEXT)
    theme.set_color("selection_color",&"LineEdit",T.ACTION_FILL)
    theme.set_stylebox("slider",&"HSlider",box(T.GRAPHITE,T.CONTROL_EDGE,unit,4,1,Vector2(0,3)))
    theme.set_stylebox("grabber_area",&"HSlider",box(T.ACTION,T.ACTION,unit,4,1,Vector2(0,3)))
    theme.set_stylebox("grabber_area_highlight",&"HSlider",box(T.ACTION.lightened(0.12),T.ACTION,unit,4,1,Vector2(0,3)))
    theme.set_icon("grabber",&"HSlider",_knob(unit,T.TEXT))
    theme.set_icon("grabber_highlight",&"HSlider",_knob(unit,T.ACTION))
    theme.set_icon("grabber_disabled",&"HSlider",_knob(unit,T.DISABLED))
    theme.set_stylebox("focus",&"HSlider",focus_box(unit))
    theme.set_stylebox("panel",&"PopupMenu",box(T.PANEL,T.CONTROL_EDGE,unit,T.CONTROL_RADIUS))
    theme.set_stylebox("hover",&"PopupMenu",box(T.ACTION_FILL,T.ACTION,unit,T.CONTROL_RADIUS))
    theme.set_color("font_color",&"PopupMenu",T.TEXT)
    theme.set_color("font_hover_color",&"PopupMenu",T.TEXT)
    theme.set_color("font_disabled_color",&"PopupMenu",T.DISABLED)
    theme.set_font_size("font_size",&"PopupMenu",_px(T.BODY_SIZE,unit))
    theme.set_constant("v_separation",&"PopupMenu",_px(12,unit))
    theme.set_constant("separation",&"HBoxContainer",_px(8,unit))
    theme.set_constant("separation",&"VBoxContainer",_px(8,unit))
    theme.set_constant("h_separation",&"GridContainer",_px(16,unit))
    theme.set_constant("v_separation",&"GridContainer",_px(16,unit))
    return theme
