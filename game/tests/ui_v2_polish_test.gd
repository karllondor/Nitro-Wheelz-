extends SceneTree
## UI/UX 2.0 Task 01 owner polish (2026-12-01, docs/dev/handoffs/ui-v2-task-01-owner-polish.md) — headless CI.
## Protects FUNCTIONAL and legibility contracts, not the old visual layout:
##  1. primary recipe: dark orange automotive gradient, every stop of normal / hover / pressed >= 4.5:1 with Ice White;
##     selected / plain / nav faces too; states independently distinguishable; focus = cool grey dashed inset without a face;
##  2. every themed button / card face is drawn INSIDE its own rect (no skew / shadow / expand overhang that a
##     ScrollContainer or the window edge would cut off) and the glow / focus ring fit in the inset;
##  3. runtime audit of every Task 01 menu page, the garage, the lobby and the pause menu at desktop 800x600, 1280x720,
##     1920x1080, 3440x1440 and PORTRAIT 720x1280, 1080x1920, 1080x2400 (simulated safe areas): no face drawn past a
##     clipping ancestor or the window, no content past its button face, no truncated button caption, no truncated or
##     overflowing label (secondary NWCaps / NWSmall text may end in an ellipsis only when its tooltip carries the full
##     text), hit rectangles = Control rects.
const BOOT = preload("res://scenes/boot.tscn")
const GARAGE = preload("res://scenes/garage.tscn")
const LOBBY = preload("res://scenes/multiplayer_lobby.tscn")
const PAUSE = preload("res://scripts/ui/race_pause.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME_V2 = preload("res://scripts/ui/v2/nw_theme.gd")
const SLANT = preload("res://scripts/ui/v2/nw_slant_box.gd")
const DESKTOP: Array[Vector2i] = [Vector2i(800,600),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(3440,1440)]
## [window, simulated safe insets in design units (l, t, r, b)]
const PHONES: Array = [[Vector2i(720,1280),Vector4(0,0,0,0)],[Vector2i(1080,1920),Vector4(0,56,0,42)],
    [Vector2i(1080,2400),Vector4(0,64,0,42)]]
const PAGES: Array[String] = ["main","drive","setup","settings","profile","records","park","build","dev","track_trash"]
const BUTTON_TYPES: Array[String] = ["Button","NWNav","NWNavPrimary","NWPrimary","NWSelected","NWGhost","NWDanger",
    "NWChip","NWTab","NWTabOn","NWCardButton","NWCardSelected","OptionButton","CheckButton","NWSegment","NWSegmentOn"]

var problems: PackedStringArray = PackedStringArray()
var checked: int = 0

func _initialize() -> void:
    call_deferred("_run")

func _frames(n: int = 3) -> void:
    for i in range(n):
        await process_frame

func _note(msg: String) -> void:
    if problems.size() < 400:
        problems.append(msg)

func _over_carbon(c: Color) -> Color:
    return Color(T.CARBON.lerp(Color(c.r,c.g,c.b),c.a),1.0)

# ------------------------------------------------------------------ 1. recipes

func _recipes() -> String:
    for state in ["normal","hover","pressed"]:
        for kind in ["primary","selected","card_on","plain","nav"]:
            var r: Dictionary = THEME_V2.recipe(kind,state)
            for stop in ["top","mid","bottom"]:
                var fill: Color = r[stop]
                if not is_equal_approx(fill.a, T.BUTTON_OPACITY):
                    return "%s %s %s must have 80%% face opacity" % [kind,state,stop]
                var c: Color = _over_carbon(fill)
                var ratio: float = T.contrast(T.TEXT,c)
                if ratio < 4.5:
                    return "%s %s %s stop %s gives %.2f:1 with Ice White (needs 4.5)" % [kind,state,stop,c.to_html(false),ratio]
            if kind in ["primary", "selected", "card_on"]:
                if Color(r.edge) != T.SELECTED_EDGE or T.contrast(T.TEXT, r.edge) <= T.contrast(T.TEXT, r.bottom):
                    return "%s %s outline must be darker than the face" % [kind,state]
    var th: Theme = THEME_V2.build(1.0,false)
    for type in BUTTON_TYPES:
        var seen: Dictionary = {}
        for state in ["normal","hover","pressed","disabled"]:
            var sb: StyleBox = th.get_stylebox(state,type)
            if not (sb is SLANT):
                return "%s/%s is not an NWSlantBox (%s)" % [type,state,sb.get_class()]
            var s2: SLANT = sb
            seen[state] = [s2.fill_top,s2.fill_mid,s2.edge,s2.glow]
        if type != "NWChip" and type != "CheckButton":
            for a in ["normal","hover","pressed","disabled"]:
                for b in ["normal","hover","pressed","disabled"]:
                    if a < b and str(seen[a]) == str(seen[b]):
                        return "%s: states %s and %s look the same" % [type,a,b]
        var f: StyleBox = th.get_stylebox("focus",type)
        if not (f is SLANT) or (f as SLANT).draw_face or (f as SLANT).edge != T.BUTTON_FOCUS \
                or (f as SLANT).edge_w < 2.0 or (f as SLANT).dash_length <= 0.0:
            return "%s: focus must use a separate dashed outline without obscuring selection" % type
    return ""

# ------------------------------------------------------------------ 2. in-rect drawing

func _in_rect() -> String:
    for mobile in [false,true]:
        for u in [0.84,1.0,1.5,2.0]:
            var th: Theme = THEME_V2.build(u,mobile)
            var boxes: Array = []
            for type in BUTTON_TYPES:
                for state in ["normal","hover","pressed","disabled","focus"]:
                    boxes.append([type+"/"+state,th.get_stylebox(state,type)])
            boxes.append(["NWCard",th.get_stylebox("panel","NWCard")])
            boxes.append(["card_box hot",THEME_V2.card_box(u,true)])
            for pair in boxes:
                var sb: StyleBox = pair[1]
                if sb is StyleBoxFlat:
                    var f: StyleBoxFlat = sb
                    if f.skew.x != 0.0 or f.shadow_size > 0 or f.expand_margin_left > 0.0 or f.expand_margin_right > 0.0:
                        return "%s draws outside its rect (skew / shadow / expand margin)" % pair[0]
                    continue
                var s2: SLANT = sb
                for rect in [Rect2(0,0,400.0*u,44.0*u),Rect2(10,20,300.0*u,120.0*u),Rect2(0,0,90.0*u,36.0*u),Rect2(0,0,260.0*u,176.0*u)]:
                    for p in s2.points(rect):
                        if not rect.grow(0.01).has_point(p):
                            return "%s face point %s leaves %s" % [pair[0],str(p),str(rect)]
                if s2.inset + 0.01 < maxf(minf(s2.glow_w,s2.inset) if s2.glow.a > 0.0 else 0.0,s2.edge_w*0.5):
                    return "%s: glow / edge do not fit in the inset" % pair[0]
    return ""

# ------------------------------------------------------------------ 3. runtime audit

func _view() -> Rect2:
    return Rect2(Vector2.ZERO,root.get_visible_rect().size)

## The rect a control's own style draws (StyleBoxFlat overhangs included; NWSlantBox stays inside).
func _drawn(c: Control) -> Rect2:
    var r: Rect2 = c.get_global_rect()
    var sb: StyleBox = null
    if c is Button:
        sb = c.get_theme_stylebox("normal")
    elif c is PanelContainer:
        sb = c.get_theme_stylebox("panel")
    if sb is StyleBoxFlat:
        var f: StyleBoxFlat = sb
        var over: float = absf(f.skew.x)*r.size.y*0.5+float(f.shadow_size)
        r = Rect2(r.position-Vector2(over+f.expand_margin_left,f.expand_margin_top+float(f.shadow_size)),
            r.size+Vector2(2.0*over+f.expand_margin_left+f.expand_margin_right,f.expand_margin_top+f.expand_margin_bottom+2.0*float(f.shadow_size)))
    return r

func _text_w(font: Font, size: int, text: String) -> float:
    var w: float = 0.0
    for line in text.split("\n"):
        w = maxf(w,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)
    return w

func _audit(scene: Node, tag: String) -> void:
    var view: Rect2 = _view()
    for n in scene.find_children("*","Control",true,false):
        var c: Control = n
        if not c.is_visible_in_tree() or c.modulate.a < 0.05:
            continue
        var r: Rect2 = c.get_global_rect()
        if r.size.x < 1.0 or r.size.y < 1.0:
            continue
        var d: Rect2 = _drawn(c)
        # clipping ancestors (scroll areas) and the button / card whose face holds this control
        var p: Node = c.get_parent()
        var scrolled: bool = false
        var holder: Control = null
        while p != null and p != root:
            if p is Control and (p as Control).clip_contents:
                var cr: Rect2 = (p as Control).get_global_rect()
                if d.end.y <= cr.position.y+1.0 or d.position.y >= cr.end.y-1.0:
                    scrolled = true
                elif (c is Button or c is PanelContainer) and (d.position.x < cr.position.x-0.5 or d.end.x > cr.end.x+0.5):
                    _note("%s: %s '%s' is cut by the scroll area %s (drawn %s, area %s)" % [tag,c.get_class(),str(c.name),str(p.name),str(d),str(cr)])
            if holder == null and p is Button:
                holder = p
            p = p.get_parent()
        if scrolled:
            continue
        checked += 1
        # inside a scroll area only the horizontal extent counts (the area itself cuts what is scrolled away)
        var in_scroll: bool = false
        var q: Node = c.get_parent()
        while q != null and q != root:
            if q is ScrollContainer:
                in_scroll = true
            q = q.get_parent()
        var off_x: bool = d.position.x < view.position.x-0.5 or d.end.x > view.end.x+0.5
        var off_y: bool = not in_scroll and (d.position.y < view.position.y-0.5 or d.end.y > view.end.y+0.5)
        if (c is Button or c is PanelContainer) and (off_x or off_y) and c.get_parent() is Container:
            _note("%s: %s '%s' drawn past the window %s (view %s)" % [tag,c.get_class(),str(c.name),str(d),str(view.size)])
        var hb: StyleBox = holder.get_theme_stylebox("normal") if holder != null else null
        var visible_face: bool = hb is SLANT and ((hb as SLANT).fill_mid.a > 0.05 or (hb as SLANT).edge.a > 0.05)
        if holder != null and not (c is Button) and visible_face:
            var face: Rect2 = (hb as SLANT).face_rect(holder.get_global_rect()) if hb is SLANT else holder.get_global_rect()
            if (c is Label or c is TextureRect) and not face.grow(1.0).encloses(r):
                _note("%s: '%s' (%s) leaves the face of button '%s' (%s vs %s)" % [tag,str(c.name),
                    (c as Label).text if c is Label else c.get_class(),str(holder.name),str(r),str(face)])
        if c is Label:
            var l: Label = c
            if l.text.strip_edges() == "" or l.autowrap_mode != TextServer.AUTOWRAP_OFF:
                continue
            var tw: float = _text_w(l.get_theme_font("font"),l.get_theme_font_size("font_size"),l.text)
            if tw > r.size.x+1.5:
                var secondary: bool = ["NWCaps","NWSmall"].has(str(l.theme_type_variation)) and l.tooltip_text != ""
                if not secondary:
                    _note("%s: label '%s' \"%s\" needs %.0f, has %.0f" % [tag,str(l.name),l.text.replace("\n"," / "),tw,r.size.x])
        elif c is Button:
            var b: Button = c
            if b.text == "" or b.get_theme_color("font_color").a < 0.05:
                continue
            if b.autowrap_mode != TextServer.AUTOWRAP_OFF:
                # a wrapping caption must still fit in height (the button grows with its lines)
                if b.get_combined_minimum_size().y > r.size.y+1.5:
                    _note("%s: wrapped caption of '%s' is taller than its button" % [tag,str(b.name)])
                continue
            var sb: StyleBox = b.get_theme_stylebox("normal")
            var room: float = r.size.x-sb.content_margin_left-sb.content_margin_right
            if b.icon != null and b.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER and b.vertical_icon_alignment == VERTICAL_ALIGNMENT_CENTER:
                room -= float(b.get_theme_constant("icon_max_width"))+float(b.get_theme_constant("h_separation"))
            var need: float = _text_w(b.get_theme_font("font"),b.get_theme_font_size("font_size"),b.text)
            if need > room+1.5:
                _note("%s: button '%s' caption \"%s\" needs %.0f, has %.0f" % [tag,str(b.name),b.text.replace("\n"," / "),need,room])

func _window(size: Vector2i, insets: Vector4) -> void:
    root.size = size
    T.simulated_insets = insets if insets.x >= 0.0 and size.y > size.x else Vector4(-1.0,0.0,0.0,0.0)
    STYLE.profile_override = "mobile" if size.y > size.x else "pc"
    await _frames(3)

func _screens(size: Vector2i, insets: Vector4) -> void:
    await _window(size,insets)
    var tag0: String = "%dx%d" % [size.x,size.y]
    for pg in PAGES:
        var menu: Control = BOOT.instantiate()
        menu.set("navigate_enabled",false)
        root.add_child(menu)
        await _frames()
        menu.call("show_page",pg)
        await _frames(4)
        _audit(menu,tag0+" "+pg)
        if pg == "dev":
            for category in ["diagnostics", "vehicle", "graphics", "tools"]:
                var tab := menu.find_child("Developer tab " + category, true, false) as Button
                if tab == null or tab.icon == null:
                    _note(tag0 + " Developer: missing tab or icon for " + category)
                    continue
                tab.pressed.emit()
                await _frames()
                _audit(menu, tag0 + " Developer " + category)
                var content := menu.find_child("Developer options scroll", true, false) as ScrollContainer
                var tabs := menu.find_child("Developer categories", true, false) as GridContainer
                if not _view().encloses(tabs.get_global_rect()) or content.get_global_rect().intersects(tabs.get_global_rect()):
                    _note(tag0 + " Developer: category rail does not fit beside or above " + category)
        if pg == "main":
            for item in ["DRIVE", "PARK", "GARAGE", "LOCAL MULTIPLAYER", "TRACK BUILDER", "SETTINGS"]:
                var tile := menu.find_child(item, true, false) as Button
                var face := tile.get_theme_stylebox("normal") as SLANT if tile != null else null
                if face == null or face.face_art == null or face.corner_radius <= 0.0:
                    _note(tag0 + " main: missing illustrated face on " + item)
                elif item == "DRIVE" and (face.glow.a <= 0.0 or face.edge == T.SELECTED_EDGE):
                    _note(tag0 + " main: DRIFT NOW lost its illuminated amber outline")
            if size.y > size.x:
                var page_scroll := menu.find_child("Page scroll", true, false) as ScrollContainer
                for route in ["DRIVE", "PARK", "GARAGE", "LOCAL MULTIPLAYER", "TRACK BUILDER", "SETTINGS"]:
                    var button := menu.find_child(route, true, false) as Button
                    if button == null or not page_scroll.get_global_rect().grow(1.0).encloses(button.get_global_rect()):
                        _note(tag0 + " main: route needs scrolling to be fully visible: " + route)
        # the exported-build OCR check (tools/qa_platform_runtime.py, 1280x720) reads the Park card title as ONE line
        if pg == "main" and size.x >= 1280 and size.x > size.y:
            var pt: Label = menu.find_child("Park title",true,false) as Label
            if pt == null:
                _note(tag0+" main: Park card title not found")
            elif pt.get_line_count() != 1:
                _note(tag0+" main: Park card title wraps to %d lines" % pt.get_line_count())
        if pg == "settings":
            menu.set("settings_tab","graphics")
            menu.call("show_page","settings")
            await _frames(3)
            _audit(menu,tag0+" settings/graphics")
        menu.queue_free()
        await _frames(2)
    var garage: Control = GARAGE.instantiate()
    garage.set("navigate_enabled",false)
    root.add_child(garage)
    await _frames(6)
    _audit(garage,tag0+" garage")
    garage.queue_free()
    await _frames(2)
    var lobby: Control = LOBBY.instantiate()
    root.add_child(lobby)
    await _frames(4)
    _audit(lobby,tag0+" lobby")
    lobby.queue_free()
    await _frames(2)
    var layer := CanvasLayer.new()
    root.add_child(layer)
    var pause: Control = PAUSE.new()
    layer.add_child(pause)
    await _frames()
    pause.call("show_pause",func(): pass,func(): pass,func(): pass,Callable())
    await _frames(3)
    _audit(pause,tag0+" pause")
    layer.queue_free()
    await _frames(2)

## Optional isolated fixture (local evidence runs only, with a throwaway XDG_DATA_HOME): a driver, local runs on the
## longest built-in names and two player tracks, so the audit sees realistic text lengths.
func _fixture() -> void:
    load("res://scripts/player/driver_profile.gd").set_driver_name("Karll QA")
    var runs: Array = [
        {"track_id":"shin_kawa_full_circuit","seconds":131.42,"score":14480,"stars":2,"date":"2026-11-30T20:10:00","driver":"Karll QA","car":"red"},
        {"track_id":"testandori_raceway","seconds":101.7,"score":8020,"stars":1,"date":"2026-11-28T19:00:00","driver":"Karll QA","car":"e30"},
        {"track_id":"driftwood_circuit","seconds":399.27,"score":36184,"stars":1,"date":"2026-11-27T12:00:00","driver":"Karll QA","car":"white"}]
    var f := FileAccess.open("user://nitro_local_runs.json",FileAccess.WRITE)
    f.store_string(JSON.stringify(runs))
    f.close()
    var store = load("res://scripts/world/player_track_store.gd")
    for pair in [["res://tracks/benchmark_sweepers.json","Night Loop Extended"],["res://tracks/driftwood_circuit.json","Tech Circuit"]]:
        store.create(JSON.parse_string(FileAccess.get_file_as_string(str(pair[0]))),str(pair[1]))

func _run() -> void:
    if OS.get_environment("UI_POLISH_FIXTURE") == "1" and OS.get_environment("XDG_DATA_HOME") != "":
        _fixture()
    # run_godot_checks.sh treats the first "PASS:" line as the end of a test: intermediate results print "OK:".
    # UI_POLISH_SCREENS_ONLY=1: only the runtime clipping audit (negative control against older code whose theme has no
    # NWSlantBox recipes)
    if OS.get_environment("UI_POLISH_SCREENS_ONLY") != "1":
        var err: String = _recipes()
        if err == "":
            err = _in_rect()
        if err != "":
            printerr("FAIL: ui v2 polish: "+err)
            quit(1)
            return
        print("OK: primary gradient >= 4.5:1 on every stop and state; states distinct; focus ring independent")
        print("OK: every button / card face is drawn inside its own rect (glow and focus ring in the inset)")
    for w in DESKTOP:
        await _screens(w,Vector4(-1.0,0.0,0.0,0.0))
    for ph in PHONES:
        await _screens(ph[0],ph[1])
    T.simulated_insets = Vector4(-1.0,0.0,0.0,0.0)
    STYLE.profile_override = ""
    if not problems.is_empty():
        for pmsg in problems:
            printerr("  "+pmsg)
        printerr("FAIL: ui v2 polish: %d clipping / truncation problems over %d checked controls" % [problems.size(),checked])
        quit(1)
        return
    print("PASS: no clipped face, truncated caption or overflowing label over %d controls (%d desktop + %d portrait windows)" % [
        checked,DESKTOP.size(),PHONES.size()])
    print("NOT RUN: physical Android / iOS devices (simulated portrait windows and safe areas only)")
    quit(0)
