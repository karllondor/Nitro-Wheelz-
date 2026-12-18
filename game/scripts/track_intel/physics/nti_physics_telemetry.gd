extends Node
## #164 REF LAB 1.9 · PHYSICS LAB telemetry (OPTIONAL, OFF by default: PHYSICS LAB page, TELEMETRY).
## While on, after every race tick (30 Hz sample) it keeps: time, speed, yaw rate, the yaw-ceiling in force, the
## adaptive gate (variant D), drift angle and the four inputs the race read. Written once when the run ends or the
## race is left, to user://ref_lab/physics_telemetry/<utc>_<variant>_<car>_<track>.csv (first line: # JSON header
## with the variant report). Read only: nothing here touches the car or the inputs.

const DIR := "user://ref_lab/physics_telemetry"
const EVERY := 4                 # 120 Hz race ticks -> 30 Hz samples
const MAX_ROWS := 30 * 600       # 10 min
const COLUMNS := "t_s,speed_kmh,yaw_dps,ceiling_dps,gate,drift_deg,steer,gas,brake,handbrake"

var race: Node
var report := {}
var rows := PackedStringArray()
var written := ""
var _tick := 0
var _t := 0.0

func setup(r: Node, rep: Dictionary) -> void:
    race = r
    report = rep.duplicate(true)
    name = "Physics LAB telemetry"
    process_physics_priority = 100   # after the race tick

func _physics_process(delta: float) -> void:
    if race == null or not race.is_physics_processing() or written != "":
        return
    _t += delta
    _tick += 1
    if _tick % EVERY != 0 or rows.size() >= MAX_ROWS:
        return
    var m = race.model
    var u: Vector4 = NitroProInput.read()
    var ceiling: float = float(m.get("last_ceiling")) if m.get("last_ceiling") != null else float(m._yaw_rate_limit(m.speed_mps(), clampf((1.0 - m.rear_traction) / maxf(1.0 - m.rear_slide_grip, 0.01), 0.0, 1.0)))
    var gate: float = float(m.get("gate")) if m.get("gate") != null else 0.0
    rows.append("%.3f,%.2f,%.2f,%.2f,%.3f,%.2f,%.3f,%.3f,%.3f,%.3f" % [_t, m.speed_kmh(), rad_to_deg(m.yaw_rate), rad_to_deg(ceiling), gate,
        m.drift_angle, u.x, u.y, u.z, u.w])
    if bool(race.get("finished")):
        save()

func _exit_tree() -> void:
    save()

func save() -> String:
    if written != "" or rows.is_empty():
        return written
    DirAccess.make_dir_recursive_absolute(DIR)
    var stamp := Time.get_datetime_string_from_system(true).replace(":", "").replace("-", "")
    var car := str(ProjectSettings.get_setting("nitro/car_variant", "car"))
    var trk := str(race.track.get("track_id")) if race != null and race.track != null else "track"
    var path := DIR.path_join("%s_%s_%s_%s.csv" % [stamp, str(report.get("variant", "A")), car, trk])
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f == null:
        written = "failed"
        return ""
    f.store_line("# " + JSON.stringify({"schema": "nti-physics-telemetry-1", "physics_lab": report, "car": car, "track": trk, "hz": 30}))
    f.store_line(COLUMNS)
    for r in rows:
        f.store_line(r)
    f.close()
    written = path
    return path
