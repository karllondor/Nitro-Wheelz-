extends CanvasLayer
class_name NitroBusy
## v0.1.27 loading / processing overlay (owner: long operations looked like
## the app froze). Dims the screen, blocks touches, shows a title
## ("GENERATING TERRAIN…", "LOADING TRACK…") with eight spinning dots and a
## chequered-flag progress strip. The long jobs themselves run in slices
## (NitroSteps.run_sliced), so the animation keeps moving while they work.
## compact = a small pill at the top instead of a full dim (quick terrain
## updates after a stroke), still blocking input.
## poster = the game's LOADING SCREEN (owner request 2026-11-22): the NITRO
## WHEELZ key art fills the screen (fitted by height, never stretched) and the
## spinner / title / chequered progress strip sit in a slim bar at the bottom.
const STYLE = preload("res://scripts/ui/hud_style.gd")
## v0.1.65 UI/UX 2.0 (sprint-01 loading concept): shared tokens; NO permanent bar — an indeterminate spinner unless a
## caller reports REAL progress (set_progress >= 0). Landscape windows show the selected car's hero render (its in-game
## model) with the original logo; portrait phones use the same car and reflective floor. Same API and lifecycle.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const PORTRAIT = preload("res://scripts/ui/v2/creative/loading_portrait.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const LOGO = preload("res://assets/brand/nitro_wheelz_logo.svg")
const POSTER_PATH: String = "res://assets/brand/loading_screen.jpg"
const POSTER_BG: Color = Color(0.039,0.008,0.075)   # the art's own edge colour

const PARK_HANDOFF := "Park loading handoff"
var render_custom_portrait := true

static func dots(elapsed_ms: int) -> String:
    return ".".repeat(1 + (elapsed_ms / 400) % 3)

var title: String = "PROCESSING"
var detail: String = ""
var progress: float = -1.0          # < 0 = unknown (moving chequers)
var compact: bool = false
var poster: bool = false
var _poster_tex: Texture2D = null
var _view: Control
var _t0: int = 0
var _car_box := Rect2()
var _floor_plate := false
var _hero_tex: Texture2D = null

static func open(parent: Node, text: String, small: bool = false, with_poster: bool = false,
        with_custom_capture: bool = true) -> NitroBusy:
    var b: NitroBusy = load("res://scripts/ui/busy_overlay.gd").new()
    b.title = text
    b.render_custom_portrait = with_custom_capture
    b.compact = small
    b.poster = with_poster and not small
    b.layer = 90
    b.name = "Busy overlay"
    parent.add_child(b)
    return b

## Where the key art is drawn: always fitted by HEIGHT and centred, so nothing
## is stretched and the logo at the top is never cropped. Narrow phones lose a
## little off the sides (the art keeps its subject in the middle 60 %), wide
## screens get dark bars of the art's own edge colour.
static func poster_rect(screen: Vector2, art: Vector2) -> Rect2:
    var k: float = screen.y/maxf(art.y,1.0)
    var size: Vector2 = art*k
    return Rect2((screen-size)*0.5,size)

func _ready() -> void:
    _t0 = Time.get_ticks_msec()
    if poster:
        var car := CARS.selected()
        _car_box = NWData.car_box(car)
        var key := PORTRAIT.identity(car)
        var factory := PORTRAIT.factory_plate(car)
        if factory != "" and ResourceLoader.exists(factory):
            _hero_tex = load(factory)
            _floor_plate = true
        elif PORTRAIT.matches(car, key):
            var still := Image.load_from_file(PORTRAIT.path(car))
            if still != null and not still.is_empty():
                _hero_tex = ImageTexture.create_from_image(still)
                _floor_plate = true
        if render_custom_portrait and not key.is_empty() and _hero_tex == null and DisplayServer.get_name() != "headless":
            # Old saves can predate the Garage still. Render once without holding the loading job open.
            RenderingServer.frame_post_draw.connect(_request_custom_still, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
        var hero_path: String = "res://assets/ui/v2/hero/car_%s.png" % car
        if _hero_tex == null and ResourceLoader.exists(hero_path):
            _hero_tex = load(hero_path) as Texture2D
        if _hero_tex == null:
            if ResourceLoader.exists(POSTER_PATH):
                _poster_tex = load(POSTER_PATH) as Texture2D
            poster = _poster_tex != null
    _view = Control.new()
    _view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    # v0.1.32: the compact pill (quick terrain updates) lets touches through
    # so the map can still be moved / zoomed; the full card blocks input.
    _view.mouse_filter = Control.MOUSE_FILTER_IGNORE if compact else Control.MOUSE_FILTER_STOP
    _view.draw.connect(_draw_view)
    add_child(_view)

func _request_custom_still() -> void:
    if is_queued_for_deletion():
        return
    var studio = load("res://scripts/ui/garage.gd").new()
    studio.loading_portrait_only = true
    studio.portrait_ready.connect(_use_custom_still, CONNECT_ONE_SHOT)
    add_child(studio)

func _use_custom_still(still: Image) -> void:
    _hero_tex = ImageTexture.create_from_image(still)
    _floor_plate = true

func set_progress(f: float) -> void:
    progress = clampf(f,0.0,1.0)
    if _view != null:
        _view.queue_redraw()

func set_text(t: String, d: String = "") -> void:
    title = t
    detail = d
    if _view != null:
        _view.queue_redraw()

func close() -> void:
    queue_free()

func _process(_delta: float) -> void:
    if _view != null:
        _view.queue_redraw()

func _draw_view() -> void:
    var s: Vector2 = _view.size
    var u: float = clampf(s.x/720.0,0.6,2.0)
    var t: float = float(Time.get_ticks_msec()-_t0)/1000.0
    var box: Rect2
    if poster:
        _draw_poster(s,u,t)
        return
    if compact:
        box = Rect2(Vector2(s.x*0.5-230.0*u,s.y*0.13),Vector2(460.0*u,74.0*u))
    else:
        _view.draw_rect(Rect2(Vector2.ZERO,s),Color(0.0,0.0,0.02,0.58))
        box = Rect2(Vector2(s.x*0.5-280.0*u,s.y*0.5-130.0*u),Vector2(560.0*u,260.0*u))
    _panel(box,u)
    # Indeterminate arc spinner (one turn per second): no fake progress.
    var c: Vector2 = box.position+Vector2(56.0*u,box.size.y*0.5) if compact else box.position+Vector2(box.size.x*0.5,78.0*u)
    _spinner(c,(17.0 if compact else 30.0)*u,u,t)
    var font: Font = STYLE.BOLD
    var fs: int = int((24.0 if compact else 30.0)*u)
    var label := title+dots(Time.get_ticks_msec()-_t0)
    if compact:
        _view.draw_string(font,box.position+Vector2(96.0*u,box.size.y*0.5+fs*0.36),label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,STYLE.WHITE)
        return
    var tw: float = font.get_string_size(title+"...",HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
    _view.draw_string(font,Vector2(box.position.x+(box.size.x-tw)*0.5,box.position.y+152.0*u),label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,STYLE.WHITE)
    if detail != "":
        var ds: int = int(17.0*u)
        var dw: float = STYLE.SEMI.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,ds).x
        _view.draw_string(STYLE.SEMI,Vector2(box.position.x+(box.size.x-dw)*0.5,box.position.y+182.0*u),detail,HORIZONTAL_ALIGNMENT_LEFT,-1,ds,STYLE.MUTED)
    # A determinate bar only for REAL progress reported by the caller.
    if progress >= 0.0:
        _draw_strip(Rect2(box.position+Vector2(36.0*u,box.size.y-50.0*u),Vector2(box.size.x-72.0*u,10.0*u)),u,t)

## The key art as the loading screen: art fitted by height on the art's own
## edge colour, a dark scrim at the bottom, then a slim bar with the spinner,
## the title / detail and the chequered strip.
func _draw_poster(s: Vector2, u: float, t: float) -> void:
    # Size the bar by the art's width (not the screen's): a wide window must not
    # get a bar bigger than the poster.
    u = clampf(minf(s.x,s.y*0.5625)/720.0,0.5,2.0)
    if _hero_tex != null:
        _draw_vehicle(s,t)
        return
    _view.draw_rect(Rect2(Vector2.ZERO,s),POSTER_BG)
    _view.draw_texture_rect(_poster_tex,poster_rect(s,_poster_tex.get_size()),false)
    # Scrim: the bottom quarter fades to near black so the bar always reads.
    var scrim_h: float = s.y*0.26
    var steps: int = 26
    for k in range(steps):
        var y0: float = s.y-scrim_h+scrim_h*float(k)/float(steps)
        var a: float = pow(float(k+1)/float(steps),1.6)*0.82
        _view.draw_rect(Rect2(0.0,y0,s.x,scrim_h/float(steps)+1.0),Color(0.01,0.0,0.03,a))
    var bw: float = minf(s.x-40.0*u,560.0*u)
    var bh: float = 104.0*u
    var box := Rect2(Vector2((s.x-bw)*0.5,s.y-bh-maxf(s.y*0.035,24.0*u)),Vector2(bw,bh))
    _status(box,u,t)

## Vehicle loading (sprint-01 pc-loading concept): carbon + brand glow, the selected car's hero render, the original
## logo, and a small status pill bottom-left. Static art, one texture, no shader.
func _draw_vehicle(s: Vector2, t: float) -> void:
    var portrait := s.y > s.x
    var u: float = s.x / 720.0 if portrait else minf(s.x/1280.0,s.y/720.0)
    _view.draw_rect(Rect2(Vector2.ZERO,s),T.CARBON)
    var glow: Texture2D = load("res://scripts/ui/v2/nw_backdrop.gd").glow_texture()
    var gr := Vector2(s.x*0.42,s.y*0.62)
    _view.draw_texture_rect(glow,Rect2(Vector2(s.x*0.60,s.y*0.50)-gr,gr*2.0),false,Color(1,1,1,0.8))
    var center := Vector2(0.5 if portrait else 0.60, 0.55 if portrait else 0.60) * s
    var stage := Rect2(0, s.y*0.23, s.x, s.y*0.48)
    if _floor_plate:
        var extent := _hero_tex.get_size()
        extent *= minf(s.x*(0.90 if portrait else 0.70)/extent.x, stage.size.y/extent.y)
        var body := Rect2(center - Vector2(extent.x*0.5, extent.y*0.55), extent)
        _view.draw_texture_rect(_hero_tex, body, false)
    else:
        var framing := NWBackdrop.hero_rect(_car_box, center, s.x*(0.90 if portrait else 0.68), stage)
        _view.draw_texture_rect(_hero_tex, framing, false)
    var lw: float = (340.0 if portrait else 420.0)*u
    var lh: float = lw*LOGO.get_height()/LOGO.get_width()
    _view.draw_texture_rect(LOGO,Rect2(Vector2((s.x-lw)*0.5 if portrait else 64*u, s.y*0.12 if portrait else 64*u),Vector2(lw,lh)),false)
    var box := Rect2(Vector2((s.x-520*u)*0.5 if portrait else 64*u, s.y-150*u),Vector2(520*u,92*u))
    _status(box,u,t)

## The status pill: spinner, title (animated dots), detail, real progress only.
func _status(box: Rect2, u: float, t: float) -> void:
    _panel(box,u)
    _spinner(box.position+Vector2(46.0*u,box.size.y*0.5),15.0*u,u,t)
    var font: Font = STYLE.BOLD
    var fs: int = int(26.0*u)
    var label := title+dots(Time.get_ticks_msec()-_t0)
    var tx: float = box.position.x+88.0*u
    var ty: float = box.position.y+box.size.y*0.5+(fs*0.12 if detail != "" else fs*0.36)
    _view.draw_string(font,Vector2(tx,ty),label,HORIZONTAL_ALIGNMENT_LEFT,box.size.x-110.0*u,fs,T.TEXT)
    if detail != "":
        var ds: int = int(15.0*u)
        _view.draw_string(STYLE.SEMI,Vector2(tx,ty+ds*1.5),detail,HORIZONTAL_ALIGNMENT_LEFT,box.size.x-110.0*u,ds,T.MUTED)
    if progress >= 0.0:
        _draw_strip(Rect2(box.position+Vector2(28.0*u,box.size.y-14.0*u),Vector2(box.size.x-56.0*u,6.0*u)),u,t)

func _panel(box: Rect2, u: float) -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(T.PANEL,0.94)
    sb.border_color = Color(T.BORDER,0.85)
    sb.set_border_width_all(maxi(1,roundi(1.5*u)))
    sb.border_width_left = maxi(3,roundi(5.0*u))
    sb.border_color = Color(T.BORDER,0.85)
    sb.set_corner_radius_all(roundi(10.0*u))
    _view.draw_style_box(sb,box)
    _view.draw_rect(Rect2(box.position,Vector2(maxf(3.0,5.0*u),box.size.y)),T.ACTION)

## Orange arc chasing round a faint ring (one turn per second).
func _spinner(c: Vector2, r: float, u: float, t: float) -> void:
    _view.draw_arc(c,r,0.0,TAU,32,Color(T.MUTED,0.18),maxf(2.0,3.0*u),true)
    var a0: float = fposmod(t*TAU,TAU)
    _view.draw_arc(c,r,a0,a0+TAU*0.28,16,T.ACTION,maxf(2.0,4.0*u),true)

func _draw_strip(strip: Rect2, u: float, t: float) -> void:
    # REAL progress only (callers that know it); never a permanent or fake bar.
    _view.draw_rect(strip,Color(T.GRAPHITE,0.9))
    _view.draw_rect(Rect2(strip.position,Vector2(strip.size.x*clampf(progress,0.0,1.0),strip.size.y)),T.ACTION)
