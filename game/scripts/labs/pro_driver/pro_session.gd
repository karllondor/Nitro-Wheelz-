extends Node
class_name NitroProSession
## NITRO PRO DRIVER LAB (#157): attaches the shared driver to a REAL race scene (race.tscn) that
## was started normally (normal start/reset placement). Opt-in, isolated, reversible:
##  - inputs only through the InputMap actions (NitroProInput); physics/tuning/score untouched;
##  - isolation: no results screen / record / star write (results_open), no player last.nwr or
##    library auto-save (ghost recorder), Cargo best not persisted; LAB-profile storage only;
##  - manual takeover: any real key / pad / touch / mouse press disengages the driver at once;
##  - telemetry measured AFTER each race tick with the track's own contact geometry.

const PROFILES = preload("pro_profiles.gd")
const GHOST_RECORDER = preload("pro_ghost_recorder.gd")
const STORE = preload("res://scripts/replay/replay_store.gd")
const SITE = preload("res://scripts/park/park_site.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const VERSION := "pd-session-1.0"

signal run_finished(result: Dictionary)
signal disengaged(reason: String)

var race: Node
var route: NitroProRoute
var plan: NitroProPlan
var ctrl: NitroProController
var transfer: NitroProTransfer
var profile: Dictionary
var variant := ""
var seed_value := 0
var strategy := "mpc"
var engaged := false
var done := false
var phase := "idle"            # transfer | arm | run | finished | stopped
var clock := 0.0
var run_clock := 0.0
var result: Dictionary = {}
var stop_reason := ""
var max_run_seconds := 420.0
var _post: Node
var _laps_total := 1
## Per-tick measurements (only during the measured run).
var tel_t := PackedFloat32Array()
var tel_s := PackedFloat32Array()
var tel_n := PackedFloat32Array()
var tel_v := PackedFloat32Array()
var tel_beta := PackedFloat32Array()
var tel_clear := PackedFloat32Array()
var tel_in := PackedVector4Array()
var tel_zone := PackedInt32Array()
var tel_bref := PackedFloat32Array()
var tel_pos := PackedVector2Array()
var contacts: Array[Dictionary] = []
var _in_contact := false
var offtrack_m := 0.0
var offtrack_s := 0.0
var reversals := 0
var _rev_prev := false
var _prev_pos := Vector2.INF
var odometer := 0.0
var frame_us := PackedInt32Array()
var _frame_t := 0
var _impacts_at_start := 0
var _cargo_start_failures := 0
var _start_pressed := false
var _arm_wait := 0.0

## Attach to a race that has finished loading (race.venue_ready).
func attach(race_node: Node, profile_id: String, seed_v: int, strat := "mpc") -> void:
    race = race_node
    profile = PROFILES.get_profile(profile_id)
    seed_value = seed_v
    strategy = strat
    variant = CARS.selected()
    name = "Nitro Pro Driver"
    process_physics_priority = -100       # before race._physics_process reads the inputs
    race.add_child(self)
    _post = Node.new()
    _post.name = "Nitro Pro Driver telemetry"
    _post.process_physics_priority = 100   # after the race tick (contact already resolved)
    _post.set_script(load("res://scripts/labs/pro_driver/pro_session_post.gd"))
    _post.set("session", self)
    race.add_child(_post)
    _isolate()
    var is_cargo: bool = race.park != null
    route = NitroProRoute.from_cargo() if is_cargo else NitroProRoute.from_track(race.track)
    if is_cargo and race.track.get("site") != null:
        var site = race.track.site
        route.refine_hard_bounds(func(p: Vector2) -> bool:
            return site.resolve_contact(p, 0.0, 0.06, 0.06) != Vector2.ZERO)
    plan = NitroProPlan.new().build(route, variant, profile)
    ctrl = NitroProController.new()
    ctrl.setup(route, plan, variant, profile, seed_value, strategy, race.model)
    _laps_total = int(race.laps_total) if not is_cargo else 1
    if is_cargo:
        transfer = NitroProTransfer.new()
        transfer.setup(race, variant, seed_value)
        phase = "transfer"
    else:
        phase = "run"
        ctrl.reset_hint(race.model)
    engaged = true

func _isolate() -> void:
    race.results_open = true          # _show_results never runs: no record, star or results write
    if race.park != null:
        race.park.cargo_run.persist = false
    if race.replay_recorder != null:
        var rec = GHOST_RECORDER.new()
        race.replay_recorder = rec
        rec.begin(race)
    _impacts_at_start = int(race.wall_collision_count)

## LAB RESET: the race's own reset (normal start placement); the measured run ends as invalid.
func reset_run() -> void:
    NitroProInput.release_all()
    race._reset_run()
    _isolate()
    if not done:
        _finish("reset")

## Detach completely (nodes leave the race; nothing of the driver remains attached).
func detach() -> void:
    stop("detach")
    if is_instance_valid(_post):
        _post.queue_free()
    if get_parent() != null:
        get_parent().remove_child(self)
    queue_free()

func _exit_tree() -> void:
    # Never leave a driving action held when the driver goes away (scene change, quit).
    if engaged:
        engaged = false
    NitroProInput.release_all()

func stop(reason := "stop") -> void:
    if not engaged:
        return
    engaged = false
    stop_reason = reason
    NitroProInput.release_all()
    if phase != "finished":
        phase = "stopped"
    disengaged.emit(reason)

func _input(event: InputEvent) -> void:
    if not engaged:
        return
    # PAUSE pauses the driver with the race (see _physics_process); it is not a takeover.
    if event.is_action("game_pause") or event.is_action("ui_cancel"):
        return
    var human: bool = (event is InputEventKey and event.pressed and not event.echo) \
        or (event is InputEventJoypadButton and event.pressed) \
        or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35) \
        or (event is InputEventScreenTouch and event.pressed) \
        or (event is InputEventMouseButton and event.pressed)
    if human:
        stop("manual_takeover")

func _physics_process(delta: float) -> void:
    if not engaged or done:
        return
    if race.paused:
        NitroProInput.release_all()
        return
    if not race.results_open:
        # The race was reset under the driver (pause-menu RESTART, LAB reset): restore the
        # isolation at once and end this measured run as invalid. A reset is never hidden
        # inside a run; the LAB starts a fresh one.
        _isolate()
        _finish("reset")
        return
    clock += delta
    match phase:
        "transfer":
            var u: Vector4 = transfer.tick(race.model, delta)
            NitroProInput.apply(u)
            if transfer.arrived(race.model):
                NitroProInput.apply(Vector4.ZERO)
                phase = "arm"
        "arm":
            NitroProInput.apply(Vector4(0, 0, 0.3, 0))
            if _start_pressed:
                # Released one tick after the press, like a tap.
                Input.action_release(&"action_secondary")
                _start_pressed = false
                if race.park.cargo_run.is_running():
                    phase = "run"
                    ctrl.reset_hint(race.model)
                    ctrl.state = "launch"
                    race.park.cargo_run.run_finished.connect(_on_cargo_finished, CONNECT_ONE_SHOT)
                else:
                    _cargo_start_failures += 1
                    if _cargo_start_failures > 20:
                        _finish("cargo_start_failed")
            elif race.park.cargo_run.can_start:
                # The real START CARGO RUN control (E / pad X); the Park reads it as just pressed.
                Input.action_press(&"action_secondary")
                _start_pressed = true
            else:
                _arm_wait += delta
                if _arm_wait > 8.0:
                    _finish("cargo_not_armed")
        "run":
            run_clock += delta
            var u2: Vector4 = ctrl.tick(race.model, delta, run_clock)
            NitroProInput.apply(u2)
            if run_clock > max_run_seconds:
                _finish("timeout")

## Called by the post-tick node after the race resolved this tick.
func after_tick(delta: float) -> void:
    if done or phase != "run":
        return
    var m: NitroDriveModel = race.model
    var loc: Vector4 = route.locate(m.position, ctrl.hint, 24)
    var k := int(loc.x)
    var clear := _clearance(m)
    tel_t.append(run_clock)
    tel_s.append(loc.z)
    tel_n.append(loc.w)
    tel_v.append(m.speed_mps())
    tel_beta.append(m.drift_angle)
    tel_clear.append(clear)
    tel_in.append(NitroProInput.read())
    tel_zone.append(plan.zone[k])
    tel_bref.append(plan.beta_ref[k])
    tel_pos.append(m.position)
    if _prev_pos.is_finite():
        var step := _prev_pos.distance_to(m.position)
        odometer += step
        if route.kind == "cargo":
            var pw: Vector2 = route.paint_at(k, loc.y)
            if loc.w < -(pw.x + 0.6) or loc.w > pw.y + 0.6:
                offtrack_m += step
                offtrack_s += delta
    _prev_pos = m.position
    var touching := clear <= 0.02
    if touching and not _in_contact:
        contacts.append({"t": snappedf(run_clock, 0.01), "s": snappedf(loc.z, 0.1), "speed_kmh": snappedf(m.speed_kmh(), 0.1),
            "clearance_m": snappedf(clear, 0.003)})
    _in_contact = touching
    var rev := m.signed_forward_speed_mps() < -0.3
    if rev and not _rev_prev:
        reversals += 1
    _rev_prev = rev
    if route.kind != "cargo" and race.finished:
        _finish("finished")

func _on_cargo_finished(res: Dictionary) -> void:
    result["cargo"] = res.duplicate()
    _finish("finished")

## Body clearance to the real boundary, using the course's own contact geometry.
func _clearance(m: NitroDriveModel) -> float:
    var track = race.track
    if route.kind == "cargo":
        var site = track.site
        var hw: float = track.body_half_width
        var hl: float = track.body_half_length
        if site.resolve_contact(m.position, m.heading, hw, hl, track.stunt_deck, track.stunt_height) != Vector2.ZERO:
            return 0.0
        for grow in [0.05, 0.15, 0.3, 0.6, 1.0]:
            if site.resolve_contact(m.position, m.heading, hw + grow, hl + grow, track.stunt_deck, track.stunt_height) != Vector2.ZERO:
                return grow
        return 1.5
    var info: Dictionary = track.sample_info(m.position)
    var hint: int = int(info["index"])
    var fwd := m.forward()
    var rgt := m.right()
    var worst := -INF
    for o: Vector2 in track.BODY_PROBES:
        var arm: Vector2 = fwd * (o.x * float(track.body_half_length)) + rgt * (o.y * float(track.body_half_width))
        var c: Vector3 = track._probe_penetration(m.position + arm, hint)
        worst = maxf(worst, c.z)
    return -worst

func _finish(reason: String) -> void:
    if done:
        return
    done = true
    phase = "finished"
    engaged = false
    NitroProInput.release_all()
    result.merge(NitroProMetrics.summarize(self, reason), true)
    run_finished.emit(result)

## The finished take with demonstration metadata (never a player record), or null.
func ghost_take():
    var rec = race.replay_recorder
    if rec == null:
        return null
    var take = rec.snapshot() if route.kind == "cargo" or not rec.completed else rec.take
    if take == null:
        return null
    take.meta["pro_driver"] = {"autonomous": true, "demonstration": true, "lab": "NITRO PRO DRIVER 1.0",
        "issue": 157, "profile": profile.id, "profile_version": profile.version, "seed": seed_value,
        "strategy": strategy, "controller": NitroProController.VERSION, "session": VERSION,
        "accepted": bool(result.get("accepted", false)), "course": route.id}
    return take

## Save the take with the production writer into the LAB profile's replay library.
func save_ghost() -> String:
    var take = ghost_take()
    if take == null:
        return ""
    return STORE.save(take)
