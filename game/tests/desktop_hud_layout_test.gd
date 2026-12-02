extends SceneTree
## Desktop / Web racing HUD (v0.1.63, Task 02). Runs in Linux headless CI.
##  * layout: the approved arrangement (track card top left, banked score top right, Web buttons below, minimap bottom left,
##    analogue speedometer bottom right with the NITRO strip under it) for real window sizes 640x360 ... 4K, ultrawide,
##    portrait browser, PC and Web profile: nothing off screen, nothing overlapping, readable real-pixel sizes,
##  * the metrics are computed from the REAL window (stretch_scale), because the project stretches canvas_items / expand,
##  * the dial: needle angle follows the speed, digital readout, drift chip, NITRO hook,
##  * live race scene: CAMERA / PAUSE mouse hit rectangles = the drawn rectangles, real clicks, transitions,
##  * the Android layout is byte-identical to v0.1.62 (hash of every mobile Rect2).
const STYLE = preload("res://scripts/ui/hud_style.gd")
const HUD = preload("res://scripts/ui/race_hud.gd")
const TOUCH = preload("res://scripts/ui/race_touch.gd")
const RACE = preload("res://scenes/race.tscn")
## Window sizes in real pixels.
const WINDOWS: Array[Vector2] = [
    Vector2(640,360),Vector2(800,600),Vector2(1024,768),Vector2(1280,720),Vector2(1366,768),
    Vector2(1920,1080),Vector2(2560,1440),Vector2(2560,1080),Vector2(3440,1440),Vector2(3840,2160),
    Vector2(768,900)]
## str(NitroHudStyle.metrics(size, "mobile")).hash() measured on v0.1.62 (ff29269): the phone layout must not move.
const MOBILE_GOLDEN: Dictionary = {
    Vector2(360,640):537380770,Vector2(720,1600):1451990529,Vector2(1280,720):2500303343,
    Vector2(1080,2340):2041108787,Vector2(2400,1080):3791561999,Vector2(1024,768):2992948215}

func _initialize() -> void:
    call_deferred("_run")

func _fail(message: String) -> void:
    printerr("FAIL: desktop HUD: "+message)
    quit(1)

func _overlaps(a: Rect2, b: Rect2) -> bool:
    return a.has_area() and b.has_area() and a.grow(-0.5).intersects(b.grow(-0.5))

## What the engine does for this project (canvas_items, expand, 1280x720 base): real pixels per UI unit and the UI viewport.
static func stretch(window: Vector2) -> float:
    return minf(window.x/1280.0,window.y/720.0)

func _layout_checks() -> String:
    for profile in ["pc","web"]:
        for window in WINDOWS:
            var z: float = stretch(window)
            var s: Vector2 = window/z
            var m: Dictionary = STYLE.fitted_metrics(s,z,profile)
            var tag: String = "%s %dx%d" % [profile,int(window.x),int(window.y)]
            var viewport := Rect2(Vector2.ZERO,s)
            for key in ["header","bank_panel","camera","pause","score","map_panel","speed","nitro","angle"]:
                if not viewport.grow(0.01).encloses(Rect2(m[key])):
                    return tag+": "+key+" off screen "+str(m[key])+" in "+str(s)
            for pair in [["header","bank_panel"],["header","camera"],["header","pause"],["camera","pause"],
                    ["bank_panel","camera"],["bank_panel","pause"],["map_panel","speed"],["map_panel","nitro"],
                    ["header","map_panel"],["header","speed"],["bank_panel","speed"],["camera","speed"],["pause","speed"],
                    ["score","header"],["score","bank_panel"],["score","camera"],["score","pause"],["score","map_panel"],
                    ["score","speed"],["bank_panel","map_panel"],["camera","map_panel"],["pause","map_panel"]]:
                if _overlaps(Rect2(m[pair[0]]),Rect2(m[pair[1]])):
                    return tag+": overlap "+str(pair[0])+"/"+str(pair[1])
            for key in ["name","lap","lap_time","chase","last","progress"]:
                if not Rect2(m["header"]).encloses(Rect2(m[key])):
                    return tag+": "+key+" exceeds the track card"
            for key in ["total","total_label","clock"]:
                if not Rect2(m["bank_panel"]).encloses(Rect2(m[key])):
                    return tag+": "+key+" exceeds the score card"
            if not Rect2(m["map_panel"]).encloses(Rect2(m["map"])):
                return tag+": minimap exceeds its card"
            if not Rect2(m["speed"]).encloses(Rect2(m["angle"])):
                return tag+": drift angle outside the dial"
            # reading order of the track card and the dial / nitro stack
            if not (Rect2(m["name"]).end.y <= Rect2(m["lap"]).position.y+0.5 and Rect2(m["lap"]).end.y <= Rect2(m["lap_time"]).position.y+0.5 \
                    and Rect2(m["lap_time"]).end.y <= Rect2(m["progress"]).position.y+0.5):
                return tag+": track card rows in the wrong vertical order"
            if Rect2(m["nitro"]).position.y < Rect2(m["speed"]).end.y-0.5:
                return tag+": the NITRO strip must be reserved BELOW the speedometer"
            # corners: track top-left, controls top-right, map bottom-left, dial bottom-right
            var c: Vector2 = viewport.size*0.5
            if Rect2(m["header"]).get_center().x > c.x or Rect2(m["header"]).get_center().y > c.y:
                return tag+": track card must be top left"
            var bank: Rect2 = m.bank_panel
            if not is_equal_approx(bank.end.x,s.x-Rect2(m.header).position.x) or not is_equal_approx(bank.position.y,Rect2(m.header).position.y):
                return tag+": score card must occupy the top-right corner"
            if profile == "web":
                if Rect2(m.camera).position.y < bank.end.y or not is_equal_approx(m.pause.end.x,bank.end.x) or m.camera.end.x >= m.pause.position.x:
                    return tag+": Web actions must be below the bank, CAMERA left of PAUSE"
            elif m.camera != Rect2() or m.pause != Rect2():
                return tag+": native PC must not reserve action rectangles"
            if Rect2(m["map_panel"]).get_center().x > c.x or Rect2(m["map_panel"]).get_center().y < c.y:
                return tag+": minimap must be bottom left"
            if Rect2(m["speed"]).get_center().x < c.x or Rect2(m["speed"]).get_center().y < c.y:
                return tag+": speedometer must be bottom right"
            # a HUD is compact: real pixels, not a share of whatever the display is
            var phys_h: float = Rect2(m["camera"]).size.y*z
            if profile == "web" and (phys_h < 32.0 or phys_h > 76.0 or Rect2(m["camera"]).size.x*z < 84.0):
                return tag+": CAMERA / PAUSE %.0f x %.0f real px" % [Rect2(m["camera"]).size.x*z,phys_h]
            var dial: float = float(m["gauge_radius"])*2.0*z
            if dial < 140.0 or (window.y >= 720.0 and (dial < window.y*0.12 or dial > window.y*0.31)):
                return tag+": speedometer %.0f real px across (%.0f %% of the window height)" % [dial,100.0*dial/window.y]
            var base_size := STYLE.fitted_metrics(s,z,"web")
            var factor := 1.20 if profile=="pc" else 1.0
            if not is_equal_approx(m.gauge_radius,base_size.gauge_radius*factor) or not is_equal_approx(m.map.size.x,base_size.map.size.x*factor):
                return tag+": incorrect instrument magnification"
            var phys_unit: float = float(m["unit"])*z
            if phys_unit < 0.87:
                return tag+": desktop text would be below the readable minimum (unit %.2f)" % phys_unit
            if window.x >= 960.0:
                var occupied: float = 0.0
                for key in ["header","bank_panel","camera","pause","map_panel","speed"]:
                    var mask_fraction := PI/4.0 if key in ["map_panel","speed"] else 1.0
                    occupied += Rect2(m[key]).get_area()*mask_fraction
                if occupied/(s.x*s.y) > 0.17:
                    return tag+": HUD covers %.0f %% of the screen" % (100.0*occupied/(s.x*s.y))
    # the old bug: sizing from the stretched viewport made the HUD 1.5x / 2x too large; real pixels must be (nearly) the same
    # on every window of one height class.
    var small: Dictionary = STYLE.fitted_metrics(Vector2(1280,720),1.0,"pc")
    var big: Dictionary = STYLE.fitted_metrics(Vector2(1280,720),2.0,"pc")   # 2560x1440 window
    var d_small: float = float(small["gauge_radius"])*1.0
    var d_big: float = float(big["gauge_radius"])*2.0
    if d_big < d_small*1.4 or d_big > d_small*2.1:
        return "HUD does not scale with the real window height (%.1f px at 720p, %.1f px at 1440p)" % [d_small,d_big]
    return ""

func _mobile_checks() -> String:
    for s in MOBILE_GOLDEN.keys():
        if str(STYLE.metrics(s,"mobile")).hash() != int(MOBILE_GOLDEN[s]) or STYLE.metrics(s) != STYLE.metrics(s,"mobile"):
            return "the Android HUD layout moved at "+str(s)
    var touch: NitroRaceTouch = TOUCH.new()
    root.add_child(touch)
    await process_frame
    var portrait := STYLE.metrics(Vector2(720,1600))
    STYLE._portrait_instruments(portrait,Rect2(0,0,720,1600),Vector2(720,1600))
    var ok: bool = touch._layout(Vector2(720,1600)).camera == portrait.camera
    touch.queue_free()
    await process_frame
    return "" if ok else "mobile camera hit-zone diverged from drawing"

func _dial_checks() -> String:
    STYLE.profile_override = "pc"
    var hud: NitroRaceHUD = HUD.new()
    hud.track_name = "TEST"
    hud.lap_limit = 3
    root.add_child(hud)
    hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    # needle geometry: 0 km/h at the dial start, GAUGE_MAX at the end of the 270 degree sweep, monotonic in between
    var a0: float = HUD.needle_angle(0.0)
    var a1: float = HUD.needle_angle(0.5)
    var a2: float = HUD.needle_angle(1.0)
    if absf(a0-HUD.GAUGE_START) > 0.0001 or absf((a2-a0)-HUD.GAUGE_SWEEP) > 0.0001 or not (a0 < a1 and a1 < a2):
        return "needle angles are not a 270 degree sweep"
    hud.speed = 0.0
    for i in range(30):
        await process_frame
    var rest: float = hud._needle
    hud.speed = 120.0
    for i in range(60):
        await process_frame
    var fast: float = hud._needle
    hud.speed = 40.0
    for i in range(60):
        await process_frame
    var slow: float = hud._needle
    if rest > 0.02 or absf(fast-0.6) > 0.03 or absf(slow-0.2) > 0.03:
        return "the needle does not follow the speed (rest %.3f, 120 km/h %.3f, 40 km/h %.3f)" % [rest,fast,slow]
    # drawing: park mode keeps only the dial; nitro hook; star text splitter; none of it may error
    hud.track_points = PackedVector2Array([Vector2(0,0),Vector2(100,0),Vector2(120,80),Vector2(0,100),Vector2(-30,40),Vector2(0,0),
        Vector2(10,10),Vector2(20,20)])
    hud.star_tiers = [1000,2000,3000] as Array[int]
    hud.nitro = 0.6
    hud.score_events = [{"text":"TEST","age":0.1}] as Array[Dictionary]
    for i in range(4):
        await process_frame
    hud.park_mode = true
    hud.nitro = -1.0
    for i in range(3):
        await process_frame
    if str(hud.chase_label()["text"]).find("★") < 0:
        return "NEXT star text expected from chase_label() (it is drawn with vector stars on desktop)"
    hud.queue_free()
    await process_frame
    STYLE.profile_override = ""
    return ""

func _run() -> void:
    root.size = Vector2i(1280,720)
    var err: String = _layout_checks()
    if err != "":
        _fail(err)
        return
    err = await _mobile_checks()
    if err != "":
        _fail(err)
        return
    err = await _dial_checks()
    if err != "":
        _fail(err)
        return
    # ---- the live race scene (PC and Web profile)
    var preference: String = "user://nitro_camera.cfg"
    var had_preference := FileAccess.file_exists(preference)
    var previous_preference := FileAccess.get_file_as_bytes(preference) if had_preference else PackedByteArray()
    for profile in ["pc","web"]:
        STYLE.profile_override = profile
        var race: Node3D = RACE.instantiate()
        root.add_child(race)
        await process_frame
        await process_frame
        var actions: NitroRaceDesktopActions = race.get("desktop_actions")
        var web: bool = profile == "web"
        if actions == null or race.get("touch").visible:
            _fail(profile+": unexpected race control layer")
            return
        var m: Dictionary = STYLE.live_metrics(root)
        var old_camera: int = int(race.get("camera_mode"))
        if web:
            for entry in [[actions.camera_button,"camera"],[actions.pause_button,"pause"]]:
                var button: Button = entry[0]
                if button == null or not button.is_visible_in_tree() or not button.get_global_rect().is_equal_approx(m[entry[1]]):
                    _fail("Web "+str(entry[1])+": visible button and hit rectangle must agree")
                    return
                if button.icon == null or button.text == "":
                    _fail("Web actions need an icon and caption")
                    return
            for step in range(1,4):
                _click(Rect2(m.camera).get_center())
                await process_frame
                await process_frame
                if race.camera_mode != (old_camera+step)%3:
                    _fail("Web CAMERA click did not advance the cycle")
                    return
        else:
            if actions.get_child_count() != 0:
                _fail("native PC created on-screen actions")
                return
            var web_metrics := STYLE.fitted_metrics(root.get_visible_rect().size,STYLE.stretch_scale(root),"web")
            for action in ["camera","pause"]:
                _click(Rect2(web_metrics[action]).get_center())
                await process_frame
                await process_frame
            if race.camera_mode != old_camera or race.paused:
                _fail("native PC captured clicks in an empty HUD area")
                return
        var key := InputEventKey.new()
        key.physical_keycode = KEY_C
        key.pressed = true
        root.push_input(key)
        key.pressed = false
        root.push_input(key)
        if int(race.get("camera_mode")) != (old_camera+1)%3:
            _fail(profile+": C did not advance the camera")
            return
        if web:
            _click(Rect2(m.pause).get_center())
        else:
            key.physical_keycode = KEY_ESCAPE
            key.pressed = true
            root.push_input(key)
            key.pressed = false
            root.push_input(key)
        await process_frame
        await process_frame
        if not bool(race.get("paused")) or actions.visible:
            _fail(profile+": pause input did not open the pause menu")
            return
        race.call("_toggle_pause")
        if race.paused or (web and not actions.pause_button.is_visible_in_tree()) or (not web and actions.get_child_count() != 0):
            _fail("RESUME did not restore PC/Web actions")
            return
        if not web:
            for step in range(1,4):
                _pad(JOY_BUTTON_Y)
                if race.camera_mode != (old_camera+1+step)%3:
                    _fail("Xbox Y did not advance the native camera")
                    return
            _pad(JOY_BUTTON_START)
            if not race.paused:
                _fail("Xbox Menu did not pause the native race")
                return
            race.call("_toggle_pause")
        race.call("_show_results")
        if actions.visible:
            _fail("actions leaked into results screen")
            return
        race.call("_restart")
        if (web and not actions.pause_button.is_visible_in_tree()) or (not web and actions.get_child_count() != 0):
            _fail("restart restored the wrong platform controls")
            return
        race.queue_free()
        await process_frame
        var reopened: Node3D = RACE.instantiate()
        root.add_child(reopened)
        if int(reopened.get("camera_mode")) != (old_camera+1)%3:
            _fail(profile+": reopening the race did not restore the camera preference")
            return
        reopened.queue_free()
        await process_frame
    if had_preference:
        var file := FileAccess.open(preference,FileAccess.WRITE)
        file.store_buffer(previous_preference)
        file.close()
    else:
        DirAccess.remove_absolute(preference)
    STYLE.profile_override = ""
    print("PASS: desktop/Web HUD layout on %d real window sizes x PC/Web (nothing off screen or overlapping, real-pixel sizes, corners: track card TL / score TR, Web actions below / minimap BL / analogue dial + NITRO strip BR), moving needle, vector stars, Web clicks and native C/Esc, no PC mouse targets, Android layout byte-identical to v0.1.62" % WINDOWS.size())
    print("NOT RUN: physical mouse, Android touchscreen, actual browser, 60 fps feel")
    quit(0)

## A left click at a UI position (window coordinates = UI position x the stretch transform).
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

func _pad(index: JoyButton) -> void:
    for pressed in [true,false]:
        var event := InputEventJoypadButton.new()
        event.button_index = index
        event.pressed = pressed
        root.push_input(event)
