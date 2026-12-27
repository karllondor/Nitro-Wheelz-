extends SceneTree
## UI/UX 2.0 (v0.1.65 Task 01) runtime evidence tool — needs a display; NOT part of run_godot_checks.sh.
## Boots the NORMAL menu scene (boot.tscn), garage, lobby and a real race (pause / results) at the window size given
## by --resolution and saves real viewport captures. Portrait windows use the phone layout (NWTokens) and the mobile
## platform profile for the legacy screens; SAFE="l,t,r,b" simulates cutout / gesture-bar insets in design units.
##   XDG_DATA_HOME=/isolated OUT_DIR=/abs TAG=v2 PAGES=main,setup xvfb-run -a -s "-screen 0 3440x3200x24" \
##     godot --path game --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_ui_v2.gd
## Always run with an isolated XDG_DATA_HOME: the tool may write a fixture profile / records (FIXTURE=1).
const STYLE = preload("res://scripts/ui/hud_style.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const BOOT = preload("res://scenes/boot.tscn")
const GARAGE = preload("res://scenes/garage.tscn")
const LOBBY = preload("res://scenes/multiplayer_lobby.tscn")
const RACE = preload("res://scenes/race.tscn")
const PROFILE = preload("res://scripts/player/driver_profile.gd")
const RESULTS = preload("res://scripts/ui/race_results.gd")
const STORE = preload("res://scripts/world/player_track_store.gd")
const BUSY = preload("res://scripts/ui/busy_overlay.gd")

var out_dir: String = "user://ui_v2/"
var tag: String = "v2"

func _initialize() -> void:
    call_deferred("_run")

func _shot(name: String, frames: int = 8) -> void:
    for i in range(frames):
        await process_frame
    var img: Image = root.get_viewport().get_texture().get_image()
    var size: Vector2i = DisplayServer.window_get_size()
    var path: String = "%s%s_%dx%d_%s.png" % [out_dir, tag, size.x, size.y, name]
    img.save_png(path)
    print("SHOT ", name, " ", img.get_size(), " -> ", path)

func _wanted(name: String) -> bool:
    var only: String = OS.get_environment("PAGES")
    return only == "" or only.split(",").has(name)

## A believable local profile so the records / stars render (isolated user dir only).
func _fixture() -> void:
    PROFILE.set_driver_name("Karll QA")
    var runs: Array = [
        {"track_id":"shin_kawa_v2","seconds":96.42,"score":12480,"stars":2,"date":"2026-11-30T20:10:00","driver":"Karll QA","car":"red"},
        {"track_id":"shin_kawa_v2","seconds":98.10,"score":10950,"stars":2,"date":"2026-11-29T19:00:00","driver":"Karll QA","car":"blue"},
        {"track_id":"shin_kawa_v2","seconds":101.7,"score":8020,"stars":1,"date":"2026-11-28T19:00:00"},
        {"track_id":"benchmark_oval","seconds":59.0,"score":4000,"stars":3,"date":"2026-11-22T12:00:00","driver":"Karll QA","car":"e30"},
        {"track_id":"driftwood_circuit","seconds":131.2,"score":6240,"stars":1,"date":"2026-11-27T12:00:00","driver":"Karll QA","car":"white"}]
    # two saved player tracks (copies of built-in layouts under player names) and one in the Track Trash
    var made: Array = []
    for pair in [["res://tracks/benchmark_sweepers.json", "Night Loop"], ["res://tracks/driftwood_circuit.json", "Tech Circuit"],
            ["res://tracks/benchmark_oval.json", "Old Practice"]]:
        var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(pair[0])))
        var res: Dictionary = STORE.create(raw, str(pair[1]))
        made.append(res)
    var night: Dictionary = made[0]
    if night.has("path"):
        runs.append({"track_id": str((night.data as Dictionary).get("id", "")), "seconds": 74.6, "score": 9310, "stars": 2,
            "date": "2026-11-30T21:00:00", "driver": "Karll QA", "car": "blue"})
    var old: Dictionary = made[2]
    if old.has("path"):
        STORE.trash(str(old.path), FileAccess.get_sha256(str(old.path)))
    var f := FileAccess.open(RESULTS.STORAGE, FileAccess.WRITE)
    f.store_string(JSON.stringify(runs))
    f.close()

## Frame cost of the menu and the garage over 240 frames (renderer counters + process time) -> perf.json.
func _perf() -> void:
    var report: Dictionary = {}
    for target in ["menu_main", "garage", "menu_drive"]:
        var node: Control
        if target == "garage":
            node = GARAGE.instantiate()
            node.set("navigate_enabled", false)
            root.add_child(node)
        else:
            node = BOOT.instantiate()
            node.set("navigate_enabled", false)
            root.add_child(node)
            await process_frame
            node.call("show_page", target.trim_prefix("menu_"))
        for i in range(30):
            await process_frame
        var frames: Array[float] = []
        var draws: int = 0
        var prims: int = 0
        var t_prev: int = Time.get_ticks_usec()
        for i in range(240):
            await process_frame
            var t: int = Time.get_ticks_usec()
            frames.append(float(t - t_prev) / 1000.0)
            t_prev = t
            draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
            prims = maxi(prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
        frames.sort()
        report[target] = {"frame_ms_p50": frames[frames.size() / 2], "frame_ms_p95": frames[int(frames.size() * 0.95)],
            "process_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
            "draw_calls_max": draws, "primitives_max": prims,
            "texture_mem_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
            "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}
        print("PERF ", target, " ", JSON.stringify(report[target]))
        root.remove_child(node)
        node.free()
        await process_frame
    var f := FileAccess.open(out_dir + tag + "_perf.json", FileAccess.WRITE)
    f.store_string(JSON.stringify(report, "  "))
    f.close()

func _run() -> void:
    var d: String = OS.get_environment("OUT_DIR")
    if d != "":
        out_dir = d.trim_suffix("/") + "/"
    DirAccess.make_dir_recursive_absolute(out_dir)
    if OS.get_environment("TAG") != "":
        tag = OS.get_environment("TAG")
    var win: Vector2i = DisplayServer.window_get_size()
    var portrait: bool = win.y > win.x
    STYLE.profile_override = "mobile" if portrait else "pc"
    var safe: String = OS.get_environment("SAFE")
    if safe != "":
        var p: PackedStringArray = safe.split(",")
        T.simulated_insets = Vector4(float(p[0]), float(p[1]), float(p[2]), float(p[3]))
    if OS.get_environment("FIXTURE") == "1":
        _fixture()
    for page in ["main", "setup", "drive", "profile", "records", "settings", "settings_graphics", "park", "build", "dev", "track_trash", "welcome"]:
        if not _wanted(page):
            continue
        var menu: Control = BOOT.instantiate()
        menu.set("navigate_enabled", false)
        root.add_child(menu)
        await process_frame
        if page == "settings_graphics":
            menu.set("settings_tab", "graphics")
            menu.call("show_page", "settings")
        else:
            menu.set("settings_tab", "sound")
            menu.call("show_page", page)
        await _shot("menu_" + page)
        root.remove_child(menu)
        menu.free()
    if _wanted("loading"):
        var holder := Control.new()
        holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        root.add_child(holder)
        var busy = BUSY.open(holder, "LOADING TRACK", false, true)
        busy.call("set_text", "LOADING TRACK", "SHIN-KAWA  •  CIRCUIT")
        await _shot("loading", 20)
        holder.queue_free()
        await process_frame
    if _wanted("perf"):
        await _perf()
    if _wanted("garage"):
        var garage: Control = GARAGE.instantiate()
        garage.set("navigate_enabled", false)
        root.add_child(garage)
        await _shot("garage", 30)
        root.remove_child(garage)
        garage.free()
    for lp in ["lobby", "lobby_host"]:
        if not _wanted(lp):
            continue
        var lobby: Control = LOBBY.instantiate()
        root.add_child(lobby)
        await process_frame
        if lp == "lobby_host":
            lobby.call("host_game")
            await process_frame
            # evidence privacy: the real LAN address / adapter name of the capture machine is masked
            for n in lobby.find_children("Address", "Label", true, false):
                (n as Label).text = "192.168.x.x  (ADDRESS MASKED IN EVIDENCE)"
        await _shot(lp, 12)
        if lobby.has_method("leave_session"):
            lobby.call("leave_session")
        root.remove_child(lobby)
        lobby.free()
    if _wanted("race") or _wanted("pause") or _wanted("results"):
        ProjectSettings.set_setting("nitro/selected_track", "res://tracks/shin_kawa_v2.json")
        var race: Node3D = RACE.instantiate()
        root.add_child(race)
        for i in range(30):
            await process_frame
        if _wanted("race"):
            await _shot("race_hud")
        if _wanted("pause"):
            race.call("_toggle_pause")
            await _shot("race_pause")
            race.call("_toggle_pause")
        if _wanted("results"):
            # the real results board over the running race (fixture records for the table, not saved by the board)
            var layer := CanvasLayer.new()
            layer.layer = 80
            race.add_child(layer)
            var view = RESULTS.new()
            layer.add_child(view)
            view.call("show_race", "shin_kawa_v2", "SHIN-KAWA", 95.31, 13120, 0.0, func(): pass, func(): pass,
                {"best_chain": 4210, "transitions": 18, "kerb_clips": 2, "chains_lost": 1, "length_m": 1100.0, "lap_limit": 3,
                "laps": [{"time": 32.4, "score": 4020}, {"time": 31.6, "score": 4480}, {"time": 31.31, "score": 4620}]})
            await _shot("race_results", 12)
    print("PASS: ui v2 captures")
    quit()
