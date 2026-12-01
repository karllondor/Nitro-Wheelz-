extends RefCounted
## Responsive design-unit conversion. Pure metrics_for() is used by tests.
## Physical dp is an estimate from display density, not a hardware QA verdict.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const LEGACY = preload("res://scripts/ui/hud_style.gd")

static func profile() -> String:
    if OS.has_feature("mobile"):
        return "mobile"
    if OS.has_feature("web"):
        if OS.has_feature("web_android") or OS.has_feature("web_ios"):
            return "mobile"
        return "web"
    return "mobile" if DisplayServer.is_touchscreen_available() else "pc"

## Safe rectangle and window bounds must be in the same display-pixel coordinate system.
## Return left/top/right/bottom in viewport units. Bad/empty data never yields negative insets.
static func safe_insets(view: Vector2, window: Rect2, safe: Rect2) -> Vector4:
    if view.x <= 0.0 or view.y <= 0.0 or window.size.x <= 0.0 or window.size.y <= 0.0:
        return Vector4.ZERO
    if safe.size.x <= 0.0 or safe.size.y <= 0.0 or not window.intersects(safe):
        return Vector4.ZERO
    var usable: Rect2 = window.intersection(safe)
    var factor: Vector2 = view / window.size
    return Vector4((usable.position.x-window.position.x)*factor.x,
        (usable.position.y-window.position.y)*factor.y,
        (window.end.x-usable.end.x)*factor.x, (window.end.y-usable.end.y)*factor.y)

static func metrics_for(view: Vector2, pixels: Vector2, platform: String, dpi: float = 160.0,
        insets: Vector4 = Vector4.ZERO, user_scale: float = 1.0) -> Dictionary:
    var v: Vector2 = Vector2(maxf(view.x,1.0),maxf(view.y,1.0))
    var p: Vector2 = pixels if pixels.x > 0.0 and pixels.y > 0.0 else v
    # Project canvas_items/expand uses a uniform stretch. Use its conservative
    # factor so a control is never smaller than the estimated target in either axis.
    var stretch: float = maxf(0.05,minf(p.x/v.x,p.y/v.y))
    var touch: bool = platform == "mobile"
    var density: float = clampf(dpi/160.0,0.75,4.0) if dpi > 0.0 else 1.0
    var zoom: float = clampf(user_scale,0.8,1.2)
    var unit: float = (density if touch else maxf(0.9,LEGACY.desktop_unit(p)))*zoom/stretch
    var row: float = maxf(T.TOUCH_DP*density/stretch,T.TOUCH_DP*unit) if touch else T.DESKTOP_ROW*unit
    var gap: float = maxf(T.TOUCH_GAP_DP*density/stretch,8.0*unit) if touch else 8.0*unit
    var pad: float = 24.0*unit if touch else 16.0*unit
    var edge := Vector4(maxf(0.0,insets.x)+pad,maxf(0.0,insets.y)+pad,
        maxf(0.0,insets.z)+pad,maxf(0.0,insets.w)+pad)
    # Keep a usable fallback for extreme narrow windows; real OS insets are
    # not reduced, only optional decorative padding.
    if edge.x+edge.z > v.x*0.35 or edge.y+edge.w > v.y*0.35:
        pad = 8.0*unit
        edge = Vector4(maxf(0.0,insets.x)+pad,maxf(0.0,insets.y)+pad,
            maxf(0.0,insets.z)+pad,maxf(0.0,insets.w)+pad)
    var width: float = maxf(0.0,v.x-edge.x-edge.z)
    return {"profile":platform,"touch":touch,"unit":unit,"row":ceilf(row),
        "gap":ceilf(gap),"edge":edge,"stretch":stretch,"density_estimate":density,
        "columns":2 if width >= 760.0*unit else 1,"usable_width":width,
        "viewport":v,"window_pixels":p}

static func current(control: Control, override: String = "", user_scale: float = 1.0) -> Dictionary:
    var v: Vector2 = control.get_viewport_rect().size
    var p: Vector2 = Vector2(control.get_window().size)
    var platform: String = profile() if override.is_empty() else override
    var dpi: float = 160.0
    var insets := Vector4.ZERO
    if platform == "mobile" and OS.has_feature("mobile") and not OS.has_feature("web"):
        dpi = float(DisplayServer.screen_get_dpi())
        var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
        var window := Rect2(Vector2(control.get_window().position),p)
        insets = safe_insets(v,window,safe)
    return metrics_for(v,p,platform,dpi,insets,user_scale)
