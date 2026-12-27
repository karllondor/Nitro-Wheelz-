extends SceneTree
## v0.1.63 Task 02 evidence tool (developer tool, needs a display; not part of run_godot_checks.sh).
## Real screenshots of the desktop / Web menus, garage, racing HUD and pause menu at one window size:
##   OUT_DIR=/abs/dir TAG=after NW_PROFILE=pc xvfb-run -a -s "-screen 0 2560x1440x24" godot --path game \
##     --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_desktop_ui.gd
## NW_PROFILE = pc | web | mobile (forces NitroHudStyle.profile_override), PAGES = comma list to limit the run.
## Writes PNGs only; touches no saves except the HUD accent in memory.
const STYLE = preload("res://scripts/ui/hud_style.gd")
const BOOT = preload("res://scenes/boot.tscn")
const GARAGE = preload("res://scenes/garage.tscn")
const RACE = preload("res://scenes/race.tscn")

var out_dir: String = "user://desktop_ui/"
var tag: String = "run"
var profile: String = "pc"

func _initialize() -> void:
    call_deferred("_run")

func _shot(name: String) -> void:
    for i in range(8):
        await process_frame
    var img: Image = root.get_viewport().get_texture().get_image()
    var size: Vector2i = DisplayServer.window_get_size()
    img.save_png("%s%s_%s_%dx%d_%s.png" % [out_dir,tag,profile,size.x,size.y,name])
    print("SHOT ",name," ",img.get_size())

func _wanted(name: String) -> bool:
    var only: String = OS.get_environment("PAGES")
    return only == "" or only.split(",").has(name)

func _run() -> void:
    var d: String = OS.get_environment("OUT_DIR")
    if d != "":
        out_dir = d.trim_suffix("/")+"/"
    DirAccess.make_dir_recursive_absolute(out_dir)
    if OS.get_environment("TAG") != "":
        tag = OS.get_environment("TAG")
    if OS.get_environment("NW_PROFILE") != "":
        profile = OS.get_environment("NW_PROFILE")
    STYLE.profile_override = profile
    STYLE.set_accent("pink")
    for page in ["main","drive","setup","settings","dev","build","profile"]:
        if not _wanted(page):
            continue
        var menu: Control = BOOT.instantiate()
        menu.set("navigate_enabled",false)
        root.add_child(menu)
        await process_frame
        menu.call("show_page",page)
        await _shot("menu_"+page)
        root.remove_child(menu)
        menu.free()
    if _wanted("garage"):
        var garage: Control = GARAGE.instantiate()
        garage.set("navigate_enabled",false)
        root.add_child(garage)
        for i in range(20):
            await process_frame
        await _shot("garage")
        root.remove_child(garage)
        garage.free()
    if _wanted("race") or _wanted("pause"):
        ProjectSettings.set_setting("nitro/selected_track","res://tracks/shin_kawa_v2.json")
        var race: Node3D = RACE.instantiate()
        root.add_child(race)
        for i in range(30):
            await process_frame
        Input.action_press("throttle")
        var t0: int = Time.get_ticks_msec()
        while Time.get_ticks_msec()-t0 < 3500:
            await process_frame
        if _wanted("race"):
            await _shot("race_hud")
        Input.action_release("throttle")
        if _wanted("pause"):
            race.call("_toggle_pause")
            await _shot("race_pause")
            var pm: Node = race.get("pause_menu")
            if pm != null:
                NitroPauseMenu.settings_open = true
                pm.call("_build")
                await _shot("race_pause_settings")
                NitroPauseMenu.settings_open = false
    quit(0)
