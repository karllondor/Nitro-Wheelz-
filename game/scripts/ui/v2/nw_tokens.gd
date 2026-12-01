extends RefCounted
## Native UI v2 foundation. Values are pinned to the owner-reviewed design
## commit 3bb0b2489510d9f46dc1ce192c193d48ff539cce (DESIGN_TOKENS.json).
## No game state or config writes.
const CARBON := Color("#10121B")
const PANEL := Color("#191C28")
const GRAPHITE := Color("#292D38")
const BRAND := Color("#8438F5")
const ACTION := Color("#FF8200")
const ACTION_FILL := Color("#63300C")
const REWARD := Color("#FFC542")
const TEXT := Color("#F8F9FC")
const MUTED := Color("#C0C6D2")
const DISABLED := Color("#9299AB")
const DANGER := Color("#E95555")
const BORDER := Color("#535968")
const CONTROL_EDGE := Color("#9299AB") # stronger contrast for interactive boundaries
const DEFAULT_FILL := Color("#222633")
const HOVER_FILL := Color("#353B4B")
const PRESSED_FILL := Color("#422109")
const DISABLED_FILL := Color("#191C25")
const DISABLED_EDGE := Color("#343846")
const DANGER_FILL := Color("#402129")
const TITLE_SIZE := 36
const SECTION_SIZE := 26
const DATA_SIZE := 24
const BUTTON_SIZE := 20
const BODY_SIZE := 16
const LABEL_SIZE := 14
const MIN_SECONDARY := 13
const SPACING := [4, 8, 12, 16, 24, 32, 48]
const CONTROL_RADIUS := 8
const PANEL_RADIUS := 12
const BORDER_WIDTH := 1
const FOCUS_WIDTH := 3
const DESKTOP_ROW := 40
const TOUCH_DP := 48
const TOUCH_GAP_DP := 8
const TRANSITION_SECONDS := 0.18
const DESIGN_COMMIT := "3bb0b2489510d9f46dc1ce192c193d48ff539cce"

static func luminance(c: Color) -> float:
    return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)

static func _linear(v: float) -> float:
    return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)

static func contrast(a: Color, b: Color) -> float:
    var x: float = luminance(a)
    var y: float = luminance(b)
    return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)
