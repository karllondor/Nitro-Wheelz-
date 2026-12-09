"""Cycles renders of the shipped Wheel Factory 2.0 GLBs (evidence, not runtime).

  .venv/bin/python tools/car_factory/blender/render_wheels_v2.py [--size 640] [--samples 16] [--only VIEWSET]

Imports each game/assets/cars/wheels/v2/<design>__<fitment>.glb (geometry as
shipped) and gives it the shipped NW_Wheel textures (the GLBs carry the
material slot only). The wheel is posed as a RIGHT wheel (outer face +X) with
its Caliper_R_* on the trailing side. Writes each view as a PNG to --frames
(default: a temporary folder) and the labelled contact sheets as JPEG to
docs/car_factory/wheel_factory_v2/renders/ (the sheets are the committed evidence).

View sets: designs (front / three-quarter / inboard per design), close (lip
and spoke close-ups), lods (HQ, LOD0, LOD1, LOD2 of one wheel side by side),
stagger (front and rear fitments of each car pairing, same scale).
"""
from __future__ import annotations

import argparse
import math
import os
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
from mathutils import Euler, Vector  # noqa: E402

import wheel_factory2 as wf  # noqa: E402

V2 = os.path.join(wf.REPO, "game", "assets", "cars", "wheels", "v2")
OUT = os.path.join(wf.REPO, "docs", "car_factory", "wheel_factory_v2", "renders")
TEX = {k: os.path.join(V2, "nw_wheel_%s.png" % k) for k in ("albedo", "orm", "normal")}
DESIGNS = [("wheel_tri03_crimson", "225_45r16_8j"), ("wheel_mesh_cyan", "235_45r16_8_5j"),
           ("wheel_five05_silver", "225_45r16_8j"), ("wheel_five05_black", "225_45r16_8j"),
           ("wheel_six06_bronze", "195_45r16_9j"), ("wheel_seven07_white", "215_45r17_11j"),
           ("wheel_turbine05_black", "185_55r16_9_5j"), ("wheel_dish06_blackgold", "195_45r16_9j"),
           ("wheel_mesh18_violet", "185_35r18_9j"), ("wheel_mesh12_gold", "195_45r16_9j")]
STAGGER = [("wheel_tri03_crimson", ["225_45r16_8j", "245_40r16_9j"]),
           ("wheel_mesh_cyan", ["235_45r16_8_5j", "265_40r17_9_5j"])]


def setup(size, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.seed = 1
    sc.render.resolution_x = size
    sc.render.resolution_y = size
    sc.view_settings.view_transform = "AgX"
    w = bpy.data.worlds.new("studio")
    sc.world = w
    w.use_nodes = True
    # dark studio like the garage plate: black rubber reads as rubber, polished parts get contrast
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.21, 0.23, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    for name, loc, energy, sz in (("key", (2.0, -1.2, 1.6), 400, 1.5), ("fill", (1.5, 1.8, 0.4), 150, 2.0),
                                  ("rim", (-1.5, 0.5, 2.0), 200, 1.0), ("back", (-2.0, -1.0, 0.6), 120, 2.0)):
        light = bpy.data.lights.new(name, "AREA")
        light.energy, light.size = energy, sz
        o = bpy.data.objects.new(name, light)
        sc.collection.objects.link(o)
        o.location = loc
        o.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.cameras.new("cam")
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    return sc, co, cam


def load(did, fk, lod, mat, offset=(0.0, 0.0, 0.0)):
    """Import one GLB, keep Wheel_<lod> + Caliper_R_<lod or LOD0>, assign NW_Wheel."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(V2, "%s__%s.glb" % (did, fk)))
    new = [o for o in bpy.data.objects if o not in before]
    cal = "Caliper_R_" + ("HQ" if lod == "HQ" else "LOD0")
    keep = []
    for o in new:
        base = o.name.split(".")[0]
        if o.type == "MESH" and base in ("Wheel_" + lod, cal if lod in ("HQ", "LOD0") else ""):
            o.data.materials.clear()
            o.data.materials.append(mat)
            o.location = Vector(o.location) + Vector(offset)
            keep.append(o)
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    return keep


def clear(objs):
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)


def aim(co, cam, view, target=(0, 0, 0), scale=0.70):
    if view == "front":
        cam.type, cam.ortho_scale = "ORTHO", scale
        co.location, co.rotation_euler = (3, target[1], target[2]), Euler((math.pi / 2, 0, math.pi / 2))
    elif view == "inboard":
        cam.type, cam.ortho_scale = "ORTHO", scale
        co.location, co.rotation_euler = (-3, target[1], target[2]), Euler((math.pi / 2, 0, -math.pi / 2))
    elif view == "top":                             # tread widths (wheels stacked along Y)
        cam.type, cam.ortho_scale = "ORTHO", scale
        co.location, co.rotation_euler = (target[0], target[1], 3), Euler((0, 0, 0))
    else:
        cam.type = "PERSP"
        cam.lens = {"q34": 85, "close": 85, "lip": 100}[view]
        pos, look = {"q34": ((1.6, -1.0, 0.55), (0, 0, 0)), "close": ((0.75, -0.35, 0.30), (0.05, 0.0, 0.08)),
                     "lip": ((0.55, -0.42, 0.42), (0.06, -0.12, 0.17))}[view]
        co.location = Vector(pos) + Vector(target)
        co.rotation_euler = (Vector(look) + Vector(target) - co.location).to_track_quat("-Z", "Y").to_euler()


def shot(sc, path):
    sc.render.filepath = path
    t = time.time()
    bpy.ops.render.render(write_still=True)
    print("RENDER %s %.0f s" % (os.path.basename(path), time.time() - t), flush=True)
    return path


def contact_sheet(paths, out, cols, label_h=26):
    from PIL import Image, ImageDraw
    ims = [Image.open(p).convert("RGB") for p in paths]
    w, h = ims[0].size
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * w, rows * (h + label_h)), (24, 24, 26))
    dr = ImageDraw.Draw(sheet)
    for i, (im, p) in enumerate(zip(ims, paths)):
        x, y = (i % cols) * w, (i // cols) * (h + label_h)
        sheet.paste(im, (x, y + label_h))
        dr.text((x + 6, y + 6), os.path.splitext(os.path.basename(p))[0], fill=(230, 230, 230))
    sheet.save(out, quality=88, optimize=True)
    print("SHEET", os.path.relpath(out, wf.REPO))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--size", type=int, default=640)
    ap.add_argument("--samples", type=int, default=16)
    ap.add_argument("--only", default="designs,close,lods,stagger")
    ap.add_argument("--frames", default="", help="folder for the single views (default: a temp folder)")
    args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    sets = args.only.split(",")
    frames = args.frames or tempfile.mkdtemp(prefix="nw_wheel_renders_")
    os.makedirs(frames, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    print("FRAMES", frames)
    sc, co, cam = setup(args.size, args.samples)
    mat = wf.make_material(TEX)
    done = {}
    if "designs" in sets:
        paths = []
        for did, fk in DESIGNS:
            objs = load(did, fk, "HQ", mat)
            for view in ("front", "q34", "inboard"):
                aim(co, cam, view)
                paths.append(shot(sc, os.path.join(frames, "%s_%s.png" % (did, view))))
            clear(objs)
        done["designs"] = paths
        contact_sheet(paths, os.path.join(OUT, "sheet_designs.jpg"), 3)
    if "close" in sets:
        paths = []
        for did, fk in DESIGNS[:3]:
            objs = load(did, fk, "HQ", mat)
            for view in ("close", "lip"):
                aim(co, cam, view)
                paths.append(shot(sc, os.path.join(frames, "%s_%s.png" % (did, view))))
            clear(objs)
        contact_sheet(paths, os.path.join(OUT, "sheet_closeups.jpg"), 2)
    if "lods" in sets:
        paths = []
        did, fk = DESIGNS[0]
        for lod in wf.LOD_ORDER:
            objs = load(did, fk, lod, mat)
            aim(co, cam, "q34")
            paths.append(shot(sc, os.path.join(frames, "lod_%s_%s.png" % (did, lod))))
            clear(objs)
        contact_sheet(paths, os.path.join(OUT, "sheet_lods.jpg"), 4)
    if "stagger" in sets:
        paths = []
        for did, fks in STAGGER:
            objs = []
            for i, fk in enumerate(fks):           # front and rear fitment side by side, same scale
                objs += load(did, fk, "HQ", mat, offset=(0.0, (i - 0.5) * 0.72, 0.0))
            aim(co, cam, "top", scale=1.45)
            paths.append(shot(sc, os.path.join(frames, "stagger_%s_top.png" % did)))
            aim(co, cam, "front", scale=1.45)
            paths.append(shot(sc, os.path.join(frames, "stagger_%s_front.png" % did)))
            clear(objs)
        contact_sheet(paths, os.path.join(OUT, "sheet_stagger.jpg"), 2)


if __name__ == "__main__":
    main()
