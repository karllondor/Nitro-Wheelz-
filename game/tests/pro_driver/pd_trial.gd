extends SceneTree
## NITRO PRO DRIVER LAB (#157) - headless trial runner. Every trial is the REAL race scene
## (race.tscn) started normally on the selected course and car; the driver only presses the real
## input actions. Run ONLY with an isolated user-data profile (tools/pro_driver/run_matrix.py sets
## XDG_DATA_HOME); the runner refuses a profile without the LAB marker file.
## Args (after --): --trials <json> --out <dir>
##   trials json: [{"course":"sweepers","car":"red","profile":"PRO","seed":1,"strategy":"mpc",
##                  "ghost":true,"telemetry":true}, ...]

const RACE = preload("res://scenes/race.tscn")
const FIX = preload("res://scripts/labs/pro_driver/pro_fixtures.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const SEASON = preload("res://scripts/winter/season.gd")
const STORE = preload("res://scripts/replay/replay_store.gd")
const LAB_MARKER := "user://NITRO_PRO_DRIVER_LAB_PROFILE"

var out_dir := ""

func _initialize() -> void:
    call_deferred("_main")

func _arg(name: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(name)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _main() -> void:
    if not FileAccess.file_exists(LAB_MARKER):
        printerr("FAIL: refusing to run outside an isolated LAB profile (", ProjectSettings.globalize_path("user://"), ")")
        quit(2)
        return
    out_dir = _arg("--out", "user://nitro_pro_driver/out")
    DirAccess.make_dir_recursive_absolute(out_dir)
    var spec: Array = JSON.parse_string(FileAccess.get_file_as_string(_arg("--trials")))
    var env := {"godot": Engine.get_version_info().string, "physics_ticks": Engine.physics_ticks_per_second,
        "season": SEASON.LABELS[SEASON.selected()], "physics_mode": CARS.physics_mode(),
        "user_dir": ProjectSettings.globalize_path("user://")}
    print("PD_ENV ", JSON.stringify(env))
    for t in spec:
        var r: Dictionary = await _trial(t)
        r["env"] = env
        var tag := "%s_%s_%s_%s_s%d" % [t.course, t.car, t.profile, t.get("strategy", "mpc"), int(t.seed)]
        var f := FileAccess.open(out_dir.path_join(tag + ".json"), FileAccess.WRITE)
        f.store_string(JSON.stringify(r, " ", false))
        f.close()
        print("PD_RESULT ", tag, " ", JSON.stringify({"reason": r.get("reason"), "completed": r.get("completed"),
            "accepted": r.get("accepted"), "contacts": r.get("contacts"), "recoveries": r.get("recoveries"),
            "drift_fraction": r.get("drift_fraction"), "angle": r.get("angle_deg"), "time": r.get("run_time_s"),
            "laps": r.get("lap_times_s"), "score": r.get("banked_score"), "reject": r.get("reject_reasons"),
            "cpu_p95": (r.get("cpu", {}) as Dictionary).get("controller_tick_us_p95")}))
    print("PASS: pd_trial ", spec.size(), " trials")
    quit(0)

static func sha256_file(path: String) -> String:
    var bytes := FileAccess.get_file_as_bytes(path)
    var ctx := HashingContext.new()
    ctx.start(HashingContext.HASH_SHA256)
    ctx.update(bytes)
    return ctx.finish().hex_encode()

static func sha256_text(text: String) -> String:
    var ctx := HashingContext.new()
    ctx.start(HashingContext.HASH_SHA256)
    ctx.update(text.to_utf8_buffer())
    return ctx.finish().hex_encode()

static func physics_fingerprint(m: NitroDriveModel) -> String:
    var parts: Array[String] = []
    for k in NitroDriveModel.TUNABLE:
        parts.append("%s=%s" % [k, var_to_str(m.get(k))])
    parts.append("real=%s" % str(m.real != null))
    return sha256_text(";".join(parts))

func _trial(t: Dictionary) -> Dictionary:
    var course := str(t.course)
    var path: String = FIX.track_path(course)
    ProjectSettings.set_setting("nitro/selected_track", path)
    ProjectSettings.set_setting("nitro/car_variant", CARS.valid(str(t.car)))
    ProjectSettings.set_setting("nitro/park_mode", "free")
    var t_load := Time.get_ticks_usec()
    var race = RACE.instantiate()
    root.add_child(race)
    var guard := 0
    while not race.venue_ready and guard < 6000:
        await process_frame
        guard += 1
    var out := {"trial": t, "track_path": path, "track_sha256": sha256_file(path),
        "car_profile_sha256": sha256_text(JSON.stringify(CARS.profile(str(t.car)), "", true)),
        "load_ms": snappedf(float(Time.get_ticks_usec() - t_load) / 1000.0, 0.1)}
    if not race.venue_ready:
        out["reason"] = "venue_not_ready"
        race.queue_free()
        await process_frame
        return out
    out["physics_sha256"] = physics_fingerprint(race.model)
    out["start_position"] = [snappedf(race.model.position.x, 0.001), snappedf(race.model.position.y, 0.001)]
    out["start_heading"] = snappedf(race.model.heading, 0.0001)
    var s := NitroProSession.new()
    s.attach(race, str(t.profile), int(t.seed), str(t.get("strategy", "mpc")))
    if t.has("max_seconds"):
        s.max_run_seconds = float(t.max_seconds)
    out["predictor_physics_sha256"] = physics_fingerprint(s.ctrl.sim)
    out["predictor_exact"] = s.ctrl.predictor_exact
    out["route"] = s.route.summary()
    out["plan"] = s.plan.summary()
    out["corners"] = s.plan.clip_windows()
    var wall_t0 := Time.get_ticks_usec()
    var limit_frames := int((s.max_run_seconds + 120.0) * 120.0)
    var frames := 0
    var verbose := _arg("--verbose", "0") == "1"
    while not s.done and frames < limit_frames:
        await physics_frame
        frames += 1
        if verbose and frames % 1200 == 0:
            print("PD_PROGRESS t=%.0f phase=%s s=%.0f v=%.0f beta=%.0f laps=%d rec=%d contacts=%d tick_us=%.0f" % [
                s.clock, s.phase, s.ctrl.s_now, race.model.speed_kmh(), race.model.drift_angle,
                (race.lap_splits as Array).size(), s.ctrl.recoveries.size(), s.contacts.size(),
                float(s.ctrl.stats.tick_us_total) / maxf(float(s.ctrl.stats.ticks), 1.0)])
    if not s.done:
        s._finish("runner_timeout")
    out.merge(s.result, true)
    if s.transfer != null:
        out["transfer"] = s.transfer.summary()
    out["wall_ms"] = snappedf(float(Time.get_ticks_usec() - wall_t0) / 1000.0, 0.1)
    out["sim_seconds_per_wall_second"] = snappedf(s.clock / maxf(float(out.wall_ms) / 1000.0, 0.001), 0.01)
    var tag := "%s_%s_%s_%s_s%d" % [course, t.car, t.profile, t.get("strategy", "mpc"), int(t.seed)]
    if bool(t.get("telemetry", true)):
        out["telemetry_csv"] = _write_telemetry(s, tag)
    if bool(t.get("ghost", true)):
        var take = s.ghost_take()
        if take != null:
            var saved := STORE.save(take)
            out["ghost_saved"] = saved
            if saved == "":
                out["ghost_error"] = STORE.last_error
            else:
                # Archive the production-written file byte for byte, then free its slot: the LAB
                # library holds STORE.CAPACITY takes, a matrix writes hundreds.
                var src := STORE.DIR.path_join(saved)
                var dst := out_dir.path_join(tag + ".nwr")
                var err := DirAccess.copy_absolute(ProjectSettings.globalize_path(src), ProjectSettings.globalize_path(dst))
                if err == OK and FileAccess.file_exists(dst):
                    out["ghost_file"] = dst
                    out["ghost_sha256"] = sha256_file(dst)
                    out["ghost_frames"] = take.count()
                    out["ghost_seconds"] = snappedf(take.duration(), 0.01)
                    STORE.erase_saved(saved)
                else:
                    out["ghost_error"] = "archive copy failed (%d)" % err
    s.stop("trial_end")
    race.queue_free()
    await process_frame
    await process_frame
    return out

## Telemetry at 30 Hz (every 4th tick): the per-tick truth the metrics were computed from.
func _write_telemetry(s: NitroProSession, tag: String) -> String:
    var p := out_dir.path_join(tag + ".csv")
    var f := FileAccess.open(p, FileAccess.WRITE)
    f.store_line("t,s,n,v_kmh,beta,beta_ref,zone,clear,steer,gas,brake,hand,x,y,line_n,v_ref_kmh")
    for i in range(0, s.tel_t.size(), 4):
        var u: Vector4 = s.tel_in[i]
        var k := s.route.index_of_s(s.tel_s[i])
        f.store_line("%.3f,%.2f,%.3f,%.2f,%.2f,%.2f,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.1f" % [s.tel_t[i], s.tel_s[i],
            s.tel_n[i], s.tel_v[i] * 3.6, s.tel_beta[i], s.tel_bref[i], s.tel_zone[i], s.tel_clear[i], u.x, u.y, u.z,
            u.w, s.tel_pos[i].x, s.tel_pos[i].y, s.plan.line_n[k], s.plan.v_ref[k] * 3.6])
    f.close()
    return p
