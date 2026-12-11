extends RefCounted
class_name NitroProProfiles
## NITRO PRO DRIVER LAB (#157): the three profiles of ONE shared controller. Profiles are
## parameter/strategy tables only; planning, state estimation, vehicle adaptation, input
## contract, safety and recovery are shared. Version this table with every tuning change.

const VERSION := "pd-profiles-1.1"
const SAFE := "SAFE"
const PRO := "PRO"
const CONTENT := "CONTENT"
const ORDER: Array[String] = [SAFE, PRO, CONTENT]
const DEFAULT := PRO
const LABELS := {SAFE: "SAFE DRIVER", PRO: "PRO DRIFTER", CONTENT: "CONTENT DRIVER"}

## clearance_m: wanted gap between the body footprint and a hard boundary (wall/rail/container).
## paint_margin_m: wanted gap to the painted edge where the course has one (Cargo).
## beta_*: drift angle reference (deg) on driftable corners; 0 = grip driving.
## a_lat_scale / a_brake_scale / a_drive_scale: fraction of the car's identified capability.
## entry_s / exit_s: seconds of drift build-up before the corner and of release after it.
## link_s: corners closer than this (seconds at the planned speed) are linked into one drift.
## steer_rate / gas_rate: hand speed limits (units/s) - smooth, human-like inputs.
## line_pull: strength of the outside-inside-outside drift line (0 = pure minimum curvature line);
## clip_in / zone_out: fraction of the usable corridor used at the inside clip / the outside zones.
## drift_turn_deg: smallest real heading change driven as a drift corner.
## beta_extra: degrees above the car's identified natural steady drift angle (capped by beta_base).
##   1.1: PRO 6 -> 2. A deeper planned angle also raises the planned speed (a(beta)); the cars
##   could not hold that pair, ran slow, shed angle and ran wide (docs/dev/pro_driver/TUNING.md).
const TABLE := {
    SAFE: {"drift": false, "clearance_m": 1.25, "paint_margin_m": 0.45, "beta_base": 0.0, "beta_max": 0.0,
        "beta_abort": 32.0, "a_lat_scale": 0.72, "a_brake_scale": 0.55, "a_drive_scale": 0.75, "v_cap_mps": 38.0,
        "entry_s": 0.0, "exit_s": 0.0, "link_s": 0.0, "steer_rate": 3.2, "gas_rate": 3.5,
        "w_lat": 2.0, "w_beta": 0.0, "w_speed": 1.0, "w_clear": 60.0, "w_prog": 1.2, "min_drift_kmh": 999.0,
        "line_pull": 0.0, "clip_in": 0.0, "zone_out": 0.0, "drift_turn_deg": 999.0, "beta_extra": 0.0},
    PRO: {"drift": true, "clearance_m": 0.9, "paint_margin_m": 0.25, "beta_base": 34.0, "beta_max": 46.0,
        "beta_abort": 68.0, "a_lat_scale": 0.92, "a_brake_scale": 0.80, "a_drive_scale": 1.0, "v_cap_mps": 52.0,
        "entry_s": 0.45, "exit_s": 0.55, "link_s": 1.1, "steer_rate": 5.5, "gas_rate": 7.0,
        "w_lat": 0.6, "w_beta": 2.5, "w_speed": 0.8, "w_clear": 110.0, "w_prog": 1.6, "min_drift_kmh": 30.0,
        "line_pull": 0.004, "clip_in": 0.7, "zone_out": 0.75, "drift_turn_deg": 20.0, "beta_extra": 2.0},
    CONTENT: {"drift": true, "clearance_m": 0.6, "paint_margin_m": 0.3, "beta_base": 40.0, "beta_max": 52.0,
        "beta_abort": 70.0, "a_lat_scale": 0.88, "a_brake_scale": 0.75, "a_drive_scale": 1.0, "v_cap_mps": 48.0,
        "entry_s": 0.65, "exit_s": 0.85, "link_s": 1.5, "steer_rate": 4.6, "gas_rate": 6.0,
        "w_lat": 0.5, "w_beta": 3.0, "w_speed": 0.6, "w_clear": 50.0, "w_prog": 1.3, "min_drift_kmh": 28.0,
        "line_pull": 0.005, "clip_in": 0.65, "zone_out": 0.8, "drift_turn_deg": 18.0, "beta_extra": 10.0},
}

static func valid(id: String) -> String:
    return id if TABLE.has(id) else DEFAULT

static func get_profile(id: String) -> Dictionary:
    var p: Dictionary = (TABLE[valid(id)] as Dictionary).duplicate()
    p["id"] = valid(id)
    p["label"] = LABELS[valid(id)]
    p["version"] = VERSION
    return p
