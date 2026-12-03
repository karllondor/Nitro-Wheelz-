extends SceneTree
## UI/UX 2.0 (v0.1.65 Task 01, owner polish 2026-12-01) developer art tool — NOT part of run_godot_checks.sh, needs a
## display. Renders the TRACK SELECT preview stills from the ACTUAL in-game circuits: the normal race scene (race.tscn,
## the same NitroDriftTrack road, kerbs, walls, terrain and scenery a race builds) for every built-in circuit in
## boot.gd TRACKS, lit by the game's own GOLDEN HOUR time-of-day preset, seen from an elevated camera outside the
## circuit's sharpest corner. The HUD / touch layers are hidden; nothing is painted over.
##   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game --rendering-driver opengl3 \
##       --resolution 1920x1080 --script res://tests/render_ui_v2_tracks.gd
## Output: res://assets/ui/v2/tracks/<track id>.jpg (960 x 540, 2x supersampled, JPEG q86). TRACKS=a,b limits the set.
## Cached stills only: the menus never build a 3D track to show a card. Not evidence of race performance.
const RACE = preload("res://scenes/race.tscn")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const OUT_DIR: String = "res://assets/ui/v2/tracks/"
const OUT_W: int = 960
const OUT_H: int = 540

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
    var only: String = OS.get_environment("TRACKS")
    for t in load("res://scripts/boot.gd").TRACKS:
        var id: String = str(t[2])
        if only != "" and not only.split(",").has(id):
            continue
        await _render(str(t[1]), id)
    print("PASS: track previews rendered")
    quit()

## Index of the sharpest corner: the largest heading change across a ~window of samples (start straight excluded).
static func corner_index(c: Array[Vector2], closed: bool) -> int:
    var n: int = c.size()
    var k: int = maxi(3, n / 40)
    var best: int = n / 2
    var best_turn: float = -1.0
    for i in range(k, n - k):
        if not closed and (i < n / 8 or i > n - n / 8):
            continue
        var a: Vector2 = c[i] - c[i - k]
        var b: Vector2 = c[(i + k) % n] - c[i]
        var turn: float = absf(a.angle_to(b))
        if turn > best_turn:
            best_turn = turn
            best = i
    return best

func _render(path: String, id: String) -> void:
    ProjectSettings.set_setting("nitro/selected_track", path)
    TIME.select(TIME.Preset.GOLDEN_HOUR)
    var race: Node3D = RACE.instantiate()
    root.add_child(race)
    for i in range(20):
        await process_frame
    for layer in race.find_children("*", "CanvasLayer", true, false):
        (layer as CanvasLayer).visible = false
    var track = race.get("track")
    var c: Array[Vector2] = track.centerline
    var i0: int = corner_index(c, bool(track.closed_loop))
    var n: int = c.size()
    var k: int = maxi(3, n / 40)
    var p: Vector2 = c[i0]
    var tangent: Vector2 = (c[(i0 + k) % n] - c[(i0 - k + n) % n]).normalized()
    # centre of curvature side: the corner bends toward (prev + next) / 2
    var mid: Vector2 = (c[(i0 + k) % n] + c[(i0 - k + n) % n]) * 0.5
    var inward: Vector2 = (mid - p).normalized()
    if inward.length() < 0.5:
        inward = Vector2(-tangent.y, tangent.x)
    var y: float = float(track.road_height_at(p))
    var eye2: Vector2 = p - inward * 40.0 - tangent * 18.0
    var cam := Camera3D.new()
    cam.fov = 52.0
    cam.far = 4000.0
    race.add_child(cam)
    cam.position = Vector3(eye2.x, y + 38.0, eye2.y)
    var look2: Vector2 = p + inward * 18.0 + tangent * 10.0
    cam.look_at(Vector3(look2.x, y, look2.y), Vector3.UP)
    race.set_process(false)
    race.set_physics_process(false)
    cam.current = true
    for i in range(12):
        await process_frame
        cam.current = true
    await RenderingServer.frame_post_draw
    var img: Image = root.get_viewport().get_texture().get_image()
    img.convert(Image.FORMAT_RGB8)
    img.resize(OUT_W, OUT_H, Image.INTERPOLATE_LANCZOS)
    var out: String = ProjectSettings.globalize_path(OUT_DIR + id + ".jpg")
    img.save_jpg(out, 0.86)
    print("TRACK ", id, " corner ", i0, "/", n, " -> ", out)
    root.remove_child(race)
    race.queue_free()
    for i in range(4):
        await process_frame
