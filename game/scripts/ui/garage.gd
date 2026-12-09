extends Control
## Nitro Wheelz garage: collectible-card style studio preview of the
## die-cast cars with a fixed camera and a drag-to-inspect turntable.
## v0.1.65 UI/UX 2.0 (Task 01, reference pc-garage.png / mobile-garage-portrait.png): one live preview of the ACTUAL
## car node (car_catalog.make) in a darker brand studio, livery presets left, car facts with provenance right, the car
## collection as cards below, BACK / TRACK / DRIVE in the footer. Same selection, cosmetics (autosaved per car),
## routes and node names as v0.1.64; nothing here changes handling, ownership or unlocks.
const CAR = preload("res://scripts/vehicles/lada_lowpoly.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const PORTRAIT = preload("res://scripts/ui/v2/creative/loading_portrait.gd")
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const BOOT = preload("res://scripts/boot.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const ICONS = preload("res://scripts/ui/ui_icons.gd")
const BACKDROP_SHADER = preload("res://assets/shaders/studio_backdrop.gdshader")
const REFLECTION_SHADER = preload("res://scripts/ui/v2/creative/garage_reflection.gdshader")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME_V2 = preload("res://scripts/ui/v2/nw_theme.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")
const BACKDROP = preload("res://scripts/ui/v2/nw_backdrop.gd")
const TUNING = preload("res://scripts/ui/v2/creative/tuning_panel.gd")
const STANCE = preload("res://scripts/vehicles/car_stance.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const WORKSPACE = preload("res://scripts/ui/v2/creative/workspace.gd")
const EDITOR_DIALOG = preload("res://scripts/ui/track_file_dialog.gd")
const TOUCH_SCROLL = preload("res://scripts/ui/touch_scroll.gd")
signal portrait_ready(still: Image)
var loading_portrait_only := false
var menu_preview_only := false
var creative_page: String = ""
var tuning_category: String = "differential"
var creative_inspector: Label
var comparison_holder: VBoxContainer
var tuning_categories: Dictionary = {}
## Stance / steering preview: the camera moves to the axle that is being changed (0 = whole car, 1 = at the wheel).
var _stance: Dictionary = {}
var _focus_t: float = 0.0
var _focus_axle: String = ""
var _focus_steer_deg: float = 0.0
var _focus_orbit: float = 0.0
var _focus_tween: Tween
var _home_xform: Transform3D
var _home_fov: float = 36.0
var creative_back: Button
var preview_pointer: int = -1
var preview: SubViewport
var car: Node3D
var turntable: Node3D
var active_variant: String = "red"
var version_label: Label
var display: SubViewportContainer
var dragging: bool = false
var _pose_return: Tween
var paint_buttons: Dictionary = {}
var cosmetic_buttons: Dictionary = {}
## v0.1.52 (issue #65): the paint palette of the selected car as colour swatches (tap = choose that paint).
var swatch_row: Container
var swatch_note: Label
var _swatch_variant: String = ""
var _livery_colors: GridContainer
var _paint_tabs: HBoxContainer
var _palette_open: bool = false
var _preset_tab: Button
var _palette_tab: Button

const PALETTE: Array = [
    ["OXIDE RED", "#A34C43"], ["CHERRY", "#B9273C"], ["HOT PINK", "#D7428F"],
    ["TANGERINE", "#E66C28"], ["GOLD", "#DBA532"], ["LEMON", "#D4D84F"],
    ["LIME", "#84AD36"], ["MOSS GREEN", "#526B40"], ["EMERALD", "#24785D"],
    ["TEAL", "#267A80"], ["ICE BLUE", "#83BDD9"], ["COBALT", "#254EA5"],
    ["LAVENDER", "#A489BC"], ["PLUM", "#632F73"], ["BRONZE", "#98684C"],
    ["SAND", "#DFD0AE"], ["SILVER", "#AFB4BB"], ["CHARCOAL", "#30343B"],
]
var title_label: Label
var info_label: Label
var ui_unit: float = 1.0
## true = desktop / Web landscape composition, false = portrait phone (NWTokens.layout).
var compact: bool = false
var L: Dictionary = {}
var _swatch_side: float = -1.0
var _backdrop_mat: ShaderMaterial
var studio_env: Environment
var studio_key: DirectionalLight3D
var studio_fill: DirectionalLight3D
var studio_practical: OmniLight3D
var _floor_surface: TextureRect
var _reflection_view: SubViewport
var _reflection_camera: Camera3D
var _reflection_material: ShaderMaterial
var camera: Camera3D
var _stats_box: VBoxContainer
var _layout_root: Control
var _relayout_queued: bool = false

func _ready() -> void:
    active_variant = CARS.selected()
    if loading_portrait_only:
        preview = SubViewport.new()
        preview.own_world_3d = true
        preview.size = Vector2i(720, 440)
        preview.transparent_bg = true
        preview.render_target_update_mode = SubViewport.UPDATE_ONCE
        add_child(preview)
        _build_studio()
        _build_turntable()
        _build_reflection()
        _spawn_car()
        return
    display = SubViewportContainer.new()
    display.name = "Preview display"
    display.stretch = true
    preview = SubViewport.new()
    preview.name = "Realtime car model preview"
    preview.size = Vector2i(640,400)
    preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    preview.own_world_3d = true
    # owner polish 2026-12-01 (cinematic garage): the live car renders over the approved garage plate, drawn in 2D
    # behind this viewport; the old studio disc remains only when the plate is missing
    preview.transparent_bg = BACKDROP.plate() != null
    # No MSAA here: multisampled SubViewports render black on some Android
    # GL Compatibility drivers (garage showed an empty card on device).
    display.add_child(preview)
    if menu_preview_only:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        display.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _add_floor_reflection(self)
        add_child(display)
        display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    else:
        _build_ui(display)
    _build_studio()
    _build_turntable()
    if preview.transparent_bg:
        _build_reflection()
    _spawn_car()
    display.resized.connect(_on_display_resized)
    if not menu_preview_only:
        get_viewport().size_changed.connect(_queue_relayout)
    visibility_changed.connect(_on_visibility)

## Hidden (e.g. covered by a scene that keeps it alive): the one preview viewport stops rendering.
func _on_visibility() -> void:
    if not is_visible_in_tree():
        _reset_preview_pose()
    if preview != null:
        var visible_mode := SubViewport.UPDATE_ONCE if menu_preview_only else SubViewport.UPDATE_ALWAYS
        preview.render_target_update_mode = visible_mode if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
    if _reflection_view != null:
        _reflection_view.render_target_update_mode = SubViewport.UPDATE_ONCE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED

func _queue_relayout() -> void:
    if not _relayout_queued:
        _relayout_queued = true
        call_deferred("_relayout")

## Window resized: rebuild only the controls (the 3D preview, the car and the selection stay).
func _relayout() -> void:
    _relayout_queued = false
    if not is_inside_tree() or _layout_root == null:
        return
    var keep_display: SubViewportContainer = display
    keep_display.get_parent().remove_child(keep_display)
    _layout_root.hide()
    _layout_root.queue_free()
    _layout_root = null
    _build_ui(keep_display)

## The card changed size (window resized): the backdrop aspect and the lens fit follow it.
func _on_display_resized() -> void:
    if _backdrop_mat != null and display != null:
        _backdrop_mat.set_shader_parameter("aspect",display.size.x/maxf(display.size.y,1.0))
    if camera != null and car != null and is_inside_tree():
        _fit_preview.call_deferred()

func _add_floor_reflection(parent: Control) -> void:
    _floor_surface = TextureRect.new()
    _floor_surface.name = "Wet floor reflection"
    _floor_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _floor_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    parent.add_child(_floor_surface)
    _floor_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if _reflection_view != null:
        _floor_surface.texture = _reflection_view.get_texture()
        _floor_surface.material = _reflection_material

func _place_garage_floor() -> void:
    if compact or not is_instance_valid(_layout_root) or not is_instance_valid(display) or not display.is_inside_tree():
        return
    var backdrop: NWBackdrop = _layout_root.get_child(0)
    backdrop.plate_area = Rect2(0, 0, backdrop.size.x, display.get_global_rect().end.y + 16 * ui_unit)
    backdrop.queue_redraw()

func _build_ui(preview_display: SubViewportContainer) -> void:
    L = T.layout(get_viewport())
    compact = not bool(L.mobile)
    var u: float = float(L.u)
    ui_unit = u
    theme = THEME_V2.build(u,not compact)
    if creative_page != "":
        WORKSPACE.straighten_tools(theme, ["Button", "NWSelected", "NWTab", "NWTabOn"])
    paint_buttons.clear()
    cosmetic_buttons.clear()
    swatch_row = null
    swatch_note = null
    _livery_colors = null
    _paint_tabs = null
    _preset_tab = null
    _palette_tab = null
    _stats_box = null
    creative_inspector = null
    comparison_holder = null
    tuning_categories.clear()
    _swatch_variant = ""
    _swatch_side = (34.0 if compact else 64.0)*u
    var root := Control.new()
    root.name = "Garage layout"
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    _layout_root = root
    var backdrop := BACKDROP.new("garage" if compact else "mobile")
    root.add_child(backdrop)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left",roundi(float(L.margin_l)))
    margin.add_theme_constant_override("margin_right",roundi(float(L.margin_r)))
    var safe: Vector4 = L.safe
    margin.add_theme_constant_override("margin_top", roundi(float(L.margin_t) if creative_page == "" else safe.y + 12.0 * u))
    margin.add_theme_constant_override("margin_bottom", roundi(float(L.margin_b) if creative_page == "" else safe.w + 12.0 * u))
    root.add_child(margin)
    var frame := UI.vbox((12.0 if compact else 16.0)*u,"Garage frame")
    margin.add_child(frame)
    if creative_page == "":
        var top := UI.top_bar(L, _open_profile, "GARAGE  /  CAR SELECT" if compact else "")
        if compact:
            var links := _creative_links()
            links.custom_minimum_size.x = 350.0 * u
            top.add_child(links)
        frame.add_child(top)
        title_label = UI.label("", "NWTitle" if compact else "NWSection")
        title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        title_label.max_lines_visible = 2
    else:
        _build_creative_header(frame, margin)
    title_label.name = "Garage title"
    # ---- preview stage: title + live viewport + facts line
    var stage := UI.vbox(6.0*u,"Garage preview column")
    stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
    version_label = UI.label("","NWKicker",true)
    version_label.name = "Garage version"
    var card := PanelContainer.new()
    card.name = "Preview card"
    card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
    card.size_flags_vertical = Control.SIZE_EXPAND_FILL
    card.custom_minimum_size = Vector2(240.0*u,(200.0 if compact else 470.0)*u)
    preview_display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    preview_display.size_flags_vertical = Control.SIZE_EXPAND_FILL
    if BACKDROP.plate() != null:
        _add_floor_reflection(card)
    if not preview_display.item_rect_changed.is_connected(_place_garage_floor):
        preview_display.item_rect_changed.connect(_place_garage_floor, CONNECT_DEFERRED)
    card.add_child(preview_display)
    display = preview_display
    info_label = UI.label("","NWSmall",true)
    info_label.name = "Garage facts"
    var drag_hint := UI.label("DRAG TO LOOK AROUND","NWSmall")
    drag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    var facts_row := UI.vbox(2.0*u,"Garage facts row")
    info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    drag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    facts_row.add_child(info_label)
    facts_row.add_child(drag_hint)
    if creative_page != "":
        _build_creative(frame, stage, card, facts_row)
        _set_status()
        _focus_creative.call_deferred()
        return
    # ---- livery (presets of the selected car, Signature reset)
    var livery: PanelContainer = UI.card("LIVERY  •  PRESETS",L,"paint","NWGlass","Livery panel")
    var lb: VBoxContainer = UI.body(livery)
    swatch_row = HBoxContainer.new()
    swatch_row.name = "Paint swatches"
    swatch_row.custom_minimum_size.y = _swatch_side
    swatch_row.add_theme_constant_override("separation",int(10.0*u))
    lb.add_child(swatch_row)
    swatch_note = UI.label("","NWMuted",true)
    swatch_note.name = "Paint note"
    lb.add_child(swatch_note)
    cosmetic_buttons["paint"] = _garage_button(lb,"PAINT",Callable(self,"_next_paint"),"Cosmetic paint","paint")
    cosmetic_buttons["wheels"] = _garage_button(lb,"WHEELS",Callable(self,"_next_wheels"),"Cosmetic wheels","wheel")
    cosmetic_buttons["signature"] = _garage_button(lb,"SIGNATURE",Callable(self,"_signature"),"Cosmetic signature","restart")
    lb.add_child(UI.label("Cosmetic only: handling, sound and collisions never change. Saved per car.","NWSmall",true))
    # ---- facts with provenance
    var stats: PanelContainer = UI.card("CAR FACTS",L,"stats","NWGlass","Stats panel")
    _stats_box = UI.body(stats)
    # ---- collection
    var cars: GridContainer = GridContainer.new()
    cars.name = "Cars"
    cars.columns = CARS.ORDER.size() if compact else 3
    cars.add_theme_constant_override("h_separation",int(12.0*u))
    cars.add_theme_constant_override("v_separation",int(12.0*u))
    for v in CARS.ORDER:
        var b: Button = _car_card(v)
        cars.add_child(b)
        paint_buttons[v] = b
    var track_text: String = "TRACK:  "+BOOT.track_label(BOOT.current_track())
    track_button = UI.button(track_text,Callable(self,"_pick_track"),L,"","tracks","Garage track")
    track_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    var foot := UI.hbox(14.0*u,"Garage footer")
    var back_b: Button = UI.button("BACK",Callable(self,"_back"),L,"","back","Garage back")
    back_b.custom_minimum_size = Vector2((200.0 if compact else 260.0)*u,(48.0 if compact else 96.0)*u)
    back_b.set_meta("nw_back",true)
    var confirm := str(ProjectSettings.get_setting("nitro/garage_return", "main")) in ["setup", "park"]
    var drive_b: Button = UI.nav("SELECT" if confirm else "DRIFT", "check" if confirm else "flag",
        _back if confirm else _drive, L, true, "Garage drive")
    drive_b.custom_minimum_size = Vector2((340.0 if compact else 0.0)*u,(60.0 if compact else 96.0)*u)
    drive_b.size_flags_horizontal = Control.SIZE_SHRINK_END if compact else Control.SIZE_EXPAND_FILL
    drive_b.set_meta("primary",true)
    foot.add_child(back_b)
    if compact:
        foot.add_child(UI.spacer(false))
        foot.add_child(UI.hints([["DRAG","ROTATE CAR"],["ENTER","SELECT"],["ESC","BACK"]],L))
    foot.add_child(drive_b)
    if compact:
        var body := UI.hbox(20.0*u,"Garage body")
        body.size_flags_vertical = Control.SIZE_EXPAND_FILL
        frame.add_child(body)
        var left := UI.vbox(12.0*u,"Garage controls")
        left.custom_minimum_size.x = 280.0*u
        left.add_child(livery)
        left.add_child(UI.spacer())
        left.add_child(track_button)
        body.add_child(left)
        var head := UI.hbox(10.0*u)
        var slash := UI.label("//","NWTitle")
        slash.add_theme_color_override("font_color",T.ACTION)
        head.add_child(slash)
        title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        head.add_child(title_label)
        stage.add_child(head)
        stage.add_child(version_label)
        stage.add_child(card)
        stage.add_child(facts_row)
        body.add_child(stage)
        stats.custom_minimum_size.x = 290.0*u
        stats.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
        body.add_child(stats)
        frame.add_child(cars)
        frame.add_child(foot)
    else:
        stage.size_flags_vertical = Control.SIZE_FILL
        stage.add_child(title_label)
        stage.add_child(version_label)
        stage.add_child(card)
        stage.add_child(facts_row)
        frame.add_child(stage)
        # the controls scroll below the preview (the preview itself never scrolls: dragging it turns the car)
        var scroll: ScrollContainer = load("res://scripts/ui/touch_scroll.gd").new()
        scroll.name = "Garage scroll"
        scroll.set("unit",u)
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        scroll.follow_focus = true
        scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
        frame.add_child(scroll)
        var col := UI.vbox(16.0*u,"Garage controls")
        col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        scroll.add_child(col)
        col.add_child(cars)
        col.add_child(_creative_links())
        col.add_child(livery)
        col.add_child(stats)
        col.add_child(track_button)
        frame.add_child(foot)
    _set_status()
    _focus_selected.call_deferred()

func _creative_links() -> Control:
    var row := UI.hbox(10.0 * ui_unit, "Creative workspaces")
    for entry in [["LIVERY EDITOR", "livery"], ["TUNING & UPGRADES", "tuning"]]:
        var target: String = entry[1]
        var button := UI.button(entry[0], _open_creative.bind(target), L, "NWTab")
        button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size", roundi((15.0 if compact else 24.0) * ui_unit))
        row.add_child(button)
    return row

func _open_creative(page: String) -> void:
    creative_page = page
    _focus_clear()
    _reset_preview_pose()
    _relayout()

## Whole-car camera again, wheels straight.
func _focus_clear() -> void:
    if _focus_tween != null:
        _focus_tween.kill()
    if _focus_t > 0.0:
        _apply_focus(0.0)
    _focus_t = 0.0
    _focus_orbit = 0.0
    _focus_steer_deg = 0.0
    _preview_steer()

func _focus_creative() -> void:
    if creative_page != "" and is_instance_valid(creative_back):
        creative_back.grab_focus(true)

func _build_creative_header(frame: VBoxContainer, margin: MarginContainer) -> void:
    var layout := WORKSPACE.editor_layout(get_viewport())
    var width: float = layout.size.x - margin.get_theme_constant("margin_left") - margin.get_theme_constant("margin_right")
    var rect := WORKSPACE.editor_header_rect(Rect2(0, 0, width, layout.size.y), layout)
    rect.position.y = 0.0
    var top := Control.new()
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    top.custom_minimum_size.y = rect.size.y
    frame.add_child(top)
    var heading := "LIVERY EDITOR" if creative_page == "livery" else "TUNING & UPGRADES"
    var header := WORKSPACE.editor_header(top, rect, layout, heading, _back, _creative_help)
    creative_back = header.back
    creative_back.name = "Creative back"
    creative_back.set_meta("nw_back", true)
    title_label = header.name

func _creative_help() -> void:
    var livery := creative_page == "livery"
    var message := "Drag the car to look around. Presets, palette colors and wheels save immediately for this car. SIGNATURE RESET restores its original look." if livery else \
        "Drag the car to look around. Set camber and spacers per axle, install a steering kit and compare differential concepts. TEST DRIVE uses the installed steering kit."
    EDITOR_DIALOG.editor_list(self, _layout_root, "LIVERY EDITOR HELP" if livery else "TUNING & UPGRADES HELP", message)

func _build_creative(frame: VBoxContainer, stage: VBoxContainer, card: PanelContainer, facts: VBoxContainer) -> void:
    var mobile: bool = not compact
    stage.add_child(version_label)
    stage.add_child(card)
    stage.add_child(facts)
    card.custom_minimum_size.y = ((380.0 if creative_page == "livery" else 320.0) if mobile else 240.0) * ui_unit
    var scroll := TOUCH_SCROLL.new()
    scroll.name = "Creative inspector scroll"
    scroll.unit = ui_unit
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var inspector := UI.vbox(12.0 * ui_unit, "Creative inspector")
    inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(inspector)
    var rail: VBoxContainer
    var show_rail: bool = compact and (creative_page == "tuning" or L.size.x / ui_unit >= 1120.0)
    if show_rail:
        rail = UI.vbox(10.0 * ui_unit, "Creative tools")
        rail.custom_minimum_size.x = 162.0 * ui_unit
    if creative_page == "livery":
        _build_livery(stage, inspector)
        if show_rail:
            rail.add_child(UI.caption("CUSTOMISE", L, "paint"))
            if COSMETICS.supported(CARS.cosmetic_profile(active_variant)):
                var paints := UI.button("PAINT", _focus_presets, L)
                rail.add_child(paints)
    else:
        var categories: BoxContainer = UI.hbox(10.0 * ui_unit) if mobile else rail
        categories.name = "Tuning categories"
        if compact:
            rail.add_child(UI.caption("SYSTEMS", L, "wrench"))
        for spec in [["DIFFERENTIAL", "differential"], ["STANCE", "stance"], ["STEERING", "steering"], ["WHEEL COLOUR", "wheelcolor"]]:
            var key: String = spec[1]
            var control := UI.button(spec[0], _choose_tuning_category.bind(key), L, "NWTab")
            control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            tuning_categories[key] = control
            categories.add_child(control)
        if mobile:
            inspector.add_child(categories)
        comparison_holder = UI.vbox(0.0, "Tuning comparison")
        inspector.add_child(comparison_holder)
        if mobile:
            inspector.add_child(TUNING.profile(active_variant, L))
        else:
            stage.add_child(TUNING.profile(active_variant, L))
        _choose_tuning_category(tuning_category)
    if compact:
        var main := UI.hbox(14.0 * ui_unit, "Creative body")
        main.size_flags_vertical = Control.SIZE_EXPAND_FILL
        if show_rail:
            main.add_child(rail)
        main.add_child(stage)
        scroll.custom_minimum_size.x = 340.0 * ui_unit
        main.add_child(scroll)
        frame.add_child(main)
    else:
        stage.size_flags_vertical = Control.SIZE_FILL
        frame.add_child(stage)
        frame.add_child(scroll)
    if creative_page == "tuning":
        var footer := UI.hbox(14.0 * ui_unit, "Creative footer")
        var unavailable := UI.button("APPLY", Callable(), L, "", "", "Tuning apply")
        unavailable.disabled = true
        unavailable.tooltip_text = "Upgrade installation is unavailable."
        var drive := UI.button("TEST DRIVE", _drive, L, "", "flag", "Tuning test drive")
        for action in [unavailable, drive]:
            action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            footer.add_child(action)
        frame.add_child(footer)

func _focus_presets() -> void:
    _preset_tab.grab_focus(true)

func _build_livery(stage: VBoxContainer, inspector: VBoxContainer) -> void:
    var palette: PanelContainer
    var options: VBoxContainer
    if compact:
        palette = UI.panel("NWGlass", "Paint options")
        options = UI.vbox(8.0 * ui_unit)
        palette.add_child(options)
    else:
        palette = UI.card("PAINT", L, "paint", "NWGlass")
        options = UI.body(palette)
    _paint_tabs = UI.hbox(8.0 * ui_unit, "Paint tabs")
    options.add_child(_paint_tabs)
    _preset_tab = _paint_tab("PRESETS", false)
    _palette_tab = _paint_tab("COLOR PALETTE", true)
    var lists: Control = options
    if compact:
        var scroll := ScrollContainer.new()
        scroll.name = "Desktop paint scroll"
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        scroll.follow_focus = true
        scroll.custom_minimum_size.y = 104.0 * ui_unit
        options.add_child(scroll)
        var content := UI.vbox(0.0)
        content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        scroll.add_child(content)
        lists = content
    var preset_columns: int = 6 if compact and L.size.x >= 1260.0 * ui_unit else 3
    swatch_row = _paint_grid("Livery paint swatches", preset_columns)
    lists.add_child(swatch_row)
    _livery_colors = _paint_grid("Livery color palette", 9 if compact else 6)
    lists.add_child(_livery_colors)
    swatch_note = UI.label("", "NWMuted", true)
    lists.add_child(swatch_note)
    if compact:
        stage.add_child(palette)
    else:
        inspector.add_child(palette)
    var details := UI.card("CURRENT PRESET", L, "paint", "NWGlass")
    var body := UI.body(details)
    creative_inspector = UI.label("", "NWBody", true)
    creative_inspector.name = "Livery selection"
    body.add_child(creative_inspector)
    cosmetic_buttons["wheels"] = _garage_button(body, "WHEELS", _next_wheels, "Creative wheels", "wheel")
    cosmetic_buttons["signature"] = _garage_button(body, "SIGNATURE RESET", _signature, "Creative signature", "restart")
    body.add_child(UI.label("Paint and wheel presets save immediately for this car.", "NWMuted", true))
    inspector.add_child(details)

func _choose_tuning_category(key: String) -> void:
    tuning_category = key
    for id in tuning_categories.keys():
        (tuning_categories[id] as Button).theme_type_variation = "NWTabOn" if id == key else "NWTab"
    for child in comparison_holder.get_children():
        comparison_holder.remove_child(child)
        child.queue_free()
    comparison_holder.add_child(TUNING.comparison(active_variant, L, key, _tuning_hooks()))
    # The camera follows what the player is changing: stance -> the axle last touched (front first), steering -> the
    # front wheel turned to the kit's lock; the differential shows the whole car.
    if key == "stance":
        _focus_wheel(_focus_axle if _focus_axle != "" else "front", 0.0)
    elif key == "steering":
        _focus_wheel("front", _kit_lock_deg())
    elif key == "wheelcolor":
        _focus_wheel(_focus_axle if _focus_axle != "" else "front", 0.0)
    else:
        _focus_wheel("", 0.0)

func _tuning_hooks() -> Dictionary:
    return {"stance": func(): return _stance, "model": _stance_model, "step": _stance_step, "reset": _stance_reset,
        "kit": _kit_install, "kit_id": func(): return str(_stance.get("steering_kit", "standard")),
        "color": _wheel_color_set, "wheel_name": _wheel_design_name, "wheel_next": _wheel_next_design}

func _stance_model() -> Dictionary:
    return CARS.stance_model(active_variant)

func _stance_save() -> void:
    STANCE.save(active_variant, _stance, _stance_model())
    if car != null and car.has_method("apply_stance"):
        car.call("apply_stance", _stance)
    _preview_steer()
    _refresh_reflection()
    _queue_portrait()

## One step of camber (0.5 deg, MORE = more negative) or spacer (5 mm) on one axle.
func _stance_step(axle: String, field: String, direction: int) -> void:
    if field.begins_with("camber_"):
        _stance[field] = float(_stance[field]) - STANCE.CAMBER_STEP * direction
    else:
        _stance[field] = int(_stance[field]) + STANCE.SPACER_STEP_MM * direction
    _stance = STANCE.sanitize(_stance, _stance_model())
    _stance_save()
    _focus_axle = axle
    _choose_tuning_category("stance")

func _stance_reset() -> void:
    STANCE.reset(active_variant)
    var kit: String = str(_stance.get("steering_kit", "standard"))
    _stance = STANCE.defaults(_stance_model())
    _stance["steering_kit"] = kit
    _stance_save()
    _choose_tuning_category("stance")

func _wheel_color_set(hex: String) -> void:
    _stance["wheel_color"] = hex
    _stance = STANCE.sanitize(_stance, _stance_model())
    _stance_save()
    _choose_tuning_category("wheelcolor")

func _wheel_design_name() -> String:
    return COSMETICS.wheel_name(COSMETICS.current(active_variant, CARS.cosmetic_profile(active_variant)))

func _wheel_next_design() -> void:
    _next_wheels()
    if car != null and car.has_method("apply_stance"):
        car.call("apply_stance", _stance)
    _choose_tuning_category("wheelcolor")

func _kit_install(id: String) -> void:
    _stance["steering_kit"] = id
    _stance = STANCE.sanitize(_stance, _stance_model())
    _stance_save()
    _choose_tuning_category("steering")

## The standing steering lock (degrees) with the installed kit: what the preview turns the front wheel to.
func _kit_lock_deg() -> float:
    var base: float = float(CARS.handling(active_variant).get("steer_lock_rest_deg", DRIVE.STEER_LOCK_REST_DEG))
    return base + float(STANCE.kit_lock_add(str(_stance.get("steering_kit", "standard"))).rest)

func _preview_steer() -> void:
    if car != null and car.has_method("show_steer"):
        car.call("show_steer", -deg_to_rad(_focus_steer_deg))   # the shown (left) wheel turns outwards, to the left

## Camera to a wheel (axle "front"/"rear", "" = back to the whole car) with the front wheel turned `steer_deg`.
func _focus_wheel(axle: String, steer_deg: float) -> void:
    _focus_axle = axle if axle != "" else _focus_axle
    _focus_steer_deg = steer_deg
    _preview_steer()
    if _focus_tween != null:
        _focus_tween.kill()
    var goal: float = 1.0 if axle != "" else 0.0
    if camera == null or car == null or not car.has_method("wheel_node"):
        return
    if _focus_t <= 0.0 and goal > 0.0:
        _home_xform = camera.transform
        _home_fov = camera.fov
    _focus_tween = create_tween()
    _focus_tween.tween_method(_apply_focus, _focus_t, goal, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _focus_pose() -> Dictionary:
    var front: bool = _focus_axle == "front"
    var wl: Node3D = car.call("wheel_node", front, true)
    var wr: Node3D = car.call("wheel_node", front, false)
    var wf: Node3D = car.call("wheel_node", true, true)
    var wb: Node3D = car.call("wheel_node", false, true)
    if wl == null or wr == null or wf == null or wb == null:
        return {}
    var centre: Vector3 = wl.global_position
    var outward: Vector3 = wl.global_position - wr.global_position
    outward.y = 0.0
    outward = outward.normalized()
    var forward: Vector3 = wf.global_position - wb.global_position
    forward.y = 0.0
    forward = forward.normalized()
    # One low three-quarter view from the front-outside (rear axle: from the rear-outside): camber, spacer
    # (wheel against the arch) and the turned wheel all read from it.
    var dir: Vector3 = (outward * 1.0 + forward * (0.3 if front else -0.3) + Vector3.UP * 0.04).normalized()
    dir = dir.rotated(Vector3.UP, _focus_orbit)
    return {"pos": centre + dir * 2.4, "look": centre + Vector3.UP * 0.08, "fov": 30.0}

func _apply_focus(t: float) -> void:
    _focus_t = t
    if camera == null or not camera.is_inside_tree():
        return
    if t <= 0.0:
        camera.transform = _home_xform
        camera.fov = _home_fov
    else:
        var pose: Dictionary = _focus_pose()
        if pose.is_empty():
            return
        var home_pos: Vector3 = _home_xform.origin
        var home_look: Vector3 = home_pos + (-_home_xform.basis.z) * home_pos.distance_to(Vector3(0, 0.4, 0))
        camera.global_position = home_pos.lerp(pose.pos, t)
        camera.look_at(home_look.lerp(pose.look, t), Vector3.UP)
        camera.fov = lerpf(_home_fov, float(pose.fov), t)
    _fit_reflection()

func _paint_tab(caption: String, palette: bool) -> Button:
    var tab := UI.button(caption, _select_paint_tab.bind(palette), L, "NWTab")
    tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _paint_tabs.add_child(tab)
    return tab

func _paint_grid(grid_name: String, columns: int) -> GridContainer:
    var grid := GridContainer.new()
    grid.name = grid_name
    grid.columns = columns
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for axis in ["h_separation", "v_separation"]:
        grid.add_theme_constant_override(axis, roundi(8.0 * ui_unit))
    return grid

func _select_paint_tab(palette: bool) -> void:
    _palette_open = palette
    _update_paint_tabs(swatch_row.get_child_count() > 0)
    if compact:
        var scroll := swatch_row.find_parent("Desktop paint scroll") as ScrollContainer
        scroll.scroll_vertical = 0

func _update_paint_tabs(supported: bool) -> void:
    _paint_tabs.visible = supported
    swatch_row.visible = supported and not _palette_open
    _livery_colors.visible = supported and _palette_open
    swatch_note.visible = not supported
    swatch_note.text = "This car has its factory paint only."
    _preset_tab.theme_type_variation = "NWTabOn" if not _palette_open else "NWTab"
    _palette_tab.theme_type_variation = "NWTabOn" if _palette_open else "NWTab"

func _build_livery_swatches(presets: Array, current: int, color: String) -> void:
    if _swatch_variant != active_variant:
        _swatch_variant = active_variant
        for grid in [swatch_row, _livery_colors]:
            for child in grid.get_children():
                grid.remove_child(child)
                child.queue_free()
        for i in range(presets.size()):
            var preset: Dictionary = presets[i]
            var button := _paint_button("Livery preset %d" % i, preset, str(preset.name), _choose_paint.bind(i))
            if (swatch_row as GridContainer).columns == 6:
                button.custom_minimum_size.y = 66.0 * ui_unit
            button.tooltip_text = "%s • %s" % [preset.name, str(preset.get("finish", "")).capitalize()]
            swatch_row.add_child(button)
        if not presets.is_empty():
            for entry in PALETTE:
                var choice := _paint_button("Palette " + str(entry[0]), {"hex": entry[1], "name": entry[0]},
                    "", _choose_palette.bind(str(entry[1])))
                _livery_colors.add_child(choice)
    for i in range(swatch_row.get_child_count()):
        _set_paint_selected(swatch_row.get_child(i), i == current)
    for i in range(_livery_colors.get_child_count()):
        _set_paint_selected(_livery_colors.get_child(i), current < 0 and color.nocasecmp_to(PALETTE[i][1]) == 0)
    _update_paint_tabs(not presets.is_empty())

func _paint_button(button_name: String, paint: Dictionary, caption: String, callback: Callable) -> Button:
    var button := Button.new()
    button.name = button_name
    button.tooltip_text = str(paint.name)
    button.accessibility_name = str(paint.name)
    button.toggle_mode = true
    button.custom_minimum_size.y = maxf(float(L.target), 48.0 * ui_unit)
    if caption.is_empty():
        button.custom_minimum_size.x = float(L.target)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.pressed.connect(callback)
    var color := Color.from_string(str(paint.hex), Color.GRAY)
    var edge: Color = color.blend(Color(T.CARBON, 0.62))
    button.add_theme_stylebox_override("normal", _paint_face(color, edge, 1.0))
    button.add_theme_stylebox_override("hover", _paint_face(color.lightened(0.10), edge, 1.0))
    button.add_theme_stylebox_override("pressed", _paint_face(color.darkened(0.09), T.SELECTED_EDGE, 3.0))
    button.add_theme_stylebox_override("hover_pressed", _paint_face(color, T.SELECTED_EDGE, 3.0))
    button.add_theme_stylebox_override("focus", THEME_V2.focus_ring(ui_unit,
        THEME_V2.face(ui_unit, "plain", "normal", 0.0, button.custom_minimum_size.y)))

    var label_height: float = (16.0 if compact else 29.0) * ui_unit if not caption.is_empty() else 0.0
    if str(paint.get("livery_id", "clean")) == "stripes":
        var stripes := TextureRect.new()
        stripes.name = "Livery stripes"
        stripes.texture = _swatch_stripes()
        stripes.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
        stripes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        stripes.offset_top = 4.0 * ui_unit
        stripes.offset_bottom = -label_height - 3.0 * ui_unit
        button.add_child(stripes)
    if not caption.is_empty():
        var label := Label.new()
        label.name = "Paint caption"
        label.text = caption
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        label.add_theme_font_override("font", T.FONT_BOLD)
        label.add_theme_font_size_override("font_size", roundi((12.0 if compact else 17.0) * ui_unit))
        label.add_theme_stylebox_override("normal", _paint_face(T.CARBON, T.CARBON, 0.0))
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        label.offset_left = 3.0 * ui_unit
        label.offset_right = -3.0 * ui_unit
        label.offset_top = -label_height - 3.0 * ui_unit
        label.offset_bottom = -3.0 * ui_unit
        button.add_child(label)
    var selected := Panel.new()
    selected.name = "Paint selected"
    selected.mouse_filter = Control.MOUSE_FILTER_IGNORE
    selected.add_theme_stylebox_override("panel", _paint_face(T.CARBON, T.SELECTED_EDGE, 1.0))
    selected.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    var check_size: float = (14.0 if compact else 20.0) * ui_unit
    selected.offset_left = -check_size - 4.0 * ui_unit
    selected.offset_right = -4.0 * ui_unit
    selected.offset_top = 4.0 * ui_unit
    selected.offset_bottom = check_size + 4.0 * ui_unit
    var check := UI.icon("check", L, 0.6, T.TEXT)
    check.custom_minimum_size = Vector2.ZERO
    check.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    selected.add_child(check)
    button.add_child(selected)
    return button

func _set_paint_selected(button: Button, selected: bool) -> void:
    button.set_pressed_no_signal(selected)
    button.get_node("Paint selected").visible = selected

func _paint_face(fill: Color, edge: Color, border: float) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = Color(fill, T.BUTTON_OPACITY)
    box.border_color = edge
    box.set_border_width_all(roundi(border * ui_unit))
    box.set_corner_radius_all(roundi(4.0 * ui_unit))
    box.set_content_margin_all(0.0)
    return box

static func _swatch_stripes() -> Texture2D:
    var image := Image.create(128, 64, false, Image.FORMAT_RGBA8)
    for row in range(image.get_height()):
        var shift: int = roundi(31.0 * (1.0 - float(row) / float(image.get_height() - 1)))
        image.fill_rect(Rect2i(35 + shift, row, 12, 1), Color(T.TEXT, T.BUTTON_OPACITY))
        image.fill_rect(Rect2i(55 + shift, row, 12, 1), Color(T.TEXT, T.BUTTON_OPACITY))
    return ImageTexture.create_from_image(image)

func _focus_selected() -> void:
    # keyboard / controller focus on the selected car (desktop); a phone opens at the top of its control list
    if not compact:
        return
    if paint_buttons.has(active_variant) and is_inside_tree() and (paint_buttons[active_variant] as Button).is_inside_tree():
        (paint_buttons[active_variant] as Button).grab_focus(true)

func _open_profile() -> void:
    ProjectSettings.set_setting("nitro/profile_return", "garage")
    ProjectSettings.set_setting("nitro/boot_page","profile")
    _goto("res://scenes/boot.tscn")

func _garage_button(parent: Control, caption: String, fn: Callable, node_name: String, icon_name: String) -> Button:
    var b: Button = UI.button(caption,fn,L,"",icon_name,node_name)
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    # long cosmetic names ("WHEELS: LADA 5-SPOKE DISH") wrap inside the face instead of being cut
    b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    b.add_theme_font_size_override("font_size",roundi((15.0 if compact else 24.0)*ui_unit))
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(b)
    return b

## One collection card: hero thumbnail of the in-game model, short name, paint and selection check.
func _car_card(v: String) -> Button:
    var u: float = ui_unit
    var info: Dictionary = CARS.info(v)
    var b := Button.new()
    b.name = "Car "+v
    b.text = str(info["short"]).replace(" • ","\n")
    b.focus_mode = Control.FOCUS_ALL
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.custom_minimum_size.y = (104.0 if compact else 190.0)*u
    b.theme_type_variation = "NWCardButton"
    for k in ["font_color","font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:
        b.add_theme_color_override(k,Color(0,0,0,0))
    b.pressed.connect(_choose.bind(v))
    var col := UI.vbox(2.0*u)
    col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    UI.pad_to_face(col,_theme_v2(),"NWCardButton",u)
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    b.add_child(col)
    var art := TextureRect.new()
    art.texture = DATA.car_thumb(v)
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    art.size_flags_vertical = Control.SIZE_EXPAND_FILL
    art.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_child(art)
    var n := UI.label(str(info["short"]),"NWBody")
    n.add_theme_font_override("font",T.FONT_BOLD)
    n.name = "Car caption"
    n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    n.clip_text = true
    col.add_child(n)
    var p := UI.label(str(info["paint"]),"NWSmall")
    p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    p.clip_text = true
    col.add_child(p)
    # more cars than the row was drawn for (A86 pair, #109) make the cards narrower: the names keep
    # their theme size when they fit and shrink only as far as their card needs (never clipped)
    for l in [n, p]:
        (l as Label).resized.connect(_fit_caption.bind(l))
    return b

func _fit_caption(l: Label) -> void:
    if not l.is_inside_tree() or l.size.x <= 0.0:
        return
    if not l.has_meta("fit_base"):
        l.set_meta("fit_base", l.get_theme_font_size("font_size"))
    var base: int = int(l.get_meta("fit_base"))
    var font: Font = l.get_theme_font("font")
    var need: float = font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, base).x
    var room: float = l.size.x - 2.0
    var fs: int = base
    if need > room:
        fs = maxi(roundi(float(base) * 0.55), int(floor(float(base) * room / need)))
    if l.get_theme_font_size("font_size") != fs:
        l.add_theme_font_size_override("font_size", fs)

## Car facts with provenance (NWData.car_stats: profile JSON, ADR-010); never invented performance ratings.
func _fill_stats() -> void:
    if _stats_box == null:
        return
    for c in _stats_box.get_children():
        if c.name != "Caption CAR FACTS":
            _stats_box.remove_child(c)
            c.queue_free()
    var info: Dictionary = CARS.info(active_variant)
    var name_l := UI.label(str(info["name"]),"NWData",true)
    _stats_box.add_child(name_l)
    _stats_box.add_child(UI.label(str(info["note"]),"NWCaps",true))
    _stats_box.add_child(UI.rule(L))
    for s in DATA.car_stats(active_variant):
        var sd: Dictionary = s
        _stats_box.add_child(UI.stat_row(str(sd.icon),str(sd.label),str(sd.value),str(sd.tag),L))
    var src := UI.label(DATA.car_source(active_variant),"NWSmall",true)
    src.name = "Stats source"
    src.max_lines_visible = 4
    _stats_box.add_child(src)

func _build_studio() -> void:
    # Soft studio matching the approved model sheets: light grey for the red
    # drift spec, lavender with a pink/violet key for the pearl-white car.
    var world := WorldEnvironment.new()
    studio_env = Environment.new()
    studio_env.background_mode = Environment.BG_COLOR
    studio_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    world.environment = studio_env
    preview.add_child(world)
    studio_key = DirectionalLight3D.new()
    studio_key.name = "Key light"
    studio_key.rotation_degrees = Vector3(-50.0,35.0,0.0)
    preview.add_child(studio_key)
    studio_fill = DirectionalLight3D.new()
    studio_fill.name = "Violet ceiling light"
    studio_fill.rotation_degrees = Vector3(-38.0, -72.0, 0.0)
    preview.add_child(studio_fill)
    studio_practical = OmniLight3D.new()
    studio_practical.name = "Amber doorway light"
    studio_practical.position = Vector3(3.4, 1.55, 2.7)
    studio_practical.omni_range = 6.5
    studio_practical.omni_attenuation = 1.6
    preview.add_child(studio_practical)
    _apply_studio()

## Per-paint exposure of the garage preview (owner polish 2026-12-01: light paints were washed out / clipped).
const STUDIO_EXPOSURE: Dictionary = {"white": 0.96, "e30": 1.0, "red": 1.08, "flame": 1.05, "blue": 1.05, "a86_kitsune": 0.94, "a86_kaiju": 1.04}

func _apply_studio() -> void:
    if studio_env == null:
        return
    # Owner polish 2026-12-01 (overexposed car renders): the old studio (ambient 0.80, key 1.15, linear clip) flattened
    # every body into its base colour and clipped the light paints (E30 yellow 16.5 %, pearl white bonnet). Now a low
    # cool ambient keeps the shadow side readable, a warmer key and a violet-cool fill model the panels, and the
    # preview's OWN Environment tonemaps with AgX (soft highlight roll-off) at a per-paint exposure. Only this
    # SubViewport's WorldEnvironment changes: no project / global renderer setting.
    # over the plate the viewport is transparent; the (alpha 0) background colour is the plate's dark violet so filtered
    # silhouette edges blend toward the plate instead of a light fringe
    var over_plate: bool = preview != null and preview.transparent_bg
    studio_env.background_mode = Environment.BG_COLOR
    studio_env.background_color = Color(0.06,0.05,0.10,0.0) if over_plate else Color(0.10,0.10,0.14)
    studio_env.ambient_light_color = Color(0.80,0.82,0.92)
    studio_env.ambient_light_energy = 0.38
    studio_env.tonemap_mode = Environment.TONE_MAPPER_AGX
    studio_env.tonemap_exposure = float(STUDIO_EXPOSURE.get(active_variant,1.0))
    studio_key.light_color = Color(0.94, 0.94, 1.0)
    studio_key.light_energy = 1.48
    studio_fill.light_color = Color("#B168FF")
    studio_fill.light_energy = 1.10
    studio_practical.light_color = Color("#FFAD71")
    studio_practical.light_energy = 2.9

func _polish_preview_paint() -> void:
    if car is NitroGlbCar:
        var material: ShaderMaterial = car.paint_material
        material.set_shader_parameter("roughness", float(material.get_shader_parameter("roughness")) * 0.74)
        material.set_shader_parameter("gloss", float(material.get_shader_parameter("gloss")) * 1.10)

const HOME_YAW: float = -122.0 * PI / 180.0
const GARAGE_FILL: float = 0.87
const STUDIO_SHADOW_LAYER: int = 20
var _car_corners: Array[Vector3] = []
var _preview_wheels: String = ""

func _collect_car_corners() -> void:
    # Sample the visible model and wheels in turntable space, excluding the contact shadow.
    var pts: Array[Vector3] = []
    var inv: Transform3D = turntable.global_transform.affine_inverse()
    for n in car.find_children("*","MeshInstance3D",true,false):
        var mi: MeshInstance3D = n
        if str(mi.name).to_lower().contains("shadow"):
            mi.set_layer_mask_value(STUDIO_SHADOW_LAYER, true)
            mi.set_layer_mask_value(1, false)
            continue
        if mi.mesh == null or not mi.visible:
            continue
        var xf: Transform3D = inv*mi.global_transform
        for si in range(mi.mesh.get_surface_count()):
            var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
            for k in range(0,verts.size(),5):
                pts.append(xf*verts[k])
    _car_corners.clear()
    if pts.is_empty():
        var box := AABB(Vector3(-0.9,0,-2.2),Vector3(1.8,1.3,4.4))
        for i in range(8):
            _car_corners.append(box.get_endpoint(i))
    else:
        var ylo: float = INF
        var yhi: float = -INF
        for p in pts:
            ylo = minf(ylo,p.y)
            yhi = maxf(yhi,p.y)
        for band in range(3):
            var b0: float = lerpf(ylo,yhi,float(band)/3.0)
            var b1: float = lerpf(ylo,yhi,float(band+1)/3.0)+0.001
            for d in range(24):
                var dir := Vector2(cos(TAU*float(d)/24.0),sin(TAU*float(d)/24.0))
                var best: Vector3 = Vector3.ZERO
                var best_v: float = -INF
                for p2 in pts:
                    if p2.y < b0 or p2.y >= b1:
                        continue
                    var v: float = p2.x*dir.x+p2.z*dir.y
                    if v > best_v:
                        best_v = v
                        best = p2
                if best_v > -INF and not _car_corners.has(best):
                    _car_corners.append(best)
        # Highest and lowest points too.
        for p3 in pts:
            if p3.y >= yhi-0.001 or p3.y <= ylo+0.001:
                _car_corners.append(p3)
                if _car_corners.size() > 90:
                    break
func _fit_preview() -> void:
    if not is_instance_valid(camera) or not camera.is_inside_tree() or _car_corners.is_empty():
        return
    var focused: float = _focus_t
    if focused > 0.0:
        _apply_focus(0.0)          # fit from the whole-car camera, then go back to the wheel
    var aspect: float = float(preview.size.x) / maxf(float(preview.size.y), 1.0)
    var view: Transform3D = camera.global_transform.affine_inverse()
    # Fit the entire turn once. Orbiting changes yaw only, never the lens or camera position.
    var need: float = 0.0
    for degrees in range(0, 360, 5):
        var orbit := Transform3D(Basis(Vector3.UP, deg_to_rad(float(degrees))), turntable.position)
        for point in _car_corners:
            var p: Vector3 = view * (orbit * point)
            var depth: float = maxf(-p.z, 0.1)
            need = maxf(need, maxf(absf(p.x), absf(p.y) * aspect) / depth)
    camera.fov = rad_to_deg(2.0 * atan(need / (0.94 if menu_preview_only else GARAGE_FILL)))
    _home_xform = camera.transform
    _home_fov = camera.fov
    if focused > 0.0:
        _apply_focus(focused)
    _fit_reflection()

func _build_turntable() -> void:
    turntable = Node3D.new()
    turntable.name = "Turntable"
    turntable.rotation.y = HOME_YAW
    preview.add_child(turntable)
    camera = Camera3D.new()
    camera.name = "Garage camera"
    # Horizontal FOV (KEEP_WIDTH): the whole 4.2 m car stays inside the tall
    # card at every turntable angle, side-on included (it was cut off).
    camera.keep_aspect = Camera3D.KEEP_WIDTH
    # A low studio camera keeps the car grounded against the approved garage plate.
    camera.position = Vector3(0.0, 1.64, 9.6)
    camera.fov = 36.0
    preview.add_child(camera)
    camera.look_at(Vector3(0, 0.40, 0), Vector3.UP)
    camera.current = true
    # Screen-space grey gradient backdrop, parented to the camera.
    var backdrop := MeshInstance3D.new()
    backdrop.name = "Studio backdrop"
    var quad := QuadMesh.new()
    quad.size = Vector2(160,160)
    backdrop.mesh = quad
    var mat := ShaderMaterial.new()
    mat.shader = BACKDROP_SHADER
    mat.set_shader_parameter("centre_colour",Color(0.30,0.27,0.40))
    mat.set_shader_parameter("edge_colour",Color(0.075,0.078,0.11))
    mat.set_shader_parameter("ring_strength",0.10)
    var card: Vector2 = Vector2(preview.size)
    mat.set_shader_parameter("aspect",card.x/maxf(card.y,1.0))
    _backdrop_mat = mat
    backdrop.material_override = mat
    backdrop.position = Vector3(0,0,-60.0)
    backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    backdrop.visible = not preview.transparent_bg
    camera.add_child(backdrop)

func _build_reflection() -> void:
    # A reflected camera samples the same model and world at half resolution. It renders once
    # per visual change, so the stationary studio has only one continuously updating viewport.
    _reflection_view = SubViewport.new()
    _reflection_view.name = "Studio reflection buffer"
    _reflection_view.world_3d = preview.find_world_3d()
    _reflection_view.transparent_bg = true
    _reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(_reflection_view)
    _reflection_camera = Camera3D.new()
    _reflection_camera.keep_aspect = camera.keep_aspect
    _reflection_camera.set_cull_mask_value(STUDIO_SHADOW_LAYER, false)
    _reflection_view.add_child(_reflection_camera)
    _reflection_camera.current = true
    _reflection_material = ShaderMaterial.new()
    _reflection_material.shader = REFLECTION_SHADER
    if _floor_surface != null:
        _floor_surface.material = _reflection_material
        _floor_surface.texture = _reflection_view.get_texture()

func _fit_reflection() -> void:
    if _reflection_view == null:
        return
    _reflection_view.size = Vector2i((Vector2(preview.size) * 0.5).round()).max(Vector2i(2, 2))
    _reflection_camera.fov = camera.fov
    var pose: Transform3D = camera.transform
    var mirror := Vector3(1.0, -1.0, 1.0)
    # Roll keeps the mirrored basis right-handed. The compositing shader flips it upright.
    _reflection_camera.transform = Transform3D(Basis(pose.basis.x * mirror, -pose.basis.y * mirror,
        pose.basis.z * mirror), pose.origin * mirror)
    var ground_y: float = camera.unproject_position(Vector3.ZERO).y / maxf(float(preview.size.y), 1.0)
    _reflection_material.set_shader_parameter("floor_center", ground_y)
    _refresh_reflection()

func _refresh_reflection() -> void:
    if menu_preview_only and is_visible_in_tree():
        preview.render_target_update_mode = SubViewport.UPDATE_ONCE
    if _reflection_view != null and is_visible_in_tree():
        _reflection_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _set_preview_yaw(yaw: float) -> void:
    if _focus_t > 0.5:
        # Zoomed on a wheel: dragging orbits the camera round it instead of turning the car away.
        _focus_orbit += yaw - turntable.rotation.y
        _apply_focus(_focus_t)
        _refresh_reflection()
        return
    turntable.rotation.y = yaw
    _refresh_reflection()

func _reset_preview_pose() -> void:
    if _pose_return != null:
        _pose_return.kill()
        _pose_return = null
    preview_pointer = -1
    dragging = false
    if turntable != null:
        _set_preview_yaw(HOME_YAW)

func _return_preview_pose() -> void:
    var yaw: float = turntable.rotation.y
    var remaining: float = angle_difference(yaw, HOME_YAW)
    if absf(remaining) < 0.001:
        _set_preview_yaw(HOME_YAW)
        return
    _pose_return = create_tween()
    _pose_return.tween_method(_set_preview_yaw, yaw, yaw + remaining, 0.45) \
        .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _pose_return.tween_callback(func() -> void:
        _set_preview_yaw(HOME_YAW)
        _pose_return = null)

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT and dragging:
        _reset_preview_pose()

func _input(event: InputEvent) -> void:
    if display == null or not display.is_visible_in_tree():
        return
    if event is InputEventScreenTouch:
        _preview_press(event.index, event.position, event.pressed)
    elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
        _preview_press(-2, event.position, event.pressed)
    elif event is InputEventScreenDrag and dragging and preview_pointer == event.index:
        _set_preview_yaw(turntable.rotation.y + event.relative.x * 0.008)
    elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and dragging and preview_pointer == -2:
        _set_preview_yaw(turntable.rotation.y + event.relative.x * 0.008)

func _preview_press(index: int, position: Vector2, pressed: bool) -> void:
    if pressed and not dragging and display.get_global_rect().has_point(position):
        if _pose_return != null:
            _pose_return.kill()
            _pose_return = null
        preview_pointer = index
        dragging = true
    elif not pressed and preview_pointer == index:
        preview_pointer = -1
        dragging = false
        _return_preview_pose()

func _choose_red() -> void:
    _choose("red")

func _choose_white() -> void:
    _choose("white")

## Tests / tools: do not really change scene; the request is recorded instead.
var navigate_enabled: bool = true
var last_scene: String = ""
var track_button: Button

func _goto(scene: String) -> void:
    last_scene = scene
    if navigate_enabled:
        get_tree().change_scene_to_file(scene)

## BACK returns to where the garage was opened from (main menu or RACE SETUP).
func _back() -> void:
    if creative_page != "":
        var last: String = creative_page
        _open_creative("")
        var route: Button = _layout_root.find_child("LIVERY EDITOR" if last == "livery" else "TUNING & UPGRADES", true, false)
        if route != null:
            route.grab_focus.call_deferred()
        return
    var from_page: String = str(ProjectSettings.get_setting("nitro/garage_return","main"))
    ProjectSettings.set_setting("nitro/garage_return","main")
    ProjectSettings.set_setting("nitro/boot_page",from_page)
    _goto("res://scenes/boot.tscn")

## The track list, then back here.
func _pick_track() -> void:
    ProjectSettings.set_setting("nitro/track_return","garage")
    ProjectSettings.set_setting("nitro/boot_page","drive")
    _goto("res://scenes/boot.tscn")

func _drive() -> void:
    ProjectSettings.set_setting("nitro/selected_track",BOOT.current_track())
    _goto("res://scenes/race.tscn")

func _set_status() -> void:
    var info: Dictionary = CARS.info(active_variant)
    var prof: Dictionary = CARS.cosmetic_profile(active_variant)
    var factory: bool = COSMETICS.supported(prof)
    version_label.text = "SELECTED: "+str(info["paint"])+"  •  "+str(info["note"])
    if CARS.uses_factory_test_model(active_variant):
        version_label.text += "  •  FACTORY GLB"
    if factory:
        var choice: Dictionary = COSMETICS.current(active_variant,prof)
        var paint_name: String = _display_paint_name(choice, prof)
        version_label.text = "%s  •  %s  •  %s" % [paint_name,
            COSMETICS.wheel_name(choice)+" WHEELS","ORIGINAL" if COSMETICS.is_signature(choice,prof) else "CUSTOM"]
        if cosmetic_buttons.has("paint"):
            cosmetic_buttons["paint"].text = "PAINT: " + paint_name
        if cosmetic_buttons.has("wheels"):
            cosmetic_buttons["wheels"].text = "WHEELS: " + COSMETICS.wheel_name(choice)
        if creative_inspector != null:
            creative_inspector.text = "%s\n%s finish  •  %s wheels\n%s wheel finish  •  %s" % [
                paint_name, str(choice.get("paint_finish", "")).capitalize(),
                COSMETICS.wheel_name(choice), str(choice.get("wheel_finish", "")).capitalize(),
                "Signature" if COSMETICS.is_signature(choice, prof) else "Custom preset"]
    else:
        if cosmetic_buttons.has("paint"):
            cosmetic_buttons["paint"].text = "PAINT: ORIGINAL"
        if cosmetic_buttons.has("wheels"):
            cosmetic_buttons["wheels"].text = "WHEELS: ORIGINAL"
        if creative_inspector != null:
            creative_inspector.text = "Factory paint and wheels"
    _build_swatches(prof,factory)
    for key in cosmetic_buttons.keys():
        cosmetic_buttons[key].disabled = not factory
        cosmetic_buttons[key].tooltip_text = "" if factory else "This car has its factory paint only"
    if title_label != null:
        title_label.text = str(info["name"])
    if info_label != null:
        info_label.text = "BODY %.3f m   •   WHEELBASE %.3f m   •   %s" % [float(info["length"]),
            float(info["wheelbase"]),str(info.get("body","WIDEBODY"))]
    for key in paint_buttons.keys():
        var on: bool = key == active_variant
        var caption := (paint_buttons[key] as Button).find_child("Car caption", true, false) as Label
        caption.add_theme_color_override("font_color", T.SELECTED_TEXT if on else T.TEXT)
        UI.set_selected(paint_buttons[key] as Button, key == active_variant, "NWCardButton")
    _fill_stats()

## One swatch per paint preset of the selected car; the chosen one is ringed. A car without a palette (the R32
## FLAME AI test car) says so in words instead of showing dead buttons.
func _build_swatches(prof: Dictionary, factory: bool) -> void:
    if swatch_row == null:
        return
    var list: Array = COSMETICS.paints(prof) if factory else []
    var choice: Dictionary = COSMETICS.current(active_variant, prof) if factory else {}
    var current: int = COSMETICS.paint_index(choice, prof) if factory else -1
    if creative_page == "livery":
        _build_livery_swatches(list, current, str(choice.get("paint_color_hex", "")))
        return
    if _swatch_variant != active_variant or swatch_row.get_child_count() != list.size():
        _swatch_variant = active_variant
        for c in swatch_row.get_children():
            swatch_row.remove_child(c)
            c.queue_free()
        var n: int = maxi(1,list.size())
        var sep: float = 10.0*ui_unit
        var side: float = minf(swatch_row.size.y,(swatch_row.size.x-sep*float(n-1))/float(n)/1.35)
        if _swatch_side > 0.0:
            side = _swatch_side
        for i in range(list.size()):
            var b := _paint_button("Paint swatch %d" % i, list[i], "", _choose_paint.bind(i))
            b.custom_minimum_size = Vector2(side*1.35,side)
            b.size_flags_horizontal = Control.SIZE_FILL
            swatch_row.add_child(b)
    for i in range(swatch_row.get_child_count()):
        _set_paint_selected(swatch_row.get_child(i), i == current)
    swatch_note.visible = list.is_empty()
    swatch_row.visible = not list.is_empty()
    swatch_note.text = "" if factory else "THIS CAR HAS ITS FACTORY PAINT ONLY"

func _display_paint_name(choice: Dictionary, profile: Dictionary) -> String:
    var name_from_profile: String = COSMETICS.paint_name(choice, profile)
    if name_from_profile != "CUSTOM":
        return name_from_profile
    for entry in PALETTE:
        if str(choice.get("paint_color_hex", "")).nocasecmp_to(entry[1]) == 0:
            return str(entry[0]) + (" + STRIPES" if choice.get("livery_id", "") == "stripes" else "")
    return name_from_profile

func _choose_palette(color: String) -> void:
    var profile: Dictionary = CARS.cosmetic_profile(active_variant)
    if not COSMETICS.supported(profile):
        return
    var choice: Dictionary = COSMETICS.current(active_variant, profile)
    choice["paint_color_hex"] = color
    COSMETICS.save(active_variant, choice)
    _apply_cosmetic(choice)

func _choose_paint(index: int) -> void:
    var prof: Dictionary = CARS.cosmetic_profile(active_variant)
    if COSMETICS.supported(prof):
        _apply_cosmetic(COSMETICS.choose_paint(active_variant,prof,index))

func _signature() -> void:
    var prof: Dictionary = CARS.cosmetic_profile(active_variant)
    if not COSMETICS.supported(prof):
        return
    var choice: Dictionary = COSMETICS.reset_to_signature(active_variant,prof)
    _apply_cosmetic(choice)

func _next_paint() -> void:
    var prof: Dictionary = CARS.cosmetic_profile(active_variant)
    if COSMETICS.supported(prof):
        _apply_cosmetic(COSMETICS.next_paint(active_variant,prof))

func _next_wheels() -> void:
    var prof: Dictionary = CARS.cosmetic_profile(active_variant)
    if COSMETICS.supported(prof):
        _apply_cosmetic(COSMETICS.next_wheel(active_variant,prof))

## Live update of the preview: same car node, new paint / wheels only.
func _apply_cosmetic(choice: Dictionary) -> void:
    if car != null and car.has_method("apply_paint"):
        var wheels_changed: bool = _preview_wheels != str(choice.get("wheel_asset_id", ""))
        car.call("apply_paint", CARS.visual_choice(active_variant, choice))
        _polish_preview_paint()
        if wheels_changed:
            car.call("apply_wheels", choice)
            _preview_wheels = str(choice.get("wheel_asset_id", ""))
            _collect_car_corners()
            _fit_preview()
        _refresh_reflection()
    _set_status()
    _queue_portrait()

func _spawn_car() -> void:
    if car != null:
        turntable.remove_child(car)
        car.queue_free()
        car = null
    car = CARS.make(active_variant)
    car.set("shadow_height",0.012)
    # Wheel Factory 2.0: the garage shows the HQ wheel LOD (race cars use LOD0..2).
    if car is NitroGlbCar:
        (car as NitroGlbCar).showroom = true
    car.name = str(CARS.info(active_variant)["name"])+" "+active_variant
    _stance = STANCE.current(active_variant, _stance_model())
    _focus_clear()
    turntable.add_child(car)
    _polish_preview_paint()
    var choice: Dictionary = COSMETICS.current(active_variant, CARS.cosmetic_profile(active_variant))
    _preview_wheels = str(choice.get("wheel_asset_id", ""))
    _reset_preview_pose()
    _collect_car_corners()
    _fit_preview()
    _queue_portrait()

func _queue_portrait() -> void:
    if menu_preview_only:
        return
    var key := PORTRAIT.identity(active_variant)
    if DisplayServer.get_name() == "headless":
        return
    if not loading_portrait_only and (PORTRAIT.factory_plate(active_variant) != "" or PORTRAIT.matches(active_variant, key)):
        return
    if not RenderingServer.frame_post_draw.is_connected(_capture_portrait):
        RenderingServer.frame_post_draw.connect(_capture_portrait, CONNECT_ONE_SHOT)

func _capture_portrait() -> void:
    if not is_visible_in_tree() or preview == null or _reflection_view == null:
        return
    var variant := active_variant
    var key := PORTRAIT.identity(variant)
    if key.is_empty() or not is_inside_tree():
        return
    # Compose both camera images in their original shared coordinates. Crop only after
    # compositing, so all four tyre contacts stay registered in a portrait or landscape fit.
    var plate := SubViewport.new()
    plate.disable_3d = true
    plate.transparent_bg = true
    var factor := minf(1.0, 720.0 / maxf(preview.size.x, preview.size.y))
    plate.size = (Vector2(preview.size) * factor).round()
    plate.render_target_update_mode = SubViewport.UPDATE_ONCE
    add_child(plate)
    for reflected in [true, false]:
        var layer := TextureRect.new()
        layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        layer.size = plate.size
        layer.texture = _reflection_view.get_texture() if reflected else preview.get_texture()
        if reflected:
            layer.material = _reflection_material
        plate.add_child(layer)
    await RenderingServer.frame_post_draw
    if variant == active_variant and key == PORTRAIT.identity(variant):
        var still := PORTRAIT.store(variant, key, plate.get_texture().get_image())
        if still != null and loading_portrait_only:
            portrait_ready.emit(still)
    plate.queue_free()
    if loading_portrait_only:
        queue_free()

func _choose(chosen: String) -> void:
    if chosen == active_variant:
        return
    active_variant = CARS.select(chosen)
    _spawn_car()
    _apply_studio()
    _set_status()

func _action(caption: String,x: float,y: float,w: float,h: float,fn: Callable,sc: float) -> Button:
    var s: Vector2 = get_viewport_rect().size
    var button := Button.new()
    button.text = caption
    button.position = Vector2(s.x*x,s.y*y)
    button.size = Vector2(s.x*w,s.y*h)
    button.add_theme_font_size_override("font_size",int(18.0*sc))
    THEME_V2.style_button(button, sc)
    button.pressed.connect(fn)
    add_child(button)
    return button

func _unhandled_input(event: InputEvent) -> void:
    if not menu_preview_only and event.is_action_pressed("ui_cancel"):
        _back()

## The garage's own v2 theme (built in _build_ui for this layout).
func _theme_v2() -> Theme:
    return theme
