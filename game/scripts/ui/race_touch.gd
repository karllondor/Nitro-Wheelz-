extends Control
class_name NitroRaceTouch
## Portrait driving controls. Mechanical faces sit inside the captured touch zones.
## Independent pointer IDs support steering, gas and handbrake simultaneously.

const STYLE = preload("res://scripts/ui/hud_style.gd")
const Paint = preload("res://scripts/ui/v2/hud/instrument_paint.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const Icons = preload("res://scripts/ui/ui_icons.gd")
const NW_MASK = preload("res://assets/brand/nw_initials_mask.png")

signal camera_requested
signal pause_requested
signal restart_requested
signal menu_requested

var steer: float = 0.0
var throttle: float = 0.0
var brake: float = 0.0
var handbrake: float = 0.0
var active_joystick: bool = false
var overlay_visible: bool = false
var contacts: Dictionary = {}
## Optional gate set by a game mode (the Park tutorial): while it returns true a NEW press is ignored
## (a full-screen card is up and the car is frozen), releases are always processed. Independent of the
## order in which nodes receive input, so a tap that dismisses a card can never become a pedal press.
var press_blocker: Callable = Callable()

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_process_input(true)

## v0.1.54 (#28): how far the GAS face is pushed in, 0..1. Purely visual: it follows the input state (throttle) a few
## frames late; the hit polygon never moves.
var gas_press: float = 0.0
const GAS_PRESS_RATE: float = 12.0

var _paint := Paint.new()
var _drawn_drive := Vector4(-2, -2, -2, -2)
var _drawn_steering := false
var _drawn_throttle := -1.0
var _drawn_accent := Color.TRANSPARENT
var _drawn_safe := Rect2()
var _hardware := StyleBoxFlat.new()

func _process(delta: float) -> void:
    gas_press = move_toward(gas_press,1.0 if throttle > 0.0 else 0.0,delta*GAS_PRESS_RATE)
    if is_visible_in_tree() and (_drawn_drive != Vector4(steer, brake, handbrake, gas_press)
            or _drawn_steering != active_joystick or _drawn_throttle != throttle
            or _drawn_accent != STYLE.PINK or _drawn_safe != STYLE.safe_play_rect(get_viewport())):
        queue_redraw()

func _layout(size_override: Vector2 = Vector2.ZERO) -> Dictionary:
    var s: Vector2 = get_viewport_rect().size if size_override == Vector2.ZERO else size_override
    # PAUSE / CAM share their rectangles with the HUD style metrics so the
    # drawn buttons and touch targets are always identical.
    var hud: Dictionary = STYLE.metrics(s)
    var portrait := s.y > s.x
    var brake_rect := Rect2(s.x*0.515,s.y*0.846,s.x*0.160,s.y*0.132) if portrait \
        else Rect2(s.x*0.698,s.y*0.817,s.x*0.096,s.y*0.161)
    var old_gas := Rect2(s.x*0.788,s.y*0.788,s.x*0.158,s.y*0.190) if portrait \
        else Rect2(s.x*0.856,s.y*0.754,s.x*0.098,s.y*0.224)
    var face := pedal_face(old_gas,true)
    var left := brake_rect.end.x+brake_rect.size.x*0.12
    var gas := Rect2(left,face.position.y,face.end.x-left,face.size.y)
    var gas_shape := STYLE.shape(gas,old_gas.size.x*0.14,0.0)
    if portrait:
        return {
            "joystick_center": Vector2(s.x*0.215,s.y*0.853),
            "joystick_radius": s.x*0.175,
            "drift": Rect2(s.x*0.790,s.y*0.470,s.x*0.188,s.y*0.300),
            "brake": brake_rect,
            "gas": gas,
            "gas_shape": gas_shape,
            "pause": hud["pause"],
            "camera": hud["camera"],
            "restart": Rect2(s.x*0.265,s.y*0.43,s.x*0.470,s.y*0.095),
            "menu": Rect2(s.x*0.265,s.y*0.55,s.x*0.470,s.y*0.095)
        }
    return {
        "joystick_center": Vector2(s.x*0.142,s.y*0.810),
        "joystick_radius": s.y*0.177,
        "drift": Rect2(s.x*0.850,s.y*0.390,s.x*0.128,s.y*0.340),
        "brake": brake_rect,
        "gas": gas,
        "gas_shape": gas_shape,
        "pause": hud["pause"],
        "camera": hud["camera"],
        "restart": Rect2(s.x*0.33,s.y*0.49,s.x*0.34,s.y*0.12),
        "menu": Rect2(s.x*0.33,s.y*0.65,s.x*0.34,s.y*0.12)
    }

func _zone_at(pos: Vector2, size_override: Vector2 = Vector2.ZERO) -> String:
    var geo: Dictionary = _layout(size_override)
    if overlay_visible:
        if Rect2(geo["restart"]).has_point(pos):
            return "restart"
        if Rect2(geo["menu"]).has_point(pos):
            return "menu"
        if Rect2(geo["pause"]).has_point(pos):
            return "pause"
        return ""
    if Rect2(geo["pause"]).has_point(pos):
        return "pause"
    if Rect2(geo["camera"]).has_point(pos):
        return "camera"
    if pos.distance_to(Vector2(geo["joystick_center"])) <= float(geo["joystick_radius"])*1.17:
        return "steering"
    for key in ["drift","brake"]:
        if Rect2(geo[key]).has_point(pos):
            return key
    if Geometry2D.is_point_in_polygon(pos,PackedVector2Array(geo["gas_shape"])):
        return "gas"
    return ""

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        var touch: InputEventScreenTouch = event
        if touch.pressed and press_blocker.is_valid() and bool(press_blocker.call()):
            return
        if touch.pressed:
            var zone: String = _zone_at(touch.position)
            if zone == "camera":
                camera_requested.emit()
            elif zone == "pause":
                pause_requested.emit()
            elif zone == "restart":
                restart_requested.emit()
            elif zone == "menu":
                menu_requested.emit()
            contacts[touch.index] = {"zone":zone,"pos":touch.position}
        else:
            contacts.erase(touch.index)
        _recompute()
    elif event is InputEventScreenDrag:
        var drag: InputEventScreenDrag = event
        if contacts.has(drag.index):
            var record: Dictionary = contacts[drag.index]
            record["pos"] = drag.position
            contacts[drag.index] = record
            _recompute()

func _recompute() -> void:
    steer = 0.0
    throttle = 0.0
    brake = 0.0
    handbrake = 0.0
    active_joystick = false
    if overlay_visible:
        return
    var geo: Dictionary = _layout()
    var center: Vector2 = Vector2(geo["joystick_center"])
    var radius: float = float(geo["joystick_radius"])
    for record in contacts.values():
        var zone: String = str(record["zone"])
        if zone == "steering":
            active_joystick = true
            var raw: float = clampf(
                (Vector2(record["pos"]).x-center.x)/radius,-1.0,1.0)
            # Short thumb movements should react without needing to drag
            # across the whole joystick radius. Still analog at centre.
            steer = signf(raw)*pow(absf(raw),0.74)
        elif zone == "gas":
            throttle = 1.0
        elif zone == "brake":
            brake = 1.0
        elif zone == "drift":
            handbrake = 1.0

## ---------------------------------------------------------------- gas pedal
## The pedal face rectangle (shared by the drawing and the shape maths).
static func pedal_face(rect: Rect2, gas_pedal: bool, press: float = 0.0) -> Rect2:
    return Rect2(rect.position.x+rect.size.x*0.05,rect.position.y+rect.size.y*0.01+press,
        rect.size.x*0.90,rect.size.y*(0.88 if gas_pedal else 0.86))

const PEDAL_SKEW: float = 0.10

## The visible GAS pedal (#28, owner: slanted mechanical face + visible press, but the wide full-height touch area stays).
## `gas_rect` / `hit_shape` are the layout's "gas" and "gas_shape": that polygon is the ONLY input area and is never moved or
## shrunk. The visible face is a parallelogram leaning like the BRAKE (PEDAL_SKEW), always drawn INSIDE the hit polygon, with a
## depth plate under it. `press` (0..1) pushes the face down onto the plate, so the pedal looks pressed in while the plate
## and the hit polygon stay where they are.
## Returns {"face","plate" (polygons), "face_rect","plate_rect" (rects before the lean), "radius","depth","skew"}.
static func gas_visual(gas_rect: Rect2, hit_shape: PackedVector2Array, press: float = 0.0) -> Dictionary:
    var hit_radius: float = _corner_radius(hit_shape)
    var radius: float = hit_radius*1.25
    var depth: float = gas_rect.size.y*0.055
    var travel: float = depth*0.6*clampf(press,0.0,1.0)
    # The smallest inset that keeps every visible point inside the hit polygon (the lean and the rounded corners need a little).
    var margin: float = maxf(1.0,hit_radius*0.12)
    var out: Dictionary = {}
    for _attempt in range(16):
        var face_h: float = gas_rect.size.y-depth-2.0*margin
        var lean: float = PEDAL_SKEW*face_h*0.5       # the lean moves the top right and the bottom left by this much
        var face_rect := Rect2(gas_rect.position.x+margin+lean,gas_rect.position.y+margin+travel,
            gas_rect.size.x-2.0*margin-2.0*lean,face_h)
        var plate_rect := Rect2(face_rect.position.x,gas_rect.position.y+margin+depth,face_rect.size.x,face_h)
        out = {"face":STYLE.shape(face_rect,radius,PEDAL_SKEW),"plate":STYLE.shape(plate_rect,radius,PEDAL_SKEW),
            "face_rect":face_rect,"plate_rect":plate_rect,"radius":radius,"depth":depth,"skew":PEDAL_SKEW}
        var inside: bool = true
        for label in ["face","plate"]:
            for p in (out[label] as PackedVector2Array):
                if not Geometry2D.is_point_in_polygon(p,hit_shape):
                    inside = false
                    break
            if not inside:
                break
        if inside:
            break
        margin *= 1.25
    return out

## Corner radius of a rounded-rectangle polygon built by STYLE.shape without lean: the top edge starts `radius` from the left.
static func _corner_radius(shape: PackedVector2Array) -> float:
    var box: Rect2 = _bounds(shape)
    var left: float = INF
    for p in shape:
        if p.y <= box.position.y+0.001:
            left = minf(left,p.x)
    return maxf(1.0,left-box.position.x)

## Face polygon of the (rectangular) brake pedal, for overlap checks.
static func brake_shape(brake_rect: Rect2) -> PackedVector2Array:
    return STYLE.shape(pedal_face(brake_rect,false),brake_rect.size.x*0.14,PEDAL_SKEW)

func release_all() -> void:
    contacts.clear()
    _recompute()

func _ui_scale() -> float:
    var s: Vector2 = get_viewport_rect().size
    if s.y > s.x:
        return clampf(s.x/700.0,1.0,2.2)
    return clampf(s.y/700.0,0.95,1.6)

func _draw() -> void:
    var geo: Dictionary = _layout()
    var u: float = _ui_scale()
    _drawn_drive = Vector4(steer, brake, handbrake, gas_press)
    _drawn_throttle = throttle
    _drawn_steering = active_joystick
    _drawn_accent = STYLE.PINK
    _drawn_safe = STYLE.safe_play_rect(get_viewport())
    _joystick(Vector2(geo["joystick_center"]),float(geo["joystick_radius"]),u)
    _handbrake(Rect2(geo["drift"]),handbrake > 0.0)
    _pedal(Rect2(geo["brake"]).intersection(_drawn_safe),"BRAKE",brake > 0.0)
    _pedal(Rect2(geo["gas"]),"GAS",throttle > 0.0,PackedVector2Array(geo["gas_shape"]))
    _button(Rect2(geo["pause"]),"pause",u)
    _button(Rect2(geo["camera"]),"camera",u)
    # PAUSE and FINISH have exclusive modal menus in their own CanvasLayers.

func _joystick(centre: Vector2, radius: float, u: float) -> void:
    draw_circle(centre, radius, Color(T.CARBON, 0.73), true, -1.0, true)
    draw_arc(centre, radius*0.985, 0, TAU, 72, T.MUTED, 2*u, true)
    var edge := T.ACTION if active_joystick else STYLE.PINK
    draw_arc(centre, radius*0.945, -0.13*PI, 0.66*PI, 28, edge, 2.5*u, true)
    var knob := centre + Vector2(steer * radius * 0.57, 0)
    var rk := radius * 0.36
    draw_circle(knob + Vector2(0, rk*0.08), rk*1.02, Color(0,0,0,0.55), true, -1.0, true)
    draw_circle(knob, rk, T.MUTED, true, -1.0, true)
    draw_circle(knob, rk*0.91, T.GRAPHITE, true, -1.0, true)
    draw_arc(knob, rk*0.83, PI, TAU, 32, Color(T.TEXT,0.5), 1.4*u, true)
    for k in range(-1, 2):
        var mid := knob + Vector2(0, k*rk*0.19)
        draw_line(mid - Vector2(rk*0.33,0), mid + Vector2(rk*0.33,0), T.MUTED, 1.5*u, true)

func _button(rect: Rect2, icon: String, u: float) -> void:
    _paint.panel(self, rect, u, T.BRAND_SOFT)
    var side := minf(rect.size.x, rect.size.y)*0.68
    Icons.draw(self, icon, Rect2(rect.get_center()-Vector2.ONE*side*0.5, Vector2.ONE*side), T.TEXT, u)

func _handbrake(rect: Rect2, pressed: bool) -> void:
    var u := _ui_scale()
    var w := rect.size.x
    var h := rect.size.y
    var at := rect.position
    var accent := T.ACTION if pressed else STYLE.PINK
    var pull := h*0.06 if pressed else 0.0
    # A fixed backing plate visually joins grip, cylinder and engraved base.
    var carrier := Rect2(at+Vector2(w*0.07,h*0.012),Vector2(w*0.86,h*0.974))
    _paint.panel(self,carrier,u,accent)
    var rail := Rect2(at+Vector2(w*0.16,h*0.105),Vector2(w*0.18,h*0.61))
    _metal_plate(rail,Color("#222633"),Color("#414553"),w*0.045,u)
    var legend := rail.position+Vector2(rail.size.x*0.50,rail.size.y*0.46)
    draw_set_transform(legend,-PI*0.5)
    Paint.label(self,Rect2(-h*0.122,-w*0.075,h*0.244,w*0.15),"HANDBRAKE",w*0.133,T.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
    draw_set_transform(Vector2.ZERO)
    for i in 3:
        var slot := rail.position+Vector2(rail.size.x*0.53,rail.size.y*(0.71+i*0.10))
        draw_line(slot,slot+Vector2(0,h*0.042),Color("#11131a"),w*0.042,true)
    var base := Rect2(at+Vector2(w*0.12,h*0.73),Vector2(w*0.76,h*0.22))
    _metal_plate(base,Color("#282d38"),Color("#747b89"),w*0.105,u)
    var grip := Rect2(at+Vector2(w*0.38,h*0.062+pull),Vector2(w*0.45,h*0.372))
    var top := Vector2(grip.get_center().x,grip.end.y-h*0.016)
    var pivot := at+Vector2(w*0.47,h*0.739)
    var normal := (pivot-top).normalized().orthogonal()*w*0.095
    # The narrow specular strip gives the piston a curved chrome surface.
    var bands := [-1.0,-0.64,-0.24,0.10,0.36,0.77,1.0]
    var metal := [Color("#262a35"),Color("#747e8d"),Color("#f0f2fa"),Color("#b5bfcc"),
        Color("#626c7c"),Color("#363a45"),Color("#8c94a1")]
    for i in metal.size()-1:
        var a: Vector2 = normal*bands[i]
        var b: Vector2 = normal*bands[i+1]
        draw_polygon(PackedVector2Array([top+a,top+b,pivot+b,pivot+a]),
            PackedColorArray([metal[i],metal[i+1],metal[i+1],metal[i]]))
    _metal_plate(Rect2(grip.position+Vector2(w*0.038,h*0.015),grip.size),Color("#0a0c11"),Color("#181b21"),w*0.10,u)
    _metal_plate(grip,Color("#20242e"),Color("#7a8290"),w*0.105,u)
    var ribs := 12
    for i in ribs:
        var y := grip.position.y+grip.size.y*(0.16+0.74*i/float(ribs-1))
        var a := Vector2(grip.position.x+w*0.050,y+h*0.003)
        var b := Vector2(grip.end.x-w*0.048,y-h*0.005)
        draw_line(a,b,Color("#0b0d14"),h*0.014,true)
        draw_line(a-Vector2(0,h*0.005),b-Vector2(0,h*0.005),Color("#6e7483"),maxf(u,h*0.0035),true)
    var cap := Rect2(grip.position-Vector2(w*0.012,h*0.014),Vector2(grip.size.x+w*0.024,h*0.053))
    _metal_plate(cap,accent if pressed else accent.darkened(0.42),accent.lightened(0.28),w*0.085,u)
    draw_line(cap.position+cap.size*Vector2(0.20,0.28),cap.position+cap.size*Vector2(0.75,0.28),Color(T.TEXT,0.72),1.5*u,true)
    # Fixed machined pivot and countersunk fasteners.
    draw_circle(pivot,w*0.116,Color("#151922"),true,-1,true)
    draw_arc(pivot,w*0.097,0,TAU,28,Color("#abb2c0"),maxf(u,w*0.021),true)
    draw_circle(pivot,w*0.043,accent,true,-1,true)
    for side in [-1,1]:
        var bolt := base.get_center()+base.size*Vector2(0.37*side,-0.28)
        draw_circle(bolt,w*0.038,Color("#c2c6d0"),true,-1,true)
        draw_line(bolt-Vector2.ONE*w*0.017,bolt+Vector2.ONE*w*0.017,T.CARBON,u,true)
    var logo_h := base.size.y*0.35
    var logo_size := Vector2(logo_h*NW_MASK.get_width()/NW_MASK.get_height(),logo_h)
    var logo := Rect2(base.get_center()+Vector2(0,base.size.y*0.075)-logo_size*0.5,logo_size)
    draw_texture_rect(NW_MASK,Rect2(logo.position+Vector2.ONE*u,logo.size),false,Color("#101119"))
    draw_texture_rect(NW_MASK,logo,false,Color("#8f97a8"))
    var edge := base.position+Vector2(base.size.x*0.28,base.size.y*0.89)
    draw_line(edge,edge+Vector2(base.size.x*0.44,0),Color(accent,0.83),1.5*u,true)

func _metal_plate(rect: Rect2, fill: Color, edge: Color, radius: float, u: float) -> void:
    _hardware.bg_color = fill
    _hardware.border_color = edge
    _hardware.set_corner_radius_all(maxi(1,roundi(radius)))
    _hardware.set_border_width_all(maxi(1,roundi(u)))
    draw_style_box(_hardware,rect)

func _pedal(rect: Rect2, label: String, pressed: bool, shape: PackedVector2Array = PackedVector2Array()) -> void:
    if not rect.has_area():
        return
    var u := _ui_scale()
    var gas := label == "GAS"
    var face: Rect2
    var points: PackedVector2Array
    var plate: PackedVector2Array
    if gas:
        var vis := gas_visual(rect, shape, gas_press)
        face = vis.face_rect
        points = vis.face
        plate = vis.plate
    else:
        face = pedal_face(rect, false, rect.size.y*0.025 if pressed else 0.0)
        var under := pedal_face(rect, false, rect.size.y*0.075)
        points = STYLE.shape(face, rect.size.x*0.14, PEDAL_SKEW)
        plate = STYLE.shape(under, rect.size.x*0.14, PEDAL_SKEW)
    draw_colored_polygon(plate, T.CARBON)
    var rim := plate.duplicate()
    rim.append(plate[0])
    draw_polyline(rim, T.ACTION if gas or pressed else T.MUTED, 1.6*u, true)
    var upper := Color("#773B14") if gas or pressed else Color("#484D5A")
    var middle := T.ACTION_FILL if gas or pressed else T.GRAPHITE
    var lower := Color("#41200D") if gas or pressed else T.PANEL
    var colours := PackedColorArray()
    for point in points:
        var t := clampf((point.y-face.position.y)/face.size.y, 0, 1)
        colours.append(upper.lerp(middle, t*2) if t < 0.5 else middle.lerp(lower, t*2-1))
    draw_polygon(points, colours)
    rim = points.duplicate()
    rim.append(points[0])
    draw_polyline(rim, T.ACTION_HOT if pressed else (T.ACTION if gas else T.MUTED), (2.6 if pressed else 1.6)*u, true)
    # Rubber tread and its machined upper edge follow the lean of the pedal.
    for k in 4:
        var rel := Vector2(0.5, 0.17+k*0.11)
        var c := STYLE.skew_point(face.position + face.size*rel, face, PEDAL_SKEW)
        var half := Vector2(face.size.x*0.30, 0)
        draw_line(c-half, c+half, T.CARBON, face.size.y*0.035, true)
        draw_line(c-half, c+half, Color(T.TEXT, 0.38), u, true)
    var caption := Rect2(face.position+face.size*Vector2(0.10,0.62),face.size*Vector2(0.78,0.26))
    Paint.label(self, caption, label, face.size.x*0.27, T.TEXT, HORIZONTAL_ALIGNMENT_CENTER)

static func _bounds(pts: PackedVector2Array) -> Rect2:
    var lo := Vector2(INF,INF)
    var hi := Vector2(-INF,-INF)
    for p in pts:
        lo = Vector2(minf(lo.x,p.x),minf(lo.y,p.y))
        hi = Vector2(maxf(hi.x,p.x),maxf(hi.y,p.y))
    return Rect2(lo,hi-lo)
