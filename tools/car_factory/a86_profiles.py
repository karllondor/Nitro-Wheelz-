"""Issue #109: writes game/cars/a86_kitsune.json and a86_kaiju.json from the owner's tuning table and the built
GLB measurements (docs/car_factory/a86/<id>_build.json). Run from anywhere: python3 tools/car_factory/a86_profiles.py
model.glb = the race body; model.glb_showroom = the garage (HQ) body, which glb_car.gd loads for a showroom car
(see NitroGlbCar.showroom_hq_allowed for the quality rule)."""
import json, math, os
REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
def ps(nm, rpm): return nm * rpm * 2 * math.pi / 60 / 735.49875
def peak(tt): return max((ps(n, r), r, n) for r, n in tt)
def build(cfg):
    b = json.load(open(os.path.join(REPO, "docs/car_factory/a86/%s_build.json" % cfg["id"])))
    d = b["dimensions"]
    p_ps, p_rpm, _ = peak(cfg["torque_table"])
    pw = cfg["power_ps"] / (cfg["mass_kg"] / 1000)
    gear = [round(cfg["top6_kmh_shift"] / r, 1) for r in cfg["ratios"]]
    prof = {
        "id": cfg["id"], "name": cfg["name"], "role": cfg["role"], "spec": cfg["spec"],
        "provenance": {
            "confirmed": [
                "Owner tuning table (issue #109, docs/dev/tasks/A86_WORKSHOP_MASTER.md): " + cfg["owner_table"],
                "Body: the owner's AI concept (A86_WORKSHOP_INPUTS/%s, sha256 %s...) rebuilt by tools/car_factory/blender/import_ai_car.py --recipe tools/car_factory/data/%s.json; dimensions measured on the built GLB (docs/car_factory/a86/%s_build.json): length %.3f m, width %.3f m, height %.3f m, wheelbase %.3f m, track F %.3f / R %.3f m."
                % (cfg["src"], cfg["sha"][:12], cfg["id"], cfg["id"], d["length_m"], d["width_overall_m"], d["height_m"], d["wheelbase_m"], d["track_front_m"], d["track_rear_m"]),
            ],
            "estimates": [
                "Gear ratios %s (a close-ratio 6-speed sequential; the game shifts) and the final drive: NOT given by the owner; chosen so that 6th reaches %d km/h at the %d rpm limiter on the rear tyre." % (cfg["ratios"], cfg["top6_kmh_limit"], cfg["limit_rpm"]),
                "Cd*A %.2f m2 (body + rear wing), efficiency 0.85, rolling 0.012: game estimates." % cfg["cda"],
            ],
            "missing": ["Real gear ratios / final drive, a dyno sheet, a weighed mass, aero data."],
        },
        "performance": {
            "power_ps": cfg["power_ps"], "mass_kg": cfg["mass_kg"], "power_to_weight_ps_per_t": round(pw, 1),
            "torque_nm": max(n for _, n in cfg["torque_table"]),
            "torque_table_peak_ps": round(p_ps, 1), "torque_table_peak_rpm": p_rpm,
            "check": "PS = Nm x rpm x 2 pi / 60 / 735.49875: the table's peak %.1f PS at %d rpm matches the stated %d PS (%+.2f %%)." % (p_ps, p_rpm, cfg["power_ps"], (p_ps / cfg["power_ps"] - 1) * 100),
            "reference": "The v0.1.36 power-to-weight law anchored on the red Lada (201 PS/t = 3.29 s / 127.8 km/h): 0-100 km/h = 3.29 s x 201 / %.1f = %.2f s and top %.1f km/h in the arcade tune; ARCADE_PLUS lifts the top to %d km/h." % (pw, 3.29 * (231 / 1.15) / pw, 127.8 * (pw / (231 / 1.15)) ** (1 / 3), cfg["plus_top"]),
        },
        "handling": cfg["handling"],
        "handling_notes": cfg["handling_notes"],
        "engine": cfg["engine"] | {"gear_top_kmh": gear},
        "engine_notes": cfg["engine_notes"],
        "model": {
            "glb": "res://assets/cars/a86/%s.glb" % cfg["id"],
            "glb_showroom": "res://assets/cars/a86/%s_hq.glb" % cfg["id"],
            "wheel_radius_m": b["hubs"]["front"]["z"],
            "wheel_radius_front_m": b["hubs"]["front"]["z"], "wheel_radius_rear_m": b["hubs"]["rear"]["z"],
            "wheel_fitment": {"front": cfg["fit"][0], "rear": cfg["fit"][1]},
            "camber_deg": cfg["camber"], "camber_note": "Visual, from the concept renders; cosmetic only, no physics.",
            "shadow_size_m": [round(d["width_overall_m"] + 0.55, 2), round(d["length_m"] + 0.9, 2)],
            "lamps": cfg["lamps"],
        } | ({"popups": cfg["popups"]} if "popups" in cfg else {}),
        "cosmetics": cfg["cosmetics"],
        "presentation": {"garage_framing": "auto"},
        "arcade_plus": {"top_kmh": cfg["plus_top"], "status": "PROPOSED target, not owner-approved",
                        "basis": "The REAL_POWER_TEST top rounded down to 5 km/h: 6th gear at the %d rpm limiter (%d km/h, estimated ratios); the power / drag limit is higher, so gearing sets the top." % (cfg["limit_rpm"], cfg["top6_kmh_limit"])},
        "real_power": {"power_ps": cfg["power_ps"], "mass_kg": cfg["mass_kg"], "cda": cfg["cda"], "efficiency": 0.85, "crr": 0.012,
                       "launch_accel": cfg["launch"], "torque_table": cfg["torque_table"],
                       "provenance": {"confirmed": ["Torque table, power, mass and limiter: the owner's tuning table (issue #109)."],
                                      "estimates": ["Gear table, Cd*A, efficiency, rolling and launch traction: game estimates (see the profile provenance)."],
                                      "missing": ["Boost build-up is not modelled by real_power.gd (steady-state curve)."]}},
    }
    return prof

ratios = [2.92, 2.11, 1.67, 1.38, 1.17, 1.00]
kitsune = {
    "id": "a86_kitsune", "name": "KITSUNE", "src": "kitsune_source.glb", "sha": "747b36e6c76b75b28853945e7bac2e60e626217b60ffde1b0c69355a6bbc35ae",
    "role": "A86 KITSUNE (issue #109): a light, high-revving turbo four in a panda-livery hatch. Agile and precise: the sharper turn-in, the easier catch, less outright speed than KAIJU.",
    "spec": "3S-GE TURBO I4 • 420 PS • 480 NM • 1050 KG",
    "owner_table": "3S-GE BEAMS Blacktop turbo, 1,998 cc inline-four DOHC 16V, bore x stroke 86 x 86 mm, firing order 1-3-4-2, 420 PS at 7,800 rpm, 480 Nm, idle 1,000 / limiter 8,500 rpm, boost 1.2 bar, 1,050 kg (400 PS/t), RWD 2-way LSD, 6-speed sequential (the game shifts), tyres 225/45R16 front / 245/40R16 rear.",
    "power_ps": 420, "mass_kg": 1050, "limit_rpm": 8500, "ratios": ratios, "top6_kmh_shift": 246, "top6_kmh_limit": 255, "plus_top": 250,
    "cda": 0.80, "launch": 5.6, "fit": ["225_45r16_8j", "245_40r16_9j"], "camber": {"front": -2.0, "rear": -1.5},
    "torque_table": [[1000,110],[2000,155],[3000,260],[3500,390],[4000,460],[4500,480],[5500,460],[6000,445],[6500,430],[6800,418],[7100,398],[7400,391],[7800,378],[8500,330]],
    "handling": {"front_grip": 6.45, "rear_grip": 6.05, "rear_slide_grip": 0.63, "handbrake_grip": 0.1, "reattach_seconds": 0.40,
                 "countersteer_assist": 0.70, "wheelbase": 2.4, "drive_accel": 20.13, "brake_accel": 17.6, "reverse_accel": 4.8,
                 "reverse_limit": 8.5, "handbrake_decel": 2.0, "drag_coeff": 0.00989, "rolling_drag": 0.45, "yaw_damping": 1.26,
                 "yaw_torque_gain": 0.56, "yaw_lateral_budget": 13.8, "slide_yaw_bonus": 2.4, "low_speed_grip_start": 2.7,
                 "top_speed_mps": 50.0, "steer_lock_rest_deg": 37.0, "steer_lock_mid_deg": 23.0, "steer_lock_high_deg": 9.0,
                 "power_loss_base": 0.80, "power_loss_per_mps": 0.022, "power_loss_max": 0.58, "power_entry_kick": 0.24,
                 "flick_yaw_impulse": 0.60, "slide_drive_factor": 0.80, "engine_brake_decel": 1.0},
    "handling_notes": {"source": "The E30 / Lada chassis numbers (the approved handling) with a sharper front (front_grip 6.45, yaw_torque_gain 0.56, 37 deg lock), a little more countersteer help (0.70) and a quicker reattach: light, short wheelbase (2.40 m), agile and precise. drive_accel / drag_coeff solve the power-to-weight law for 400 PS/t (measured 1.654 s / 160.6 km/h, tests/car_performance_test.gd).",
                       "status": "PROPOSED handling, not owner-approved."},
    "engine": {"layout": "3S-GE TURBO I4", "cylinders": 4, "firing_order": [1,3,4,2], "displacement_cc": 1998, "bore_stroke_mm": [86,86],
               "idle_rpm": 1000, "limit_rpm": 8500, "shift_floor_rpm": 4600, "gear_end_rpm": 8200,
               "cylinder_gain": [1.0, 0.93, 0.97, 0.9], "cylinder_timing": [0.0, 0.008, -0.006, 0.005],
               "boom_hz": 100, "boom_bw": 90, "pipe_hz": 320, "pipe_bw": 130, "rasp_hz": 1050, "rasp_bw": 360, "intake_hz": 640, "intake_bw": 230,
               "boom_gain": 0.85, "intake_gain": 0.8, "uneven_idle": 0.18, "uneven_high": 0.04, "loudness": 1.12, "bank": [0,1,0,1],
               "header_m": [0.42,0.42], "tail_m": 2.2, "header_reflect": -0.24, "tail_reflect": 0.3, "pipe_damp_hz": 900, "jet": 1.3,
               "jitter_idle": 0.014, "jitter_high": 0.004, "wander": 0.012, "misfire": 0.22, "mech": 0.62, "mech_hz": 3600, "room": 0.2,
               "afterfire": 0.6, "turbo": {"level": 1.15, "boost_bar": 1.2, "whistle_hz": [2900, 8200], "spool_seconds": 0.55, "flutter": 1.1}},
    "engine_notes": {"physical_layout": "Inline-four, firing order 1-3-4-2 (even 180 deg crank: one pulse every 180 deg, the 2nd engine order = RPM/30 dominates); a single turbo on a 4-into-1 manifold, modelled as bank [0,1,0,1].",
                     "character": "Revvy, hard-edged four: thin bark, intake honk, strong compressor whistle and a blow-off flutter, afterfire crackle on lift (left-side exit). Sound-design values; Stage 3 of #109 replaces the synth model.",
                     "not_car_data": "Gear table = the estimated ratios (see provenance); resonances, gains and jitter are sound design."},
    "lamps": {"preset": "kitsune_popup_xenon", "beam_mount": [0.552, 0.777, -2.01], "tail_mount": [0.525, 0.73, 2.0],
              "main_rgb": [0.86, 0.92, 1.0], "fog_rgb": [1.0, 0.78, 0.12], "tail_rgb": [0.85, 0.022, 0.032],
              "indicator_rgb": [1.0, 0.46, 0.04], "reverse_rgb": [0.95, 0.95, 0.92],
              "note": "WHITE xenon main beams in two hinged pop-ups (lit only when open), independent yellow fogs, classic rear: red tail / brake, amber indicator, white reverse."},
    "popups": {"open_deg": 78.0, "seconds": 0.45},
    "cosmetics": {"signature": {"paint_name": "PANDA WHITE", "paint_color_hex": "#ECECE8", "paint_finish": "solid", "wheel_asset_id": "wheel_tri03_crimson", "wheel_finish": "standard", "livery_id": "clean"},
                  "signature_note": "The concept's panda livery: white paint, the black lower body / bonnet / trim are atlas parts (not paint), red TRI-03 wheels.",
                  "paints": [{"name": "PANDA WHITE", "hex": "#ECECE8", "finish": "solid"}, {"name": "RACING RED", "hex": "#C8141E", "finish": "solid"},
                             {"name": "NITRO PINK", "hex": "#FF2A8E", "finish": "pearl"}, {"name": "SKY BLUE", "hex": "#2F7FD0", "finish": "metallic"},
                             {"name": "GUNMETAL", "hex": "#3A3D44", "finish": "metallic"}, {"name": "MIDNIGHT", "hex": "#17181C", "finish": "metallic"}],
                  "wheels": ["wheel_tri03_crimson", "wheel_five05_black", "wheel_five05_silver", "wheel_mesh_cyan"]},
}
kaiju = {
    "id": "a86_kaiju", "name": "KAIJU", "src": "kaiju_source.glb", "sha": "00a9de8ff4aad41aa78d8f1edd18c26da5320d10b147c20c36ada9ef285b46a4",
    "role": "A86 KAIJU (issue #109): a turbo V8 in the same hatch shell. Violent torque, heavier and throttle-sensitive, harder to recover once it lets go; faster in a straight line, not better everywhere.",
    "spec": "1UZ-FE TURBO V8 • 650 PS • 780 NM • 1150 KG",
    "owner_table": "1UZ-FE turbo, 3,969 cc 90-degree crossplane V8 DOHC 32V, bore x stroke 87.5 x 82.5 mm, firing order 1-8-4-3-6-5-7-2, 650 PS at 6,800 rpm, 780 Nm, idle 900 / limiter 7,400 rpm, boost 1.2 bar, 1,150 kg (565.2 PS/t), RWD competition 2-way LSD, 6-speed sequential (the game shifts), tyres 235/45R16 front / 265/40R17 rear.",
    "power_ps": 650, "mass_kg": 1150, "limit_rpm": 7400, "ratios": ratios, "top6_kmh_shift": 273, "top6_kmh_limit": 285, "plus_top": 280,
    "cda": 0.82, "launch": 5.0, "fit": ["235_45r16_8_5j", "265_40r17_9_5j"], "camber": {"front": -2.5, "rear": -1.5},
    "torque_table": [[900,240],[1000,260],[2000,350],[3000,500],[3500,680],[4000,760],[4500,780],[5500,750],[6000,720],[6500,700],[6800,671],[7100,640],[7400,600]],
    "handling": {"front_grip": 6.15, "rear_grip": 5.95, "rear_slide_grip": 0.56, "handbrake_grip": 0.1, "reattach_seconds": 0.52,
                 "countersteer_assist": 0.56, "wheelbase": 2.4, "drive_accel": 27.23, "brake_accel": 16.4, "reverse_accel": 4.8,
                 "reverse_limit": 8.5, "handbrake_decel": 2.0, "drag_coeff": 0.01071, "rolling_drag": 0.45, "yaw_damping": 1.16,
                 "yaw_torque_gain": 0.50, "yaw_lateral_budget": 13.5, "slide_yaw_bonus": 2.6, "low_speed_grip_start": 2.7,
                 "top_speed_mps": 58.0, "steer_lock_rest_deg": 36.0, "steer_lock_mid_deg": 22.0, "steer_lock_high_deg": 8.0,
                 "power_loss_base": 0.92, "power_loss_per_mps": 0.024, "power_loss_max": 0.68, "power_entry_kick": 0.34,
                 "flick_yaw_impulse": 0.52, "slide_drive_factor": 0.92, "engine_brake_decel": 1.6,
                 "slide_drive_accel_limit": 4.6, "powered_handbrake_grip": 0.45, "slide_yaw_damping": 2.35},
    "handling_notes": {"source": "The E30 / Lada chassis numbers with more power-on oversteer (power_loss_base 0.92, power_entry_kick 0.34, slide_drive_factor 0.92), less rear slide grip (0.56), a slower reattach (0.52 s), less countersteer help (0.56), less yaw damping and a longer stop (brake 16.4): violent, throttle-sensitive, harder to recover. drive_accel / drag_coeff solve the power-to-weight law for 565.2 PS/t (measured 1.171 s / 180.1 km/h). Experimental slide-only tyre drive limit, partial rear grip after the handbrake flick under power, and progressive yaw damping at larger slip angles.",
                       "status": "PROPOSED handling, not owner-approved."},
    "engine": {"layout": "1UZ-FE TURBO V8", "cylinders": 8, "firing_order": [1,8,4,3,6,5,7,2], "displacement_cc": 3969, "bore_stroke_mm": [87.5,82.5],
               "idle_rpm": 900, "limit_rpm": 7400, "shift_floor_rpm": 3600, "gear_end_rpm": 7100,
               "cylinder_gain": [1.0, 0.88, 1.0, 0.96, 0.86, 1.0, 0.9, 0.86], "cylinder_timing": [0.0, 0.008, -0.005, 0.004, 0.01, -0.004, 0.007, -0.008],
               "boom_hz": 78, "boom_bw": 80, "pipe_hz": 235, "pipe_bw": 110, "rasp_hz": 600, "rasp_bw": 250, "intake_hz": 480, "intake_bw": 190,
               "boom_gain": 1.3, "intake_gain": 1.0, "uneven_idle": 0.14, "uneven_high": 0.04, "loudness": 1.22, "bank": [0,1,1,0,1,0,0,1],
               "header_m": [0.6,0.78], "bank_lag_m": 0.45, "tail_m": 3.3, "header_reflect": -0.32, "tail_reflect": 0.32, "pipe_damp_hz": 850, "jet": 0.7,
               "jitter_idle": 0.01, "jitter_high": 0.004, "wander": 0.008, "misfire": 0.12, "mech": 0.45, "mech_hz": 3300, "room": 0.2,
               "afterfire": 0.8, "turbo": {"level": 1.0, "boost_bar": 1.2, "whistle_hz": [2300, 6400], "spool_seconds": 0.7, "flutter": 0.9}},
    "engine_notes": {"physical_layout": "90-degree crossplane V8, firing order 1-8-4-3-6-5-7-2: the uneven per-bank sequence bank [0,1,1,0,1,0,0,1] gives the V8 burble (half-orders around the 4th order = RPM/15). Turbocharged, left-side exhaust exit.",
                     "character": "Deep, uneven crossplane burble, heavy boom, a lower and slower turbo whistle than KITSUNE, blow-off on lift, afterfire. Sound-design values; Stage 3 of #109 replaces the synth model.",
                     "not_car_data": "Gear table = the estimated ratios; resonances, gains and jitter are sound design."},
    "lamps": {"preset": "kaiju_fixed_yellow_led", "beam_mount": [0.57, 0.53, -2.0], "tail_mount": [0.53, 0.70, 2.06],
              "main_rgb": [1.0, 0.8, 0.22], "fog_rgb": [1.0, 0.74, 0.1], "tail_rgb": [1.0, 0.02, 0.035],
              "indicator_rgb": [1.0, 0.46, 0.04], "reverse_rgb": [0.95, 0.95, 0.92],
              "note": "Fixed low-profile YELLOW main lamps in the pop-up zone (no pop-ups), yellow lower fogs, dual horizontal RED LED strips (tail / brake), amber indicator, white reverse."},
    "cosmetics": {"signature": {"paint_name": "KAIJU GREY", "paint_color_hex": "#8E9396", "paint_finish": "solid", "wheel_asset_id": "wheel_mesh_cyan", "wheel_finish": "standard", "livery_id": "clean"},
                  "signature_note": "The concept's flat battleship grey with black aero / bonnet (atlas parts) and cyan mesh wheels.",
                  "paints": [{"name": "KAIJU GREY", "hex": "#8E9396", "finish": "solid"}, {"name": "SIGNAL YELLOW", "hex": "#F2C200", "finish": "solid"},
                             {"name": "ACID GREEN", "hex": "#6CCB1F", "finish": "pearl"}, {"name": "DEEP BLUE", "hex": "#1C2E78", "finish": "metallic"},
                             {"name": "ALPINE WHITE", "hex": "#F0F0EA", "finish": "solid"}, {"name": "GUNMETAL", "hex": "#3A3D44", "finish": "metallic"}],
                  "wheels": ["wheel_mesh_cyan", "wheel_five05_black", "wheel_five05_silver", "wheel_tri03_crimson"]},
}
for cfg in (kitsune, kaiju):
    p = build(cfg)
    open(os.path.join(REPO, "game/cars/%s.json" % cfg["id"]), "w").write(json.dumps(p, indent=2, ensure_ascii=False) + "\n")
    print(cfg["id"], p["performance"]["check"], p["engine"]["gear_top_kmh"], p["model"]["shadow_size_m"])
