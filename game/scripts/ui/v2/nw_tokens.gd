extends RefCounted
class_name NWTokens
## Nitro Wheelz UI/UX 2.0 "Underground Motorsport" design tokens (v0.1.65 Task 01).
## Source of truth: docs/design/ui-ux-v2/DESIGN_TOKENS.json (design branch 3bb0b24). One shared token set for every
## menu screen; the race HUD keeps its own NitroHudStyle metrics and the scoring palette keeps its fixed semantics.
##
## Units. The project stretches canvas items from a 1280 x 720 base with aspect "expand", so a landscape window always
## reports a viewport at least 1280 wide and 720 tall and a portrait phone reports a viewport exactly 1280 wide. Layout
## numbers below are DESIGN UNITS; layout() returns `u` = viewport units per design unit:
##   desktop (landscape window): design frame 1280 x 720, u = min(w / 1280, h / 720) (1.0 at every 16:9 size), grown on
##                               small windows so 1 design unit >= 0.84 real px (800 x 600) while a 1000-unit frame fits;
##   mobile  (portrait):        design frame 720 wide,    u = min(w / 720, h / 1280) (= w / 720 on every 9:16 .. 9:20
##                               phone; one design unit ~ 0.57 dp on a 411 dp-wide phone).
## The 3D render budget is independent: these numbers only size Controls.

# ---------------------------------------------------------------- colour
const CARBON := Color("#10121B")
const PANEL := Color("#191C28")
const GRAPHITE := Color("#292D38")
const BRAND := Color("#8438F5")
const BRAND_SOFT := Color("#A36CFF")
const ACTION := Color("#FF8200")
const ACTION_FILL := Color("#63300C")
const ACTION_HOT := Color("#FFA640")
const REWARD := Color("#FFC542")
const TEXT := Color("#F1F2F5")
const MUTED := Color("#C0C6D2")
const DISABLED := Color("#686D79")
const DANGER := Color("#E95555")
const SUCCESS := Color("#4FD18B")
const BORDER := Color("#535968")
## Interaction states (DESIGN_TOKENS.json "states").
const FACE := Color("#222633")
const EDGE := Color("#606879")
const DISABLED_FILL := Color("#1B1E27")
const DISABLED_EDGE := Color("#343846")
const SELECTION := REWARD
const FOCUS := SELECTION
const BUTTON_FOCUS := SELECTION
const SELECTED_TEXT := SELECTION
const PRESSED_TEXT := SELECTION
const BUTTON_OPACITY: float = 0.80
const SELECTED_EDGE := Color("#30170F")
const SELECTED_ACCENT := Color("#A85D32")

# ---------------------------------------------------------------- type (design units)
const TITLE: float = 36.0
const SECTION: float = 26.0
const DATA: float = 24.0
const BUTTON: float = 20.0
const BODY: float = 16.0
const LABEL: float = 14.0
const MIN_SECONDARY: float = 13.0

# ---------------------------------------------------------------- rhythm
const SPACE: Array[float] = [4.0, 8.0, 12.0, 16.0, 24.0, 32.0, 48.0]
const RADIUS_PANEL: float = 12.0
const RADIUS_CONTROL: float = 8.0
const BORDER_W: float = 1.0
const FOCUS_W: float = 3.0
## Angular cut of nav tiles and cards (StyleBoxFlat.skew, fraction of the height). Legacy: v0.1.65 owner polish
## replaced skewed StyleBoxFlat buttons (drawn outside their rect, clipped by scroll areas) with NWSlantBox.
const SKEW: float = 0.16
## Owner polish 2026-12-01 — stronger lean, drawn inside the rect (NWSlantBox): horizontal run per px of face height.
const LEAN: float = 0.11
const LEAN_NAV: float = 0.14
const LEAN_CARD: float = 0.14
## Upper bound of the lean run (design units) so tall tiles keep the angle without losing width.
const LEAN_MAX: float = 40.0
const LEAN_MAX_CARD: float = 22.0
## Space between a control's rect and its face (focus ring, edge, glow live here) and the restrained glow width.
const INSET: float = 4.0
const INSET_GLOW: float = 8.0
const GLOW: float = 7.0
const PRIMARY_TOP := Color("#844C27")
const PRIMARY_MID := Color("#513C2B")
const PRIMARY_BOTTOM := Color("#60351C")
const PRIMARY_HOVER_TOP := Color("#87421B")
const PRIMARY_HOVER_MID := Color("#783718")
const PRIMARY_HOVER_BOTTOM := Color("#60290F")
const PRIMARY_PRESSED_TOP := Color("#6A2E12")
const PRIMARY_PRESSED_MID := Color("#57240E")
const PRIMARY_PRESSED_BOTTOM := Color("#46200C")
const SELECTED_TOP := Color("#55463A")
const SELECTED_MID := Color("#513C2B")
const SELECTED_BOTTOM := Color("#392D27")
## Desktop rows 36-44 design units; mobile >= 48 dp. On a 411 dp-wide phone 48 dp = 84 design units of the 720 frame;
## every mobile hit target uses at least MOBILE_TARGET (88).
const DESKTOP_ROW: float = 44.0
const MOBILE_TARGET: float = 88.0
const MOBILE_GAP: float = 14.0
## Motion (ms): input feedback, panel transitions. Lightweight tweens of modulate / position only.
const INPUT_MS: float = 100.0
const TRANSITION_MS: float = 170.0

const FONT_BOLD = preload("res://assets/fonts/Exo2-ExtraBoldItalic.woff2")
const FONT_SEMI = preload("res://assets/fonts/Exo2-SemiBoldItalic.woff2")

## Tests and screenshot tools force a layout ("desktop" | "mobile"); the game never sets it.
static var mode_override: String = ""
## Tests / simulated phones: extra safe-area insets in DESIGN units (left, top, right, bottom), e.g. a 32 dp cutout and a
## 48 dp gesture bar. A negative x means "not simulated" (use the platform's real safe area).
static var simulated_insets: Vector4 = Vector4(-1.0, 0.0, 0.0, 0.0)

## The responsive layout of a viewport: mode, design unit, safe margins (viewport units) and helpers.
static func layout(vp: Viewport) -> Dictionary:
    var s: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
    var mode: String = mode_override
    if mode == "":
        mode = "mobile" if s.y > s.x * 1.05 else "desktop"
    # portrait: 720 design units across; never taller than a 9:16 frame allows (near-square windows / tablets)
    var u: float = minf(s.x / 720.0, s.y / 1280.0) if mode == "mobile" else minf(s.x / 1280.0, s.y / 720.0)
    if mode != "mobile":
        # small windows (800 x 600 shows 0.625 real px per unit): grow the unit so text stays readable (>= 0.84 real px
        # per design unit), as long as a 1000-unit wide frame still fits the window
        u = maxf(u, minf(0.84 / _stretch(vp), s.x / 1000.0))
    u = maxf(u, 0.5)
    var pad: float = (24.0 if mode == "mobile" else 32.0) * u
    var safe: Vector4 = _safe_insets(vp, u)
    return {
        "mode": mode,
        "mobile": mode == "mobile",
        "size": s,
        "u": u,
        # real screen pixels per viewport unit (sharp icon rasters)
        "z": _stretch(vp),
        "pad": pad,
        "safe": safe,
        "margin_l": safe.x + pad,
        "margin_t": safe.y + (16.0 * u if mode == "mobile" else 20.0 * u),
        "margin_r": safe.z + pad,
        "margin_b": safe.w + (20.0 * u if mode == "mobile" else 18.0 * u),
        "target": (MOBILE_TARGET if mode == "mobile" else DESKTOP_ROW) * u,
        "gap": (MOBILE_GAP if mode == "mobile" else 10.0) * u,
    }

static func _stretch(vp: Viewport) -> float:
    if vp == null:
        return 1.0
    var z: float = vp.get_final_transform().get_scale().x
    return z if z > 0.05 else 1.0

## Safe-area insets (viewport units). Real devices: DisplayServer safe area vs the window (cutouts, status / gesture
## bars); desktop: none. A simulated value (tests) wins.
static func _safe_insets(vp: Viewport, u: float) -> Vector4:
    if simulated_insets.x >= 0.0:
        return simulated_insets * u
    if vp == null or DisplayServer.get_name() == "headless" or not OS.has_feature("mobile"):
        return Vector4.ZERO
    # The OS can already exclude status/navigation bars from the game window.
    # Convert the display safe rectangle into this viewport before taking insets.
    var display_safe := Rect2(DisplayServer.get_display_safe_area())
    var window_rect := vp.get_visible_rect()
    if not display_safe.has_area():
        return Vector4.ZERO
    var usable := (vp.get_screen_transform().affine_inverse() * display_safe).intersection(window_rect)
    if not usable.has_area():
        return Vector4.ZERO
    return Vector4(usable.position.x - window_rect.position.x, usable.position.y - window_rect.position.y,
        window_rect.end.x - usable.end.x, window_rect.end.y - usable.end.y)

static func space(i: int, u: float) -> float:
    return SPACE[clampi(i, 0, SPACE.size() - 1)] * u

## Rounded thousands separator ("12,480").
static func group(value: int) -> String:
    var neg: bool = value < 0
    var digits: String = str(absi(value))
    var out: String = ""
    while digits.length() > 3:
        out = "," + digits.substr(digits.length() - 3) + out
        digits = digits.substr(0, digits.length() - 3)
    return ("-" if neg else "") + digits + out

## Relative luminance contrast ratio (WCAG 2.x) for token checks.
static func contrast(a: Color, b: Color) -> float:
    var la: float = _lum(a)
    var lb: float = _lum(b)
    return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

static func _lum(c: Color) -> float:
    var f := func(v: float) -> float:
        return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
    return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)
