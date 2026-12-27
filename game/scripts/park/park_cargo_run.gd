extends Control
class_name NitroParkCargoRun
## CARGO RUN: a timed, scored run through the Cargo Crossover (owner request, 2026-12-10).
## Stop in the start box before the G1 line and a START RUN button appears (tap it, or E /
## controller X). From then on the clock runs and drifts score until the G2 finish line. The
## road has paint, not walls, so the run is valid only through every checkpoint in order; a skipped
## checkpoint is announced at once and the finished run is shown as NOT COUNTED.
## Drifting outside the lines scores nothing; a wall contact or a spin loses the open chain; a
## short jump loses it too (the car is put back before the ramp and the clock keeps running).
const SITE = preload("res://scripts/park/park_site.gd")
const SCORER = preload("res://scripts/race/drift_scorer.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const BEST_PATH := "user://park_cargo_run.cfg"
## Drifts count only between the lines (plus a little paint).
const SCORING_HALF_WIDTH := SITE.CARGO_ROAD_WIDTH * 0.5 + 0.6
const MAX_RUN_SECONDS := 900.0
const RESULT_SECONDS := 8.0
const STOPPED_KMH := 1.5

signal run_started
signal run_finished(result: Dictionary)

var state := "idle"            # idle | running
var time := 0.0
var scorer: NitroDriftScorer = SCORER.new()
var next_gate := 0
var missed := 0
var best_score := 0
var best_time := 0.0
var last_result: Dictionary = {}
var can_start := false
var persist := true
## Set by the Park controller while a tutorial lesson owns the screen.
var blocked := false
var _gates: Array[Dictionary] = []
var _route := PackedVector2Array()
var _cursor := 0
var _previous := Vector2.INF
var _result_left := 0.0
var _message := ""
var _message_left := 0.0
var _button_rect := Rect2()
var _press_cooldown := 0.0
var _face: StyleBox
var _face_unit := -1.0

func _ready() -> void:
    name = "Cargo run"
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    STYLE.ensure_fonts()
    _gates = SITE.cargo_run_gates()
    _route = SITE.cargo_route("in", 1.0).duplicate()   # packed arrays are shared: never extend the cache
    _route.append_array(SITE.cargo_route("out", 1.0))
    if persist:
        _load_best()

func gate_count() -> int:
    return _gates.size()

## Checkpoints between the start and the finish line.
func checkpoint_count() -> int:
    return maxi(0, _gates.size() - 2)

func is_running() -> bool:
    return state == "running"

# ------------------------------------------------------------------ per tick

## Called once per physics tick by the Park controller.
func step(dt: float, model: NitroDriveModel, air_height: float, airborne: bool) -> void:
    _press_cooldown = maxf(0.0, _press_cooldown - dt)
    _message_left = maxf(0.0, _message_left - dt)
    _result_left = maxf(0.0, _result_left - dt)
    var pos := model.position
    can_start = state == "idle" and not blocked and SITE.CARGO_START_BOX.has_point(pos) and model.speed_kmh() < STOPPED_KMH \
        and air_height < 0.05
    if can_start and Input.is_action_just_pressed("action_secondary"):
        start()
    if state == "running":
        time += dt
        _gate_step(_previous, pos)
        if state == "running":
            var on_road := _lateral_offset(pos) <= SCORING_HALF_WIDTH
            var edge := SITE.CARGO_ROAD_WIDTH * 0.5 - _lateral_offset(pos)
            var drifting := model.is_drifting() and on_road and not airborne and air_height < 0.05
            scorer.update(dt, drifting, model.drift_angle, model.speed_mps(), maxf(0.0, edge))
            if time > MAX_RUN_SECONDS:
                cancel("RUN TIMED OUT")
            elif not SITE.INDUSTRIAL.grow(6.0).merge(SITE.CARGO_START_BOX.grow(4.0)).has_point(pos):
                cancel("RUN CANCELLED")
    _previous = pos
    queue_redraw()

func start() -> void:
    if state == "running":
        return
    state = "running"
    time = 0.0
    scorer.reset()
    next_gate = 0
    missed = 0
    _cursor = 0
    _result_left = 0.0
    last_result = {}
    _flash("GO!  ·  CARGO RUN")
    run_started.emit()

func cancel(reason: String) -> void:
    if state != "running":
        return
    state = "idle"
    scorer.reset()
    _flash(reason)

func wall_hit(impact_speed: float) -> void:
    if state == "running":
        scorer.wall_hit(impact_speed)

func short_jump() -> void:
    if state == "running":
        scorer.lose_chain("SHORT JUMP")

## A jump of more than a few metres (recovery, reset) never counts as crossing a gate.
func _gate_step(a: Vector2, b: Vector2) -> void:
    if not a.is_finite() or a.distance_to(b) > 5.0:
        return
    # The next few gates: one passed ahead of its predecessors means those were skipped.
    for j in range(next_gate, mini(next_gate + 6, _gates.size())):
        if not SITE.crosses_gate(_gates[j], a, b):
            continue
        if j > next_gate:
            missed += j - next_gate
            _flash("MISSED CHECKPOINT")
        next_gate = j + 1
        if str(_gates[j].kind) == "finish":
            _finish()
        elif str(_gates[j].kind) == "checkpoint" and j > 0:
            _flash("CHECKPOINT  %d / %d" % [j, checkpoint_count()], 1.2)
        return

func _finish() -> void:
    scorer.bank()
    state = "idle"
    var valid := missed == 0
    var result := {"score": scorer.total, "time": time, "valid": valid, "missed": missed,
        "best_chain": scorer.best_chain, "new_best": false}
    if valid and scorer.total > best_score:
        best_score = scorer.total
        result.new_best = true
    if valid and (best_time <= 0.0 or time < best_time):
        best_time = time
    if valid and persist:
        _save_best()
    last_result = result
    _result_left = RESULT_SECONDS
    run_finished.emit(result)

## Distance from the route centre line, searched near the last match (the route is one-way).
func _lateral_offset(p: Vector2) -> float:
    var best := INF
    var best_i := _cursor
    var lo := maxi(0, _cursor - 40)
    var hi := mini(_route.size(), _cursor + 60)
    for i in range(lo, hi):
        var d := p.distance_squared_to(_route[i])
        if d < best:
            best = d
            best_i = i
    if best > 64.0:
        # Lost the window (reset to the run-up after a short jump): search everywhere once.
        for i in _route.size():
            var d := p.distance_squared_to(_route[i])
            if d < best:
                best = d
                best_i = i
    _cursor = best_i
    return sqrt(best)

# ------------------------------------------------------------------ best score

func _load_best() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(BEST_PATH) == OK:
        best_score = int(cfg.get_value("best", "score", 0))
        best_time = float(cfg.get_value("best", "time", 0.0))

func _save_best() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("best", "score", best_score)
    cfg.set_value("best", "time", best_time)
    cfg.save(BEST_PATH)

# ------------------------------------------------------------------ input and drawing

func _input(event: InputEvent) -> void:
    if not can_start or _press_cooldown > 0.0:
        return
    var pos := Vector2.INF
    if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
        pos = (event as InputEventScreenTouch).position
    elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
            and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
        pos = (event as InputEventMouseButton).position
    if pos.is_finite() and _button_rect.has_point(pos):
        _press_cooldown = 0.35   # the same tap also arrives as an emulated mouse click
        start()
        get_viewport().set_input_as_handled()

func press_button() -> bool:
    if not can_start:
        return false
    start()
    return true

func button_visible() -> bool:
    return can_start

func _flash(text: String, seconds := 2.2) -> void:
    _message = text
    _message_left = seconds

static func clock(seconds: float) -> String:
    var minutes := int(seconds / 60.0)
    return "%d:%04.1f" % [minutes, seconds - minutes * 60.0]

static func points(value: int) -> String:
    var digits := str(absi(value))
    var out := ""
    while digits.length() > 3:
        out = "," + digits.substr(digits.length() - 3) + out
        digits = digits.substr(0, digits.length() - 3)
    return digits + out

func _draw() -> void:
    var view := get_viewport_rect().size
    var safe := STYLE.safe_play_rect(get_viewport())
    var u := maxf(0.6, minf(view.x / 1280.0, view.y / 720.0) if view.x > view.y else view.x / 720.0)
    if not is_equal_approx(_face_unit, u):
        _face_unit = u
        _face = NWTheme.face(u, "selected", "normal", NWTokens.LEAN, 58.0 * u)
    var width := minf(view.x * 0.62, 520.0 * u)
    var top := safe.position.y + view.y * (0.20 if view.y > view.x else 0.15)
    var centre_x := view.x * 0.5
    _button_rect = Rect2()
    if state == "running":
        var panel := Rect2(centre_x - width * 0.5, top, width, 92.0 * u)
        STYLE.panel(self, panel, u, 12.0, STYLE.SKEW, false)
        var chain := scorer.chain_score()
        var live := "%s PTS" % points(scorer.total)
        if chain > 0:
            live += "   +%s ×%.1f" % [points(chain), scorer.multiplier]
        STYLE.text(self, Vector2(panel.position.x, panel.position.y + 34.0 * u), "CARGO RUN   " + clock(time),
            STYLE.fit_size("CARGO RUN   0:00.0", 28.0 * u, width * 0.9), STYLE.GOLD, HORIZONTAL_ALIGNMENT_CENTER, width)
        STYLE.text(self, Vector2(panel.position.x, panel.position.y + 64.0 * u), live,
            STYLE.fit_size(live, 24.0 * u, width * 0.9), STYLE.WHITE, HORIZONTAL_ALIGNMENT_CENTER, width)
        var cp := "CHECKPOINT %d / %d" % [clampi(next_gate - 1, 0, checkpoint_count()), checkpoint_count()]
        if missed > 0:
            cp += "   ·   MISSED %d" % missed
        STYLE.text(self, Vector2(panel.position.x, panel.position.y + 85.0 * u), cp, 15.0 * u,
            Color(1.0, 0.55, 0.55) if missed > 0 else Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, width)
        top = panel.end.y + 10.0 * u
    elif _result_left > 0.0 and not last_result.is_empty():
        var panel := Rect2(centre_x - width * 0.5, top, width, 118.0 * u)
        STYLE.panel(self, panel, u, 12.0)
        var valid := bool(last_result.valid)
        var title := "CARGO RUN COMPLETE" if valid else "RUN NOT COUNTED"
        STYLE.text(self, Vector2(panel.position.x, panel.position.y + 34.0 * u), title,
            STYLE.fit_size(title, 28.0 * u, width * 0.9), STYLE.GOLD if valid else Color(1.0, 0.55, 0.55),
            HORIZONTAL_ALIGNMENT_CENTER, width)
        var line := "%s PTS   ·   %s" % [points(int(last_result.score)), clock(float(last_result.time))]
        STYLE.text(self, Vector2(panel.position.x, panel.position.y + 70.0 * u), line,
            STYLE.fit_size(line, 30.0 * u, width * 0.9), STYLE.WHITE, HORIZONTAL_ALIGNMENT_CENTER, width)
        var sub := "MISSED %d CHECKPOINT%s" % [int(last_result.missed), "" if int(last_result.missed) == 1 else "S"]
        if valid:
            sub = "NEW BEST!" if bool(last_result.new_best) else "BEST  %s PTS   ·   %s" % [points(best_score), clock(best_time)]
        STYLE.text(self, Vector2(panel.position.x, panel.position.y + 102.0 * u), sub,
            STYLE.fit_size(sub, 19.0 * u, width * 0.9), STYLE.GOLD if valid else Color(1, 1, 1, 0.85),
            HORIZONTAL_ALIGNMENT_CENTER, width)
        top = panel.end.y + 10.0 * u
    if can_start:
        var bw := minf(view.x * 0.5, 340.0 * u)
        _button_rect = Rect2(centre_x - bw * 0.5, top, bw, 64.0 * u)
        draw_style_box(_face, _button_rect)
        STYLE.text(self, Vector2(_button_rect.position.x, _button_rect.position.y + 40.0 * u), "START CARGO RUN",
            STYLE.fit_size("START CARGO RUN", 28.0 * u, bw * 0.86), NWTokens.SELECTED_TEXT, HORIZONTAL_ALIGNMENT_CENTER, bw)
        var hint := "TAP  ·  E  ·  X" if best_score <= 0 else "BEST  %s PTS" % points(best_score)
        STYLE.text(self, Vector2(_button_rect.position.x, _button_rect.end.y + 22.0 * u), hint, 16.0 * u,
            Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, bw)
        top = _button_rect.end.y + 34.0 * u
    if _message_left > 0.0 and _message != "":
        STYLE.text(self, Vector2(centre_x - width * 0.5, top + 30.0 * u), _message,
            STYLE.fit_size(_message, 26.0 * u, width), Color("#ffe48e"), HORIZONTAL_ALIGNMENT_CENTER, width)
