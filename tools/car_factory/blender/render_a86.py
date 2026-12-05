"""Cycles evidence renders of a built A86 car GLB with its Wheel Factory 2.0 wheels.

  .venv/bin/python tools/car_factory/blender/render_a86.py -- --car a86_kitsune \\
      [--glb PATH] [--views nine|check] [--lod LOD0|HQ] [--popups open|closed] [--size 900] [--wire]

One physical model: the shipped body GLB (geometry + atlas as exported) and the shipped
v2 wheel GLBs placed on its wheel_* hub empties (left wheels turned 180 degrees about the
vertical axis, Caliper_L_* as exported), wheel faces textured with the shipped NW_Wheel
textures. "nine": front / rear / left / right / top + four 45-degree views, all
orthographic with ONE fixed ortho scale; every frame is labelled with the real triangle
counts (body, pop-ups, wheels, calipers). Sheets go to docs/car_factory/a86/renders/.
"glass": four perspective close-ups (windscreen, rear, both sides) in the game's glass tint;
with --glass-chrome the panes render as mirrors under strip lights (a 'zebra' check: every ripple,
dent and ragged pane edge shows).
"""
from __future__ import annotations

import argparse
import json
import math
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
from mathutils import Euler, Vector  # noqa: E402

import wheel_factory2 as wf  # noqa: E402

REPO = wf.REPO
V2 = os.path.join(REPO, "game", "assets", "cars", "wheels", "v2")
TEX = {k: os.path.join(V2, "nw_wheel_%s.png" % k) for k in ("albedo", "orm", "normal")}
ORTHO_SCALE = 5.4
NINE = [("front", 0.0, 0.0), ("rear", 180.0, 0.0), ("left", 90.0, 0.0), ("right", -90.0, 0.0), ("top", 0.0, 90.0),
        ("front_left_45", 45.0, 0.0), ("front_right_45", -45.0, 0.0), ("rear_left_45", 135.0, 0.0), ("rear_right_45", -135.0, 0.0)]


def tris(o):
    o.data.calc_loop_triangles()
    return len(o.data.loop_triangles)


def setup(size, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.seed = 1
    sc.render.resolution_x = size
    sc.render.resolution_y = int(size * 0.62)
    sc.view_settings.view_transform = "AgX"
    w = bpy.data.worlds.new("studio")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.43, 0.46, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.65
    for name, loc, energy, sz in (("key", (4, -5, 6), 2200, 4), ("fill", (-5, 3, 3), 900, 5), ("top", (0, 0, 7), 1200, 6),
                                  ("back", (0, 7, 2), 700, 5)):
        light = bpy.data.lights.new(name, "AREA")
        light.energy, light.size = energy, sz
        o = bpy.data.objects.new(name, light)
        sc.collection.objects.link(o)
        o.location = loc
        o.rotation_euler = (Vector((0, 0, 0.6)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    floor = bpy.data.meshes.new("floor")
    floor.from_pydata([(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [], [(0, 1, 2, 3)])
    fo = bpy.data.objects.new("floor", floor)
    sc.collection.objects.link(fo)
    fm = bpy.data.materials.new("floor")
    fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.30, 0.31, 0.33, 1)
    fm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.6
    floor.materials.append(fm)
    cam = bpy.data.cameras.new("cam")
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    return sc, co, cam


def load_car(glb, popups_open):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=glb)
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.type == "EMPTY" and o.name.startswith("Popup_") and o.name.endswith("_hinge") and popups_open:
            o.rotation_mode = "XYZ"
            o.rotation_euler = (math.radians(float(o.get("open_deg", 78.0))), 0.0, 0.0)
    for o in new:
        if o.type == "MESH":
            for m in o.data.materials:
                if m and m.name.startswith("NW_Body"):
                    # the emissive slot carries the paint / lamp MASK (data for the game shader)
                    b = m.node_tree.nodes.get("Principled BSDF")
                    if b is not None:
                        b.inputs["Emission Strength"].default_value = 0.0
                if m and m.name.startswith("NW_Glass"):
                    # the game's glass shader: dark tint, ~64 % opaque (nitro_car_glass.gdshader)
                    b = m.node_tree.nodes.get("Principled BSDF")
                    if b is not None:
                        b.inputs["Base Color"].default_value = (0.028, 0.034, 0.044, 1.0)
                        b.inputs["Alpha"].default_value = 0.72
                        b.inputs["Roughness"].default_value = 0.05
    bpy.context.view_layer.update()
    return new


def load_wheels(car_objs, prof, lod, mat):
    hubs = {o.name.split(".")[0]: o for o in car_objs if o.type == "EMPTY" and o.name.startswith("wheel_")}
    wheels = json.load(open(os.path.join(V2, "wheels_v2.json")))["wheels"]
    counts = {"wheels": 0, "calipers": 0}
    for hub_name, hub in sorted(hubs.items()):
        ax = "front" if hub_name[6] == "F" else "rear"
        left = hub_name.endswith("L")
        f = prof["fitment"][ax]
        path = os.path.join(V2, os.path.basename(wheels[f["design"]]["fitments"][f["fitment"]]["file"]))
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        keep_w = "Wheel_" + lod
        keep_c = "Caliper_%s_%s" % ("L" if left else "R", "HQ" if lod == "HQ" else "LOD0")
        for o in new:
            base = o.name.split(".")[0]
            if o.type == "MESH" and base in (keep_w, keep_c):
                o.data.materials.clear()
                o.data.materials.append(mat)
                o.parent = None
                rot = math.pi if (left and base == keep_w) else 0.0
                o.matrix_world = hub.matrix_world @ Euler((0, 0, rot)).to_matrix().to_4x4()
                counts["wheels" if base == keep_w else "calipers"] += tris(o)
            else:
                bpy.data.objects.remove(o, do_unlink=True)
    return counts


def wire_material():
    """Light clay with every triangle edge drawn (Cycles Wireframe node, 1 px lines)."""
    m = bpy.data.materials.new("NW_Wire")
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    wire = nt.nodes.new("ShaderNodeWireframe")
    wire.use_pixel_size = True
    wire.inputs["Size"].default_value = 1.0
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = (0.78, 0.79, 0.81, 1.0)
    mix.inputs[7].default_value = (0.02, 0.10, 0.30, 1.0)
    nt.links.new(wire.outputs["Fac"], mix.inputs[0])
    bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse")
    nt.links.new(mix.outputs[2], bsdf.inputs["Color"])
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    return m


# Glass inspection close-ups (perspective, 50 mm): camera location, target (Blender: +Y = nose, Z up).
GLASS = [("glass_windscreen", (1.1, 3.6, 2.15), (0.0, 0.55, 1.02)),
         ("glass_rear", (1.1, -4.0, 2.25), (0.0, -1.15, 1.0)),
         ("glass_side_left", (-3.9, 0.2, 1.35), (0.0, -0.35, 1.02)),
         ("glass_side_right", (3.9, 0.2, 1.35), (0.0, -0.35, 1.02))]


def aim_glass(co, cam, loc, target):
    cam.type, cam.lens = "PERSP", 50.0
    co.location = Vector(loc)
    co.rotation_euler = (Vector(target) - co.location).to_track_quat("-Z", "Y").to_euler()


def chrome_glass(objs):
    """Inspection only: the glass as a near-mirror, so every ripple, dent and ragged edge of the pane shows."""
    for o in objs:
        if o.type == "MESH":
            for m in o.data.materials:
                if m and m.name.startswith("NW_Glass"):
                    b = m.node_tree.nodes.get("Principled BSDF")
                    if b is not None:
                        b.inputs["Base Color"].default_value = (0.9, 0.9, 0.92, 1.0)
                        b.inputs["Metallic"].default_value = 1.0
                        b.inputs["Roughness"].default_value = 0.04
                        b.inputs["Alpha"].default_value = 1.0


def stripe_lights(sc):
    """Inspection only: three long thin strip lights above the car (a 'zebra' check: they reflect as smooth
    bands on a fair surface and as wavy / broken bands on a rippled one)."""
    for i, x in enumerate((-1.6, 0.0, 1.6)):
        light = bpy.data.lights.new("strip%d" % i, "AREA")
        light.shape, light.size, light.size_y, light.energy = "RECTANGLE", 0.12, 9.0, 900
        o = bpy.data.objects.new("strip%d" % i, light)
        sc.collection.objects.link(o)
        o.location = (x, 0.0, 4.2)


def aim(co, cam, view, yaw, pitch, centre):
    cam.type, cam.ortho_scale = "ORTHO", ORTHO_SCALE
    d = 12.0
    if pitch >= 89.0:
        co.location = Vector(centre) + Vector((0, 0, d))
        co.rotation_euler = Euler((0, 0, 0))
        return
    a = math.radians(yaw)
    # yaw 0 = looking at the nose (camera in front, +Y), 90 = the car's left side (-X)
    dirv = Vector((-math.sin(a), math.cos(a), 0.12))
    co.location = Vector(centre) + dirv.normalized() * d
    co.rotation_euler = (Vector(centre) - co.location).to_track_quat("-Z", "Y").to_euler()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--car", required=True)
    ap.add_argument("--glb", default="")
    ap.add_argument("--views", default="nine")
    ap.add_argument("--lod", default="LOD0")
    ap.add_argument("--popups", default="closed")
    ap.add_argument("--size", type=int, default=900)
    ap.add_argument("--samples", type=int, default=24)
    ap.add_argument("--frames", default="")
    ap.add_argument("--sheet", default="")
    ap.add_argument("--wire", action="store_true", help="wireframe evidence: every triangle edge, hidden lines removed")
    ap.add_argument("--glass-chrome", action="store_true", help="--views glass: render the panes as mirrors under strip lights")
    args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    prof = json.load(open(os.path.join(REPO, "tools", "car_factory", "data", args.car + ".json")))
    glb = args.glb or os.path.join(REPO, "game", "assets", "cars", "a86", args.car + ".glb")
    frames = args.frames or tempfile.mkdtemp(prefix="nw_a86_")
    os.makedirs(frames, exist_ok=True)
    sc, co, cam = setup(args.size, args.samples)
    car = load_car(glb, args.popups == "open")
    mat = wf.make_material(TEX)
    counts = load_wheels(car, prof, args.lod, mat)
    body_t = sum(tris(o) for o in car if o.type == "MESH" and not o.name.startswith("Popup_"))
    pop_t = sum(tris(o) for o in car if o.type == "MESH" and o.name.startswith("Popup_"))
    total = body_t + pop_t + counts["wheels"] + counts["calipers"]
    label = "%s  %s wheels  pop-ups %s | body %d + pop-ups %d + wheels %d + calipers %d = %d tris | ortho %.1f m" % (
        prof["name"], args.lod, args.popups, body_t, pop_t, counts["wheels"], counts["calipers"], total, ORTHO_SCALE)
    print("TRIS", label, flush=True)
    if args.wire:
        label += " | WIREFRAME (triangles)"
        bpy.context.view_layer.material_override = wire_material()
    if args.views == "glass":
        if args.glass_chrome:
            chrome_glass(car)
            stripe_lights(sc)
            label += " | GLASS AS MIRROR + strip lights (inspection)"
        views = [(n, loc, tgt) for n, loc, tgt in GLASS]
    else:
        views = NINE if args.views == "nine" else [v for v in NINE if v[0] in args.views.split(",")]
    paths = []
    for name, yaw, pitch in views:
        if args.views == "glass":
            aim_glass(co, cam, yaw, pitch)
        else:
            aim(co, cam, name, yaw, pitch, (0, 0, 0.62))
        p = os.path.join(frames, "%s_%s.png" % (args.car, name))
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        paths.append((p, name))
        print("RENDER", p, flush=True)
    if args.sheet:
        from PIL import Image, ImageDraw
        ims = [Image.open(p).convert("RGB") for p, _ in paths]
        w, h = ims[0].size
        cols = 3 if len(ims) > 4 else (2 if len(ims) == 4 else len(ims))
        rows = (len(ims) + cols - 1) // cols
        lh = 24
        sheet = Image.new("RGB", (cols * w, rows * (h + lh) + 30), (22, 22, 24))
        dr = ImageDraw.Draw(sheet)
        dr.text((8, 8), label, fill=(240, 240, 240))
        for i, (im, (p, name)) in enumerate(zip(ims, paths)):
            x, y = (i % cols) * w, 30 + (i // cols) * (h + lh)
            sheet.paste(im, (x, y + lh))
            dr.text((x + 6, y + 5), name, fill=(230, 230, 230))
        os.makedirs(os.path.dirname(args.sheet), exist_ok=True)
        sheet.save(args.sheet, quality=88, optimize=True)
        print("SHEET", args.sheet)
        with open(os.path.splitext(args.sheet)[0] + ".txt", "w") as fh:
            fh.write(label + "\n")


if __name__ == "__main__":
    main()
