extends Node3D
## Nitro Wheelz TERRAIN-FIRST TRACK BUILDER (v0.1.25).
##
##   1. choose a COUNTRY (Japan / Poland / Ireland)
##   2. choose a LANDSCAPE (its archetypes) and the event (practice/club/pro)
##   3. GENERATE TERRAIN (again = a new landscape), look around (drag to
##      orbit, pinch to zoom, two fingers to pan / twist, VIEW angles)
##   4. DRAW ROAD on the tiles: green = on grade, amber = cut / fill / walls /
##      bridge, red = not buildable (with the reason)
##   5. the terrain adapts automatically around the road (cuts, fills,
##      retaining walls, bridges, cliff walls; only near the road)
##   6. DRIVE: the race loads the same saved world + road.
##
## Closed circuits (LOOP, CLOSE LOOP auto-connects the ends over buildable
## tiles) and open point-to-point routes (ROUTE). UNDO / REDO cover every
## road edit; the generated terrain itself is deterministic per seed.
const CAT = preload("res://scripts/world/terrain/terrain_catalog.gd")
const TOUCH_DIAG = preload("res://scripts/ui/touch_diagnostics.gd")
const FIELD = preload("res://scripts/world/terrain/terrain_field.gd")
const WORLD = preload("res://scripts/world/terrain/terrain_world.gd")
const STORE = preload("res://scripts/world/player_track_store.gd")
const FILE_DIALOG = preload("res://scripts/ui/track_file_dialog.gd")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const PROFILE = preload("res://scripts/world/terrain/road_profile.gd")
const GRID = preload("res://scripts/world/track_grid.gd")
const TRACK = preload("res://scripts/world/drift_track.gd")
const DNA = preload("res://scripts/world/track_dna.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const STEPS = preload("res://scripts/world/step_runner.gd")
const BUSY = preload("res://scripts/ui/busy_overlay.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME_V2 = preload("res://scripts/ui/v2/nw_theme.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const WORK = preload("res://scripts/ui/v2/creative/workspace.gd")
const DRAFT: String = "user://nitro_terrain_builder_draft.json"
const DRIVE_PATH: String = "user://nitro_track_terrain_drive.json"
const REBUILD_INTERVAL: float = 0.30
const VIEWS: Array[String] = ["3D","TOP","LOW"]
const VIEW_PITCH: Dictionary = {"3D":40.0,"TOP":82.0,"LOW":22.0}
const DIST_MIN: float = 90.0
const DIST_MAX: float = 1900.0

var stage: String = "setup"
var country: String = "japan"
var archetype: String = "jp_sakura"
var terrain_seed: int = 1
var event_mode: String = "club"
var topology: String = "loop"          # loop | route
var road_style := "circuit"
var route_start: Vector2i = Vector2i(-1,-1)
var generated_key: String = ""

var world: NitroTerrainWorld
var grid: NitroTrackGrid
var build_map: Dictionary = {}
var road_root: Node3D
var overlay_root: Node3D
var highlight: MeshInstance3D
var highlight_mat: StandardMaterial3D
var flash_time: float = 0.0
var camera: Camera3D

var mode: String = "draw"
var stroke_active: bool = false
var stroke_pointer: int = -1
var stroke_last: Vector2i = Vector2i(-1,-1)
var stroke_changed: bool = false
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var dirty: bool = false
var since_rebuild: float = 99.0
var adapt_pending: bool = false
var track_ok: bool = false
var last_eval: Dictionary = {}
var last_data: Dictionary = {}
var last_adapt: Dictionary = {}

# camera orbit
var cam_target: Vector3 = Vector3.ZERO
var cam_yaw: float = 0.0
var cam_pitch: float = 52.0
var cam_dist: float = 1150.0
var goal_target: Vector3 = Vector3.ZERO
var goal_dist: float = 1150.0
var goal_pitch: float = 52.0
var goal_yaw: float = 0.0
var view_index: int = 0
var touches: Dictionary = {}
var gesture_active: bool = false
var g_start_dist: float = 1.0
var g_start_angle: float = 0.0
var g_start_cam_dist: float = 1000.0
var g_start_yaw: float = 0.0
var g_anchor: Vector3 = Vector3.ZERO
var orbit_pointer: int = -1
var orbit_last: Vector2 = Vector2.ZERO

# ui
var ui_unit: float = 1.0
var ui_root: Control
var header_rect: Rect2 = Rect2()
var map_rect: Rect2 = Rect2()
var title_label: Label
var editor_title: Label
var status_label: Label
var desc_label: Label
var setup_box: Control
var build_box: Control
var buttons: Dictionary = {}
var workspace_layout: Dictionary
var landscape_buttons: Rect2
var build_details: Label
var terrain_details_open: bool = false
var _file_gate: String = ""
var _last_fog: float = -1.0
var pending_panel: Panel
var pending_label: Label
var dim_rect: ColorRect
# Camera line-of-sight cache (v0.1.27): effective pitch that keeps the
# building area visible over mountain walls.
var _cam_key: String = ""
var view_pitch: float = 40.0
var _pitch_goal: float = 40.0
## v0.1.27: in the game, long jobs run in frame slices behind a loading
## animation; tests (a scripted SceneTree) keep the synchronous calls.
var ui_async: bool = false
var busy_running: bool = false
## v0.1.27 navigation: MOVE mode (one finger pans while building), pan on a
## fixed ground plane (no jumps over mountains), fling, twist dead zone,
## auto-scroll when a stroke reaches the map edge.
var pan_mode: bool = false
var pan_pointer: int = -1
var pan_plane_y: float = 0.0
var pan_anchor: Vector3 = Vector3.ZERO
var pan_vel: Vector2 = Vector2.ZERO
var pan_last_t: int = 0
# v0.1.32 mobile QA: the map rectangle of each stage (BUILD has only two
# button rows: the old SETUP rectangle left a dead strip above them), the
# camera lift over terrain (eased per frame, never inside an input event)
# and a pending occlusion-pitch update while a finger moves the map.
var map_rect_setup: Rect2 = Rect2()
var map_rect_build: Rect2 = Rect2()
var cam_lift: float = 0.0
var _pitch_dirty: bool = false
## Developer touch diagnostics: what the map received (see touch_diagnostics.gd).
var diag_events: PackedStringArray = []
var diag_rebuilds: int = 0
var diag_camera_rebuilds: int = 0
var diag_generate_ms: int = 0
var diag_adapt_ms: int = 0
var _adapt_t0: int = 0

## Lines for DEVELOPER > TOUCH DIAGNOSTICS (touch_diagnostics.gd).
func diag_text() -> String:
    return "BUILDER %s  %s  navigating %s  busy %s  touches %s\nmap rect %s  cam %.0f m  pitch %.1f (goal %.1f)  lift %.1f m\nterrain: last generate %d ms (sliced)  road fits %d, last %d ms  fits during a camera move: %d\n%s" % [
        stage.to_upper(),"MOVE" if pan_mode else mode.to_upper(),str(navigating()),str(busy_running),str(touches.keys()),
        str(map_rect),cam_dist,view_pitch,_pitch_goal,cam_lift,diag_generate_ms,diag_rebuilds,diag_adapt_ms,
        diag_camera_rebuilds,"\n".join(diag_events)]
var stroke_pos: Vector2 = Vector2(-1,-1)
var g_twist_on: bool = false
var g_plane_y: float = 0.0
var dialog: Control
var dialog_focus_hidden := true
var dialog_previous_focus: Control
## Saved track being edited (SAVE overwrites it; SAVE AS NEW makes a copy).
var loaded_path: String = ""
var loaded_name: String = ""
var source_signature: String = ""
var _adapt_again: bool = false

func _ready() -> void:
    STYLE.ensure_settings()
    ui_async = get_tree().get_script() == null
    grid = TT.new_grid()
    _build_scene_nodes()
    TOUCH_DIAG.attach(self)
    var edit_path: String = str(ProjectSettings.get_setting("nitro/terrain_edit_track",""))
    ProjectSettings.set_setting("nitro/terrain_edit_track","")
    var loaded: bool = false
    if edit_path != "":
        loaded = load_track_file(edit_path)
    if not loaded:
        _load_draft()
    elif edit_path == DRIVE_PATH:
        _restore_draft_owner(JSON.parse_string(FileAccess.get_file_as_string(DRAFT)) if FileAccess.file_exists(DRAFT) else null)
    _build_ui()
    get_viewport().size_changed.connect(_on_resize)
    var enter := func() -> void:
        if stage == "build":
            _enter_build()
        else:
            _enter_setup()
    if ui_async:
        _enter_setup_ui_only()
        _generate_async(false,enter,"LOADING TRACK" if loaded else "GENERATING TERRAIN")
        return
    generate_terrain(false)
    enter.call()

# ------------------------------------------------------------------ scene

func _build_scene_nodes() -> void:
    road_root = Node3D.new()
    road_root.name = "Road preview"
    add_child(road_root)
    overlay_root = Node3D.new()
    overlay_root.name = "Buildability overlay"
    add_child(overlay_root)
    highlight = MeshInstance3D.new()
    highlight.name = "Touched tile"
    var quad := PlaneMesh.new()
    quad.size = Vector2(GRID.CELL_M,GRID.CELL_M)*0.94
    highlight.mesh = quad
    highlight_mat = StandardMaterial3D.new()
    highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    highlight_mat.no_depth_test = true
    highlight_mat.albedo_color = Color(1,0.16,0.56,0.0)
    highlight.material_override = highlight_mat
    add_child(highlight)
    camera = Camera3D.new()
    camera.name = "Builder camera"
    camera.fov = 50.0
    camera.near = 1.0
    camera.far = 9000.0
    add_child(camera)
    camera.current = true

func descriptor() -> Dictionary:
    var desc:=CAT.descriptor(archetype,terrain_seed,-1,event_mode)
    desc["road_style"]=road_style
    return desc

## (Re)generate the landscape for the current selection. new_seed = true
## rolls a new terrain seed ("NEW LANDSCAPE").
func generate_terrain(new_seed: bool = true) -> void:
    if ui_async:
        _generate_async(new_seed)
        return
    if new_seed:
        _roll_seed()
    if world != null:
        remove_child(world)
        world.queue_free()
    world = WORLD.new()
    world.name = "Terrain world"
    world.setup(descriptor())
    world.field.bake()
    add_child(world)
    world.build()
    world.set_fog_scale(0.0)
    _last_fog = -1.0
    build_map = world.field.build_map()
    generated_key = "%s/%d" % [archetype,terrain_seed]
    _rebuild_overlay()
    dirty = true
    adapt_pending = true
    _rebuild_preview()
    _adapt_now()
    if title_label != null:
        _refresh_titles()

func _roll_seed() -> void:
    terrain_seed = (terrain_seed*1103515245+12345+int(Time.get_ticks_usec()%9973)) % 999983
    if terrain_seed <= 0:
        terrain_seed += 1

## generate_terrain() in frame slices behind the loading animation (field
## bake -> terrain chunks -> scenery chunks -> road fit), then `then`.
func _generate_async(new_seed: bool, then: Callable = Callable(), title: String = "GENERATING TERRAIN") -> void:
    if busy_running:
        return
    busy_running = true
    var gen_t0: int = Time.get_ticks_msec()
    var b: NitroBusy = BUSY.open(self,title)
    b.set_text(title,"%s • %s" % [str(CAT.info(archetype)["name"]),str(CAT.info(archetype)["country"]).to_upper()])
    await get_tree().process_frame
    await get_tree().process_frame
    if new_seed:
        _roll_seed()
    var w: NitroTerrainWorld = WORLD.new()
    w.name = "Terrain world"
    w.setup(descriptor())
    await STEPS.run_sliced(w.field.bake_steps(),get_tree(),35.0,func(f: float): b.set_progress(f*0.25))
    if world != null:
        remove_child(world)
        world.queue_free()
    world = w
    add_child(w)
    await STEPS.run_sliced(w.build_steps(),get_tree(),35.0,func(f: float): b.set_progress(0.25+f*0.6))
    world.set_fog_scale(0.0)
    _last_fog = -1.0
    build_map = world.field.build_map()
    generated_key = "%s/%d" % [archetype,terrain_seed]
    _rebuild_overlay()
    dirty = true
    adapt_pending = true
    _rebuild_preview()
    diag_generate_ms = Time.get_ticks_msec()-gen_t0
    b.set_text("FITTING THE ROAD","CUT / FILL • BRIDGES • SCENERY")
    await _adapt_sliced(b)
    if title_label != null:
        _refresh_titles()
    b.close()
    busy_running = false
    if then.is_valid():
        then.call()

func _rebuild_overlay() -> void:
    for child in overlay_root.get_children():
        overlay_root.remove_child(child)
        child.queue_free()
    # Buildability squares: painted by the terrain shader, so they always
    # lie ON the ground (v0.1.27; flat quads used to sink into slopes).
    var half0 := Vector2(grid.cols,grid.rows)*GRID.CELL_M*0.5
    _refresh_tile_marks()
    world.ground_mat.set_shader_parameter("tile_origin",-half0)
    world.ground_mat.set_shader_parameter("tile_count",Vector2(grid.cols,grid.rows))
    world.ground_mat.set_shader_parameter("tile_size",GRID.CELL_M)
    _show_tiles(stage == "build")
    # Tile grid lines draped on the terrain.
    var st2 := SurfaceTool.new()
    st2.begin(Mesh.PRIMITIVE_TRIANGLES)
    var half := Vector2(grid.cols,grid.rows)*GRID.CELL_M*0.5
    for x2 in range(grid.cols+1):
        var px: float = -half.x+float(x2)*GRID.CELL_M
        _drape(st2,Vector2(px,-half.y),Vector2(px,half.y),0.9 if (x2 == 0 or x2 == grid.cols) else 0.32)
    for y2 in range(grid.rows+1):
        var pz: float = -half.y+float(y2)*GRID.CELL_M
        _drape(st2,Vector2(-half.x,pz),Vector2(half.x,pz),0.9 if (y2 == 0 or y2 == grid.rows) else 0.32)
    var lines: ArrayMesh = st2.commit()
    var lm := StandardMaterial3D.new()
    lm.vertex_color_use_as_albedo = true
    lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    lm.cull_mode = BaseMaterial3D.CULL_DISABLED
    lines.surface_set_material(0,lm)
    var ln := MeshInstance3D.new()
    ln.name = "Tile grid"
    ln.mesh = lines
    overlay_root.add_child(ln)

## v0.1.32 (owner: "large coloured squares in a regular grid around the
## track" - in the mountains the map read as a building grid): markers are
## guidance near the road, not a carpet over the landscape.
##  * green "you can build here" only next to the open ends of the road;
##  * amber / red only within 2 tiles of the road (before the first tile:
##    faint red where nothing can be built);
##  * road tiles and everything else: no marker (the landscape shows).
func _refresh_tile_marks() -> void:
    if world == null or world.ground_mat == null or build_map.is_empty():
        return
    var cols: Array[Color] = [Color(0.25,0.95,0.45),Color(1.0,0.72,0.12),Color(1.0,0.18,0.20)]
    var road: Array = grid.links.keys()
    var ends: Array = []
    for r in road:
        if grid.degree(r) < 2:
            ends.append(r)
    var img := Image.create(grid.cols,grid.rows,false,Image.FORMAT_RGBA8)
    for y in range(grid.rows):
        for x in range(grid.cols):
            var c := Vector2i(x,y)
            var st: int = int(build_map[c]["state"])
            var a: float = 0.0
            if not grid.is_road(c):
                var near: int = 99
                for r in road:
                    near = mini(near,maxi(absi(r.x-c.x),absi(r.y-c.y)))
                if road.is_empty():
                    a = 0.45 if st == 2 else 0.0
                elif st == 0:
                    for e in ends:
                        if absi(e.x-c.x)+absi(e.y-c.y) == 1:
                            a = 0.85
                            break
                elif near <= 2:
                    a = 0.55 if st == 1 else 0.70
            img.set_pixel(x,y,Color(cols[st].r,cols[st].g,cols[st].b,a))
    world.ground_mat.set_shader_parameter("tile_tex",ImageTexture.create_from_image(img))

func _show_tiles(on: bool) -> void:
    overlay_root.visible = on
    if world != null and world.ground_mat != null:
        world.ground_mat.set_shader_parameter("tiles",1.0 if on else 0.0)

func _drape(st: SurfaceTool, a: Vector2, b: Vector2, width: float) -> void:
    var d: Vector2 = (b-a)
    var steps: int = maxi(1,int(d.length()/8.0))
    var n := Vector2(-d.y,d.x).normalized()*width
    var col := Color(1,1,1,0.16) if width < 0.8 else Color(STYLE.PINK.r,STYLE.PINK.g,STYLE.PINK.b,0.8)
    for i in range(steps):
        var p0: Vector2 = a+d*float(i)/float(steps)
        var p1: Vector2 = a+d*float(i+1)/float(steps)
        var y0: float = world.height_at(p0.x,p0.y)+0.7
        var y1: float = world.height_at(p1.x,p1.y)+0.7
        var q: Array = [Vector3(p0.x-n.x,y0,p0.y-n.y),Vector3(p0.x+n.x,y0,p0.y+n.y),
            Vector3(p1.x-n.x,y1,p1.y-n.y),Vector3(p1.x+n.x,y1,p1.y+n.y)]
        for k in [0,1,2,2,1,3]:
            st.set_color(col)
            st.add_vertex(q[k])

# --------------------------------------------------------------------- ui

const TOOL_ICONS := {
    "UNDO": "undo",
    "REDO": "redo",
    "CLEAR": "clear",
    "FIT": "fit",
    "MOVE": "pan",
}

func _build_ui() -> void:
    workspace_layout = WORK.editor_layout(get_viewport())
    var layout := workspace_layout
    ui_unit = layout.u
    var mobile: bool = layout.mobile
    var layer := CanvasLayer.new()
    layer.layer = 8
    add_child(layer)
    ui_root = Control.new()
    ui_root.name = "Terrain builder UI"
    ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui_root.theme = WORK.editor_theme(layout)
    layer.add_child(ui_root)
    ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var bounds: Rect2 = WORK.edit_bounds(layout)
    var gap: float = (4.0 if mobile else 5.0) * ui_unit
    var row: float = layout.target
    var step: float = row + gap
    header_rect = WORK.editor_header_rect(bounds, layout)
    WORK.dock(ui_root, header_rect, layout, true)
    var header := WORK.editor_header(ui_root, header_rect, layout, "TERRAIN BUILDER", _guarded.bind("_back"), _help)
    editor_title = header.title
    title_label = header.name
    buttons["BACK"] = header.back
    buttons["HELP"] = header.help
    var top: float = header_rect.end.y + gap
    var bottom := WORK.editor_bottom(bounds, layout)
    var files_y := bottom - row
    var setup_bottom := files_y - step
    var setup_start: float = setup_bottom - (3.0 if mobile else 2.0) * step
    var setup_y: float = setup_start - (59.0 if mobile else 26.0) * ui_unit
    map_rect_setup = Rect2(bounds.position.x, top, bounds.size.x, setup_y - gap - top)
    setup_box = Control.new()
    setup_box.name = "Setup"
    setup_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui_root.add_child(setup_box)
    WORK.dock(setup_box, Rect2(bounds.position.x, setup_y, bounds.size.x, bounds.end.y - setup_y), layout, false)
    var inset: float = 10.0 * ui_unit
    var left: float = bounds.position.x + inset
    var width: float = bounds.size.x - 2.0 * inset
    _row(setup_box, [["JAPAN","_pick_country","japan"],["POLAND","_pick_country","poland"],["IRELAND","_pick_country","ireland"]],
        setup_start, row, left, width, "country_")
    var picker_width := width if mobile else (width - gap) * 0.5
    landscape_buttons = Rect2(left, setup_start + step, picker_width, row)
    _landscape_row()
    var event_left := left if mobile else landscape_buttons.end.x + gap
    var event_y := setup_start + (2.0 if mobile else 1.0) * step
    _row(setup_box, [["PRACTICE","_pick_event","practice"],["CLUB EVENT","_pick_event","club"],["PRO EVENT","_pick_event","pro"]],
        event_y, row, event_left, picker_width, "event_")
    _row(setup_box, [["GENERATE TERRAIN","_generate_pressed",null],["VIEW","_cycle_view",null],
        ["DRAW ROAD","_enter_build",null]], setup_bottom, row, left, width, "")
    desc_label = UI.label("", "NWSmall", true)
    desc_label.name = "Landscape description"
    var description_pad := (6.0 if mobile else 2.0) * ui_unit
    WORK.place(setup_box, desc_label, Rect2(left, setup_y + description_pad, width, setup_start - setup_y - 2.0 * description_pad))
    dim_rect = ColorRect.new()
    dim_rect.name = "Pending dim"
    dim_rect.color = Color(0.0, 0.0, 0.0, 0.42)
    dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    WORK.place(setup_box, dim_rect, map_rect_setup)
    pending_panel = Panel.new()
    pending_panel.name = "Pending generation"
    pending_panel.theme_type_variation = "NWModal"
    pending_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var notice_size := Vector2(map_rect_setup.size.x * 0.84, 116.0 * ui_unit)
    WORK.place(setup_box, pending_panel, Rect2(map_rect_setup.get_center() - notice_size * 0.5, notice_size))
    pending_label = UI.label("", "NWBody", true, HORIZONTAL_ALIGNMENT_CENTER)
    pending_label.name = "Pending text"
    WORK.place(pending_panel, pending_label, Rect2(Vector2.ZERO, notice_size))
    build_box = Control.new()
    build_box.name = "Build"
    build_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui_root.add_child(build_box)

    var tool_items := [["DRAW","_set_draw",null], ["ERASE","_set_erase",null], ["UNDO","_undo",null],
        ["REDO","_redo",null], ["CLEAR","_clear",null]]
    var files: Array = [["OPEN","_open_tracks",null],["SAVE","_save",null],["SAVE AS","_request_save_as",null],
        ["RENAME","_request_rename",null],["DRIVE","_drive",null]]
    var tools_y: float = files_y - 2.0 * step
    var info_height := 24.0 * ui_unit
    if terrain_details_open:
        info_height += step + (72.0 * ui_unit if mobile else 0)
    map_rect_build = Rect2(bounds.position.x, top, bounds.size.x, tools_y - info_height - top)
    WORK.dock(build_box, Rect2(bounds.position.x, map_rect_build.end.y, bounds.size.x, bounds.end.y - map_rect_build.end.y), layout, false)
    var status_rect := Rect2(left, map_rect_build.end.y, width, 24.0 * ui_unit)
    _row(build_box, tool_items, tools_y, row, bounds.position.x, bounds.size.x, "")
    var options := Rect2(bounds.position.x, tools_y + step, bounds.size.x, row)
    var mode_cell := WORK.cell(options, gap, 5, 0)
    _button(build_box, "EVENT", "_cycle_event", mode_cell, "EVENT")
    _button(build_box, "ROAD", "_toggle_topology", WORK.cell(options, gap, 5, 1), "b_LOOP")
    _button(build_box, "AUTO", "_auto", WORK.cell(options, gap, 5, 2), "b_AUTO")
    _button(build_box, "VIEW", "_cycle_view", WORK.cell(options, gap, 5, 3), "b_VIEW")
    _button(build_box, "LESS" if terrain_details_open else "DETAILS", "_toggle_details", WORK.cell(options, gap, 5, 4), "DETAILS")
    var extra := Rect2(left, tools_y - step, width, row)
    _button(build_box, "CLOSE LOOP", "_close_loop", WORK.cell(extra, gap, 2, 0), "b_CLOSE").visible = terrain_details_open
    _button(build_box, "SURFACE", "_toggle_surface", WORK.cell(extra, gap, 2, 1), "SURFACE").visible = terrain_details_open
    _row(ui_root, files, files_y, row, bounds.position.x, bounds.size.x, "b_")
    var floating := Rect2(map_rect_build.end - Vector2(row + gap, row + gap), Vector2(row, row))
    _button(build_box, "FIT", "_fit", floating, "FIT").set_meta("map_tool", true)
    floating.position.y -= step
    _button(build_box, "MOVE", "_toggle_pan", floating, "MOVE").set_meta("map_tool", true)
    for key in TOOL_ICONS:
        WORK.tool_icon(buttons[key], TOOL_ICONS[key], str(key).capitalize(), layout)
    status_label = UI.label("", "NWSmall", true)
    status_label.name = "Status"
    if mobile:
        status_label.max_lines_visible = 1
        status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    WORK.place(build_box, status_label, status_rect)
    if mobile:
        build_details = UI.label("", "NWSmall", true)
        build_details.name = "Terrain details"
        WORK.place(build_box, build_details, Rect2(left, status_rect.end.y, width, 68.0 * ui_unit))
    else:
        build_details = null
    var recorder := get_node_or_null("/root/BlackBox")
    if recorder != null and recorder.active:
        var bug_rect := Rect2(bounds.position.x + gap, top + gap, 150.0 * ui_unit, row)
        buttons["REPORT BUG"] = WORK.button(ui_root, bug_rect, layout, "REPORT BUG", recorder.report_bug)
        buttons["REPORT BUG"].set_meta("map_tool", true)
    _sync_map_rect()
    _enter_setup_ui_only()
    _refresh_titles()

func _help() -> void:
    if stage == "setup":
        FILE_DIALOG.editor_list(self, ui_root, "TERRAIN BUILDER HELP",
            "Choose a country, landscape and event. GENERATE TERRAIN creates the world; DRAW ROAD opens Track Builder 3D.

" +
            "Drag to move the map. Pinch to zoom and twist two fingers to rotate. VIEW switches camera modes.

" +
            "OPEN loads an existing road and its landscape. Available file actions apply to the current road.")
    else:
        FILE_DIALOG.editor_list(self, ui_root, "TRACK BUILDER 3D HELP",
            "DRAW connects adjacent tiles. ERASE removes a tile. MOVE pans without editing. Pinch to zoom and twist to rotate. FIT frames the road.

" +
            "ROAD switches between a circuit and a point-to-point route. AUTO draws a road and DETAILS exposes surface and closure tools.

" +
            "UNDO and REDO step through edits. SAVE updates this file, SAVE AS makes a copy, RENAME keeps its identity and DRIVE starts a test run.")

func _toggle_details() -> void:
    terrain_details_open = not terrain_details_open
    _on_resize(false)
    (buttons["DETAILS"] as Button).grab_focus(dialog_focus_hidden)

func _sync_map_rect() -> void:
    map_rect = map_rect_build if stage == "build" else map_rect_setup

func _row(parent: Control, items: Array, y: float, h: float, left: float, width: float, prefix: String) -> void:
    var gap: float = (4.0 if workspace_layout.mobile else 5.0) * ui_unit
    var row := Rect2(left, y, width, h)
    for k in range(items.size()):
        var it: Array = items[k]
        var key: String = prefix+(str(it[2]) if it[2] != null else str(it[0]))
        _button(parent,str(it[0]),str(it[1]),WORK.cell(row, gap, items.size(), k),key,
            str(it[2]) if it[2] != null else null)

func _landscape_row() -> void:
    for key in buttons.keys():
        if str(key).begins_with("land_"):
            var old: Button = buttons[key]
            old.queue_free()
            buttons.erase(key)
    var items: Array = []
    for a in CAT.of_country(country):
        items.append([str(CAT.info(a)["short"]),"_pick_landscape",a])
    _row(setup_box, items, landscape_buttons.position.y, landscape_buttons.size.y,
        landscape_buttons.position.x, landscape_buttons.size.x, "land_")

## v0.1.32: buttons stay pressable while the terrain adapts (the compact
## pill lets touches through); only actions that would change or leave the
## world wait for it.
const BUSY_SAFE: Array[String] = ["_toggle_pan","_fit","_cycle_view"]

func _guarded(method: String, arg: Variant = null) -> void:
    if busy_running and not BUSY_SAFE.has(method):
        _status("UPDATING TERRAIN • ONE MOMENT",false)
        return
    if arg == null:
        call(method)
    else:
        call(method,arg)

func _button(parent: Control, text: String, method: String, rect: Rect2, key: String, arg: Variant = null) -> Button:
    var caption: String = text
    var b := WORK.button(parent, rect, workspace_layout, caption, _guarded.bind(method, arg), key)
    buttons[key] = b
    return b

## The selection differs from the landscape on screen (not generated yet).
func is_pending() -> bool:
    return world == null or str(world.desc.get("archetype","")) != archetype

func _refresh_titles() -> void:
    if title_label == null:
        return
    var inf: Dictionary = CAT.info(archetype)
    var pending: bool = is_pending()
    editor_title.text = "TRACK BUILDER 3D" if stage == "build" else "TERRAIN BUILDER"
    if loaded_name != "":
        title_label.text = loaded_name.to_upper()
    elif stage == "build":
        title_label.text = _default_name()
    else:
        title_label.text = "%s • %s" % [str(CAT.COUNTRY_NAMES[country]), str(inf["name"])]
    if pending_panel != null:
        pending_panel.visible = pending and stage == "setup"
        dim_rect.visible = pending and stage == "setup"
        pending_label.text = "%s • %s\nNOT GENERATED YET\nTAP  GENERATE TERRAIN" % [str(CAT.COUNTRY_NAMES[country]),str(inf["name"])]
    if buttons.has("DRAW ROAD"):
        (buttons["DRAW ROAD"] as Button).disabled = pending
    title_label.tooltip_text = title_label.text
    var desc_break := "\n" if workspace_layout.mobile else "  •  "
    desc_label.text = "%s%sROAD GRADE %s • EVENT %s" % [inf["desc"], desc_break, inf["grade_hint"], event_mode.to_upper()]
    for c in CAT.COUNTRIES:
        if buttons.has("country_"+c):
            (buttons["country_"+c] as Button).theme_type_variation = "NWSelected" if c == country else ""
    for a in CAT.ORDER:
        if buttons.has("land_"+a):
            (buttons["land_"+a] as Button).theme_type_variation = "NWSelected" if a == archetype else ""
    for e in CAT.EVENT_MODES:
        if buttons.has("event_"+e):
            (buttons["event_"+e] as Button).theme_type_variation = "NWSelected" if e == event_mode else ""
    var gen: Button = buttons.get("GENERATE TERRAIN",null)
    if gen != null:
        gen.text = "NEW LANDSCAPE" if generated_key == "%s/%d" % [archetype,terrain_seed] else "GENERATE TERRAIN"
    if buttons.has("DRAW"):
        buttons["SURFACE"].text="ROAD SURFACE" if road_style=="road" else "CIRCUIT SURFACE"
        buttons["EVENT"].text=TRACK.EVENT_LAYOUT.MODES.get(event_mode,"Practice")
        (buttons["DRAW"] as Button).theme_type_variation = "NWSelected" if mode == "draw" and not pan_mode else ""
        if buttons.has("MOVE"):
            (buttons["MOVE"] as Button).theme_type_variation = "NWSelected" if pan_mode else ""
        (buttons["ERASE"] as Button).theme_type_variation = "NWSelected" if mode == "erase" and not pan_mode else ""
        (buttons["b_LOOP"] as Button).text = "TRACK" if topology == "loop" else "ROAD"
        (buttons["b_LOOP"] as Button).theme_type_variation = "NWSelected"
        (buttons["b_CLOSE"] as Button).disabled = topology != "loop"
        var rename: Button = buttons["b_RENAME"]
        rename.disabled = not STORE.owned_path(loaded_path)
        rename.tooltip_text = "Save a copy before renaming." if rename.disabled else ""
        var close: Button = buttons["b_CLOSE"]
        close.tooltip_text = "Switch to Loop to close the road." if close.disabled else ""
        _refresh_file_actions()

func _status(text: String, ok: bool) -> void:
    if status_label == null:
        return
    status_label.text = text
    status_label.tooltip_text = text
    if stage == "setup":
        desc_label.tooltip_text = text
        if not ok:
            desc_label.text = text
    if build_details != null:
        build_details.visible = terrain_details_open
        build_details.text = "%s  •  SEED %d  •  %s  •  %d TILES\nBridges and retaining walls fit automatically." % [
            str(CAT.info(archetype)["name"]), terrain_seed, topology.to_upper(), grid.tile_count()]
    _refresh_file_actions()
    status_label.add_theme_color_override("font_color",Color(0.55,0.95,0.77) if ok else Color(1.0,0.62,0.45))

func _refresh_file_actions() -> void:
    if not buttons.has("b_DRIVE"):
        return
    buttons["UNDO"].disabled = undo_stack.is_empty()
    buttons["REDO"].disabled = redo_stack.is_empty()
    var reason: String = ""
    if busy_running or stroke_active or adapt_pending:
        reason = "Wait for the road fit to finish."
    elif is_pending():
        reason = "Generate the selected landscape first."
    elif not track_ok:
        reason = "Finish a valid %s first." % topology
    if _file_gate != reason or (buttons["b_DRIVE"] as Button).disabled != (reason != ""):
        _file_gate = reason
        for key in ["b_SAVE", "b_SAVE AS", "b_DRIVE"]:
            var button: Button = buttons[key]
            button.disabled = reason != ""
            button.tooltip_text = reason

func _on_resize(refit: bool = true) -> void:
    var old_status: String = status_label.text
    var old_color: Color = status_label.get_theme_color("font_color")
    ui_root.hide()
    ui_root.get_parent().queue_free()
    buttons.clear()
    _build_ui()
    _status(old_status, true)
    status_label.add_theme_color_override("font_color", old_color)
    if refit:
        _fit()

# ------------------------------------------------------------ setup stage

## Bars only (no camera fit) while the first landscape is still loading.
func _enter_setup_ui_only() -> void:
    setup_box.visible = stage != "build"
    build_box.visible = stage == "build"
    _refresh_titles()

func _enter_setup() -> void:
    stage = "setup"
    _enter_setup_ui_only()
    _show_tiles(false)
    view_index = 0
    _set_view("3D")
    _fit()
    _status("DRAG TO MOVE • PINCH TO ZOOM • TWIST TO ROTATE • GENERATE FOR A NEW LANDSCAPE",true)

func _enter_build() -> void:
    if is_pending():
        _status("GENERATE THE SELECTED LANDSCAPE FIRST",false)
        return
    stage = "build"
    _enter_setup_ui_only()
    _show_tiles(true)
    _set_view("TOP" if grid.tile_count() == 0 else "3D")
    _fit()
    _update_status()
    _save_draft()

func _pick_country(c: String) -> void:
    if c == country:
        return
    country = c
    var list: Array[String] = CAT.of_country(c)
    archetype = list[0]
    _landscape_row()
    _refresh_titles()

func _pick_landscape(a: String) -> void:
    archetype = a
    _refresh_titles()

func _cycle_event() -> void:
    var modes:=["practice","club","pro"]
    _pick_event(modes[(modes.find(event_mode)+1)%3])

func _pick_event(e: String) -> void:
    event_mode = e
    if world != null:
        world.desc["event_mode"] = e
        if world.scenery != null:
            world.scenery._build_venue()
        _after_edit()
    _refresh_titles()
    _save_draft()

func _generate_pressed() -> void:
    var again: bool = generated_key == "%s/%d" % [archetype,terrain_seed]
    if ui_async:
        _generate_async(again,_after_generate)
        return
    generate_terrain(again)
    _after_generate()

## v0.1.27: a new landscape keeps the WHOLE drawn road (no more scattered
## pieces): it is re-fitted to the new terrain; tiles that are red there
## are reported (ERASE them or CLEAR) instead of silently cut out.
func _after_generate() -> void:
    var red: int = 0
    for c in grid.links.keys():
        if int(build_map[c]["state"]) >= 2:
            red += 1
            _flash(c,false)
    _refresh_titles()
    _fit()
    _save_draft()
    if red > 0:
        _status("TERRAIN %s • YOUR ROAD CROSSES %d RED TILE%s HERE • ERASE THEM OR CLEAR" % [str(CAT.info(archetype)["name"]),red,"" if red == 1 else "S"],false)
    else:
        _status("TERRAIN %s • SEED %d • %s" % [str(CAT.info(archetype)["name"]),terrain_seed,_map_summary()],true)

func _map_summary() -> String:
    var cnt: Array = [0,0,0]
    for c in build_map.keys():
        cnt[int(build_map[c]["state"])] += 1
    return "%d GREEN / %d AMBER / %d RED TILES" % cnt

func _drop_unbuildable_tiles() -> void:
    var removed: int = 0
    for c in grid.links.keys():
        if int(build_map[c]["state"]) >= 2:
            grid.erase(c)
            removed += 1
    if removed > 0:
        dirty = true
        _rebuild_preview()
        _adapt_now()

# ------------------------------------------------------------------ camera

func _set_view(name: String) -> void:
    view_index = maxi(VIEWS.find(name),0)
    goal_pitch = float(VIEW_PITCH[name])

func _cycle_view() -> void:
    view_index = (view_index+1)%VIEWS.size()
    goal_pitch = float(VIEW_PITCH[VIEWS[view_index]])
    if VIEWS[view_index] == "LOW":
        goal_dist = minf(goal_dist,520.0)
    _status("VIEW %s • TWO FINGERS: PINCH ZOOM, DRAG PAN, TWIST ROTATE" % VIEWS[view_index],true)

func occupied_bounds() -> Rect2:
    if grid.tile_count() == 0:
        var size := Vector2(grid.cols,grid.rows)*GRID.CELL_M
        return Rect2(-size*0.5,size)
    var lo := Vector2(INF,INF)
    var hi := Vector2(-INF,-INF)
    for c in grid.links.keys():
        var w: Vector2 = grid.world_of(c)
        lo = lo.min(w)
        hi = hi.max(w)
    var m: float = GRID.CELL_M*1.2
    return Rect2(lo-Vector2(m,m),(hi-lo)+Vector2(m,m)*2.0)

func _fit() -> void:
    var b: Rect2 = occupied_bounds()
    var c: Vector2 = b.get_center()
    goal_target = Vector3(c.x,world.height_at(c.x,c.y) if world != null else 0.0,c.y)
    _sync_map_rect()
    var view: Vector2 = get_viewport().get_visible_rect().size
    var free: Vector2 = map_rect.size
    var aspect: float = free.x / maxf(free.y, 1.0)
    var usable_height: float = clampf(free.y / maxf(view.y, 1.0), 0.4, 1.0)
    var need: float = maxf(b.size.y, b.size.x / maxf(aspect, 0.3)) / usable_height
    goal_dist = clampf(need*1.35/tan(deg_to_rad(camera.fov*0.5))*0.5,DIST_MIN,DIST_MAX)

func _cam_pos(pitch_deg: float) -> Vector3:
    var p: float = deg_to_rad(pitch_deg)
    var y: float = deg_to_rad(cam_yaw)
    var pos: Vector3 = cam_target+Vector3(sin(y)*cos(p),sin(p),cos(y)*cos(p))*cam_dist
    # v0.1.32: the lift over a mountain is eased once per frame (_process),
    # so the projection never jumps between two touch events.
    pos.y += cam_lift
    return pos

## Height the camera must rise to stay 12 m above the terrain under it.
func _needed_lift() -> float:
    if world == null:
        return 0.0
    var p: float = deg_to_rad(view_pitch)
    var y: float = deg_to_rad(cam_yaw)
    var pos: Vector3 = cam_target+Vector3(sin(y)*cos(p),sin(p),cos(y)*cos(p))*cam_dist
    return maxf(0.0,world.height_at(pos.x,pos.z)+12.0-pos.y)

## A finger (or the mouse) is moving the map right now.
func navigating() -> bool:
    return pan_pointer >= 0 or gesture_active or orbit_pointer >= 0

## Terrain between the camera and a ground point (sampled along the ray).
func _occluded(from: Vector3, to: Vector3) -> bool:
    var n: int = 28
    for k in range(1,n-2):
        var p: Vector3 = from.lerp(to,float(k)/float(n))
        if world.height_at(p.x,p.z) > p.y-4.0:
            return true
    return false

## v0.1.27 FIT / occlusion: the camera rises (steeper pitch) until it sees
## the target and the corners of the area around it over any mountain wall
## or snow ridge, instead of looking through the terrain.
func _clear_pitch() -> float:
    if world == null:
        return cam_pitch
    var y: float = deg_to_rad(cam_yaw)
    var fwd := Vector3(-sin(y),0.0,-cos(y))
    var right := Vector3(cos(y),0.0,-sin(y))
    var r: float = clampf(cam_dist*0.32,40.0,360.0)
    var pts: Array[Vector3] = [cam_target]
    for o in [fwd*r,-fwd*r,right*r,-right*r]:
        var q: Vector3 = cam_target+o
        pts.append(Vector3(q.x,world.height_at(q.x,q.z),q.z))
    var p: float = cam_pitch
    for _i in range(16):
        var pos: Vector3 = _cam_pos(p)
        var blocked: bool = false
        for q2 in pts:
            if _occluded(pos,q2):
                blocked = true
                break
        if not blocked or p >= 86.0:
            break
        p = minf(p+4.0,86.0)
    return p

func _apply_camera() -> void:
    var key: String = "%.1f|%.1f|%.1f|%.1f|%.2f|%.2f" % [cam_target.x,cam_target.z,cam_target.y,cam_dist,cam_pitch,cam_yaw]
    if key != _cam_key:
        _cam_key = key
        # v0.1.32: while a finger moves the map the view keeps its pitch
        # (the occlusion search ran per drag event, cost ~2 000 terrain
        # samples each time and changed the projection under the finger:
        # the map jumped or moved against the finger). It runs once the
        # finger lifts.
        if navigating():
            _pitch_dirty = true
        else:
            _pitch_goal = _clear_pitch()
    if not ui_async:
        view_pitch = _pitch_goal
    camera.position = _cam_pos(view_pitch)
    # On a fixed-point depth buffer the depth step at the target grows with
    # distance squared. Budget about half the 32 mm asphalt/shoulder gap
    # at overview zoom. Keep the close-edit lens and the 12 m terrain clearance.
    var overview_near := cam_dist * cam_dist / (16777216.0 * 0.016)
    camera.near = clampf(maxf(cam_dist * 0.0025, overview_near), 0.3, 12.0)
    camera.look_at(cam_target,Vector3.UP)
    if world != null:
        # Overview without haze (it washed the whole map out); a little
        # aerial perspective only for close, low views.
        var fog: float = clampf((700.0-cam_dist)/700.0,0.0,1.0)*0.5
        if absf(fog-_last_fog) > 0.02:
            _last_fog = fog
            world.set_fog_scale(fog)
    if map_rect.size.y > 0.0:
        var s: Vector2 = get_viewport().get_visible_rect().size
        camera.v_offset = 0.0
        camera.h_offset = 0.0
        # Keep the target in the middle of the free map area.
        var shift: float = (map_rect.get_center().y-s.y*0.5)/s.y
        camera.v_offset = shift*2.0*cam_dist*tan(deg_to_rad(camera.fov*0.5))

## Ground point under a screen position (ray marched against the terrain).
func ground_hit(screen: Vector2) -> Vector3:
    var o: Vector3 = camera.project_ray_origin(screen)
    var d: Vector3 = camera.project_ray_normal(screen)
    var t: float = 0.0
    var prev_t: float = 0.0
    var step: float = 6.0
    while t < 7000.0:
        var p: Vector3 = o+d*t
        if p.y <= world.height_at(p.x,p.z):
            var lo: float = prev_t
            var hi: float = t
            for _i in range(16):
                var mid: float = (lo+hi)*0.5
                var q: Vector3 = o+d*mid
                if q.y <= world.height_at(q.x,q.z):
                    hi = mid
                else:
                    lo = mid
            return o+d*hi
        prev_t = t
        step = clampf((p.y-world.height_at(p.x,p.z))*0.5,2.0,60.0)
        t += step
    return Vector3(o.x,0.0,o.z)

func pick(screen: Vector2) -> Vector2i:
    var g: Vector3 = ground_hit(screen)
    return grid.cell_at(Vector2(g.x,g.z))

# ------------------------------------------------------------------ input

func _map_input_at(point: Vector2) -> bool:
    if not map_rect.has_point(point):
        return false
    for key in ["MOVE", "FIT", "REPORT BUG"]:
        var tool: Button = buttons.get(key)
        if tool != null and tool.is_visible_in_tree() and tool.has_meta("map_tool") and tool.get_global_rect().has_point(point):
            return false
    return true

func _unhandled_input(event: InputEvent) -> void:
    if dialog != null:
        if event.is_action_pressed("ui_cancel"):
            _close_dialog()
            get_viewport().set_input_as_handled()
        return
    if has_node("Track file dialog") or has_node("Editor list dialog"):
        return
    _sync_map_rect()
    # v0.1.32: while the terrain adapts (compact UPDATING pill) the map can
    # still be moved and zoomed; only drawing waits.
    var draw_ok: bool = stage == "build" and not pan_mode and not busy_running
    if event is InputEventScreenTouch:
        var t: InputEventScreenTouch = event
        _diag("%s #%d %s" % ["down" if t.pressed else "up",t.index,"MAP" if _map_input_at(t.position) else "outside map"])
        if t.pressed and _map_input_at(t.position):
            touches[t.index] = t.position
        else:
            touches.erase(t.index)
        if t.pressed and _map_input_at(t.position) and touches.size() == 2:
            pan_pointer = -1
            _begin_gesture()
        elif t.pressed and touches.size() == 1 and not gesture_active and _map_input_at(t.position):
            if draw_ok:
                stroke_pointer = t.index
                stroke_pos = t.position
                begin_stroke(pick(t.position))
            else:
                _begin_pan(t.index,t.position)
        elif not t.pressed:
            if t.index == stroke_pointer:
                stroke_pointer = -1
                stroke_pos = Vector2(-1,-1)
                if stroke_active:
                    end_stroke()
            if t.index == pan_pointer:
                _end_pan()
            if t.index == orbit_pointer:
                orbit_pointer = -1
        if gesture_active and touches.size() < 2:
            gesture_active = false
            # The finger left on screen keeps panning (no jump).
            if touches.size() == 1 and not draw_ok:
                var k: int = int(touches.keys()[0])
                _begin_pan(k,touches[k])
    elif event is InputEventScreenDrag:
        var dr: InputEventScreenDrag = event
        if touches.has(dr.index):
            touches[dr.index] = dr.position
        if gesture_active and touches.has(dr.index):
            _update_gesture()
        elif dr.index == stroke_pointer:
            stroke_pos = dr.position if _map_input_at(dr.position) else Vector2(-1, -1)
            if stroke_pos.x >= 0.0:
                move_stroke(pick(dr.position))
        elif dr.index == pan_pointer:
            _move_pan(dr.position)
        elif dr.index == orbit_pointer:
            _orbit(dr.position-orbit_last)
            orbit_last = dr.position
    elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
        var mb: InputEventMouseButton = event
        if mb.pressed and not _map_input_at(mb.position):
            return
        if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            zoom_at(mb.position,goal_dist*(0.85 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.18))
            return
        if mb.button_index == MOUSE_BUTTON_RIGHT:
            orbit_pointer = 99 if mb.pressed else -1
            orbit_last = mb.position
            return
        if mb.button_index != MOUSE_BUTTON_LEFT:
            return
        if mb.pressed and _map_input_at(mb.position):
            if draw_ok:
                stroke_pos = mb.position
                begin_stroke(pick(mb.position))
            else:
                _begin_pan(98,mb.position)
        elif not mb.pressed:
            if stroke_active:
                stroke_pos = Vector2(-1,-1)
                end_stroke()
            if pan_pointer == 98:
                _end_pan()
    elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
        var mm: InputEventMouseMotion = event
        if stroke_active and mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
            stroke_pos = mm.position if _map_input_at(mm.position) else Vector2(-1, -1)
            if stroke_pos.x >= 0.0:
                move_stroke(pick(mm.position))
        elif pan_pointer == 98:
            _move_pan(mm.position)
        elif orbit_pointer >= 98:
            _orbit(mm.position-orbit_last)
            orbit_last = mm.position
    elif event.is_action_pressed("ui_cancel"):
        _back()

## Ground point under a screen position on the horizontal plane y (smooth
## panning: the anchor never jumps between near and far terrain).
func _plane_hit(screen: Vector2, y: float) -> Vector3:
    var o: Vector3 = camera.project_ray_origin(screen)
    var d: Vector3 = camera.project_ray_normal(screen)
    # v0.1.32: never switch to the (bumpy) terrain hit in the middle of a
    # drag; a ray near the horizon is clamped onto the plane far away.
    d.y = minf(d.y,-0.02)
    var t: float = (y-o.y)/d.y
    return o+d*t

func _begin_pan(index: int, pos: Vector2) -> void:
    pan_pointer = index
    pan_anchor = ground_hit(pos)
    pan_plane_y = pan_anchor.y
    pan_vel = Vector2.ZERO
    pan_last_t = Time.get_ticks_msec()

func _move_pan(pos: Vector2) -> void:
    var now: Vector3 = _plane_hit(pos,pan_plane_y)
    var d := Vector2(pan_anchor.x-now.x,pan_anchor.z-now.z)
    cam_target += Vector3(d.x,0.0,d.y)
    _clamp_target()
    goal_target = cam_target
    _apply_camera()
    _diag("pan #%d" % pan_pointer)
    var t: int = Time.get_ticks_msec()
    var dt: float = maxf(float(t-pan_last_t)/1000.0,0.004)
    pan_vel = pan_vel.lerp(d/dt,0.35)
    pan_last_t = t

func _end_pan() -> void:
    pan_pointer = -1
    # v0.1.32: no fling. A quick release used to throw the camera up to
    # 0.44 x the camera distance (hundreds of metres) away from the track;
    # the map now stops exactly where the finger left it.
    pan_vel = Vector2.ZERO
    goal_target = cam_target

## The view centre stays over the generated map (never far off the track).
func _clamp_target() -> void:
    if grid == null:
        return
    var half := Vector2(grid.cols,grid.rows)*GRID.CELL_M*0.5
    cam_target.x = clampf(cam_target.x,-half.x,half.x)
    cam_target.z = clampf(cam_target.z,-half.y,half.y)

func _diag(text: String) -> void:
    diag_events.append("%d %s" % [Time.get_ticks_msec()%100000,text])
    if diag_events.size() > 10:
        diag_events.remove_at(0)

func _toggle_pan() -> void:
    pan_mode = not pan_mode
    _refresh_titles()
    _status("MOVE: ONE FINGER PANS THE MAP • TAP ✋ MOVE AGAIN TO DRAW" if pan_mode
        else "DRAW: DRAG OVER TILES • TWO FINGERS ALWAYS MOVE / ZOOM",true)

func _orbit(delta: Vector2) -> void:
    goal_yaw -= delta.x*0.25
    goal_pitch = clampf(goal_pitch+delta.y*0.18,14.0,86.0)
    cam_yaw = goal_yaw
    cam_pitch = goal_pitch
    _apply_camera()

## Two fingers: cancel a half-drawn stroke, then pinch = zoom, midpoint =
## pan (anchored to the ground under it), twist = rotate the view.
func _begin_gesture() -> void:
    if stroke_active:
        stroke_active = false
        stroke_pointer = -1
        if stroke_changed and not undo_stack.is_empty():
            _restore(undo_stack.pop_back())
            dirty = true
            _rebuild_preview()
        elif not undo_stack.is_empty():
            undo_stack.pop_back()
    # v0.1.32: the first finger may not have started a stroke (outside the
    # grid); it must never end one (and run a terrain fit) when it lifts.
    stroke_pointer = -1
    stroke_pos = Vector2(-1,-1)
    orbit_pointer = -1
    var pts: Array = touches.values()
    gesture_active = true
    var a: Vector2 = pts[0]
    var b: Vector2 = pts[1]
    g_start_dist = maxf(a.distance_to(b),1.0)
    g_start_angle = (b-a).angle()
    g_start_cam_dist = cam_dist
    g_start_yaw = cam_yaw
    g_anchor = ground_hit((a+b)*0.5)
    g_plane_y = g_anchor.y
    g_twist_on = false

func _update_gesture() -> void:
    var pts: Array = touches.values()
    if pts.size() < 2:
        return
    var a: Vector2 = pts[0]
    var b: Vector2 = pts[1]
    var mid: Vector2 = (a+b)*0.5
    cam_dist = clampf(g_start_cam_dist*g_start_dist/maxf(a.distance_to(b),1.0),DIST_MIN,DIST_MAX)
    # Twist rotates only after a clear turn (12 deg), so pinching never
    # spins the map by accident.
    var twist: float = rad_to_deg(wrapf((b-a).angle()-g_start_angle,-PI,PI))
    if not g_twist_on and absf(twist) > 12.0:
        g_twist_on = true
        g_start_angle += deg_to_rad(12.0*signf(twist))
        twist = rad_to_deg(wrapf((b-a).angle()-g_start_angle,-PI,PI))
    if g_twist_on:
        cam_yaw = g_start_yaw-twist
    _apply_camera()
    var now: Vector3 = _plane_hit(mid,g_plane_y)
    cam_target += Vector3(g_anchor.x-now.x,0.0,g_anchor.z-now.z)
    _clamp_target()
    goal_target = cam_target
    _diag("pinch / pan / twist")
    goal_dist = cam_dist
    goal_yaw = cam_yaw
    _apply_camera()

func zoom_at(screen_pos: Vector2, new_dist: float) -> void:
    var anchor: Vector3 = ground_hit(screen_pos)
    cam_dist = clampf(new_dist,DIST_MIN,DIST_MAX)
    _apply_camera()
    var now: Vector3 = ground_hit(screen_pos)
    cam_target += Vector3(anchor.x-now.x,0.0,anchor.z-now.z)
    goal_target = cam_target
    goal_dist = cam_dist
    _apply_camera()

# --------------------------------------------------------------- drawing

func _tile_state(c: Vector2i) -> Dictionary:
    return build_map.get(c,{"state":2,"reason":"OUTSIDE THE MAP"})

func begin_stroke(c: Vector2i) -> void:
    if not grid.in_bounds(c):
        return
    _push_undo()
    stroke_active = true
    stroke_changed = false
    stroke_last = c
    if mode == "erase":
        stroke_changed = grid.erase(c)
        _flash(c,true)
    elif not grid.is_road(c):
        var st: Dictionary = _tile_state(c)
        if int(st["state"]) >= 2:
            _flash(c,false)
            _status("NOT BUILDABLE: "+str(st["reason"]),false)
            stroke_last = Vector2i(-1,-1)
        else:
            grid.add_tile(c)
            if grid.tile_count() == 1:
                route_start = c
            for d in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
                var n: Vector2i = c+d
                if grid.is_road(n) and grid.degree(n) < 2 and grid.degree(c) < 2:
                    grid.link(c,n)
            stroke_changed = true
            _flash(c,true)
            if int(st["state"]) == 1:
                _status("AMBER: "+str(st["reason"]),false)
    else:
        _flash(c,true)
    dirty = true

func move_stroke(c: Vector2i) -> void:
    if not stroke_active or not grid.in_bounds(c) or c == stroke_last or stroke_last.x < 0:
        return
    var guard: int = 0
    while stroke_last != c and guard < 64:
        guard += 1
        var d: Vector2i = c-stroke_last
        var step := Vector2i(signi(d.x),0) if absi(d.x) >= absi(d.y) else Vector2i(0,signi(d.y))
        var next: Vector2i = stroke_last+step
        if mode == "erase":
            if grid.erase(next):
                stroke_changed = true
            stroke_last = next
            _flash(next,true)
            continue
        var st: Dictionary = _tile_state(next)
        if int(st["state"]) >= 2 and not grid.is_road(next):
            _flash(next,false)
            _status("NOT BUILDABLE: "+str(st["reason"]),false)
            break
        var result: String = grid.link(stroke_last,next)
        if result == "ok" or result == "linked":
            stroke_changed = stroke_changed or result == "ok"
            stroke_last = next
            _flash(next,true)
            if int(st["state"]) == 1:
                _status("AMBER: "+str(st["reason"]),false)
        else:
            _flash(next,false)
            _status("A TILE JOINS ONLY TWO NEIGHBOURS • NO CROSSINGS",false)
            if OS.has_feature("mobile"):
                Input.vibrate_handheld(40,0.4)
            break
    dirty = true

func end_stroke() -> void:
    stroke_active = false
    if not stroke_changed:
        # Nothing changed (e.g. a refused red tile): keep the message.
        if not undo_stack.is_empty():
            undo_stack.pop_back()
        return
    redo_stack.clear()
    _rebuild_preview()
    _adapt_now()
    _save_draft()

func _flash(c: Vector2i, ok: bool) -> void:
    var w: Vector2 = grid.world_of(c)
    highlight.position = Vector3(w.x,world.height_at(w.x,w.y)+2.0,w.y)
    highlight_mat.albedo_color = Color(STYLE.PINK.r,STYLE.PINK.g,STYLE.PINK.b,0.35) if ok else Color(1.0,0.12,0.10,0.60)
    flash_time = 0.6

func _snapshot() -> Dictionary:
    return {"links":grid.snapshot(),"style":road_style,"topology":topology,"route_start":route_start}

func _restore(s: Dictionary) -> void:
    grid.restore(s["links"])
    topology = str(s["topology"])
    road_style=s["style"]
    route_start = s["route_start"]

func _push_undo() -> void:
    undo_stack.append(_snapshot())
    if undo_stack.size() > 80:
        undo_stack.pop_front()

func _set_draw() -> void:
    pan_mode = false
    mode = "draw"
    _refresh_titles()

func _set_erase() -> void:
    pan_mode = false
    mode = "erase"
    _refresh_titles()

func _undo() -> void:
    if undo_stack.is_empty():
        _status("NOTHING TO UNDO",false)
        return
    redo_stack.append(_snapshot())
    _restore(undo_stack.pop_back())
    _after_edit()

func _redo() -> void:
    if redo_stack.is_empty():
        _status("NOTHING TO REDO",false)
        return
    undo_stack.append(_snapshot())
    _restore(redo_stack.pop_back())
    _after_edit()

func _clear() -> void:
    if grid.tile_count() == 0:
        return
    _push_undo()
    redo_stack.clear()
    grid.clear()
    route_start = Vector2i(-1,-1)
    _after_edit()

func _after_edit() -> void:
    dirty = true
    _rebuild_preview()
    _adapt_now()
    _save_draft()

func _toggle_surface() -> void:
    _push_undo()
    redo_stack.clear()
    road_style = "circuit" if road_style=="road" else "road"
    _after_edit()

func _toggle_topology() -> void:
    _push_undo()
    redo_stack.clear()
    topology = "route" if topology == "loop" else "loop"
    road_style="road" if topology=="route" else "circuit"
    if topology == "route":
        # A closed loop becomes a route by opening it at its start tile.
        var ro: Dictionary = TT.route_order(grid)
        if bool(ro["closed"]):
            var order: Array = ro["order"]
            var a: Vector2i = order[0]
            var b: Vector2i = order[order.size()-1]
            (grid.links[a] as Array).erase(b)
            (grid.links[b] as Array).erase(a)
            route_start = a
    _after_edit()

## CLOSE LOOP: connect the two ends of the drawn road over buildable tiles.
func _close_loop() -> void:
    var ro: Dictionary = TT.route_order(grid,route_start)
    if int(ro["parts"]) != 1 or bool(ro["closed"]):
        _status("DRAW ONE OPEN ROAD FIRST" if not bool(ro.get("closed",false)) else "ALREADY A CLOSED LOOP",false)
        return
    var order: Array[Vector2i] = []
    for c in ro["order"]:
        order.append(c)
    var path: Array[Vector2i] = TT.close_path(grid,world.field,order)
    var a: Vector2i = order[order.size()-1]
    var b: Vector2i = order[0]
    var adjacent: bool = absi(a.x-b.x)+absi(a.y-b.y) == 1
    if path.is_empty() and not adjacent:
        _status("NO BUILDABLE CONNECTION BETWEEN THE ENDS",false)
        return
    _push_undo()
    redo_stack.clear()
    var prev: Vector2i = a
    for c2 in path:
        grid.link(prev,c2)
        prev = c2
    grid.link(prev,b)
    topology = "loop"
    _after_edit()
    _status("LOOP CLOSED WITH %d NEW TILES" % path.size(),true)

## AUTO: a random buildable loop / route on this terrain.
func _auto() -> void:
    if ui_async:
        if busy_running:
            return
        busy_running = true
        var b: NitroBusy = BUSY.open(self,"FINDING A %s" % topology.to_upper())
        await get_tree().process_frame
        await get_tree().process_frame
        b.close()
        busy_running = false
    _push_undo()
    redo_stack.clear()
    var seed_value: int = terrain_seed*31+int(Time.get_ticks_msec()%100000)
    var res: Dictionary = TT.generate_loop(grid,world.field,descriptor(),seed_value) if topology == "loop" \
        else TT.generate_route(grid,world.field,descriptor(),seed_value)
    if not bool(res.get("ok",false)):
        _restore(undo_stack.pop_back())
        _status("NO VALID %s FOUND ON THIS TERRAIN • TRY AGAIN" % topology.to_upper(),false)
        return
    if topology == "route":
        route_start = (res["order"] as Array)[0]
    else:
        route_start = TT.route_order(grid)["order"][0]
    _after_edit()
    _fit()

# ---------------------------------------------------------------- preview

func _process(delta: float) -> void:
    since_rebuild += delta
    _refresh_file_actions()
    _sync_map_rect()
    # Camera lift over terrain and the occlusion pitch ease here, once per
    # frame - never inside a touch event (stable projection under a finger).
    if world != null:
        cam_lift = lerpf(cam_lift,_needed_lift(),1.0-exp(-6.0*delta))
    if _pitch_dirty and not navigating():
        _pitch_dirty = false
        _pitch_goal = _clear_pitch()
    if ui_async and not navigating():
        view_pitch = move_toward(view_pitch,_pitch_goal,90.0*delta)
    var k: float = 1.0-exp(-7.0*delta)
    if not gesture_active and orbit_pointer < 0:
        var moved: bool = absf(cam_dist-goal_dist) > 0.05 or cam_target.distance_to(goal_target) > 0.05 \
            or absf(cam_pitch-goal_pitch) > 0.05 or absf(cam_yaw-goal_yaw) > 0.05
        if moved:
            cam_dist = lerpf(cam_dist,goal_dist,k)
            cam_target = cam_target.lerp(goal_target,k)
            cam_pitch = lerpf(cam_pitch,goal_pitch,k)
            cam_yaw = lerpf(cam_yaw,goal_yaw,k)
    if stroke_active and stroke_pos.x >= 0.0 and map_rect.size.x > 0.0:
        # Drawing towards the map edge scrolls the map (long roads).
        var m: float = map_rect.size.x*0.09
        var push := Vector2.ZERO
        if stroke_pos.x < map_rect.position.x+m:
            push.x = -1.0
        elif stroke_pos.x > map_rect.end.x-m:
            push.x = 1.0
        if stroke_pos.y < map_rect.position.y+m:
            push.y = -1.0
        elif stroke_pos.y > map_rect.end.y-m:
            push.y = 1.0
        if push != Vector2.ZERO:
            var yaw: float = deg_to_rad(cam_yaw)
            var right := Vector3(cos(yaw),0.0,-sin(yaw))
            var fwd := Vector3(-sin(yaw),0.0,-cos(yaw))
            var v: Vector3 = (right*push.x-fwd*push.y)*cam_dist*0.55*delta
            cam_target += v
            goal_target = cam_target
            move_stroke(pick(stroke_pos))
    _apply_camera()
    if dirty and stroke_active and since_rebuild >= REBUILD_INTERVAL:
        _rebuild_preview()
    if flash_time > 0.0:
        flash_time = maxf(flash_time-delta,0.0)
        var c: Color = highlight_mat.albedo_color
        c.a *= clampf(flash_time/0.6,0.0,1.0)
        highlight_mat.albedo_color = c

## Fast road preview while drawing: every piece drawn with the race road
## code on heights solved on the (undeformed) terrain.
func _rebuild_preview() -> void:
    dirty = false
    since_rebuild = 0.0
    _refresh_tile_marks()
    for child in road_root.get_children():
        road_root.remove_child(child)
        child.queue_free()
    var index: int = 0
    for part in grid.components():
        var order: Array[Vector2i] = []
        for c in part["cells"]:
            order.append(c)
        var closed: bool = bool(part["closed"])
        var samples: Array[Vector2] = grid.preview_samples(order,closed)
        if samples.size() < 2:
            continue
        var hw := PackedFloat32Array()
        hw.resize(samples.size())
        hw.fill((12.0 if road_style=="road" else GRID.WIDTH_M)*0.5)
        var h: PackedFloat32Array = _draped_heights(samples,closed)
        var piece: NitroDriftTrack = TRACK.new()
        piece.name = "Road piece %d" % index
        piece.with_props = false
        piece.event_mode=event_mode
        piece.road_style=road_style
        piece.apply_region_style(descriptor())
        piece.build_from_samples(samples,(12.0 if road_style=="road" else GRID.WIDTH_M)*0.5,closed,"terrain_preview_%d" % index,false,h)
        road_root.add_child(piece)
        index += 1

## Preview heights for road pieces the terrain is NOT adapted to yet (while
## a stroke is drawn, unjoined pieces): laid on the current ground across
## the full road width, lightly smoothed, never below it. (The graded
## profile is only used once the terrain is cut / filled for it, otherwise
## the preview sank into hills.)
func _draped_heights(samples: Array[Vector2], closed: bool) -> PackedFloat32Array:
    var n: int = samples.size()
    var raw := PackedFloat32Array()
    raw.resize(n)
    var hw: float = (12.0 if road_style=="road" else GRID.WIDTH_M)*0.5
    for i in range(n):
        var a: Vector2 = samples[(i-1+n)%n] if (closed or i > 0) else samples[i]
        var b: Vector2 = samples[(i+1)%n] if (closed or i < n-1) else samples[i]
        var t: Vector2 = (b-a).normalized() if b != a else Vector2.RIGHT
        var nrm := Vector2(-t.y,t.x)
        var top: float = -INF
        for o in [-1.0,-0.5,0.0,0.5,1.0]:
            var q: Vector2 = samples[i]+nrm*o*hw
            top = maxf(top,world.height_at(q.x,q.y))
        raw[i] = top+0.25
    var out := PackedFloat32Array(raw)
    for i2 in range(n):
        var acc: float = 0.0
        var wsum: float = 0.0
        for d in range(-2,3):
            var j: int = i2+d
            if closed:
                j = (j+n)%n
            elif j < 0 or j >= n:
                continue
            var wgt: float = 3.0-absf(float(d))
            acc += raw[j]*wgt
            wsum += wgt
        out[i2] = maxf(acc/wsum,raw[i2])
    return out

## Full terrain adaptation for the drawn road (one connected piece): the
## saved data (with knot heights) -> Track DNA -> the race road + terrain.
func _adapt_now() -> void:
    _adapt_t0 = Time.get_ticks_msec()
    diag_rebuilds += 1
    if navigating():
        diag_camera_rebuilds += 1
    _diag("terrain adapt #%d" % diag_rebuilds)
    if ui_async:
        _adapt_ui()
        return
    var prep: Dictionary = _adapt_prepare()
    if prep.has("comp"):
        var comp: Dictionary = prep["comp"]
        last_adapt = world.set_road(comp["centerline"],comp["halfwidths"],comp["heights"],bool(comp["closed"]))
    else:
        last_adapt = world.set_road([] as Array[Vector2],PackedFloat32Array(),PackedFloat32Array(),false)
    _adapt_finish(prep)

## Game: road fit after an edit in slices behind a small "UPDATING" pill.
func _adapt_ui() -> void:
    if busy_running:
        _adapt_again = true
        return
    busy_running = true
    var b: NitroBusy = BUSY.open(self,"UPDATING TERRAIN",true)
    await get_tree().process_frame
    await _adapt_sliced(b)
    b.close()
    busy_running = false
    if _adapt_again:
        _adapt_again = false
        _adapt_ui()

func _adapt_sliced(b: NitroBusy) -> void:
    var prep: Dictionary = _adapt_prepare()
    var steps: Array
    if prep.has("comp"):
        var comp: Dictionary = prep["comp"]
        steps = world.set_road_steps(comp["centerline"],comp["halfwidths"],comp["heights"],bool(comp["closed"]))
    else:
        steps = world.set_road_steps([] as Array[Vector2],PackedFloat32Array(),PackedFloat32Array(),false)
    await STEPS.run_sliced(steps,get_tree(),35.0,func(f: float): b.set_progress(f))
    last_adapt = world.road_result
    _adapt_finish(prep)

## Evaluate the drawn road: {} = no single drivable piece (terrain cleared),
## else {"comp", "ev", "data", "closed"}.
func _adapt_prepare() -> Dictionary:
    adapt_pending = false
    track_ok = false
    last_eval = {}
    last_data = {}
    var ro: Dictionary = TT.route_order(grid,route_start)
    var order: Array[Vector2i] = []
    for c in ro.get("order",[]):
        order.append(c)
    var closed: bool = bool(ro.get("closed",false))
    if int(ro.get("parts",0)) != 1 or order.size() < 2 or (closed and topology == "route"):
        return {}
    var data: Dictionary = TT.track_data(grid,order,closed,world.field,descriptor(),"Terrain track","terrain_check")
    var ev: Dictionary = TT.evaluate(world.field,data)
    last_eval = ev
    last_data = data
    var comp: Dictionary = ev.get("compiled",{})
    if bool(comp.get("ok",false)) and (comp["heights"] as PackedFloat32Array).size() == (comp["centerline"] as Array).size():
        return {"comp":comp,"ev":ev,"data":data,"closed":closed}
    return {}

func _adapt_finish(prep: Dictionary) -> void:
    if _adapt_t0 > 0:
        diag_adapt_ms = Time.get_ticks_msec()-_adapt_t0
    if prep.has("comp"):
        var comp: Dictionary = prep["comp"]
        var ev: Dictionary = prep["ev"]
        var closed: bool = bool(prep["closed"])
        # Replace the quick preview by the exact race road.
        for child in road_root.get_children():
            road_root.remove_child(child)
            child.queue_free()
        var piece: NitroDriftTrack = TRACK.new()
        piece.name = "Race road"
        piece.with_props = false
        piece.with_environment = false
        piece.event_mode=event_mode
        piece.road_style=road_style
        piece.apply_region_style(descriptor())
        piece._apply_compiled(comp)
        road_root.add_child(piece)
        last_eval["event_layout"]=piece.event_layout
        var drivable: bool = (closed and topology == "loop") or (not closed and topology == "route")
        track_ok = bool(ev["ok"]) and drivable
    _update_status()

func _update_status() -> void:
    _refresh_titles()
    if stage != "build":
        return
    var parts: Array = grid.components()
    if grid.tile_count() == 0:
        _status("TAP A GREEN / AMBER TILE TO START • DRAG TO LAY ROAD • AUTO = RANDOM %s" % topology.to_upper(),true)
        return
    if parts.size() > 1:
        _status("%d PIECES • JOIN THEM INTO ONE ROAD" % parts.size(),false)
        return
    var closed: bool = bool(parts[0]["closed"])
    var comp: Dictionary = last_eval.get("compiled",{})
    if comp.is_empty() or not bool(comp.get("ok",false)):
        var errs: PackedStringArray = comp.get("errors",PackedStringArray()) if not comp.is_empty() else PackedStringArray()
        if topology == "loop" and not closed:
            _status("%d TILES • CONNECT THE ENDS OR TAP CLOSE LOOP" % grid.tile_count(),false)
        else:
            _status("INVALID: "+(str(errs[0]) if not errs.is_empty() else "DRAW MORE ROAD"),false)
        return
    var cls: Dictionary = last_eval.get("class",{})
    var counts: Array = [0,0,0,0,0,0,0]
    for v in cls.get("class",PackedInt32Array()):
        counts[int(v)] += 1
    var works: Array[String] = []
    for k in [2,3,4,5]:
        if counts[k] > 0:
            works.append(PROFILE.NAMES[k])
    var length: int = int(comp["length_metres"])
    var gmax: float = float(last_eval.get("max_grade",0.0))*100.0
    if not bool(last_eval.get("ok",false)):
        _status("RED: "+", ".join(PackedStringArray(cls.get("reasons",[]))),false)
    elif not last_eval.get("event_layout",{}).get("warnings",[]).is_empty():
        _status(str(last_eval.event_layout.warnings[0]),false)
    elif topology == "loop" and not closed:
        _status("%d m • MAX GRADE %.1f %% • CONNECT THE ENDS OR CLOSE LOOP" % [length,gmax],false)
    elif topology == "route" and closed:
        _status("LOOP DRAWN IN ROUTE MODE • TAP ROUTE/LOOP",false)
    else:
        _status("%s READY • %d m • MAX GRADE %.1f %%%s • DRIVE" % ["LOOP" if closed else "ROUTE",length,gmax,
            (" • "+" / ".join(works)) if not works.is_empty() else ""],true)

# ------------------------------------------------------------ save / drive

func current_track_data(title: String, id: String) -> Dictionary:
    if not track_ok or last_data.is_empty():
        return {}
    var d: Dictionary = last_data.duplicate(true)
    d["name"] = title
    d["id"] = id
    return d

func _write(path: String, title: String, id: String) -> bool:
    var data: Dictionary = current_track_data(title,id)
    if data.is_empty():
        _status("FINISH A VALID %s FIRST" % topology.to_upper(),false)
        return false
    # Records per layout (v0.1.32): the id carries a geometry fingerprint.
    data["id"] = load("res://scripts/ui/race_results.gd").layout_id(id,data)
    var file := FileAccess.open(path,FileAccess.WRITE)
    if file == null:
        _status("STORAGE UNAVAILABLE",false)
        return false
    file.store_string(JSON.stringify(data,"  ",false,true))
    file.close()
    return bool(DNA.read_track(path).get("ok",false))

func _save() -> bool:
    if not _can_save():
        return false
    var path := loaded_path
    var saved := STORE.read(path)
    if not STORE.owned_path(path):
        _name_dialog()
        return true
    if saved.is_empty():
        _status("TRACK UNAVAILABLE • USE SAVE AS",false)
        return false
    var expected := FileAccess.get_sha256(path)
    FILE_DIALOG.show(self,"SAVE TRACK","Replace the saved layout of “%s”?" % str(saved.get("name","TRACK")),
        "SAVE",func() -> String:
            if path != loaded_path:
                return "TRACK CHANGED • REOPEN IT"
            return _persist_track(str(saved.get("name","TRACK")),expected))
    return true

func _can_save() -> bool:
    if current_track_data("x","x").is_empty():
        _status("FINISH A VALID %s FIRST" % topology.to_upper(),false)
        return false
    return true

func _default_name() -> String:
    if loaded_name != "":
        return loaded_name
    return "MY %s %s" % [str(CAT.info(archetype)["short"]),"ROUTE" if topology == "route" else "CIRCUIT"]

func _request_save_as() -> void:
    if _can_save():
        _name_dialog(STORE.owned_path(loaded_path))

func _request_rename() -> void:
    var path := loaded_path
    var raw := STORE.read(path)
    if raw.is_empty():
        _status("SAVE A COPY BEFORE RENAMING",false)
        return
    var expected := FileAccess.get_sha256(path)
    FILE_DIALOG.show(self,"RENAME TRACK","Rename the saved track. Your layout edits stay in the editor.",
        "RENAME",func(title: String) -> String:
            var result := STORE.rename(path,title,expected)
            if result.has("error"):
                return result.error
            loaded_name = result.data.name
            _refresh_titles()
            _status("RENAMED • "+loaded_name,true)
            return "",str(raw.get("name","TRACK")))

func _persist_track(title: String, expected: String = "") -> String:
    var raw := current_track_data(title,"")
    if raw.is_empty():
        return "FINISH A VALID %s FIRST" % topology.to_upper()
    if expected != "" and _build_signature() == source_signature:
        # A legacy road may have been baked by an earlier builder version.
        # Keep its authored geometry when no editable input changed.
        raw = STORE.read(loaded_path)
    var result := STORE.create(raw,title,"terrain_") if expected == "" else STORE.replace(loaded_path,raw,expected)
    if result.has("error"):
        return result.error
    loaded_path = result.path
    loaded_name = result.data.name
    source_signature = _build_signature()
    STORE.mark_recent(loaded_path)
    _save_draft()
    _refresh_titles()
    _status("SAVED • %s • DRIVE > MY TRACKS" % loaded_name,true)
    return ""

func _modal(title: String, height: float) -> VBoxContainer:
    _close_dialog()
    touches.clear()
    gesture_active = false
    orbit_pointer = -1
    if pan_pointer != -1:
        _end_pan()
    if stroke_active:
        stroke_pointer = -1
        stroke_pos = Vector2(-1, -1)
        end_stroke()
    dialog_previous_focus = get_viewport().gui_get_focus_owner()
    dialog_focus_hidden = dialog_previous_focus == null or not dialog_previous_focus.has_focus(true)
    for button in buttons.values():
        button.focus_mode = Control.FOCUS_NONE
    var s: Vector2 = get_viewport().get_visible_rect().size
    var layer := CanvasLayer.new()
    layer.layer = 40
    add_child(layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_STOP
    root.theme = ui_root.theme
    layer.add_child(root)
    dialog = root
    var shade := ColorRect.new()
    shade.color = Color(0,0,0,0.62)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_child(shade)
    var panel := PanelContainer.new()
    panel.theme = ui_root.theme
    panel.theme_type_variation = "NWModal"
    panel.position = Vector2(s.x*0.06,s.y*0.12)
    panel.size = Vector2(s.x*0.88,height)
    root.add_child(panel)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation",int(12*ui_unit))
    panel.add_child(box)
    var head := Label.new()
    head.text = title
    head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    head.add_theme_font_override("font",STYLE.BOLD)
    head.add_theme_font_size_override("font_size",int(26*ui_unit))
    box.add_child(head)
    return box

func _close_dialog() -> void:
    if dialog != null:
        dialog.hide()
        dialog.get_parent().queue_free()
        dialog = null
        for button in buttons.values():
            button.focus_mode = Control.FOCUS_ALL
        if is_instance_valid(dialog_previous_focus):
            dialog_previous_focus.grab_focus(dialog_focus_hidden)
        dialog_previous_focus = null

func _dialog_button(parent: Control, text: String, cb: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(0,int(58*ui_unit))
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.add_theme_font_size_override("font_size",int(19*ui_unit))
    b.pressed.connect(cb)
    parent.add_child(b)
    return b

func _name_dialog(as_copy: bool = false) -> void:
    var title := _default_name().left(37)+" COPY" if as_copy else _default_name().left(42)
    FILE_DIALOG.show(self,"SAVE AS" if as_copy else "SAVE TRACK","Name your track.",
        "SAVE",func(new_name: String) -> String: return _persist_track(new_name),title)

## Saved terrain tracks on this device (newest first).
static func terrain_tracks() -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    for entry in STORE.entries():
        var raw: Dictionary = entry.raw
        var w: Dictionary = TT.world_of(raw)
        if not w.is_empty():
            out.append({"path":entry.path,"name":entry.name,"archetype":str(w.get("archetype","")),
                "closed":bool(raw.get("closed",true)),"time":entry.time})
    return out

## MY TRACKS: pick a saved terrain track to edit (its landscape is rebuilt).
func _open_tracks() -> void:
    var list: Array[Dictionary] = terrain_tracks()
    var box: VBoxContainer = _modal("MY TRACKS",get_viewport().get_visible_rect().size.y*0.66)
    var scroll := NitroTouchScroll.new()
    scroll.unit = ui_unit
    scroll.custom_minimum_size.y = get_viewport().get_visible_rect().size.y*0.46
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    box.add_child(scroll)
    var col := VBoxContainer.new()
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_theme_constant_override("separation",int(10*ui_unit))
    scroll.add_child(col)
    _dialog_button(col,"EVENT WORKSHOP  •  TEST ROUTE",func():
        _close_dialog()
        _request_open_saved("res://tracks/event_workshop_29.json"))
    if list.is_empty():
        var none := Label.new()
        none.text = "NO SAVED TERRAIN TRACKS YET\nDRAW A ROAD AND TAP SAVE"
        none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        col.add_child(none)
    for t in list:
        var inf: Dictionary = CAT.info(str(t["archetype"]))
        var label: String = "%s\n%s • %s" % [str(t["name"]).to_upper(),str(inf.get("name","")),"LOOP" if bool(t["closed"]) else "ROUTE"]
        var b: Button = _dialog_button(col,label,func():
            _close_dialog()
            _request_open_saved(str(t["path"])))
        b.custom_minimum_size.y = 84*ui_unit
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    _dialog_button(box,"CLOSE",_close_dialog).grab_focus(dialog_focus_hidden)

func _request_open_saved(path: String) -> void:
    if grid.tile_count() == 0 or _build_signature() == source_signature:
        _open_saved(path)
        return
    FILE_DIALOG.show(self, "UNSAVED CHANGES", "Replace the current road draft?", "DISCARD", func() -> String:
        _open_saved.call_deferred(path)
        return "")

func _open_saved(path: String) -> void:
    var shaped := STORE.read(path)
    if bool((shaped.get("builder",{}) as Dictionary).get("nodes_edited",false)):
        STORE.mark_recent(path)
        get_tree().change_scene_to_file("res://scenes/track_editor.tscn")
        return
    if not load_track_file(path):
        _status("COULD NOT OPEN THAT TRACK",false)
        return
    _save_draft()
    _generate_async(false,func():
        _enter_build()
        _status("EDITING %s" % loaded_name,true),"LOADING TRACK")

func _drive() -> void:
    if not _write(DRIVE_PATH,"MY %s %s" % [str(CAT.info(archetype)["short"]),"ROUTE" if topology == "route" else "CIRCUIT"],"player_terrain_track"):
        return
    _save_draft()
    ProjectSettings.set_setting("nitro/selected_track",DRIVE_PATH)
    get_tree().change_scene_to_file("res://scenes/race.tscn")

func _back() -> void:
    if stage == "build":
        _enter_setup()
        return
    _save_draft()
    ProjectSettings.set_setting("nitro/boot_page", ProjectSettings.get_setting("nitro/builder_return", "build"))
    get_tree().change_scene_to_file("res://scenes/boot.tscn")

# ------------------------------------------------------------ persistence

func _grid_data() -> Dictionary:
    var tiles: Array = []
    var pairs: Array = []
    var cells := grid.links.keys()
    cells.sort()
    for c in cells:
        tiles.append([c.x,c.y])
        var neighbors: Array = grid.links[c].duplicate()
        neighbors.sort()
        for n in neighbors:
            if c < n:
                pairs.append([c.x,c.y,n.x,n.y])
    return {"tiles":tiles,"links":pairs}

func _build_signature() -> String:
    return JSON.stringify([descriptor(),_grid_data(),topology,[route_start.x,route_start.y]]).sha256_text()

func _save_draft() -> void:
    var grid_data := _grid_data()
    var file := FileAccess.open(DRAFT,FileAccess.WRITE)
    if file != null:
        file.store_string(JSON.stringify({"version":1,"world":descriptor(),"tiles":grid_data.tiles,"links":grid_data.links,
            "topology":topology,"route_start":[route_start.x,route_start.y],"stage":stage,
            "source_path":loaded_path,"source_signature":source_signature}))
        file.close()

func _load_draft() -> void:
    if not FileAccess.file_exists(DRAFT):
        return
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DRAFT))
    if not (raw is Dictionary):
        return
    _restore_draft_owner(raw)
    var w: Variant = raw.get("world",{})
    if w is Dictionary and CAT.ARCHETYPES.has(str(w.get("archetype",""))):
        archetype = str(w["archetype"])
        country = str(CAT.info(archetype)["country"])
        terrain_seed = int(w.get("terrain_seed",1))
        event_mode = str(w.get("event_mode","club"))
    topology = str(raw.get("topology","loop"))
    road_style=str(w.get("road_style","road" if topology=="route" else "circuit"))
    var rs: Array = raw.get("route_start",[-1,-1])
    route_start = Vector2i(int(rs[0]),int(rs[1]))
    for t in raw.get("tiles",[]):
        grid.add_tile(Vector2i(int(t[0]),int(t[1])))
    for l in raw.get("links",[]):
        grid.link(Vector2i(int(l[0]),int(l[1])),Vector2i(int(l[2]),int(l[3])))
    stage = "build" if str(raw.get("stage","setup")) == "build" and grid.tile_count() > 0 else "setup"

func _restore_draft_owner(raw: Variant) -> void:
    if raw is Dictionary:
        var path := str(raw.get("source_path",""))
        var saved := STORE.read(path)
        if not saved.is_empty():
            source_signature = str(raw.get("source_signature",""))
            loaded_path = path
            loaded_name = str(saved.get("name","TRACK"))

## Open a saved terrain track for editing (same world + road).
func load_track_file(path: String) -> bool:
    var raw := STORE.read(path)
    if path == DRIVE_PATH or path == "res://tracks/event_workshop_29.json":
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
        raw = parsed if parsed is Dictionary else {}
    var w: Dictionary = TT.world_of(raw)
    if w.is_empty() or not CAT.ARCHETYPES.has(str(w.get("archetype",""))) \
            or bool((raw.get("builder",{}) as Dictionary).get("nodes_edited",false)):
        return false
    var candidate := TT.new_grid()
    var lg: Dictionary = TT.load_grid(candidate,raw)
    if not bool(lg.get("ok",false)):
        return false
    grid = candidate
    undo_stack.clear()
    redo_stack.clear()
    archetype = str(w["archetype"])
    country = str(CAT.info(archetype)["country"])
    terrain_seed = int(w.get("terrain_seed",1))
    event_mode = str(w.get("event_mode","club"))
    topology = "loop" if bool(lg["closed"]) else "route"
    road_style = str(raw.get("road_style","road" if topology=="route" else "circuit"))
    var order: Array = lg["order"]
    route_start = order[0] if not order.is_empty() else Vector2i(-1,-1)
    stage = "build"
    loaded_path = path if STORE.owned_path(path) else ""
    loaded_name = str(raw.get("name",""))
    source_signature = _build_signature() if loaded_path != "" else ""
    return true
