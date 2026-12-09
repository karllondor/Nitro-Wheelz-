"""Build the Wheel Factory 2.0 wheels (see wheel_factory2.py).

  .venv/bin/python tools/car_factory/blender/build_wheels_v2.py            # build into the game
  .venv/bin/python tools/car_factory/blender/build_wheels_v2.py --out DIR  # build elsewhere (repeat-build check)

Writes, per design and fitment, game/assets/cars/wheels/v2/<design>__<fitment>.glb
(objects Wheel_HQ / Wheel_LOD0..2, Caliper_{R,L}_{HQ,LOD0}; material NW_Wheel,
geometry only), the shared textures nw_wheel_{albedo,orm,normal}.png, the
runtime manifest wheels_v2.json (merged by car_cosmetics.gd with the legacy
wheels.json, which this tool never touches) and a build report with triangle
budgets, sizes and SHA-256 of every output.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import wheel_factory2 as wf  # noqa: E402

REPO = wf.REPO
OUT_DEFAULT = os.path.join(REPO, "game", "assets", "cars", "wheels", "v2")
REPORT_DEFAULT = os.path.join(REPO, "docs", "car_factory", "wheel_factory_v2", "build_report.json")
RUNTIME_FIELDS = ("file", "label", "tyre_radius_m", "rolling_radius_m", "tyre_width_m", "overall_width_m",
                  "rim_radius_m", "rim_half_width_m", "outer_face_offset_m", "inner_face_offset_m", "section_mm",
                  "aspect", "rim_in", "rim_width_in", "et_mm", "pcd_mm", "lugs", "caliper", "rotor_mm")


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def write_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(data, fh, indent=2, sort_keys=True)
        fh.write("\n")


def build(out_dir, only=None):
    meas = wf.load_profile()
    tex = wf.make_shared_textures(meas, out_dir)
    designs = {}
    for did, d in wf.DESIGNS.items():
        if only and did not in only:
            continue
        fits = {}
        for fk in d["fitments"]:
            path = os.path.join(out_dir, "%s__%s.glb" % (did, fk))
            e = wf.build_wheel(did, fk, path, meas, tex)
            e["file"] = "v2/" + os.path.basename(path)
            e["sha256"] = sha256(path)
            fits[fk] = e
            print("WHEEL %s %s HQ %d LOD0 %d LOD1 %d LOD2 %d bytes %d" % (
                did, fk, e["lods"]["Wheel_HQ"]["triangles"], e["lods"]["Wheel_LOD0"]["triangles"],
                e["lods"]["Wheel_LOD1"]["triangles"], e["lods"]["Wheel_LOD2"]["triangles"], e["glb_bytes"]))
        designs[did] = {"name": d["name"], "note": d["note"], "face": d["face"], "fitments": fits,
                        "default_fitment": d["fitments"][0],
                        # the paint colour the baked textures carry: the run-time colour editor re-tints the
                        # painted texels (nw_wheel_paint.png mask) relative to this colour
                        "paint_ref": wf.SWATCHES[d["keys"]["face"]][0],
                        "paint_shade_ref": wf.SWATCHES[d["keys"]["shade"]][0]}
    textures = {k: {"file": "v2/" + os.path.basename(p), "sha256": sha256(p), "bytes": os.path.getsize(p)}
                for k, p in tex.items()}
    return designs, textures, meas


# Legacy (v1, flat atlas) wheel ids that now resolve to a v2 design. The ids stay so saved garages, multiplayer
# looks and the signature presets keep working; the old GLBs stay on disk, untouched (owner brief 2026-12-09:
# the old wheels must look like the new ones). Remove an entry here to bring the legacy wheel back.
ALIASES = {"wheel_signature_e30": "wheel_mesh_cyan", "wheel_mesh_silver": "wheel_mesh_cyan",
           "wheel_tri03_gunmetal": "wheel_tri03_crimson", "wheel_five05_silver": "wheel_five05_black", "wheel_lada_mesh": "wheel_mesh18_violet",
           "wheel_lada_5spoke": "wheel_seven07_white", "wheel_ryu_5spoke": "wheel_five05_black",
           "wheel_nw_deep_dish": "wheel_dish06_blackgold"}


def runtime_manifest(designs, textures):
    wheels = {}
    for did, d in designs.items():
        fits = {fk: {f: e[f] for f in RUNTIME_FIELDS} for fk, e in d["fitments"].items()}
        default = fits[d["default_fitment"]]
        wheels[did] = {
            "name": d["name"], "note": d["note"], "factory": 2, "file": default["file"],
            "tyre_radius_m": default["tyre_radius_m"], "tyre_width_m": default["tyre_width_m"],
            "rim_radius_m": default["rim_radius_m"], "rim_half_width_m": default["rim_half_width_m"],
            "outer_face_offset_m": default["outer_face_offset_m"], "default_fitment": d["default_fitment"],
            "fitments": fits, "paint_ref": d["paint_ref"], "paint_shade_ref": d["paint_shade_ref"],
        }
    for alias, target in ALIASES.items():
        if target in wheels:
            wheels[alias] = dict(wheels[target], alias_of=target)
    return {"schema": 2, "factory": "wheel_factory2", "material": "NW_Wheel", "atlas_blocks": wf.ATLAS_BLOCKS,
            "paint_mask": "v2/nw_wheel_paint.png",
            "textures": {k: v["file"] for k, v in textures.items()},
            "lods": {"wheel": ["Wheel_HQ", "Wheel_LOD0", "Wheel_LOD1", "Wheel_LOD2"],
                     "caliper_right": ["Caliper_R_HQ", "Caliper_R_LOD0"],
                     "caliper_left": ["Caliper_L_HQ", "Caliper_L_LOD0"]},
            "wheels": wheels}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=OUT_DEFAULT)
    ap.add_argument("--report", default=None, help="build report path (default: docs/... when --out is default)")
    ap.add_argument("--only", default="", help="comma separated design ids")
    args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    only = [w for w in args.only.split(",") if w]
    out = os.path.abspath(args.out)
    designs, textures, meas = build(out, only)
    manifest_path = os.path.join(out, "wheels_v2.json")
    runtime = runtime_manifest(designs, textures)
    if only and os.path.exists(manifest_path):        # keep the designs that were not rebuilt
        with open(manifest_path, encoding="utf-8") as fh:
            old = json.load(fh)
        for k, v in old.get("wheels", {}).items():
            runtime["wheels"].setdefault(k, v)
    write_json(manifest_path, runtime)
    report_path = args.report or (REPORT_DEFAULT if out == os.path.abspath(OUT_DEFAULT) else
                                  os.path.join(out, "build_report.json"))
    report = {
        "tool": {"blender": bpy.app.version_string, "script": "tools/car_factory/blender/build_wheels_v2.py"},
        "source_measurements": {"file": "tools/car_factory/data/wheel_source_profile.json",
                                "source_sha256": meas["source"]["sha256"]},
        "lod_parameters": wf.LODS, "fitments": wf.FITMENTS, "textures": textures,
        "designs": designs,
        "manifest_sha256": sha256(manifest_path),
    }
    write_json(report_path, report)
    print("MANIFEST", manifest_path)
    print("REPORT", report_path)


if __name__ == "__main__":
    main()
