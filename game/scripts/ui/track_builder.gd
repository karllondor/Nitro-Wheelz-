extends Node3D
## Nitro Wheelz TILE BUILDER (tap-to-build, procedural).
## Tap the grass: a road tile appears with kerbs, verge, flowers and trees.
## Tap next to the end of a road to extend it, drag to lay a strip, erase
## with ERASE, or let GENERATE grow a random loop. The preview is drawn by
## the same NitroDriftTrack code as the race; DRIVE compiles the closed loop
## through the fail-closed Track DNA validator, saves it and starts a race.

const GRID = preload("res://scripts/world/track_grid.gd")
const TRACK = preload("res://scripts/world/drift_track.gd")
const DNA = preload("res://scripts/world/track_dna.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const GRASS = preload("res://assets/surfaces/grass_night.webp")
const DRAFT: String = "user://nitro_builder_draft.json"
const STORE = preload("res://scripts/world/player_track_store.gd")
const WORK = preload("res://scripts/ui/v2/creative/workspace.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const BUILT: String = "user://nitro_track_built.json"
const FILE_DIALOG = preload("res://scripts/ui/track_file_dialog.gd")
const TILT_DEG: float = 68.0
const REBUILD_INTERVAL: float = 0.35
const PROC_WORLD = preload("res://scripts/world/procedural_world.gd")
const DEFAULT_WORLD_SEED: int = 2106
const ZOOM_MIN: float = 70.0      # ortho size limits (metres on screen)
const ZOOM_MAX: float = 1400.0

var grid: NitroTrackGrid
var camera: Camera3D
var road_root: Node3D
var marker_root: Node3D
var highlight: MeshInstance3D
var highlight_mat: StandardMaterial3D
var flash_time: float = 0.0
var mode: String = "draw"
var stroke_active: bool = false
var stroke_pointer: int = -1
var stroke_last: Vector2i = Vector2i(-1,-1)
var stroke_changed: bool = false
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var stroke_before: Dictionary = {}
var saved_path := ""
var saved_hash := ""
var saved_data: Dictionary = {}
var clean_layout: Dictionary = {}
var ui_root: Control
var dirty: bool = true
var since_rebuild: float = 99.0
var map_rect: Rect2 = Rect2()
var ui_layer: CanvasLayer
var title_label: Label
var status_label: Label
var hint_label: Label
var buttons: Dictionary = {}
var loop_ok: bool = false
var loop_length: float = 0.0
var seed_counter: int = 0
var ui_unit: float = 1.0
## Procedural Japan Drift Town around the road (same world in the race).
var world: NitroProceduralWorld
var world_seed: int = DEFAULT_WORLD_SEED
# Camera: target on the ground + orthographic size, eased toward the goal.
var cam_target: Vector3 = Vector3.ZERO
var cam_size: float = 600.0
var cam_goal_target: Vector3 = Vector3.ZERO
var cam_goal_size: float = 600.0
var touches: Dictionary = {}
var pinch_active: bool = false
var pinch_start_dist: float = 1.0
var pinch_start_size: float = 600.0
var pinch_anchor: Vector3 = Vector3.ZERO
var header_rect: Rect2 = Rect2()

func _ready() -> void:
    grid = GRID.new(8,12)
    _load_draft()
    var requested := str(ProjectSettings.get_setting("nitro/tile_edit_track", ""))
    ProjectSettings.set_setting("nitro/tile_edit_track", "")
    _build_world()
    _build_ui()
    _fit_camera(true)
    get_viewport().size_changed.connect(_on_resize)
    _rebuild()
    if requested != "" and requested != saved_path:
        _confirm_project_change.call_deferred(_open_track.bind(requested))

# ------------------------------------------------------------------ world

func _build_world() -> void:
    var env := WorldEnvironment.new()
    var res := Environment.new()
    res.background_mode = Environment.BG_COLOR
    res.background_color = Color(0.02,0.022,0.04)
    res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    res.ambient_light_color = Color(0.52,0.48,0.66)
    res.ambient_light_energy = 0.85
    env.environment = res
    add_child(env)
    var moon := DirectionalLight3D.new()
    moon.rotation_degrees = Vector3(-62,-38,0)
    moon.light_color = Color(0.86,0.87,1.0)
    moon.light_energy = 1.05
    add_child(moon)
    var size: Vector2 = grid.size_metres()
    var ground := MeshInstance3D.new()
    ground.name = "Builder grass"
    var plane := PlaneMesh.new()
    plane.size = size+Vector2(400,400)
    ground.mesh = plane
    ground.position.y = -0.08
    var gm := StandardMaterial3D.new()
    gm.albedo_texture = GRASS
    gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    gm.uv1_scale = Vector3(plane.size.x/18.0,plane.size.y/18.0,1.0)
    gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    ground.material_override = gm
    add_child(ground)
    _build_grid_overlay(size)
    road_root = Node3D.new()
    road_root.name = "Built road preview"
    add_child(road_root)
    world = PROC_WORLD.new()
    world.name = "Procedural world"
    add_child(world)
    marker_root = Node3D.new()
    marker_root.name = "Open end markers"
    add_child(marker_root)
    highlight = MeshInstance3D.new()
    highlight.name = "Touched tile"
    var quad := PlaneMesh.new()
    quad.size = Vector2(GRID.CELL_M,GRID.CELL_M)*0.96
    highlight.mesh = quad
    highlight_mat = StandardMaterial3D.new()
    highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    highlight_mat.albedo_color = Color(1,0.16,0.56,0.0)
    highlight.material_override = highlight_mat
    highlight.position.y = 0.2
    add_child(highlight)
    camera = Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.far = 4000.0
    add_child(camera)
    camera.current = true

func _build_grid_overlay(size: Vector2) -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var half: Vector2 = size*0.5
    var w: float = 0.45
    var col := Color(1,1,1,0.13)
    for x in range(grid.cols+1):
        var px: float = -half.x+float(x)*GRID.CELL_M
        _strip(st,Vector2(px,-half.y),Vector2(px,half.y),w,col)
    for y in range(grid.rows+1):
        var py: float = -half.y+float(y)*GRID.CELL_M
        _strip(st,Vector2(-half.x,py),Vector2(half.x,py),w,col)
    var pink := Color(STYLE.PINK.r,STYLE.PINK.g,STYLE.PINK.b,0.85)
    _strip(st,Vector2(-half.x,-half.y),Vector2(half.x,-half.y),1.6,pink)
    _strip(st,Vector2(half.x,-half.y),Vector2(half.x,half.y),1.6,pink)
    _strip(st,Vector2(half.x,half.y),Vector2(-half.x,half.y),1.6,pink)
    _strip(st,Vector2(-half.x,half.y),Vector2(-half.x,-half.y),1.6,pink)
    var mesh: ArrayMesh = st.commit()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mesh.surface_set_material(0,mat)
    var node := MeshInstance3D.new()
    node.name = "Build grid"
    node.mesh = mesh
    node.position.y = 0.0
    add_child(node)

func _strip(st: SurfaceTool, a: Vector2, b: Vector2, width: float, col: Color) -> void:
    var d: Vector2 = (b-a).normalized()
    var n := Vector2(-d.y,d.x)*width*0.5
    var pts: Array[Vector3] = []
    for p in [a-n,a+n,b-n,b+n]:
        pts.append(Vector3(p.x,0.0,p.y))
    for k in [0,1,2,2,1,3]:
        st.set_color(col)
        st.set_normal(Vector3.UP)
        st.add_vertex(pts[k])

# --------------------------------------------------------------------- ui

func _build_ui() -> void:
    var layout := WORK.editor_layout(get_viewport())
    var bounds := WORK.edit_bounds(layout)
    var s: Vector2 = layout.size
    ui_unit = layout.u
    var row: float = layout.target
    var gap: float = (4.0 if layout.mobile else 5.0) * ui_unit
    ui_layer = CanvasLayer.new()
    ui_layer.layer = 8
    add_child(ui_layer)
    var root := Control.new()
    ui_root = root
    root.name = "Builder UI"
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.theme = WORK.editor_theme(layout)
    ui_layer.add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    header_rect = WORK.editor_header_rect(bounds, layout)
    WORK.dock(root, header_rect, layout, true)
    var header := WORK.editor_header(root, header_rect, layout, "TILE BUILDER", _back, _help)
    title_label = header.name
    buttons["BACK"] = header.back
    buttons["HELP"] = header.help
    status_label = UI.label("", "NWSmall", false, HORIZONTAL_ALIGNMENT_CENTER)
    status_label.clip_text = true
    status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    hint_label = Label.new()
    hint_label.text = "TAP THE GRASS TO PLACE ROAD\nTAP NEXT TO AN END TO EXTEND IT\nDRAG TO LAY A WHOLE STRIP"
    hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint_label.position = Vector2(s.x*0.08,s.y*0.40)
    hint_label.size = Vector2(s.x*0.84,s.y*0.12)
    hint_label.add_theme_font_override("font",STYLE.BOLD)
    hint_label.add_theme_font_size_override("font_size",int(22.0*ui_unit))
    hint_label.add_theme_color_override("font_color",Color(1,1,1,0.85))
    hint_label.add_theme_color_override("font_outline_color",Color(0,0,0,0.8))
    hint_label.add_theme_constant_override("outline_size",int(6.0*ui_unit))
    hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(hint_label)
    var rows: Array = [
        [["DRAW", _set_draw], ["ERASE", _set_erase], ["UNDO", _undo], ["REDO", _redo], ["NEW", _request_new]],
        [["GENERATE", _generate], ["CLEAR", _clear]],
        [["OPEN", _request_open], ["SAVE", _save], ["SAVE AS", _request_save_as], ["RENAME", _request_rename], ["DRIVE", _drive]]]
    var recorder := get_node_or_null("/root/BlackBox")
    if recorder != null and recorder.active:
        rows[1].append(["REPORT BUG", recorder.report_bug])
    var bottom := WORK.editor_bottom(bounds, layout)
    var tools := Rect2(bounds.position.x, bottom - 3 * row - 2 * gap, bounds.size.x, row)
    var status_height := 22.0 * ui_unit
    var map_end := tools.position.y - status_height
    WORK.dock(root, Rect2(bounds.position.x, map_end, bounds.size.x, bounds.end.y - map_end), layout, false)
    WORK.place(root, status_label, Rect2(bounds.position.x, map_end, bounds.size.x, status_height))
    for items: Array in rows:
        for k in items.size():
            var item: Array = items[k]
            var caption: String = item[0]
            var button := WORK.button(root, WORK.cell(tools, gap, items.size(), k), layout, caption, item[1])
            var icon: String = {"UNDO": "undo", "REDO": "redo", "NEW": "new", "CLEAR": "clear", "FIT": "fit"}.get(caption, "")
            if not icon.is_empty():
                WORK.tool_icon(button, icon, caption.capitalize(), layout)
            buttons[caption] = button
        tools.position.y += row + gap
    map_rect = Rect2(bounds.position.x, header_rect.end.y + gap, bounds.size.x, map_end - header_rect.end.y - gap)
    var fit := Rect2(map_rect.end - Vector2(row + gap, row + gap), Vector2(row, row))
    var fit_button := WORK.button(root, fit, layout, "FIT", _fit_camera.bind(false))
    WORK.tool_icon(fit_button, "fit", "Fit track", layout)
    fit_button.set_meta("map_tool", true)
    buttons["FIT"] = fit_button
    _refresh_mode_buttons()

func _help() -> void:
    FILE_DIALOG.editor_list(self, ui_root, "TILE BUILDER HELP",
        "DRAW: tap a tile or drag to connect adjacent tiles. ERASE removes tiles. Connect both ends to form one valid loop.

" +
        "Pinch to zoom and move two fingers together to pan. On desktop, use the mouse wheel to zoom. FIT frames the road.

" +
        "GENERATE creates a loop. UNDO and REDO step through edits. NEW starts a separate project. OPEN loads a saved tile circuit. " +
        "SAVE updates that file, SAVE AS creates a copy, RENAME keeps its identity, and DRIVE tests the loop.")

func _refresh_mode_buttons() -> void:
    buttons["DRAW"].theme_type_variation = "NWSelected" if mode == "draw" else &""
    buttons["ERASE"].theme_type_variation = "NWSelected" if mode == "erase" else &""
    buttons["UNDO"].disabled = undo_stack.is_empty()
    buttons["REDO"].disabled = redo_stack.is_empty()
    for key in ["SAVE", "SAVE AS", "DRIVE"]:
        buttons[key].disabled = not loop_ok
    buttons["RENAME"].disabled = saved_path.is_empty()
    title_label.text = str(saved_data.get("name", "UNTITLED TRACK")).to_upper()
    title_label.tooltip_text = title_label.text

func _on_resize() -> void:
    if ui_layer == null:
        return
    var previous_text := status_label.text
    var previous_color := status_label.get_theme_color("font_color")
    ui_layer.hide()
    ui_layer.queue_free()
    buttons.clear()
    _build_ui()
    hint_label.visible = grid.tile_count() == 0
    status_label.text = previous_text
    status_label.add_theme_color_override("font_color", previous_color)
    _fit_camera(true)

## Occupied road bounds (+ one tile of scenery) or the whole grid when empty.
func occupied_bounds() -> Rect2:
    if grid.tile_count() == 0:
        var size: Vector2 = grid.size_metres()+Vector2(24,24)
        return Rect2(-size*0.5,size)
    var lo := Vector2(INF,INF)
    var hi := Vector2(-INF,-INF)
    for c in grid.links.keys():
        var w: Vector2 = grid.world_of(c)
        lo = lo.min(w)
        hi = hi.max(w)
    var margin: float = GRID.CELL_M*1.15
    return Rect2(lo-Vector2(margin,margin),(hi-lo)+Vector2(margin,margin)*2.0)

## FIT: frame the occupied track (not the whole grid) in the paint area.
func _fit_camera(instant: bool = false) -> void:
    var s: Vector2 = get_viewport().get_visible_rect().size
    if map_rect.size == Vector2.ZERO:
        map_rect = Rect2(0,s.y*0.07,s.x,s.y*0.75)
    var b: Rect2 = occupied_bounds()
    var tilt: float = deg_to_rad(TILT_DEG)
    var need_h: float = b.size.y*sin(tilt)*s.y/map_rect.size.y
    var need_w: float = b.size.x*s.y/map_rect.size.x
    cam_goal_size = clampf(maxf(need_h,need_w),ZOOM_MIN,ZOOM_MAX)
    var c: Vector2 = b.get_center()
    cam_goal_target = Vector3(c.x,0.0,c.y)
    if instant:
        cam_size = cam_goal_size
        cam_target = cam_goal_target
    _apply_camera()

func _apply_camera() -> void:
    var s: Vector2 = get_viewport().get_visible_rect().size
    var tilt: float = deg_to_rad(TILT_DEG)
    camera.size = cam_size
    var distance: float = 1500.0
    camera.position = cam_target+Vector3(0.0,distance*sin(tilt),distance*cos(tilt))
    camera.look_at(cam_target,Vector3.UP)
    # Negative v_offset lifts the content so the target centres in the map area.
    camera.v_offset = (map_rect.get_center().y-s.y*0.5)/s.y*cam_size

## Ground point under a screen position.
func _ground(screen: Vector2) -> Vector3:
    var origin: Vector3 = camera.project_ray_origin(screen)
    var dir: Vector3 = camera.project_ray_normal(screen)
    if absf(dir.y) < 0.0001:
        return cam_target
    return origin+dir*(-origin.y/dir.y)

# ------------------------------------------------------------------ input

func _pick(screen: Vector2) -> Vector2i:
    var origin: Vector3 = camera.project_ray_origin(screen)
    var dir: Vector3 = camera.project_ray_normal(screen)
    if absf(dir.y) < 0.0001:
        return Vector2i(-1,-1)
    var t: float = -origin.y/dir.y
    var hit: Vector3 = origin+dir*t
    return grid.cell_at(Vector2(hit.x,hit.z))

func _map_input_at(point: Vector2) -> bool:
    var fit: Button = buttons["FIT"]
    return map_rect.has_point(point) and not fit.get_global_rect().has_point(point)

func _unhandled_input(event: InputEvent) -> void:
    if has_node("Track file dialog") or has_node("Editor list dialog"):
        return
    if event is InputEventScreenTouch:
        var touch: InputEventScreenTouch = event
        if touch.pressed and _map_input_at(touch.position):
            touches[touch.index] = touch.position
        else:
            touches.erase(touch.index)
        if touch.pressed and touches.size() == 2:
            _begin_pinch()
        elif touch.pressed and stroke_pointer == -1 and not pinch_active and _map_input_at(touch.position):
            stroke_pointer = touch.index
            begin_stroke(_pick(touch.position))
        elif not touch.pressed and touch.index == stroke_pointer:
            stroke_pointer = -1
            end_stroke()
        if pinch_active and touches.size() < 2:
            pinch_active = false
    elif event is InputEventScreenDrag:
        var drag: InputEventScreenDrag = event
        if touches.has(drag.index):
            touches[drag.index] = drag.position
        if pinch_active:
            _update_pinch()
        elif drag.index == stroke_pointer:
            move_stroke(_pick(drag.position))
    elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
        var mb: InputEventMouseButton = event
        if mb.pressed and _map_input_at(mb.position) and mb.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            zoom_at(mb.position,cam_size*(0.85 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.18))
            return
        if mb.button_index != MOUSE_BUTTON_LEFT:
            return
        if mb.pressed and _map_input_at(mb.position):
            begin_stroke(_pick(mb.position))
        elif not mb.pressed and stroke_active:
            end_stroke()
    elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
        if stroke_active and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
            move_stroke(_pick((event as InputEventMouseMotion).position))
    elif event.is_action_pressed("ui_cancel"):
        _back()

## Two fingers: any half-painted stroke is undone (no accidental road), then
## pinch zooms and the midpoint pans, anchored to the ground under it.
func _begin_pinch() -> void:
    if stroke_active:
        stroke_active = false
        stroke_pointer = -1
        if stroke_changed:
            grid.restore(stroke_before.links)
            dirty = true
            _rebuild()
        stroke_before = {}
    var pts: Array = touches.values()
    pinch_active = true
    pinch_start_dist = maxf((pts[0] as Vector2).distance_to(pts[1]),1.0)
    pinch_start_size = cam_size
    pinch_anchor = _ground(((pts[0] as Vector2)+(pts[1] as Vector2))*0.5)

func _update_pinch() -> void:
    var pts: Array = touches.values()
    if pts.size() < 2:
        return
    var mid: Vector2 = ((pts[0] as Vector2)+(pts[1] as Vector2))*0.5
    cam_size = clampf(pinch_start_size*pinch_start_dist/maxf((pts[0] as Vector2).distance_to(pts[1]),1.0),ZOOM_MIN,ZOOM_MAX)
    _apply_camera()
    cam_target += pinch_anchor-_ground(mid)
    cam_target.y = 0.0
    cam_goal_size = cam_size
    cam_goal_target = cam_target
    _apply_camera()

## Zoom keeping the ground point under screen_pos fixed (wheel / tests).
func zoom_at(screen_pos: Vector2, new_size: float) -> void:
    var anchor: Vector3 = _ground(screen_pos)
    cam_size = clampf(new_size,ZOOM_MIN,ZOOM_MAX)
    _apply_camera()
    cam_target += anchor-_ground(screen_pos)
    cam_target.y = 0.0
    cam_goal_size = cam_size
    cam_goal_target = cam_target
    _apply_camera()

## Public for tests: start a touch on a tile.
func begin_stroke(c: Vector2i) -> void:
    if not grid.in_bounds(c):
        return
    stroke_before = _snapshot()
    stroke_active = true
    stroke_changed = false
    stroke_last = c
    if mode == "erase":
        stroke_changed = grid.erase(c)
        _flash(c,true)
    elif not grid.is_road(c):
        grid.add_tile(c)
        # Tap next to a road end: extend it (and close the loop when the
        # new tile touches both ends).
        for d in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
            var n: Vector2i = c+d
            if grid.is_road(n) and grid.degree(n) < 2 and grid.degree(c) < 2:
                grid.link(c,n)
        stroke_changed = true
        _flash(c,true)
    else:
        _flash(c,true)
    dirty = true

func move_stroke(c: Vector2i) -> void:
    if not stroke_active or not grid.in_bounds(c) or c == stroke_last:
        return
    # Walk 4-connected so fast swipes do not skip tiles.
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
        var result: String = grid.link(stroke_last,next)
        if result == "ok" or result == "linked":
            stroke_changed = stroke_changed or result == "ok"
            stroke_last = next
            _flash(next,true)
        else:
            _flash(next,false)
            _status("A TILE JOINS ONLY TWO NEIGHBOURS • ONE LOOP, NO CROSSINGS",false)
            if OS.has_feature("mobile"):
                Input.vibrate_handheld(40,0.4)
            break
    dirty = true

func end_stroke() -> void:
    stroke_active = false
    if stroke_changed:
        _push_undo(stroke_before)
    stroke_before = {}
    _save_draft()
    _rebuild()

func _flash(c: Vector2i, ok: bool) -> void:
    var w: Vector2 = grid.world_of(c)
    highlight.position = Vector3(w.x,0.2,w.y)
    highlight_mat.albedo_color = Color(STYLE.PINK.r,STYLE.PINK.g,STYLE.PINK.b,0.32) if ok else Color(1.0,0.12,0.10,0.55)
    flash_time = 0.6

# ---------------------------------------------------------------- actions

func _layout_state() -> Dictionary:
    return {"links": grid.snapshot(), "seed": world_seed}

func _snapshot() -> Dictionary:
    var state := _layout_state()
    state.merge({"path": saved_path, "hash": saved_hash, "data": saved_data, "clean": clean_layout})
    return state

func _push_undo(previous: Dictionary) -> void:
    undo_stack.append(previous)
    if undo_stack.size() > 64:
        undo_stack.pop_front()
    redo_stack.clear()

func _restore_snapshot(state: Dictionary) -> void:
    grid.restore(state.links)
    world_seed = state.seed
    saved_path = state.path
    saved_hash = state.hash
    saved_data = state.data
    clean_layout = state.clean
    _save_draft()
    _rebuild()

func _set_draw() -> void:
    mode = "draw"
    _refresh_mode_buttons()

func _set_erase() -> void:
    mode = "erase"
    _refresh_mode_buttons()

func _undo() -> void:
    if not undo_stack.is_empty():
        redo_stack.append(_snapshot())
        _restore_snapshot(undo_stack.pop_back())

func _redo() -> void:
    if not redo_stack.is_empty():
        undo_stack.append(_snapshot())
        _restore_snapshot(redo_stack.pop_back())

func _clear() -> void:
    if grid.tile_count() == 0:
        return
    _push_undo(_snapshot())
    grid.clear()
    _save_draft()
    _rebuild()
    _fit_camera(false)

func _generate() -> void:
    var candidate := GRID.new(grid.cols, grid.rows)
    seed_counter += 1
    var seed := int(Time.get_unix_time_from_system()) + seed_counter * 7919
    if not candidate.generate(seed, rng_target(seed)):
        _status("GENERATION FAILED • TRY AGAIN", false)
        return
    _push_undo(_snapshot())
    grid.restore(candidate.snapshot())
    _save_draft()
    _rebuild()
    _fit_camera(false)

static func rng_target(seed: int) -> int:
    return 20 + absi(seed) % 9

func _confirm_project_change(action: Callable) -> void:
    if _layout_state() == clean_layout or (saved_path.is_empty() and grid.tile_count() == 0):
        action.call()
        return
    FILE_DIALOG.show(self, "UNSAVED CHANGES", "Replace the current tile draft?", "DISCARD", func() -> String:
        action.call_deferred()
        return "")

func _request_new() -> void:
    _confirm_project_change(func():
        _push_undo(_snapshot())
        grid.clear()
        saved_path = ""
        saved_hash = ""
        saved_data = {}
        clean_layout = {}
        _save_draft()
        _rebuild()
        _fit_camera(false))

static func editable_tile_data(raw: Dictionary) -> Dictionary:
    if raw.is_empty() or not raw.get("builder", {}) is Dictionary:
        return {}
    var builder: Dictionary = raw.get("builder", {})
    if builder.get("cols", 0) != 8 or builder.get("rows", 0) != 12 or builder.get("nodes_edited", false):
        return {}
    if raw.has("world"):
        return raw if TRACK.world_grid(raw) != null else {}
    var legacy := raw.duplicate(true)
    legacy.world = {"theme": PROC_WORLD.THEME, "seed": DEFAULT_WORLD_SEED, "version": PROC_WORLD.VERSION}
    return raw if TRACK.world_grid(legacy) != null else {}

func _load_project(path: String) -> bool:
    if not STORE.owned_path(path):
        return false
    var hash := FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
    var raw := editable_tile_data(STORE.read(path))
    if raw.is_empty() or hash.is_empty() or FileAccess.get_sha256(path) != hash:
        return false
    var candidate := GRID.new(grid.cols, grid.rows)
    if not candidate.load_builder_data(raw):
        return false
    grid.restore(candidate.snapshot())
    world_seed = int(raw.get("world", {}).get("seed", DEFAULT_WORLD_SEED))
    saved_path = path
    saved_hash = hash
    saved_data = raw
    clean_layout = _layout_state()
    return true

func _request_open() -> void:
    var choices: Array = []
    for entry in STORE.entries():
        if not editable_tile_data(entry.raw).is_empty():
            var path: String = entry.path
            choices.append([str(entry.name), func(): _confirm_project_change(_open_track.bind(path))])
    FILE_DIALOG.editor_list(self, ui_root, "OPEN TILE CIRCUIT",
        "No editable tile circuits have been saved." if choices.is_empty() else "Choose a tile circuit.", choices)

func _open_track(path: String) -> void:
    var before := _snapshot()
    if not _load_project(path):
        _status("COULD NOT OPEN TILE CIRCUIT", false)
        return
    _push_undo(before)
    STORE.mark_recent(path)
    _save_draft()
    _rebuild()
    _fit_camera(false)

func _save() -> bool:
    if not loop_ok:
        return false
    if saved_path.is_empty():
        _request_save_as()
    else:
        FILE_DIALOG.show(self, "SAVE TRACK", "Replace the saved layout of “%s”?" % str(saved_data.name),
            "SAVE", func() -> String: return _persist(str(saved_data.name), false))
    return true

func _request_save_as() -> void:
    if not loop_ok:
        return
    var title := str(saved_data.get("name", "MY BUILT CIRCUIT"))
    if not saved_path.is_empty():
        title = title.left(37) + " COPY"
    FILE_DIALOG.show(self, "SAVE TRACK", "Name this tile circuit.", "SAVE",
        func(value: String) -> String: return _persist(value, true), title)

func _persist(title: String, copy: bool) -> String:
    if not loop_ok:
        return "CLOSE ONE VALID LOOP BEFORE SAVING"
    var raw := saved_data if _layout_state() == clean_layout and not saved_data.is_empty() else _track_data(title, "")
    var result := STORE.create(raw, title, "built_") if copy else STORE.replace(saved_path, raw, saved_hash)
    if result.has("error"):
        return result.error
    _accept_saved(result)
    _status("SAVED • " + str(saved_data.name), true)
    return ""

func _accept_saved(result: Dictionary) -> void:
    saved_path = result.path
    saved_hash = FileAccess.get_sha256(saved_path)
    saved_data = result.data
    clean_layout = _layout_state()
    STORE.mark_recent(saved_path)
    _save_draft()
    _refresh_mode_buttons()

func _request_rename() -> void:
    if saved_path.is_empty():
        return
    FILE_DIALOG.show(self, "RENAME TRACK", "Rename the saved circuit. Unsaved layout edits stay in the editor.",
        "RENAME", func(title: String) -> String:
            var result := STORE.rename(saved_path, title, saved_hash)
            if result.has("error"):
                return result.error
            saved_hash = FileAccess.get_sha256(saved_path)
            saved_data = result.data
            _save_draft()
            _refresh_mode_buttons()
            return "", str(saved_data.name))

func _track_data(title: String, id: String) -> Dictionary:
    var data: Dictionary = grid.to_track_data(title,id)
    # Theme + seed: the race rebuilds exactly this world from the tiles.
    data["world"] = world.descriptor() if world != null else {"theme":PROC_WORLD.THEME,"seed":world_seed,"version":PROC_WORLD.VERSION}
    return data

func _write_track(path: String, title: String, id: String) -> bool:
    var data := _track_data(title,id)
    var compiled: Dictionary = DNA.compile(data)
    if not bool(compiled.get("ok",false)):
        _status("INVALID: "+str((compiled.get("errors",PackedStringArray()) as PackedStringArray)[0]),false)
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

func _drive() -> void:
    if not loop_ok:
        _status("CLOSE ONE VALID LOOP TO DRIVE",false)
        return
    var path := saved_path
    if path.is_empty() or _layout_state() != clean_layout or not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != saved_hash:
        path = BUILT
        if not _write_track(path, str(saved_data.get("name", "MY BUILT CIRCUIT")), "player_built_track"):
            return
    ProjectSettings.set_setting("nitro/selected_track", path)
    get_tree().change_scene_to_file("res://scenes/race.tscn")

func _back() -> void:
    ProjectSettings.set_setting("nitro/boot_page", ProjectSettings.get_setting("nitro/builder_return", "build"))
    get_tree().change_scene_to_file("res://scenes/boot.tscn")

# ------------------------------------------------------------ persistence

func _save_draft() -> void:
    var pairs: Array = []
    var tiles: Array = []
    for c in grid.links.keys():
        tiles.append([c.x,c.y])
        for n in grid.links[c]:
            if c < n:
                pairs.append([c.x,c.y,n.x,n.y])
    var file := FileAccess.open(DRAFT,FileAccess.WRITE)
    if file != null:
        file.store_string(JSON.stringify({"version":1,"cols":grid.cols,"rows":grid.rows,
            "tiles":tiles,"links":pairs,"world_seed":world_seed,"saved_path":saved_path,"saved_hash":saved_hash}))
        file.close()

func _load_draft() -> void:
    if not FileAccess.file_exists(DRAFT):
        return
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DRAFT))
    if not (raw is Dictionary) or int(raw.get("cols",0)) != grid.cols or int(raw.get("rows",0)) != grid.rows:
        return
    world_seed = int(raw.get("world_seed",DEFAULT_WORLD_SEED))
    for t in raw.get("tiles",[]):
        grid.add_tile(Vector2i(int(t[0]),int(t[1])))
    for l in raw.get("links",[]):
        grid.link(Vector2i(int(l[0]),int(l[1])),Vector2i(int(l[2]),int(l[3])))
    var path := str(raw.get("saved_path", ""))
    var hash := str(raw.get("saved_hash", ""))
    if STORE.owned_path(path) and not hash.is_empty() and FileAccess.file_exists(path) and FileAccess.get_sha256(path) == hash:
        var draft := _layout_state()
        if _load_project(path):
            grid.restore(draft.links)
            world_seed = draft.seed

# ---------------------------------------------------------------- preview

func _process(delta: float) -> void:
    since_rebuild += delta
    if not pinch_active and (absf(cam_size-cam_goal_size) > 0.05 or cam_target.distance_to(cam_goal_target) > 0.05):
        var k: float = 1.0-exp(-8.0*delta)
        cam_size = lerpf(cam_size,cam_goal_size,k)
        cam_target = cam_target.lerp(cam_goal_target,k)
        _apply_camera()
    if dirty and stroke_active and since_rebuild >= REBUILD_INTERVAL:
        _rebuild()
    if flash_time > 0.0:
        flash_time = maxf(flash_time-delta,0.0)
        var c: Color = highlight_mat.albedo_color
        c.a = c.a*clampf(flash_time/0.6,0.0,1.0)+0.0
        highlight_mat.albedo_color = c
    var pulse: float = 1.0+0.12*sin(Time.get_ticks_msec()*0.006)
    for m in marker_root.get_children():
        (m as Node3D).scale = Vector3(pulse,1.0,pulse)

func _rebuild() -> void:
    dirty = false
    since_rebuild = 0.0
    for child in road_root.get_children():
        road_root.remove_child(child)
        child.queue_free()
    for child in marker_root.get_children():
        marker_root.remove_child(child)
        child.queue_free()
    var parts: Array = grid.components()
    var index: int = 0
    for part in parts:
        var order: Array[Vector2i] = []
        for c in part["cells"]:
            order.append(c)
        var closed: bool = bool(part["closed"])
        var piece: NitroDriftTrack = TRACK.new()
        piece.name = "Road piece %d" % index
        piece.with_props = false   # the procedural world owns the scenery
        piece.build_from_samples(grid.preview_samples(order,closed),GRID.WIDTH_M*0.5,closed,
            "builder_%d_%d" % [index,order.size()],false)
        road_root.add_child(piece)
        index += 1
    for c in grid.open_ends():
        var ring := MeshInstance3D.new()
        var torus := TorusMesh.new()
        torus.inner_radius = 9.0
        torus.outer_radius = 11.0
        torus.rings = 32
        ring.mesh = torus
        var mat := StandardMaterial3D.new()
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.albedo_color = STYLE.PINK
        ring.material_override = mat
        var w: Vector2 = grid.world_of(c)
        ring.position = Vector3(w.x,0.6,w.y)
        marker_root.add_child(ring)
    # Scenery reacts to the road: full build once, then only what changed
    # (at the end of a stroke, not on every intermediate preview).
    if world.rules == null or world.world_seed != world_seed:
        world.generate(grid.links,grid.cols,grid.rows,world_seed)
    elif not stroke_active:
        world.update(grid.links)
    _update_status(parts)

func _update_status(parts: Array) -> void:
    loop_ok = false
    loop_length = 0.0
    hint_label.visible = grid.tile_count() == 0
    if grid.tile_count() == 0:
        _status("EMPTY PARK • TAP, DRAG OR GENERATE",true)
    elif parts.size() > 1:
        _status("%d PIECES • JOIN THEM INTO ONE LOOP" % parts.size(),false)
    elif not bool(parts[0]["closed"]):
        _status("%d TILES • CONNECT THE TWO GLOWING ENDS TO CLOSE THE LOOP" % grid.tile_count(),false)
    else:
        var check: Dictionary = grid.validate()
        if bool(check.get("ok",false)):
            loop_ok = true
            loop_length = float(check["length_metres"])
            _status("LOOP CLOSED • %d m • %d TILES • READY TO DRIVE" % [int(loop_length),grid.tile_count()],true)
        else:
            _status("LOOP INVALID: "+str((check["errors"] as PackedStringArray)[0]),false)
    _refresh_mode_buttons()

func _status(text: String, ok: bool) -> void:
    if status_label == null:
        return
    status_label.text = text
    status_label.add_theme_color_override("font_color",Color(0.55,0.95,0.77) if ok else Color(1.0,0.50,0.62))
