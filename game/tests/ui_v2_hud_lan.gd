extends SceneTree
## Two loopback ENet peers and one production race window. Use an isolated profile.
const Session = preload("res://scripts/net/net_session.gd")
const P = preload("res://scripts/net/net_protocol.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")
const Race = preload("res://scenes/race.tscn")
var host := Session.new()
var guest := Session.new()
var race: Node3D
var out := OS.get_environment("OUT_DIR")

func _initialize() -> void:
    call_deferred("run")

func until(condition: Callable) -> bool:
    var deadline := Time.get_ticks_msec()+12000
    while not condition.call() and Time.get_ticks_msec() < deadline:
        await process_frame
    return condition.call()

func stop(problem: String = "") -> void:
    Input.action_release("throttle")
    if race != null:
        race.queue_free()
    guest.leave()
    host.leave()
    Session.current = null
    if problem.is_empty():
        print("PASS: shared countdown, neutral race timer, drive after GO and shared restart")
    else:
        printerr("FAIL: ",problem)
    quit(0 if problem.is_empty() else 1)

func shot(label_: String) -> void:
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(out.path_join(label_+".png"))
    print("LAN ",label_," state=",host.state," frozen=",race.net.freezes()," speed=",race.hud.speed,
        " time=",race.hud.race_time," count=",race.net._count.text," name=",race.net.remote_label.text,
        " local targets=",race.hud.shows_local_targets())

func run() -> void:
    Style.profile_override = OS.get_environment("NW_PROFILE")
    if Style.profile_override == "mobile":
        Tokens.simulated_insets = Vector4(0,56,0,42)
    root.add_child(host)
    root.add_child(guest)
    if host.host(47997,"HOST","e30",P.TRACKS[0]) != OK or guest.join("127.0.0.1",47997,"GUEST","blue") != OK:
        stop("host/join")
        return
    if not await until(func(): return not host.other.is_empty() and not guest.other.is_empty()):
        stop("lobby")
        return
    host.set_ready(true)
    guest.set_ready(true)
    if not await until(host.can_start) or not host.start_race():
        stop("ready")
        return
    if not await until(func(): return guest.state == Session.State.STARTING):
        stop("start")
        return
    Session.current = host
    ProjectSettings.set_setting("nitro/selected_track",host.track_path)
    race = Race.instantiate()
    root.add_child(race)
    var spawn: Vector2 = race.model.position
    Input.action_press("throttle")
    guest.report_loaded()
    if not await until(func(): return host.state == Session.State.COUNTDOWN and not race.net._count.text.is_empty()):
        stop("countdown")
        return
    if not race.net.freezes() or race.model.position != spawn or race.hud.race_time > 0 or race.hud.shows_local_targets():
        stop("countdown freeze/local targets")
        return
    if Style.profile_override == "mobile":
        var layout: Dictionary = race.hud._instrument_layout()
        var rows: Rect2 = race.net._score.get_rect().merge(race.net._status.get_rect())
        if rows.intersects(layout.map_panel) or rows.intersects(layout.score) or rows.intersects(layout.speed):
            stop("remote name/link overlaps map, chain or speedometer")
            return
    await shot("14-countdown")
    if not await until(func(): return host.state == Session.State.RACING and race.hud.speed > 10):
        stop("drive after GO")
        return
    await shot("15-go")
    var round_id := host.round_id
    race._restart()
    if not await until(func(): return guest.round_id != round_id and host.round_id == guest.round_id and race.net.freezes()):
        stop("shared restart")
        return
    await shot("16-lan-restart")
    stop()
