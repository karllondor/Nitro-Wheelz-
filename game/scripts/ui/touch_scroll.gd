extends ScrollContainer
class_name NitroTouchScroll
## Phone-first vertical scroll for menu pages (issue #65 / #59, v0.1.52).
## Owner report: My Tracks / DEVELOPER scrolled "only sometimes". The list is almost all buttons; a drag that starts
## on a button was either eaten by the button (no scroll) or, once the list moved, released as a TAP on whatever
## button ended up under the finger (accidental DRIVE / DELETE). This container decides itself, before the GUI:
##  * a finger that moves more than DRAG_SLOP (and more vertically than sideways) is a SCROLL: the content follows
##    the finger, a short fling keeps gliding, and the button that was touched is cancelled (no press on release);
##  * a finger that stays within DRAG_SLOP is a TAP: the button works exactly as before;
##  * horizontal drags (sliders) are left alone; mouse wheel / scroll bar keep the engine behaviour.
## The engine's own drag-to-scroll is disabled (huge dead zone) so the two never fight.
const DRAG_SLOP_UNITS: float = 14.0
const FRICTION: float = 5.5

var unit: float = 1.0
var drag_slop_units := DRAG_SLOP_UNITS
## True from the moment the current (or last) gesture became a scroll until the next press.
var moved: bool = false
var _active: bool = false
var _index: int = -1
var _start: Vector2 = Vector2.ZERO
var _last: Vector2 = Vector2.ZERO
var _velocity: float = 0.0
var _last_t: int = 0
var _offset := 0.0
var _writing_scroll := false

func _init() -> void:
    horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll_deadzone = 1000000
    follow_focus = true

func gesture_in_progress() -> bool:
    return moved and (_active or absf(_velocity) > 20.0 * unit)

func drag_slop() -> float:
    return drag_slop_units * unit

func _input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    if event is InputEventScreenTouch:
        var t: InputEventScreenTouch = event
        if t.pressed:
            if not _active and get_global_rect().has_point(t.position):
                _press(t.index,t.position)
        elif _active and t.index == _index:
            _release()
            if t.canceled:
                _velocity = 0.0
    elif event is InputEventScreenDrag:
        var d: InputEventScreenDrag = event
        if _active and d.index == _index:
            _drag(d.position)
    elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
        # A real mouse (desktop / web). Touch arrives above as screen events; its emulated mouse copy is ignored.
        var mb: InputEventMouseButton = event
        if mb.button_index != MOUSE_BUTTON_LEFT:
            return
        if mb.pressed:
            if not _active and get_global_rect().has_point(mb.position):
                _press(-2,mb.position)
        elif _active and _index == -2:
            _release()
    elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
        if _active and _index == -2:
            _drag((event as InputEventMouseMotion).position)

func _press(index: int, p: Vector2) -> void:
    for child in find_children("*", "ScrollContainer", true, false):
        if child is NitroTouchScroll and child.is_visible_in_tree() and child.get_global_rect().has_point(p):
            return
    _active = true
    _index = index
    _start = p
    _last = p
    _offset = scroll_vertical
    _velocity = 0.0
    _last_t = Time.get_ticks_usec()
    moved = false

func _drag(p: Vector2) -> void:
    var total: Vector2 = p-_start
    var dy: float = p.y - _last.y
    if not moved and absf(total.y) > drag_slop() and absf(total.y) > absf(total.x):
        moved = true
        _cancel_touched_buttons()
        _offset = scroll_vertical
        _move_by(-total.y)
    elif moved:
        _move_by(-dy)
    var now := Time.get_ticks_usec()
    var dt := maxf(0.004, float(now - _last_t) / 1000000.0)
    _velocity = lerpf(_velocity, clampf(-dy / dt, -2600.0 * unit, 2600.0 * unit), 0.45)
    _last_t = now
    _last = p

func _release() -> void:
    _active = false
    _index = -1
    if not moved or Time.get_ticks_usec() - _last_t > 85000:
        _velocity = 0.0

func _ready() -> void:
    get_v_scroll_bar().value_changed.connect(func(value: float):
        if not _writing_scroll:
            _offset = value
            _velocity = 0.0)

func _move_by(amount: float) -> bool:
    var bar := get_v_scroll_bar()
    var end := maxf(bar.min_value, bar.max_value - bar.page)
    var desired := _offset + amount
    _offset = clampf(desired, bar.min_value, end)
    _writing_scroll = true
    scroll_vertical = roundi(_offset)
    _writing_scroll = false
    return is_equal_approx(_offset, desired)

func _process(delta: float) -> void:
    if _active or absf(_velocity) < 20.0 * unit:
        return
    var decay := exp(-FRICTION * delta)
    if _move_by(_velocity * (1.0 - decay) / FRICTION):
        _velocity *= decay
    else:
        _velocity = 0.0

## The button under the finger must not fire when the finger lifts after a scroll. Toggling `disabled` clears a
## BaseButton's press attempt (engine behaviour), so its release is no longer a press; its state is restored at once.
func _cancel_touched_buttons() -> void:
    for n in find_children("*","BaseButton",true,false):
        var b: BaseButton = n
        if b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(_start):
            b.disabled = true
            b.disabled = false
