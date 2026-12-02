extends SceneTree
## Desktop / Web menus (v0.1.63, Task 02): main menu, track list, race setup, settings, developer, track builder, park,
## player card, PAUSE menu and GARAGE at real window sizes (PC and Web profile). Linux headless CI; the window size is the
## real size (the project stretches canvas_items / expand, so the test sets root.size and reads the real pixel scale).
##  * no control is off screen or overlaps another control, no text label overlaps a control,
##  * controls have a sane real-pixel size (not oversized, not tiny), fonts are readable,
##  * short pages need no scrolling, long pages keep BACK on screen,
##  * no text uses a glyph the shipped fonts lack (they show as empty boxes on the Web),
##  * mouse hit rectangles (real clicks), keyboard focus + ui_down / ui_accept / ui_cancel work,
##  * the pause menu is compact and the garage controls never overlap.
const STYLE = preload("res://scripts/ui/hud_style.gd")
const BOOT = preload("res://scenes/boot.tscn")
const GARAGE = preload("res://scenes/garage.tscn")
const PAUSE = preload("res://scripts/ui/race_pause.gd")
const TERRAIN = preload("res://scripts/world/terrain/terrain_world.gd")
const ENV = preload("res://scripts/lighting/race_environment.gd")
const WINDOWS: Array[Vector2i] = [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(800,600),Vector2i(768,900)]
const PAGES: Array[String] = ["main","drive","setup","settings","dev","build","park","profile"]
## Short pages must fit the window without a scroll bar (height of the window in real pixels from which this is demanded).
const NO_SCROLL_FROM: Dictionary = {"main":600,"setup":600,"build":600,"park":600,"settings":720,"drive":900}

var z: float = 1.0

func _initialize() -> void:
    call_deferred("_run")

func _fail(message: String) -> void:
    printerr("FAIL: desktop UI: "+message)
    quit(1)

func _frames(n: int = 3) -> void:
    for i in range(n):
        await process_frame

func _view() -> Rect2:
    return Rect2(Vector2.ZERO,root.get_visible_rect().size)

func _buttons(node: Node) -> Array[Button]:
    var out: Array[Button] = []
    for b in node.find_children("*","Button",true,false):
        if (b as Button).is_visible_in_tree():
            out.append(b)
    return out

## A click at a UI position (window coordinates = UI position x the stretch transform).
func _click(p: Vector2) -> void:
    var win: Vector2 = root.get_final_transform()*p
    for pressed in [true,false]:
        var e := InputEventMouseButton.new()
        e.button_index = MOUSE_BUTTON_LEFT
        e.position = win
        e.global_position = win
        e.pressed = pressed
        e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
        Input.parse_input_event(e)

func _key(code: Key) -> void:
    for pressed in [true,false]:
        var e := InputEventKey.new()
        e.keycode = code
        e.physical_keycode = code
        e.pressed = pressed
        Input.parse_input_event(e)

## Every character of every shown text must exist in the shipped fonts (a Web export has no system fallback font).
func _glyphs(node: Node) -> String:
    var seen: Dictionary = {}
    for n in node.find_children("*","Control",true,false):
        var text: String = ""
        if n is Button or n is Label:
            text = (n as Control).get("text")
        for i in range(text.length()):
            var code: int = text.unicode_at(i)
            if code <= 32 or seen.has(code):
                continue
            seen[code] = true
            if not (STYLE.BOLD.has_char(code) and STYLE.SEMI.has_char(code)):
                return "U+%04X (%s) in \"%s\" is missing from the Exo 2 fonts" % [code,char(code),text.replace("\n"," / ")]
    return ""

func _sane(button: Button, tag: String, scroll: ScrollContainer = null) -> String:
    var r: Rect2 = button.get_global_rect()
    var is_swatch: bool = str(button.name).begins_with("Accent ") or str(button.name).begins_with("Paint swatch")
    # a button inside a page that scrolls may lie further down (reached by scrolling); it is then simply not on screen yet
    var scrolled_away: bool = scroll != null and scroll.is_ancestor_of(button) and r.position.y >= scroll.get_global_rect().end.y-1.0
    # v0.1.65: lists may scroll inside their own ScrollContainer (track select): the nearest one counts as well
    var holder: Node = button.get_parent()
    while holder != null and not scrolled_away:
        if holder is ScrollContainer and r.position.y >= (holder as ScrollContainer).get_global_rect().end.y-1.0:
            scrolled_away = true
        holder = holder.get_parent()
    # what a scroll container clips away is not on screen: judge the visible part
    var vis_r: Rect2 = _shown(button)
    if vis_r.size.x <= 1.0 or vis_r.size.y <= 1.0:
        scrolled_away = true
    if not scrolled_away and not _view().grow(0.6).encloses(vis_r):
        return "%s: button %s is off screen %s in %s" % [tag,str(button.name),str(r),str(_view().size)]
    if r.size.y*z < 22.0 or r.size.x*z < 22.0:
        return "%s: button %s is tiny (%.0f x %.0f real px)" % [tag,str(button.name),r.size.x*z,r.size.y*z]
    # v0.1.65 UI/UX 2.0: the desktop composition scales with the window like the reference (pc-main.png), so the caps
    # are relative to the window height: a control row <= 12 %, a whole-card hit area (track / car / summary card) <= 26 %.
    var card: bool = ["NWCardButton","NWCardSelected"].has(str(button.theme_type_variation))
    var cap: float = _view().size.y*(0.26 if card else 0.12)
    if not is_swatch and r.size.y > cap:
        return "%s: button %s is oversized (%.0f of %.0f UI units high)" % [tag,str(button.name),r.size.y,_view().size.y]
    if button.text != "":
        var font_px: float = float(button.get_theme_font_size("font_size"))*z
        var font_units: float = float(button.get_theme_font_size("font_size"))
        if font_px < 10.5 or font_units > _view().size.y*0.05:
            return "%s: button %s font %.1f real px (%.0f UI units)" % [tag,str(button.name),font_px,font_units]
    return ""

## The part of a button a person can see: what a scrolling page clips away cannot overlap anything.
func _shown(button: Control) -> Rect2:
    var r: Rect2 = button.get_global_rect()
    var node: Node = button.get_parent()
    while node != null and node != root:
        if node is ScrollContainer:
            r = r.intersection((node as ScrollContainer).get_global_rect())
        node = node.get_parent()
    return r

func _overlaps(list: Array[Button], tag: String) -> String:
    for i in range(list.size()):
        for j in range(i+1,list.size()):
            var a: Rect2 = _shown(list[i])
            var b: Rect2 = _shown(list[j])
            if a.size.x <= 2.0 or a.size.y <= 2.0 or b.size.x <= 2.0 or b.size.y <= 2.0:
                continue   # clipped away by a scrolling page
            if a.grow(-1.0).intersects(b.grow(-1.0)):
                return "%s: %s overlaps %s (%s / %s)" % [tag,str(list[i].name),str(list[j].name),str(a),str(b)]
    return ""

func _page_checks(profile: String, window: Vector2i) -> String:
    for pg in PAGES:
        var tag: String = "%s %dx%d page %s" % [profile,window.x,window.y,pg]
        var menu: Control = BOOT.instantiate()
        menu.set("navigate_enabled",false)
        root.add_child(menu)
        await _frames()
        menu.call("show_page",pg)
        await _frames(4)
        var err: String = _glyphs(menu)
        if err != "":
            return tag+": "+err
        var list: Array[Button] = _buttons(menu)
        if list.is_empty():
            return tag+": no buttons"
        var page_scroll: ScrollContainer = menu.find_child("Page scroll",true,false)
        for b in list:
            err = _sane(b,tag,page_scroll)
            if err != "":
                return err
        err = _overlaps(list,tag)
        if err != "":
            return err
        # BACK is in the footer, on screen and mouse sized (pages other than the main menu)
        var footer: Control = menu.find_child("Page footer",true,false)
        if pg != "main":
            var back: Button = null
            for c in footer.get_children():
                if c is Button and (c as Button).has_meta("nw_back"):
                    back = c
            if back == null or not back.is_visible_in_tree():
                return tag+": BACK must sit in the footer"
            if back.icon == null or back.text.find("◀") >= 0:
                return tag+": BACK needs the vector chevron, not the missing ◀ glyph"
            if back.size.y*z < 34.0:
                return tag+": BACK is only %.0f real px high" % (back.size.y*z)
        # short pages need no scroll bar
        var scroll: ScrollContainer = menu.find_child("Page scroll",true,false)
        var page: Control = menu.find_child("Menu page",true,false)
        # the track list grows with the player's saved tracks (other tests leave some behind): only demand one screen without them
        var grows: bool = pg == "drive" and not menu.get_script().saved_tracks().is_empty()
        # v0.1.65: a portrait window uses the phone layout, whose long lists scroll by design (BACK stays in the footer)
        if not bool(menu.get("compact")):
            grows = true
        if NO_SCROLL_FROM.has(pg) and window.y >= int(NO_SCROLL_FROM[pg]) and not grows:
            if page.get_combined_minimum_size().y > scroll.size.y+1.0:
                return "%s: needs scrolling (content %.0f, room %.0f UI units)" % [tag,page.get_combined_minimum_size().y,scroll.size.y]
        if scroll.get_global_rect().end.y > _view().end.y+0.5:
            return tag+": the scrolling area runs below the window"
        # the column is not wider than the window
        if menu.find_child("Menu page",true,false).get_global_rect().end.x > _view().end.x+0.5:
            return tag+": page wider than the window"
        menu.queue_free()
        await _frames(2)
    return ""

func _input_checks(profile: String) -> String:
    var menu: Control = BOOT.instantiate()
    menu.set("navigate_enabled",false)
    root.add_child(menu)
    await _frames(4)
    var focus: Control = root.gui_get_focus_owner()
    if focus == null or not (focus is Button) or not menu.is_ancestor_of(focus):
        return profile+": the first menu button must have keyboard focus"
    # keyboard: ui_down moves the focus, ui_accept presses, ui_cancel goes back
    var first: Control = focus
    _key(KEY_DOWN)
    await _frames(2)
    if root.gui_get_focus_owner() == first or not (root.gui_get_focus_owner() is Button):
        return profile+": ui_down did not move the focus to the next button"
    _key(KEY_UP)
    await _frames(2)
    if root.gui_get_focus_owner() != first:
        return profile+": ui_up did not return the focus"
    _key(KEY_ENTER)
    await _frames(3)
    if str(menu.get("page_name")) != "setup":
        return profile+": ui_accept on DRIVE did not open the race setup (page %s)" % str(menu.get("page_name"))
    _key(KEY_ESCAPE)
    await _frames(3)
    if str(menu.get("page_name")) != "main":
        return profile+": Escape (ui_cancel) did not go back to the main menu (page %s)" % str(menu.get("page_name"))
    # mouse: a real click on SETTINGS, then on the footer BACK
    var settings: Button = menu.find_child("SETTINGS",true,false)
    _click(settings.get_global_rect().get_center())
    await _frames(3)
    if str(menu.get("page_name")) != "settings":
        return profile+": a mouse click on SETTINGS did not open the settings page"
    var footer: Control = menu.find_child("Page footer",true,false)
    var back: Button = null
    for c in footer.get_children():
        if c is Button:
            back = c
    _click(back.get_global_rect().get_center())
    await _frames(3)
    if str(menu.get("page_name")) != "main":
        return profile+": a mouse click on BACK did not return to the main menu"
    # focus is visible: the focus style differs from the normal one (the page was rebuilt: look the button up again)
    var drive: Button = menu.find_child("DRIVE",true,false)
    var normal: StyleBox = drive.get_theme_stylebox("normal")
    var focused: StyleBox = drive.get_theme_stylebox("focus")
    # v0.1.65 UI/UX 2.0: a white 3-unit focus ring drawn over the face, independent of selection (orange) and accent.
    # Owner polish 2026-12-01: faces are NWSlantBox (drawn inside the rect); the ring is its edge-only twin.
    var ring_ok: bool = false
    if focused is StyleBoxFlat:
        var ff := focused as StyleBoxFlat
        ring_ok = ff.border_color == Color("#F8F9FC") and not ff.draw_center and ff.border_width_top >= 2
    elif focused != null and focused.get_script() == load("res://scripts/ui/v2/nw_slant_box.gd"):
        ring_ok = Color(focused.get("edge")) == Color("#F8F9FC") and not bool(focused.get("draw_face")) \
            and float(focused.get("edge_w")) >= 2.0
    if normal == focused or not ring_ok:
        return profile+": the focused button needs the white focus ring (UI/UX 2.0 tokens)"
    menu.call("show_page","dev")
    var wall_mode := TERRAIN.retaining_wall_mode()
    var wall_start: int = TERRAIN.WALL_MODES.find(wall_mode)
    for step in range(TERRAIN.WALL_MODES.size()):
        var wall: Button = menu.find_child("Retaining walls",true,false)
        var expected: String = TERRAIN.WALL_MODES[(wall_start+step)%TERRAIN.WALL_MODES.size()]
        var terrain := TERRAIN.new().setup({})
        var applied: String = terrain.wall_mode
        terrain.free()
        if wall == null or not wall.text.begins_with("RETAINING WALLS: "+expected.to_upper()) \
                or applied != expected:
            return profile+": terrain mode did not match the Developer setting "+expected
        wall.pressed.emit()
    var quality_start: int = ENV.shadow_quality()
    for step in range(ENV.SHADOW_QUALITY_NAMES.size()):
        var quality: Button = menu.find_child("Render quality",true,false)
        var selected := (quality_start+step)%ENV.SHADOW_QUALITY_NAMES.size()
        if quality == null or not quality.text.begins_with("RENDER QUALITY: "+ENV.SHADOW_QUALITY_NAMES[selected]) \
                or ENV.shadow_quality() != selected:
            return profile+": render quality did not match the Developer setting"
        quality.pressed.emit()
    menu.queue_free()
    await _frames(2)
    return ""

func _pause_checks(profile: String, window: Vector2i) -> String:
    var tag: String = "%s %dx%d pause" % [profile,window.x,window.y]
    for open in [false,true]:
        PAUSE.settings_open = open
        var host := Control.new()
        host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        root.add_child(host)
        var pause: NitroPauseMenu = PAUSE.new()
        host.add_child(pause)
        var calls: Array[String] = []
        pause.show_pause(func(): calls.append("resume"),func(): calls.append("restart"),func(): calls.append("garage"),Callable(),
            Callable(),"",{},{"mode":0,"set_mode":func(_i: int): pass,"time":1,"set_time":func(_i: int): pass})
        await _frames(5)
        var t: String = tag+(" (settings open)" if open else "")
        var err: String = _glyphs(pause)
        if err != "":
            return t+": "+err
        var list: Array[Button] = _buttons(pause)
        var options: ScrollContainer = pause.find_child("Pause options",true,false)
        for b in list:
            err = _sane(b,t,options)
            if err != "":
                return err
        err = _overlaps(list,t)
        if err != "":
            return err
        var scroll: ScrollContainer = pause.find_child("Pause options",true,false)
        var panel: Control = scroll.get_child(0)
        # v0.1.65 (sprint-01 pause concept): actions column left, lighting / sound column right, the race visible between
        for col_name in ["Pause actions","Pause side"]:
            var col: Control = pause.find_child(col_name,true,false)
            var pr: Rect2 = col.get_global_rect() if col != null else Rect2()
            # portrait windows use the phone layout: one full-width column (still inside the window)
            var max_w: float = float(window.x)*(0.42 if bool(pause.get("compact")) else 1.0)
            if col == null or pr.size.x*z > max_w or pr.size.x*z < 240.0:
                return "%s: the %s column is %.0f real px wide" % [t,col_name,pr.size.x*z]
        if not _view().grow(0.6).encloses(scroll.get_global_rect()):
            return t+": the pause panel leaves the window"
        var resume: Button = pause.find_child("RESUME",true,false)
        if resume.size.y > _view().size.y*0.10 or resume.icon == null or resume.text.find("▶") >= 0:
            return "%s: RESUME must be compact (%.0f UI units) with a vector icon" % [t,resume.size.y]
        var room: float = scroll.size.y
        var need: float = panel.get_combined_minimum_size().y
        if window.y >= 720 and not open and need > room+1.0:
            return "%s: pause menu needs scrolling (%.0f > %.0f)" % [t,need,room]
        if window.y >= 900 and need > room+1.0 and bool(pause.get("compact")):
            return "%s: pause menu with settings needs scrolling (%.0f > %.0f)" % [t,need,room]
        # a real click on RESUME
        if not open:
            _click(resume.get_global_rect().get_center())
            await _frames(2)
            if not calls.has("resume"):
                return t+": a mouse click on RESUME did nothing"
            # keyboard focus reaches the buttons (Tab / ui_down)
            resume.grab_focus()
            _key(KEY_DOWN)
            await _frames(2)
            if root.gui_get_focus_owner() == resume:
                return t+": ui_down does not leave RESUME"
        host.queue_free()
        await _frames(2)
    PAUSE.settings_open = false
    return ""

func _garage_checks(profile: String, window: Vector2i) -> String:
    var tag: String = "%s %dx%d garage" % [profile,window.x,window.y]
    var garage: Control = GARAGE.instantiate()
    garage.set("navigate_enabled",false)
    root.add_child(garage)
    await _frames(12)
    var err: String = _glyphs(garage)
    if err != "":
        return tag+": "+err
    var list: Array[Button] = _buttons(garage)
    if list.size() < 10:
        return tag+": the garage controls are missing (%d buttons)" % list.size()
    for b in list:
        err = _sane(b,tag)
        if err != "":
            return err
    err = _overlaps(list,tag)
    if err != "":
        return err
    # no text label may sit on a button
    for l in garage.find_children("*","Label",true,false):
        var label: Label = l
        if not label.is_visible_in_tree() or label.text == "":
            continue
        var lr: Rect2 = _shown(label)
        if lr.size.x < 3.0 or lr.size.y < 3.0:
            continue   # empty or scrolled out of its list
        lr = lr.grow(-1.0)
        for b in list:
            var br: Rect2 = _shown(b)
            if br.size.x < 3.0 or br.size.y < 3.0:
                continue   # scrolled out of its list
            # v0.1.65: a composite button (profile chip, car card) carries its own labels; any OTHER overlap fails
            if lr.intersects(br.grow(-1.0)) and not b.is_ancestor_of(label):
                return "%s: label \"%s\" overlaps button %s" % [tag,label.text.left(30),str(b.name)]
        if not _view().grow(0.6).encloses(label.get_global_rect()):
            return "%s: label \"%s\" is off screen" % [tag,label.text.left(30)]
    var display: Control = garage.get("display")
    for b in list:
        if display.get_global_rect().grow(-1.0).intersects(b.get_global_rect().grow(-1.0)):
            return "%s: button %s lies on the 3D preview" % [tag,str(b.name)]
    var preview: SubViewport = garage.get("preview")
    if absf(float(preview.size.x)-display.size.x*z) > 3.0*maxf(z,1.0) and absf(float(preview.size.x)-display.size.x) > 3.0:
        return "%s: preview %s does not follow its card %s" % [tag,str(preview.size),str(display.size)]
    # real click on BACK records the scene change
    var back: Button = garage.find_child("Garage back",true,false)
    _click(back.get_global_rect().get_center())
    await _frames(2)
    if not str(garage.get("last_scene")).ends_with("boot.tscn"):
        return tag+": a mouse click on BACK did not return to the menu"
    garage.queue_free()
    await _frames(2)
    return ""

func _run() -> void:
    for profile in ["pc","web"]:
        STYLE.profile_override = profile
        for window in WINDOWS:
            root.size = window
            await _frames(3)
            z = STYLE.stretch_scale(root)
            var expect: float = minf(float(window.x)/1280.0,float(window.y)/720.0)
            if absf(z-expect) > 0.01:
                _fail("stretch_scale %.3f differs from the engine's %.3f at %s" % [z,expect,str(window)])
                return
            var err: String = await _page_checks(profile,window)
            if err == "":
                err = await _pause_checks(profile,window)
            # the 3D garage is the slow part: every size on PC, one size on the Web profile
            if err == "" and (profile == "pc" or window == Vector2i(1280,720)):
                err = await _garage_checks(profile,window)
            if err != "":
                _fail(err)
                return
        root.size = Vector2i(1280,720)
        await _frames(3)
        z = STYLE.stretch_scale(root)
        var err2: String = await _input_checks(profile)
        if err2 != "":
            _fail(err2)
            return
    STYLE.profile_override = ""
    print("PASS: desktop/Web menus on %d window sizes x PC/Web: %d pages (main, tracks, setup, settings, developer, builder, park, player card) + pause + garage - no off-screen or overlapping controls (scroll-clipped parts excluded), window-relative button / font caps with a 10.5 px readability floor, no scrolling on short landscape pages, BACK always visible with a vector chevron, white focus ring, every shown character exists in Exo 2, real mouse clicks, keyboard focus / ui_down / ui_accept / ui_cancel" % [WINDOWS.size(),PAGES.size()])
    print("NOT RUN: physical mouse, an actual browser, Android")
    quit(0)
