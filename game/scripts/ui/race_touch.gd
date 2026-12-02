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
    var portrait := s.y > s.x
    var live_phone := portrait and size_override == Vector2.ZERO and STYLE.platform_profile() == "mobile"
    var hud := STYLE.live_metrics(get_viewport()) if live_phone else STYLE.metrics(s)
    var brake_rect := Rect2(s.x*0.515,s.y*0.846,s.x*0.160,s.y*0.132) if portrait \
        else Rect2(s.x*0.698,s.y*0.817,s.x*0.096,s.y*0.161)
    var old_gas := Rect2(s.x*0.788,s.y*0.788,s.x*0.158,s.y*0.190) if portrait \
        else Rect2(s.x*0.856,s.y*0.754,s.x*0.098,s.y*0.224)
    var face := pedal_face(old_gas,true)
    var left := brake_rect.end.x+brake_rect.size.x*0.12
    var gas := Rect2(left,face.position.y,face.end.x-left,face.size.y)
    var gas_shape := STYLE.shape(gas,old_gas.size.x*0.14,0.0)
    if portrait:
        if size_override != Vector2.ZERO:
            STYLE._portrait_instruments(hud,Rect2(Vector2.ZERO,s))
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
    var knob := centre + Vector2(steer * radius * 0.57, 0)
    var rk := radius * 0.36
    draw_circle(knob + Vector2(0, rk*0.08), rk*1.02, Color(0,0,0,0.55), true, -1.0, true)
    draw_circle(knob,rk,Color("#44404f") if active_joystick else Color("#353340"),true,-1,true)
    for k in range(-1, 2):
        var mid := knob + Vector2(0, k*rk*0.19)
        draw_line(mid - Vector2(rk*0.33,0), mid + Vector2(rk*0.33,0), T.MUTED, 1.5*u, true)

func _button(rect: Rect2, icon: String, u: float) -> void:
    _paint.panel(self, rect, u)
    var side := minf(rect.size.x, rect.size.y)*0.68
    Icons.draw(self, icon, Rect2(rect.get_center()-Vector2.ONE*side*0.5, Vector2.ONE*side), T.TEXT, u)

func _handbrake(rect: Rect2, pressed: bool) -> void:
    var u := _ui_scale()
    var w := rect.size.x
    var h := rect.size.y
    var at := rect.position
    var accent := T.ACTION if pressed else STYLE.PINK
    var pull := h*0.06 if pressed else 0.0
    # Chrome rod behind the fixed hydraulic housing. Its exposed lower end and
    # dark collar are visible below the box, as on a separate cylinder assembly.
    var pivot := at+Vector2(w*0.48,h*0.753)
    var rod_top := at+Vector2(w*0.52,h*0.78)
    var rod_end := at+Vector2(w*0.76,h*0.95)
    var side := (rod_end-rod_top).normalized().orthogonal()*w*0.084
    var stops := [-1.0,-0.68,-0.18,0.14,0.64,1.0]
    var steel := [Color("#343a47"),Color("#737e8a"),Color("#eef0f2"),Color("#bac4c9"),Color("#616b77"),Color("#333943")]
    for i in stops.size()-1:
        var a: Vector2 = side*stops[i]
        var b: Vector2 = side*stops[i+1]
        draw_polygon(PackedVector2Array([rod_top+a,rod_top+b,rod_end+b,rod_end+a]),
            PackedColorArray([steel[i],steel[i+1],steel[i+1],steel[i]]))
    draw_line(rod_end-side,rod_end+side,Color("#20242b"),w*0.056,true)
    # The perforated lever disappears into the back of the NW box. Its neck
    # moves with the rubber grip, while the lower pivot stays bolted in place.
    var neck := at+Vector2(w*0.61,h*0.34+pull)
    var elbow := at+Vector2(w*0.59,h*0.57+pull*0.4)
    var arm := PackedVector2Array([neck-Vector2(w*0.078,0),neck+Vector2(w*0.078,0),
        elbow+Vector2(w*0.082,0),pivot+Vector2(w*0.13,h*0.025),
        pivot-Vector2(w*0.11,h*0.034),elbow-Vector2(w*0.081,h*0.018)])
    draw_polygon(arm,PackedColorArray([Color("#535a65"),Color("#242932"),Color("#292d35"),
        Color("#181c22"),Color("#343b46"),Color("#6d7680")]))
    for i in 4:
        var bore := neck.lerp(elbow,(i+1)/5.0)
        draw_circle(bore,w*0.038,Color("#101219"),true,-1,true)
    var grip := Rect2(at+Vector2(w*0.439,h*0.056+pull),Vector2(w*0.36,h*0.33))
    var rubber := STYLE.shape(grip,w*0.114,0)
    var shades := PackedColorArray()
    for point in rubber:
        var x := (point.x-grip.position.x)/grip.size.x
        shades.append(Color("#53505a").lerp(Color("#171820"),x))
    draw_polygon(rubber,shades)
    for i in 12:
        var y := grip.position.y+grip.size.y*(0.16+i*0.061)
        var inset := grip.size.x*(0.105+absf(i-5.5)*0.008)
        var left := Vector2(grip.position.x+inset,y)
        var right := Vector2(grip.end.x-inset,y-h*0.006)
        draw_line(left,right,Color("#121319"),h*0.009,true)
        draw_line(left-Vector2(0,u),right-Vector2(0,u),Color("#585660"),u,true)
    # A narrow anodised crown, inset into the black tip.
    var cap := Rect2(grip.position+grip.size*Vector2(0.21,0.037),Vector2(grip.size.x*0.58,h*0.008))
    _round_part(cap,accent,cap.size.y*0.5)
    _round_part(Rect2(grip.position.x+w*0.058,grip.end.y-h*0.009,grip.size.x-w*0.116,h*0.020),Color("#292d34"),u*2)
    var base := Rect2(at+Vector2(w*0.15,h*0.693),Vector2(w*0.70,h*0.192))
    _round_part(base,Color("#14151c"),w*0.088)
    for bolt_x in [0.13,0.87]:
        var bolt := base.position+base.size*Vector2(bolt_x,0.19)
        draw_circle(bolt,w*0.034,Color("#8c929a"),true,-1,true)
        draw_line(bolt-Vector2.ONE*w*0.015,bolt+Vector2.ONE*w*0.015,T.CARBON,u,true)
    var logo_h := base.size.y*0.35
    var logo_size := Vector2(logo_h*NW_MASK.get_width()/NW_MASK.get_height(),logo_h)
    var logo := Rect2(base.get_center()+Vector2(0,base.size.y*0.06)-logo_size*0.5,logo_size)
    draw_texture_rect(NW_MASK,Rect2(logo.position+Vector2.ONE*u,logo.size),false,Color("#090a10"))
    draw_texture_rect(NW_MASK,logo,false,Color("#666875"))

func _round_part(rect: Rect2, colour: Color, radius: float) -> void:
    _hardware.bg_color = colour
    _hardware.set_corner_radius_all(maxi(1,roundi(radius)))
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
    draw_colored_polygon(plate,Color(T.CARBON,0.19))
    var upper := Color("#d57939") if gas or pressed else Color("#656372")
    var lower := Color("#6d381e") if gas or pressed else Color("#2c2d38")
    var colours := PackedColorArray()
    for point in points:
        var t := clampf((point.y-face.position.y)/face.size.y,0,1)
        colours.append(Color(upper.lerp(lower,t),0.75 if pressed else 0.52))
    draw_polygon(points,colours)
    # Different tread directions keep the pedals legible without captions.
    var count := 3 if gas else 5
    for k in count:
        var start := Vector2(0.34+k*0.17,0.18) if gas else Vector2(0.20,0.23+k*0.13)
        var end := start+Vector2(-0.10,0.64) if gas else start+Vector2(0.60,-0.045)
        var a := STYLE.skew_point(face.position+face.size*start,face,PEDAL_SKEW)
        var b := STYLE.skew_point(face.position+face.size*end,face,PEDAL_SKEW)
        draw_line(a,b,Color(T.CARBON,0.55),maxf(u,face.size.x*0.067),true)

static func _bounds(pts: PackedVector2Array) -> Rect2:
    var lo := Vector2(INF,INF)
    var hi := Vector2(-INF,-INF)
    for p in pts:
        lo = Vector2(minf(lo.x,p.x),minf(lo.y,p.y))
        hi = Vector2(maxf(hi.x,p.x),maxf(hi.y,p.y))
    return Rect2(lo,hi-lo)
