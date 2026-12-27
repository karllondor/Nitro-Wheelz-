extends Node
## Issue #65 / #59 on a real Android build (emulator in CI, started by tools/android_three_circuits_smoke.sh with
## NITRO_SMOKE=uxrescue through the debug-only marker user://qa-uxrescue.once). Real OS input, not simulated events:
##  * DEVELOPER: after the screenshot the script swipes up with `adb shell input swipe` starting ON a button ->
##    the page must scroll and that button must NOT be pressed;
##  * Android BACK (`adb shell input keyevent KEYCODE_BACK`) -> DEVELOPER returns to the main menu, the game keeps
##    running (quit_on_go_back off);
##  * DELETE and RENAME cards: screenshot, then BACK closes the card without confirming;
##  * the GARAGE with its paint swatches (screenshot).
## Writes nothing to the player's tracks, records or settings: the cards are opened with test callbacks.
const FILE_DIALOG = preload("res://scripts/ui/track_file_dialog.gd")
const GARAGE = preload("res://scenes/garage.tscn")

var failures: Array[String] = []
var android: bool = OS.has_feature("android")

func _ready() -> void:
    _run.call_deferred()

func _check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)

func _wait(seconds: float) -> void:
    await get_tree().create_timer(seconds).timeout

func _shot(label: String, input_points: String = "") -> void:
    for _f in range(4):
        await get_tree().process_frame
    await RenderingServer.frame_post_draw
    if not android:
        return
    var marker := FileAccess.open("user://ready-"+label,FileAccess.WRITE)
    marker.store_line(input_points if not input_points.is_empty() else label)
    marker.close()
    while not FileAccess.file_exists("user://captured-"+label):
        await _wait(0.15)
    await _wait(1.5) # the script's swipe / BACK after the screenshot lands here

func _run() -> void:
    var boot: Node = get_tree().current_scene
    for _i in range(40):
        if boot != null and boot.has_method("show_page"):
            break
        await _wait(0.25)
        boot = get_tree().current_scene
    _check(boot != null and boot.has_method("show_page"),"the menu did not start")
    if failures.is_empty():
        var completed: Variant = await _exercise(boot)
        _check(completed == true, "Android UX fixture stopped before completing all checks")
    var verdict := "PASS: Android real swipe and BACK, safe track dialogs, Garage paint, and portrait digital speed/RPM HUD"
    if not failures.is_empty():
        verdict = "FAIL: "+str(failures)
    print(verdict)
    var file := FileAccess.open("user://uxrescue-verdict.txt",FileAccess.WRITE)
    file.store_line(verdict)
    file.close()

func _exercise(boot: Node) -> bool:
    boot.set("navigate_enabled",false)
    boot.set("last_scene","")
    boot.call("show_page","main")
    (boot.find_child("DEVELOPER", true, false) as Button).pressed.emit()
    (boot.find_child("Developer tab graphics", true, false) as Button).pressed.emit()
    var scroll := boot.find_child("Developer options scroll", true, false) as ScrollContainer
    _check(scroll != null, "Developer Graphics options are missing their scroll container")
    if scroll == null:
        return false
    for _frame in range(4):
        await get_tree().process_frame
    var bounds := scroll.get_global_rect()
    var start := Vector2.ZERO
    var pressed := [false]
    for node in scroll.find_children("*", "Button", true, false):
        var option := node as Button
        option.pressed.connect(func(): pressed[0] = true)
        if option is OptionButton or not option.is_visible_in_tree():
            continue
        var center := option.get_global_rect().get_center()
        if bounds.grow(-20.0).has_point(center) and center.y > start.y:
            start = center
    var bar := scroll.get_v_scroll_bar()
    _check(bar.max_value - bar.page > 100.0 and start.y - bounds.position.y > 130.0,
        "Developer Graphics must provide a scrollable pane and a visible switch for the device swipe")
    var quality := boot.find_child("Render quality", true, false) as OptionButton
    var initial_quality := quality.selected
    var screen := scroll.get_viewport().get_screen_transform()
    var end := screen * Vector2(start.x, bounds.position.y + 20.0)
    start = screen * start
    await _shot("ux-dev-top", "%d %d %d" % [roundi(start.x), roundi(start.y), roundi(end.y)])
    _check(scroll.scroll_vertical > 100, "a real swipe on DEVELOPER did not scroll (%d)" % scroll.scroll_vertical)
    _check(not pressed[0] and str(boot.get("last_scene")) == ""
        and quality.selected == initial_quality and not quality.get_popup().visible,
        "the swipe activated a Developer option")
    # v0.1.54: real navigation is ON for the BACK steps, so a game-side quit on the main menu would really close the app
    # (the smoke script then fails on `pidof`). The v0.1.52 check ran with navigation off and could not see it.
    boot.set("navigate_enabled",true)
    await _shot("ux-dev-scrolled")
    if not _same_boot(boot, "Developer BACK"):
        return false
    _check(str(boot.get("page_name")) == "main","Android BACK did not return from DEVELOPER (%s)" % str(boot.get("page_name")))
    # One more system BACK on the main menu (sent by the script after this shot): the game must stay open and ask again.
    await _shot("ux-main-back")
    if not _same_boot(boot, "Home BACK"):
        return false
    var prompt: String = (boot.get("status_label") as Label).text
    _check(prompt.contains("AGAIN"),"one BACK on the main menu must ask to press again (got '%s')" % prompt)
    _check(str(boot.get("page_name")) == "main","the main menu must stay after one BACK")
    # BACK by GESTURE (the script switches the emulator to gesture navigation and swipes in from the left edge).
    boot.call("show_page","dev")
    await _shot("ux-gesture")
    if not _same_boot(boot, "gesture BACK"):
        return false
    var after_gesture: String = str(boot.get("page_name"))
    if after_gesture == "main":
        print("GESTURE BACK: DEVELOPER -> main menu")
    else:
        print("GESTURE BACK: not delivered by this emulator (page %s) - not counted" % after_gesture)
    boot.set("navigate_enabled",false)
    var nav: Node = get_tree().root.get_node_or_null("AndroidBack")
    if nav != null:
        print("BACK LOG:\n"+"\n".join(nav.call("log_lines",10)))
    boot.call("show_page","drive")
    var confirmed: Array = []
    var del: Node = FILE_DIALOG.show(boot,"DELETE TRACK","Move “QA UX” to Track Trash? It will disappear from My Tracks until restored.",
        "DELETE",func() -> String:
            confirmed.append("delete")
            return "")
    await _shot("ux-delete")
    _check(not is_instance_valid(del) or del.is_queued_for_deletion(),"Android BACK did not close the DELETE card")
    var ren: Node = FILE_DIALOG.show(boot,"RENAME TRACK","Rename QA UX","RENAME",func(_n: String) -> String:
        confirmed.append("rename")
        return "","QA UX")
    # The field is released so the emulator's BACK reaches the game (with the field focused, Android's first BACK
    # only hides the on-screen keyboard - expected behaviour, checked by the owner on the phone).
    var edit: LineEdit = ren.find_child("Track name",true,false)
    if edit != null:
        edit.release_focus()
        DisplayServer.virtual_keyboard_hide()
    await _shot("ux-rename")
    for _i in range(10): # the first BACK may only hide the on-screen keyboard
        if not is_instance_valid(ren) or ren.is_queued_for_deletion():
            break
        await _wait(0.5)
    _check(not is_instance_valid(ren) or ren.is_queued_for_deletion(),"Android BACK did not close the RENAME card")
    _check(confirmed.is_empty(),"BACK confirmed a card: "+str(confirmed))
    var garage: Control = GARAGE.instantiate()
    get_tree().root.add_child(garage)
    (boot as CanvasItem).visible = false
    await _shot("ux-garage")
    var row: Node = garage.find_child("Paint swatches",true,false)
    _check(row != null and (row.get_child_count() > 0 or (garage.find_child("Paint note",true,false) as Label).visible),
        "garage paint swatches missing")
    garage.queue_free()
    var selected_track: Variant = ProjectSettings.get_setting("nitro/selected_track", "")
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/benchmark_oval.json")
    var race = load("res://scenes/race.tscn").instantiate()
    get_tree().root.add_child(race)
    await _shot("ux-race-hud")
    var hud := race.hud as NitroRaceHUD
    _check(hud != null and hud._digital_portrait and not hud._dial.visible and hud._rev_fraction() >= 0.0,
        "Portrait Android must show the digital HUD and receive engine RPM")
    race.queue_free()
    ProjectSettings.set_setting("nitro/selected_track", selected_track)
    (boot as CanvasItem).visible = true
    boot.call("show_page","main")
    return true

func _same_boot(boot: Variant, action: String) -> bool:
    var active: bool = is_instance_valid(boot) and get_tree().current_scene == boot
    _check(active, "The Boot scene changed after " + action)
    return active
