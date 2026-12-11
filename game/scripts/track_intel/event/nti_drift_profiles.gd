extends RefCounted
class_name NitroDriftProfiles
## NITRO TRACK INTELLIGENCE 1.0 · Phase B (#159): the three driving STYLE envelopes of the master
## specification, independent from the event type (3 modes × 3 profiles). They are PROPOSED initial
## envelopes: not measured capability, not a calibrated vehicle limit and never an automatic
## acceptance. Phase B uses them only for structural comparison with the judged targets (lateral
## band and edge clearance) and for display. Pace (% of a vehicle limit) needs the Phase C vehicle
## calibration: it is shown as NOT AVAILABLE, never converted into a speed.

const STATUS := "PROPOSED · not validated"

const PROFILES := {
    "SAFE": {"label": "SAFE", "bands": [3, 2, 4], "bands_text": "Z3 ± Z2/Z4", "angle_deg": [12.0, 22.0],
        "pace_pct": [65, 75], "clearance_m": [1.5, 2.5]},
    "CONTENT": {"label": "CONTENT", "bands": [2, 4, 1, 5], "bands_text": "Z2/Z4, occasional Z1/Z5", "angle_deg": [25.0, 38.0],
        "pace_pct": [75, 88], "clearance_m": [0.6, 1.2]},
    "PRO": {"label": "PRO", "bands": [1, 5], "bands_text": "Z1/Z5 at clipping windows", "angle_deg": [32.0, 45.0],
        "pace_pct": [88, 98], "clearance_m": [0.25, 0.6]},
}
const ORDER: Array[String] = ["SAFE", "CONTENT", "PRO"]

static func get_profile(name_: String) -> Dictionary:
    return PROFILES.get(name_, PROFILES.SAFE)

## One-line description for the LAB panel (all values marked proposed).
static func describe(name_: String) -> String:
    var p := get_profile(name_)
    return "%s (%s): bands %s · angle %d–%d° · edge clearance %.2f–%.2f m · pace %d–%d %% of a vehicle limit = NOT AVAILABLE (Phase C)" % [
        p.label, STATUS, p.bands_text, int(p.angle_deg[0]), int(p.angle_deg[1]),
        float(p.clearance_m[0]), float(p.clearance_m[1]), int(p.pace_pct[0]), int(p.pace_pct[1])]
