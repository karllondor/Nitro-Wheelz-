extends SceneTree
## Issue #109 developer probe (needs a display; NOT in run_godot_checks.sh): does garage memory stay flat over a
## session?
## Steps, in the REAL garage scene:
## 1. warm up (KITSUNE, KAIJU);
## 2. switch KITSUNE <-> KAIJU ten times;
## 3. leave the garage (scene freed) and enter it again, twice.
## After every step it records:
## - renderer texture / video memory;
## - Godot object and resource counts;
## - the sizes of NitroGlbCar's static caches (_scenes, _converted).
## Desktop GL Compatibility numbers; NOT a phone measurement.
## Run:
##   OUT_DIR=/abs/dir [QUALITY=AUTO|LOW|MEDIUM|HIGH|ULTRA] xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
##     --rendering-driver opengl3 --resolution 1280x720 --script res://tests/a86_garage_session_probe.gd
const DEV = preload("res://scripts/dev_settings.gd")
const GARAGE_SCENE = "res://scenes/garage.tscn"

var garage: Control
var rows: Array = []

func _initialize() -> void:
    call_deferred("_run")

func _frames(n: int) -> void:
    for i in range(n):
        await process_frame

func _sample(step: String) -> Dictionary:
    var car = garage.get("car") if garage != null else null
    var row := {"step": step,
        "texture_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
        "video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
        "static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
        "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
        "resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
        "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
        "converted_cache": NitroGlbCar._converted.size(),
        "scene_cache": NitroGlbCar._scenes.size(),
        "loaded_glb": (car as NitroGlbCar).loaded_glb.get_file() if car is NitroGlbCar else ""}
    rows.append(row)
    print("SESSION ", JSON.stringify(row))
    return row

func _choose(id: String) -> void:
    garage.call("_choose", id)
    await _frames(30)

func _enter() -> void:
    garage = (load(GARAGE_SCENE) as PackedScene).instantiate()
    root.add_child(garage)
    await _frames(30)

func _leave() -> void:
    root.remove_child(garage)
    garage.queue_free()
    garage = null
    await _frames(30)

func _run() -> void:
    var out_dir := OS.get_environment("OUT_DIR")
    if out_dir == "":
        out_dir = ProjectSettings.globalize_path("user://a86_garage_session/")
    DirAccess.make_dir_recursive_absolute(out_dir)
    var q := OS.get_environment("QUALITY")
    var restore: int = DEV.render_quality()
    if q != "":
        DEV.set_render_quality(DEV.RENDER_PROFILE_BASE + ["AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA"].find(q))
    var quality: String = DEV.RENDER_QUALITY_NAMES[DEV.render_quality()]
    var hq: bool = NitroGlbCar.showroom_hq_allowed()
    await _enter()
    await _choose("e30")
    await _choose("a86_kitsune")
    await _choose("a86_kaiju")
    _sample("warm-up done (KAIJU)")
    for i in range(10):
        await _choose("a86_kitsune" if i % 2 == 0 else "a86_kaiju")
        _sample("switch %d" % (i + 1))
    for visit in range(2):
        await _leave()
        _sample("left the garage %d" % (visit + 1))
        await _enter()
        _sample("entered again %d" % (visit + 1))
        await _choose("a86_kitsune" if garage.get("active_variant") != "a86_kitsune" else "a86_kaiju")
        await _choose("a86_kaiju" if garage.get("active_variant") != "a86_kaiju" else "a86_kitsune")
        _sample("re-entry %d + two switches" % (visit + 1))
    var f := FileAccess.open(out_dir.path_join("garage_session.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify({"quality_option": quality, "hq_allowed": hq, "rows": rows}, "  ", false))
    f.close()
    if q != "":
        DEV.set_render_quality(restore)
    print("DONE session probe")
    quit(0)
