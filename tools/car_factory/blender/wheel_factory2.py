"""Nitro Wheelz Wheel Factory 2.0: parametric wheels rebuilt from measurements.

Inputs are NUMBERS, not the AI mesh: tools/car_factory/data/wheel_source_profile.json
(written by wheel_source_measure.py from the owner's 1.5M-triangle reference,
SHA-256 4908bfc5...). The source supplies the tyre cross-section (crown, shoulder
roll, sidewall ribs, rim protector), the circumferential groove position and the
FIVE-05 face proportions; everything is rebuilt here so that it is closed,
mathematically symmetric and exactly periodic:

  * tyre: the measured normalised half-profile, mirrored about the midplane and
    mapped onto a physical size (section width, aspect ratio, rim diameter);
    the bead wraps over the rim flange with clearance and an inner liner
    closes the tyre. HQ carries the circumferential grooves and the sidewall
    ribs as geometry; coarser LODs get them from the texture. The tread is a
    periodic, point-symmetric procedural normal / AO pattern (the source slant
    grooves are irregular and partly broken: rebuilt, not copied);
  * rim: flange, lip (painted deep dish or polished step lip), dish wall,
    inner barrel and inboard flange as lathe surfaces with analytic normals;
    the mounting face sits at ET from the wheel centre plane;
  * face: ONE period is triangulated with a constrained Delaunay
    triangulation (mathutils.geometry.delaunay_2d_cdt) between sector
    boundaries that run inside solid material (the spoke centre line, or a
    zigzag along the lattice bars), windows as holes; that canonical sector
    is rotated N times, so the repetition is exact. The hub disc is a second
    region with the lug periodicity; shared ring samples join the regions and
    the rim lathe exactly. The front surface is a height field (design profile
    + a smoothstep "pillow" crown away from the window edges) with ANALYTIC
    normals written as custom split normals, so the triangulation never shows
    as facets. Window edges are rounded (HQ) or chamfered (LOD0). LOD1 / LOD2
    replace the face by a disc carrying a bake of the HQ face;
  * centre cap, lug nuts on the real bolt circle, a rotating rotor and a
    NON-rotating caliper exported as separate Caliper_R_* / Caliper_L_* objects
    (left = mirrored geometry) that the game hangs on the steering upright.

Conventions (unchanged runtime contract): metres, axle = +X, OUTER face = +X,
origin = wheel centre (tyre midplane on the axle); the glTF exporter turns
Blender Y-forward / Z-up into Godot -Z forward / +Y up. All wheels share ONE
material NW_Wheel and one texture set (albedo, ORM = AO / roughness /
metallic, normal) so every wheel and caliper is a single draw call with a
shared material; the GLBs carry geometry only.
"""
from __future__ import annotations

import json
import math
import os

import numpy as np
import bpy  # noqa: F401  (bpy must be imported before mathutils.geometry)
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt
from matplotlib.path import Path as MplPath
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
PROFILE_JSON = os.path.join(REPO, "tools", "car_factory", "data", "wheel_source_profile.json")
INCH = 0.0254
TAU = math.tau
TEX_SIZE = 1024             # width, and the height of one atlas block

# ------------------------------------------------------------------ texture layout
# Blender UV space (origin bottom-left). Swatches: 64 px cells, 8 columns, in
# u 0..0.5 / v 0..0.5. Face bakes: four 256 px slots in u 0.5..1 / v 0..0.5.
# Sidewall strips and the tread strip fill the top half.
SWATCHES = {
    "rubber": ("#19191B", 0.88, 0.0),
    "tyre_side": ("#1E1E21", 0.80, 0.0),
    "crimson": ("#A10B17", 0.22, 0.30),
    "crimson_shade": ("#5C0710", 0.34, 0.30),
    "cyan": ("#0FB2B6", 0.24, 0.30),
    "cyan_shade": ("#086A6E", 0.34, 0.30),
    "silver": ("#C3C6CB", 0.26, 0.85),
    "silver_shade": ("#7E8187", 0.36, 0.80),
    "gunmetal": ("#24262B", 0.30, 0.65),
    "gunmetal_shade": ("#17181B", 0.40, 0.60),
    "polished": ("#ECEDF0", 0.05, 1.0),
    "machined": ("#CDCFD3", 0.16, 1.0),
    "barrel": ("#8B8E93", 0.40, 0.90),
    "cavity": ("#0A0A0C", 0.92, 0.0),
    "nut_chrome": ("#DADBDF", 0.10, 1.0),
    "nut_black": ("#16161A", 0.32, 0.55),
    "rotor": ("#85827E", 0.40, 0.85),
    "rotor_edge": ("#57534F", 0.62, 0.70),
    "rotor_hat": ("#38383B", 0.52, 0.45),
    "caliper_red": ("#B8121C", 0.30, 0.10),
    "caliper_gold": ("#C08F2C", 0.26, 0.70),
    "caliper_black": ("#141417", 0.36, 0.20),
    "cap_black": ("#111114", 0.22, 0.25),
    # recolourable colourways of the new designs (owner brief 2026-12-09: more wheels, editable colour)
    "white": ("#E7E8EB", 0.28, 0.20),
    "white_shade": ("#A9ABB2", 0.38, 0.20),
    "bronze": ("#8D5E32", 0.30, 0.65),
    "bronze_shade": ("#563519", 0.40, 0.60),
    "violet": ("#6F6489", 0.30, 0.45),
    "violet_shade": ("#3D3550", 0.40, 0.40),
    "gold": ("#C6A04A", 0.26, 0.85),
    "gold_shade": ("#7C6228", 0.36, 0.80),
}
# Swatches whose colour the player can change at run time (shader + paint mask): every painted swatch.
PAINT_KEYS = {"crimson", "crimson_shade", "cyan", "cyan_shade", "silver", "silver_shade", "gunmetal",
              "gunmetal_shade", "white", "white_shade", "bronze", "bronze_shade", "violet", "violet_shade",
              "gold", "gold_shade"}
SWATCH_ORDER = list(SWATCHES)
SWATCH_COLS = 8
CELL = 1.0 / 16.0
TREAD_V = (0.752, 0.998)
SIDE_RIBS_V = (0.627, 0.748)
SIDE_PLAIN_V = (0.502, 0.623)
TREAD_REPEATS = 6           # texture repeats around the tyre
PITCHES_PER_REPEAT = 8      # 48 tread pitches around the tyre
REF_FIT = "225_45r16_8j"    # tread / sidewall textures are authored on this size


# The atlas grows by whole 1024 px blocks stacked in V ("old space": block 0 is the original 1024 px layout,
# v in 0..1; block b covers v in b..b+1). Every mesh UV is divided by TEX_BLOCKS when it is written out, so
# adding a block never moves what is already there. Block 0 is full (swatches, tyre strips, slots 0-5).
# Block 1: row 0 = 64 more swatch cells (16 x 4), rows 1-3 = face slots 6-17. Blocks 2+: 16 face slots each.
# Raise ATLAS_BLOCKS (the build asserts every slot fits) for the next batch of wheels; the manifest records it.
ATLAS_BLOCKS = 2
FIRST_NEW_SLOT = 6
SWATCH_BASE_CELLS = SWATCH_COLS * 4          # block 0 swatch cells (v 0..0.25)


def swatch_cell(key):
    i = SWATCH_ORDER.index(key)
    if i >= SWATCH_BASE_CELLS:
        j = i - SWATCH_BASE_CELLS
        return ((j % 16) + 0.5) * CELL, 1.0 + ((j // 16) + 0.5) * CELL
    return ((i % SWATCH_COLS) + 0.5) * CELL, ((i // SWATCH_COLS) + 0.5) * CELL


def swatch_pixel_cell(key):
    """(column, bottom-up row) of the 64 px cell in the full atlas (row 0 = bottom)."""
    u, v = swatch_cell(key)
    return int(u / CELL), int(v / CELL)


def slot_rect(slot):
    if slot >= FIRST_NEW_SLOT:
        i = slot - FIRST_NEW_SLOT
        if i < 12:
            return 0.25 * (i % 4), 1.0 + 0.25 * (1 + i // 4), 0.25
        j = i - 12
        return 0.25 * (j % 4), 2.0 + (j // 16) + 0.25 * ((j % 16) // 4), 0.25
    if slot >= 4:       # slots 4-5: the free band left of the face bakes (swatches end at v 0.25)
        return 0.25 * (slot % 2), 0.25, 0.25
    return 0.5 + 0.25 * (slot % 2), 0.25 * (slot // 2), 0.25


# ------------------------------------------------------------------ fitments
# Rim width J (inch, between the flange inner faces) inside the ETRTO range for
# each tyre; ET (mm, + = mounting face outboard of the centre plane) chosen for
# deep lips under the A86 widebody arches. Tyre sizes are the owner's table
# (A86_WORKSHOP_MASTER.md): KITSUNE 225/45 R16 + 245/40 R16, KAIJU 235/45 R16 +
# 265/40 R17.
FITMENTS = {
    "225_45r16_8j": {"label": "225/45 R16 on 16x8J ET0", "section_mm": 225, "aspect": 45, "rim_in": 16,
                     "width_in": 8.0, "et_mm": 0, "caliper": "caliper_red", "rotor_mm": 280},
    "245_40r16_9j": {"label": "245/40 R16 on 16x9J ET-8", "section_mm": 245, "aspect": 40, "rim_in": 16,
                     "width_in": 9.0, "et_mm": -8, "caliper": "caliper_red", "rotor_mm": 276},
    "235_45r16_8_5j": {"label": "235/45 R16 on 16x8.5J ET-5", "section_mm": 235, "aspect": 45, "rim_in": 16,
                       "width_in": 8.5, "et_mm": -5, "caliper": "caliper_gold", "rotor_mm": 284},
    "265_40r17_9_5j": {"label": "265/40 R17 on 17x9.5J ET-12", "section_mm": 265, "aspect": 40, "rim_in": 17,
                       "width_in": 9.5, "et_mm": -12, "caliper": "caliper_gold", "rotor_mm": 304},
    # Stretched fitments (owner brief 2026-12-09, reference photo 1): the tyre section is 35-60 mm NARROWER than
    # the rim, so the sidewall leans in from the bead and the polished lip stands proud. Rolling radius stays
    # within ~4 % of the car's data (the game rescales a wheel by radius / tyre_radius). Rear rims are wider.
    # Both A86 cars share these two sizes (KITSUNE's rear is scaled 0.96).
    "185_55r16_9_5j": {"label": "185/55 R16 stretched on 16x9.5J ET-8", "stretch": True, "section_mm": 185, "aspect": 55, "rim_in": 16,
                       "width_in": 9.5, "et_mm": -8, "caliper": "caliper_gold", "rotor_mm": 284},
    "215_45r17_11j": {"label": "215/45 R17 stretched on 17x11J ET-15", "stretch": True, "section_mm": 215, "aspect": 45, "rim_in": 17,
                      "width_in": 11.0, "et_mm": -15, "caliper": "caliper_gold", "rotor_mm": 304},
    # The other cars (one radius per car in their data): E30 16 in, Lada 18 in, RYU-32 20 in.
    "195_45r16_9j": {"label": "195/45 R16 stretched on 16x9J ET0", "stretch": True, "section_mm": 195, "aspect": 45, "rim_in": 16,
                     "width_in": 9.0, "et_mm": 0, "caliper": "caliper_black", "rotor_mm": 260},
    "185_35r18_9j": {"label": "185/35 R18 stretched on 18x9J ET0", "stretch": True, "section_mm": 185, "aspect": 35, "rim_in": 18,
                     "width_in": 9.0, "et_mm": 0, "caliper": "caliper_black", "rotor_mm": 280},
    "215_35r20_10j": {"label": "215/35 R20 stretched on 20x10J ET-10", "stretch": True, "section_mm": 215, "aspect": 35, "rim_in": 20,
                      "width_in": 10.0, "et_mm": -10, "caliper": "caliper_red", "rotor_mm": 330},
}

# ------------------------------------------------------------------ designs
DESIGNS = {
    "wheel_tri03_crimson": {
        "name": "TRI-03 CRIMSON", "face": "tri", "lugs": 4, "pcd_mm": 100.0, "bore_mm": 54.1,
        "lip": "painted", "slot": 0, "bake_fit": "225_45r16_8j",
        "fitments": ["225_45r16_8j", "245_40r16_9j", "185_55r16_9_5j", "215_45r17_11j", "185_35r18_9j"],
        "keys": {"face": "crimson", "shade": "crimson_shade", "lip": "crimson", "dish": "crimson",
                 "nut": "nut_black", "cap": "crimson", "cap_ring": "polished"},
        "note": "KITSUNE deep-dish red three-spoke: exact 120-degree repetition, broad crowned spokes with "
                "rounded edges, painted deep lip, 4x100 hub."},
    "wheel_mesh_cyan": {
        "name": "MESH CYAN", "face": "mesh", "lugs": 4, "pcd_mm": 100.0, "bore_mm": 54.1,
        "lip": "step_polished", "slot": 1, "bake_fit": "235_45r16_8_5j",
        "fitments": ["235_45r16_8_5j", "265_40r17_9_5j", "185_55r16_9_5j", "215_45r17_11j"],
        "keys": {"face": "cyan", "shade": "cyan_shade", "lip": "polished", "dish": "machined",
                 "nut": "nut_black", "cap": "cap_black", "cap_ring": "polished"},
        "note": "KAIJU vivid turquoise cross-laced mesh: open lattice geometry (24 + 24 crossing bars on "
                "log spirals), exact 15-degree repetition, polished deep step lip, 4x100 hub (A86 family "
                "bolt pattern)."},
    "wheel_mesh_silver": {
        "name": "MESH SILVER", "face": "mesh", "lugs": 4, "pcd_mm": 100.0, "bore_mm": 54.1,
        "lip": "step_polished", "slot": 4, "bake_fit": "235_45r16_8_5j",
        "fitments": ["195_45r16_9j", "185_35r18_9j", "215_35r20_10j"],
        "keys": {"face": "silver", "shade": "silver_shade", "lip": "polished", "dish": "machined",
                 "nut": "nut_chrome", "cap": "silver", "cap_ring": "polished"},
        "note": "The KAIJU cross-laced mesh in silver with the polished step lip: the stretched-tyre wheel of the "
                "E30 (16 in) and the Lada (18 in), replacing their two flat legacy wheels."},
    "wheel_tri03_gunmetal": {
        "name": "TRI-03 GUNMETAL", "face": "tri", "lugs": 4, "pcd_mm": 100.0, "bore_mm": 54.1,
        "lip": "painted", "slot": 5, "bake_fit": "225_45r16_8j",
        "fitments": ["195_45r16_9j", "185_35r18_9j", "215_35r20_10j"],
        "keys": {"face": "gunmetal", "shade": "gunmetal_shade", "lip": "gunmetal", "dish": "gunmetal",
                 "nut": "nut_chrome", "cap": "gunmetal", "cap_ring": "polished"},
        "note": "The KITSUNE three-spoke in gloss gunmetal with a painted deep lip: the stretched-tyre wheel that "
                "replaces the legacy NW DEEP DISH on the E30, the Lada and the RYU-32."},
    "wheel_five05_silver": {
        "name": "FIVE-05 SILVER", "face": "five", "lugs": 5, "pcd_mm": 114.3, "bore_mm": 60.1,
        "lip": "step_polished", "slot": 2, "bake_fit": "225_45r16_8j",
        "fitments": ["225_45r16_8j", "245_40r16_9j", "185_55r16_9_5j", "215_45r17_11j", "215_35r20_10j"],
        "keys": {"face": "silver", "shade": "silver_shade", "lip": "polished", "dish": "machined",
                 "nut": "nut_chrome", "cap": "silver", "cap_ring": "polished"},
        "note": "Five-spoke from the new high-poly reference: measured flat face and deep dish, 72-degree "
                "repetition, five lugs on the spoke centre lines as measured (5x114.3; the source bolt "
                "circle scales to ~131 mm at 16 in, see the measurement report)."},
    "wheel_five05_black": {
        "name": "FIVE-05 BLACK", "face": "five", "lugs": 5, "pcd_mm": 114.3, "bore_mm": 60.1,
        "lip": "step_polished", "slot": 3, "bake_fit": "225_45r16_8j",
        "fitments": ["225_45r16_8j", "245_40r16_9j", "185_55r16_9_5j", "215_45r17_11j"],
        "keys": {"face": "gunmetal", "shade": "gunmetal_shade", "lip": "polished", "dish": "machined",
                 "nut": "nut_black", "cap": "gunmetal", "cap_ring": "polished"},
        "note": "FIVE-05 in gloss gunmetal black with a polished lip."},
    "wheel_six06_bronze": {
        "name": "SIX-06 BRONZE", "face": "spoke", "lugs": 4, "pcd_mm": 100.0, "bore_mm": 54.1, "spoke": {"n": 6, "hw_in": 0.024, "hw_out": 0.017, "f_in": 0.014, "f_out": 0.012},
        "lip": "step_polished", "slot": 6, "bake_fit": "225_45r16_8j",
        "fitments": ["185_55r16_9_5j", "215_45r17_11j", "195_45r16_9j", "185_35r18_9j", "215_35r20_10j"],
        "keys": {"face": "bronze", "shade": "bronze_shade", "lip": "polished", "dish": "machined", "nut": "nut_chrome", "cap": "bronze", "cap_ring": "polished"},
        "note": "Six straight spokes, flat face, polished step lip; bronze paint (colour editable in the garage)."},
    "wheel_seven07_white": {
        "name": "SEVEN-07 WHITE", "face": "spoke", "lugs": 5, "pcd_mm": 114.3, "bore_mm": 60.1, "spoke": {"n": 7, "hw_in": 0.019, "hw_out": 0.014, "f_in": 0.012, "f_out": 0.011},
        "lip": "painted", "slot": 7, "bake_fit": "225_45r16_8j",
        "fitments": ["185_55r16_9_5j", "215_45r17_11j", "195_45r16_9j", "185_35r18_9j", "215_35r20_10j"],
        "keys": {"face": "white", "shade": "white_shade", "lip": "white", "dish": "white", "nut": "nut_chrome", "cap": "white", "cap_ring": "polished"},
        "note": "Seven slim spokes with a deep painted lip: the white dish-wheel look of the old Lada concept, colour editable."},
    "wheel_turbine05_black": {
        "name": "TURBINE-05 BLACK", "face": "spoke", "lugs": 5, "pcd_mm": 114.3, "bore_mm": 60.1, "spoke": {"n": 5, "hw_in": 0.030, "hw_out": 0.016, "f_in": 0.016, "f_out": 0.012, "sweep_deg": 18.0},
        "lip": "step_polished", "slot": 8, "bake_fit": "225_45r16_8j",
        "fitments": ["185_55r16_9_5j", "215_45r17_11j", "195_45r16_9j", "185_35r18_9j", "215_35r20_10j"],
        "keys": {"face": "gunmetal", "shade": "gunmetal_shade", "lip": "polished", "dish": "machined", "nut": "nut_chrome", "cap": "gunmetal", "cap_ring": "polished"},
        "note": "Five raked, swept spokes (18 degrees of sweep) in gloss black with a polished lip; colour editable."},
    "wheel_dish06_blackgold": {
        "name": "DISH-06 BLACK GOLD", "face": "spoke", "lugs": 4, "pcd_mm": 100.0, "bore_mm": 54.1, "spoke": {"n": 6, "hw_in": 0.030, "hw_out": 0.024, "f_in": 0.016, "f_out": 0.014, "dish_m": 0.006},
        "lip": "painted", "slot": 9, "bake_fit": "225_45r16_8j",
        "fitments": ["185_55r16_9_5j", "215_45r17_11j", "195_45r16_9j", "185_35r18_9j", "215_35r20_10j"],
        "keys": {"face": "gunmetal", "shade": "gunmetal_shade", "lip": "gold", "dish": "gold", "nut": "nut_chrome", "cap": "gold", "cap_ring": "polished"},
        "note": "Six broad spokes in black with a gold painted deep lip (the old NW DEEP DISH colours); colour editable."},
    "wheel_mesh18_violet": {
        "name": "MESH-18 VIOLET", "face": "mesh", "lugs": 4, "pcd_mm": 100.0, "bore_mm": 54.1, "mesh_n": 18,
        "lip": "step_polished", "slot": 10, "bake_fit": "235_45r16_8_5j",
        "fitments": ["185_55r16_9_5j", "215_45r17_11j", "195_45r16_9j", "185_35r18_9j", "215_35r20_10j"],
        "keys": {"face": "violet", "shade": "violet_shade", "lip": "polished", "dish": "machined", "nut": "nut_chrome", "cap": "violet", "cap_ring": "polished"},
        "note": "Coarse cross-laced mesh (18-fold) in grey-violet with a polished lip, after the old Lada mesh; colour editable."},
    "wheel_mesh12_gold": {
        "name": "MESH-12 GOLD", "face": "mesh", "lugs": 4, "pcd_mm": 100.0, "bore_mm": 54.1, "mesh_n": 12,
        "lip": "step_polished", "slot": 11, "bake_fit": "235_45r16_8_5j",
        "fitments": ["185_55r16_9_5j", "215_45r17_11j", "195_45r16_9j", "185_35r18_9j", "215_35r20_10j"],
        "keys": {"face": "gold", "shade": "gold_shade", "lip": "polished", "dish": "machined", "nut": "nut_black", "cap": "cap_black", "cap_ring": "polished"},
        "note": "Large-diamond cross-laced mesh (12-fold) in gold with a polished lip; colour editable."},
}

# Per LOD. tyre_seg: multiple of TREAD_REPEATS. outline: window outline
# spacing (m). steiner: interior point spacing (m). rim_tol / prof_tol:
# Douglas-Peucker tolerance on the lathe profiles (m).
LODS = {
    "HQ": {"tyre_seg": 72, "prof_tol": 0.0006, "fillet": True, "rim_seg": 72, "rim_tol": 0.0,
           "face": "geo", "outline": 0.0045, "round": 3, "walls": True, "mesh_walls": True, "mesh_round": 1,
           "back": True, "steiner": 0.014, "grooves": True, "ribs": "geometry", "rotor": "full",
           "rotor_seg": 72, "nut": "full", "cap": 36, "cal": 14},
    "LOD0": {"tyre_seg": 30, "prof_tol": 0.004, "fillet": False, "rim_seg": 30, "rim_tol": 0.0025,
             "face": "geo", "outline": 0.013, "round": 1, "walls": True, "mesh_walls": False, "mesh_round": 0,
             "back": False, "steiner": 0.06, "grooves": False, "ribs": "texture", "rotor": "simple",
             "rotor_seg": 18, "nut": "simple", "cap": 10, "cal": 3},
    "LOD1": {"tyre_seg": 24, "prof_tol": 0.005, "fillet": False, "rim_seg": 24, "rim_tol": 0.004,
             "face": "disc", "grooves": False, "ribs": "texture", "rotor": None, "nut": None, "cap": 0, "cal": 0},
    "LOD2": {"tyre_seg": 18, "prof_tol": 0.006, "fillet": False, "rim_seg": 18, "rim_tol": 0.008,
             "face": "disc", "grooves": False, "ribs": "texture", "rotor": None, "nut": None, "cap": 0, "cal": 0},
}
LOD_ORDER = ["HQ", "LOD0", "LOD1", "LOD2"]


# ======================================================================= mesh builder
class MB:
    """Polygons with per-corner positions, normals and UVs."""

    def __init__(self):
        self.chunks = []
        self.nv = 0
        self.F = []
        self.UV = []
        self.N = []

    def verts(self, P):
        P = np.asarray(P, dtype=np.float64).reshape(-1, 3)
        base = self.nv
        self.chunks.append(P)
        self.nv += len(P)
        return base

    def all_verts(self):
        return np.vstack(self.chunks) if self.chunks else np.zeros((0, 3))

    def poly(self, idx, pts, nrms, key, uvs=None):
        """Add a polygon; the winding follows the mean corner normal; swatch UVs when uvs is None."""
        pts = np.asarray(pts, np.float64)
        nrms = np.asarray(nrms, np.float64)
        fn = face_normal(pts)
        if np.dot(fn, nrms.mean(0)) < 0:
            idx = list(reversed(idx))
            nrms = nrms[::-1]
            pts = pts[::-1]
            uvs = list(reversed(uvs)) if uvs is not None else None
            fn = -fn
        if uvs is None:
            uvs = swatch_uvs(key, pts, fn)
        self.F.append(list(idx))
        self.UV.extend([(float(u[0]), float(u[1])) for u in uvs])
        self.N.extend([(float(n[0]), float(n[1]), float(n[2])) for n in nrms])

    def tris(self):
        return sum(len(f) - 2 for f in self.F)

    def append_transformed(self, other, M):
        P = other.all_verts() @ M[:3, :3].T + M[:3, 3]
        base = self.verts(P)
        for f in other.F:
            self.F.append([i + base for i in f])
        self.UV.extend(other.UV)
        if other.N:
            self.N.extend([tuple(map(float, n)) for n in (np.asarray(other.N) @ M[:3, :3].T)])

    def corners(self):
        P = self.all_verts()
        idx = np.fromiter((i for f in self.F for i in f), np.int64)
        return P[idx], np.asarray(self.N, np.float64), np.asarray(self.UV, np.float64)

    def to_object(self, name, material, weld=2e-7, min_dot=0.9995):
        """Create a Blender object. Corners are welded into vertices when they
        coincide AND share the normal, so creases stay crisp (custom split
        normals are preserved exactly) and smooth seams (sector copies, lathe
        rings) join."""
        Pc, Nc, UVc = self.corners()
        Nc = Nc / np.maximum(np.linalg.norm(Nc, axis=1, keepdims=True), 1e-12)
        n = len(Pc)
        pairs = cKDTree(Pc).query_pairs(weld, output_type="ndarray")
        if len(pairs):
            ok = np.einsum("ij,ij->i", Nc[pairs[:, 0]], Nc[pairs[:, 1]]) > min_dot
            pairs = pairs[ok]
        if len(pairs):
            G = coo_matrix((np.ones(len(pairs)), (pairs[:, 0], pairs[:, 1])), shape=(n, n))
        else:
            G = coo_matrix((n, n))
        _, labels = connected_components(G, directed=False)
        uniq, first = np.unique(labels, return_index=True)
        remap = np.empty(labels.max() + 1, np.int64)
        remap[uniq] = np.arange(len(uniq))
        vid = remap[labels]
        verts = Pc[first]
        faces, keep_c = [], []
        c = 0
        for f in self.F:
            k = len(f)
            fv = vid[c:c + k].tolist()
            if len(set(fv)) == k:
                faces.append(fv)
                keep_c.extend(range(c, c + k))
            c += k
        keep_c = np.asarray(keep_c)
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts.tolist(), [], faces)
        uvl = me.uv_layers.new(name="UVMap")
        uv_out = UVc[keep_c].astype(np.float64) * np.array([1.0, 1.0 / ATLAS_BLOCKS])
        uvl.data.foreach_set("uv", uv_out.astype(np.float32).reshape(-1))
        me.materials.append(material)
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        me.normals_split_custom_set(Nc[keep_c].tolist())
        me.update()
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def face_normal(P):
    P = np.asarray(P)
    n = np.zeros(3)
    for i in range(len(P)):
        n += np.cross(P[i], P[(i + 1) % len(P)])
    ln = np.linalg.norm(n)
    return n / ln if ln > 1e-18 else np.array([1.0, 0.0, 0.0])


def swatch_uvs(key, pts, nrm):
    """UVs of a polygon in a solid swatch cell."""
    cu, cv = swatch_cell(key)
    # constant UV per swatch: corners shared between polygons of one finish
    # weld into one vertex (the swatch normal map is flat, so tangents do not
    # matter there)
    return [(cu, cv)] * len(pts)


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    M = np.eye(4)
    M[1, 1], M[1, 2], M[2, 1], M[2, 2] = c, -s, s, c
    return M


def rot2(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s], [s, c]])


def smoothstep(e0, e1, x):
    t = np.clip((np.asarray(x, np.float64) - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ======================================================================= lathe
def auto_sharp(P, deg=40.0):
    out = set()
    for i in range(1, len(P) - 1):
        a = P[i] - P[i - 1]
        b = P[i + 1] - P[i]
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        if la < 1e-9 or lb < 1e-9:
            continue
        if float(np.dot(a, b) / (la * lb)) < math.cos(math.radians(deg)):
            out.add(i)
    return out


def profile_normals(P, outward, sharp):
    """Per-point (before, after) 2D normals of a polyline in (x, r).
    outward=+1: the tangent rotated clockwise, (t_r, -t_x)."""
    n = len(P)
    segn = []
    for i in range(n - 1):
        t = P[i + 1] - P[i]
        ln = np.linalg.norm(t)
        t = t / ln if ln > 1e-15 else np.array([1.0, 0.0])
        segn.append(np.array([t[1], -t[0]]) * outward)
    before, after = [], []
    for i in range(n):
        if i == 0:
            b = a = segn[0]
        elif i == n - 1:
            b = a = segn[-1]
        elif i in sharp:
            b, a = segn[i - 1], segn[i]
        else:
            m = segn[i - 1] + segn[i]
            ln = np.linalg.norm(m)
            m = m / ln if ln > 1e-12 else segn[i]
            b = a = m
        before.append(b)
        after.append(a)
    return before, after


def lathe(mb, prof, seg, key, outward=1, sharp=None, uv_fn=None, flat=False, start=0.0, matrix=None,
          keys=None):
    """Revolve [(x, r), ...] about +X (full turn, `seg` segments from angle
    `start`). Analytic corner normals; `sharp` profile indices split normals
    (default: turns over 40 degrees); `flat` = faceted (hex nuts).
    uv_fn(k, i_point, side, i_seg) gives textured UVs; keys[i_seg] the swatch."""
    P = np.asarray(prof, np.float64)
    if sharp is None:
        sharp = auto_sharp(P)
    th = start + TAU * np.arange(seg) / seg
    c, s = np.cos(th), np.sin(th)
    G = np.stack([np.c_[np.full(seg, x), r * c, r * s] for x, r in P])
    R3 = matrix[:3, :3] if matrix is not None else np.eye(3)
    if matrix is not None:
        G = G @ R3.T + matrix[:3, 3]
    base = mb.verts(G.reshape(-1, 3))
    before, after = profile_normals(P, outward, set(sharp))

    def n3(n2, k):
        return R3 @ np.array([n2[0], n2[1] * c[k], n2[1] * s[k]])
    for i in range(len(P) - 1):
        if np.hypot(*(P[i + 1] - P[i])) < 1e-12:
            continue
        kk = keys[i] if keys is not None else key
        on0, on1 = P[i][1] < 1e-9, P[i + 1][1] < 1e-9
        for k in range(seg):
            k2 = (k + 1) % seg
            idx = [base + i * seg + k, base + i * seg + k2, base + (i + 1) * seg + k2, base + (i + 1) * seg + k]
            pts = [G[i, k], G[i, k2], G[i + 1, k2], G[i + 1, k]]
            if flat:
                fn = face_normal(pts)
                ref = n3(after[i], k)
                fn = fn if np.dot(fn, ref) >= 0 else -fn
                nr = [fn] * 4
            else:
                nr = [n3(after[i], k), n3(after[i], k2), n3(before[i + 1], k2), n3(before[i + 1], k)]
            uvs = None
            if uv_fn is not None:
                uvs = [uv_fn(k, i, 0, i), uv_fn(k, i, 1, i), uv_fn(k, i + 1, 1, i), uv_fn(k, i + 1, 0, i)]
            if on0 or on1:
                drop = 1 if on0 else 2
                sel = [j for j in range(4) if j != drop]
                idx = [idx[j] for j in sel]
                pts = [pts[j] for j in sel]
                nr = [nr[j] for j in sel]
                uvs = [uvs[j] for j in sel] if uvs is not None else None
            mb.poly(idx, pts, nr, kk, uvs)
    return base


def dp_keep(P, eps):
    P = np.asarray(P, np.float64)
    n = len(P)
    if eps <= 0:
        return np.arange(n)
    keep = np.zeros(n, bool)
    keep[0] = keep[-1] = True
    stack = [(0, n - 1)]
    while stack:
        a, b = stack.pop()
        if b <= a + 1:
            continue
        ab = P[b] - P[a]
        L = max(np.hypot(*ab), 1e-15)
        q = P[a + 1:b] - P[a]
        d = np.abs(ab[0] * q[:, 1] - ab[1] * q[:, 0]) / L
        i = int(np.argmax(d))
        if d[i] > eps:
            keep[a + 1 + i] = True
            stack += [(a, a + 1 + i), (a + 1 + i, b)]
    return np.where(keep)[0]


def fillet_profile(P, radius, k=2, min_turn=35.0):
    P = np.asarray(P, np.float64)
    out = [P[0]]
    for i in range(1, len(P) - 1):
        a = P[i - 1] - P[i]
        b = P[i + 1] - P[i]
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        if la < 1e-6 or lb < 1e-6:
            out.append(P[i])
            continue
        a, b = a / la, b / lb
        ang = math.acos(max(-1.0, min(1.0, float(np.dot(a, b)))))
        if math.pi - ang < math.radians(min_turn):
            out.append(P[i])
            continue
        rr = min(radius, 0.4 * min(la, lb) * math.tan(ang / 2))
        d = rr / math.tan(ang / 2)
        s0, e0 = P[i] + a * d, P[i] + b * d
        for j in range(k + 1):
            t = j / k
            out.append((1 - t) ** 2 * s0 + 2 * (1 - t) * t * P[i] + t * t * e0)
    out.append(P[-1])
    return np.asarray(out)


# ======================================================================= sizes
class Fit:
    def __init__(self, key):
        f = FITMENTS[key]
        self.key = key
        self.f = f
        self.W = f["section_mm"] / 1000.0
        self.H = self.W * f["aspect"] / 100.0
        self.r_seat = f["rim_in"] * INCH / 2
        self.R = self.r_seat + self.H
        self.x_fi = f["width_in"] * INCH / 2           # flange inner face
        self.t_fl = 0.0085
        self.x_fo = self.x_fi + self.t_fl              # flange outer face
        self.r_ft = self.r_seat + 0.0175               # J flange, 17.5 mm
        self.rr_fl = 0.0045
        self.x_m = f["et_mm"] / 1000.0                 # mounting face (ET)
        self.r_barrel = self.r_seat - 0.016
        self.rotor_r = f["rotor_mm"] / 2000.0


def load_profile():
    with open(PROFILE_JSON, encoding="utf-8") as fh:
        return json.load(fh)


# ======================================================================= tyre
def tyre_half_profile(fit, meas):
    """+X half of the tyre in metres, bead (flange wrap) -> crown centre."""
    tp = meas["tyre_profile_normalised"]
    uv = np.asarray(tp["half_profile_uv_bead_to_crown"], np.float64)
    side = uv[uv[:, 1] <= 0.95].copy()
    crown = uv[uv[:, 1] > 0.95]
    A = np.c_[np.ones(len(crown)), -crown[:, 0] ** 4]
    (v0, c4), *_ = np.linalg.lstsq(A, crown[:, 1], rcond=None)
    side[:, 1] /= v0
    u_sh = float(side[-1, 0])
    us = np.linspace(u_sh, 0.0, 10)[1:]
    crown_fit = np.c_[us, (v0 - c4 * us ** 4) / v0]
    prof_uv = np.vstack([side, crown_fit])
    v_min = (fit.r_ft + 0.0065 - fit.r_seat) / fit.H     # below this: the bead wraps the flange
    prof_uv = prof_uv[prof_uv[:, 1] > v_min]
    v_sh = float(side[-1, 1])
    x_sh = u_sh * fit.W / 2
    pts = []
    for u, v in prof_uv:
        r = fit.r_seat + v * fit.H
        blend = float(smoothstep(v_min, 0.62, v))
        x_src = u * fit.W / 2
        x_low = fit.x_fo + 0.0035 + (u - 0.97) * fit.W / 2 * 0.45     # rim protector ~5-8 mm past the flange
        x = blend * x_src + (1 - blend) * max(x_low, fit.x_fo + 0.0025)
        if fit.f.get("stretch") and v <= v_sh:
            # Stretched tyre: a STRAIGHT sidewall line from the rim protector to the shoulder with a
            # slight outward bulge (never concave), like a real stretched tyre.
            t = (v - v_min) / max(v_sh - v_min, 1e-6)
            x0 = fit.x_fo + 0.0035
            x1 = x_sh
            x = x0 + t * (x1 - x0) + 0.07 * max(x0 - x1, 0.0) * math.sin(math.pi * t)
        pts.append((x, r))
    return np.asarray(bead_profile(fit, True) + pts)


BEAD_CLEARANCE = 0.0015


def bead_profile(fit, detailed, seg=72):
    """The bead wraps the rim flange at a constant BEAD_CLEARANCE: up the
    inner flange face, round its rounded top, over the outer corner (HQ).
    Race LODs use 3 points that stay outside the same offset (hidden at that
    distance). Never simplified, so no LOD touches the rim. Over the flange
    top the clearance grows by the facet sagitta of a `seg` lathe: the tyre's
    flat facets dip inward between its vertices, the rim's vertices do not."""
    rr = fit.rr_fl
    c = BEAD_CLEARANCE + (fit.r_ft + BEAD_CLEARANCE) * (1 - math.cos(math.pi / seg))
    q = (rr + c) * math.sqrt(0.5)
    tail = (fit.x_fo + 0.0030, fit.r_ft + max(0.0040, c + 0.0008))
    if not detailed:
        return [(fit.x_fi - c, fit.r_seat + 0.0010), (fit.x_fi - c, fit.r_ft + c), tail]
    return [(fit.x_fi - c, fit.r_seat + 0.0010), (fit.x_fi - c, fit.r_ft - rr),
            (fit.x_fi + rr - q, fit.r_ft - rr + q), (fit.x_fi + rr, fit.r_ft + c),
            (fit.x_fo - rr, fit.r_ft + c), (fit.x_fo - rr + q, fit.r_ft - rr + q), tail]


N_BEAD = 7          # points of the detailed bead (tyre_half_profile)


def tyre_profile(fit, meas, lod):
    """Full closed profile (+X bead -> crown -> -X bead -> liner) for a LOD."""
    L = LODS[lod]
    half = tyre_half_profile(fit, meas)
    side = half[N_BEAD - 1:]                            # the bead stays exact (rim clearance)
    bead = np.asarray(bead_profile(fit, lod == "HQ", L["tyre_seg"]))
    tol = L["prof_tol"] * (1.6 if fit.f.get("stretch") and lod in ("LOD1", "LOD2") else 1.0)   # stretched tyres have a longer sidewall line
    keep = sorted(set(int(i) for i in dp_keep(side, tol)) | {int(np.argmax(side[:, 0]))})
    side = side[keep][1:]                               # the rim protector (widest point) survives every LOD
    half = np.vstack([bead, side[side[:, 1] > bead[-1, 1] + 0.0003]])
    g = meas["tyre_profile_normalised"]
    gx = g["groove_u"] * fit.W / 2
    gw = float(np.clip(g["groove_width_u"] * fit.W / 2, 0.0085, 0.011))
    gd = float(np.clip(g["groove_depth_v"] * fit.H, 0.005, 0.0075))
    if L["grooves"]:
        xo, xi = gx + gw / 2, gx - gw / 2

        def rr(x):
            return float(np.interp(x, half[::-1, 0], half[::-1, 1]))
        keep = [tuple(p) for p in half if not (xi - 0.0015 < p[0] < xo + 0.0015)]
        groove = [(xo + 0.0015, rr(xo + 0.0015)), (xo, rr(xo) - 0.0008), (xo - 0.0010, rr(xo) - gd),
                  (xi + 0.0008, rr(xi) - gd), (xi, rr(xi) - 0.0005), (xi - 0.0015, rr(xi - 0.0015))]
        half = np.asarray([p for p in keep if p[0] > xo] + groove + [p for p in keep if p[0] < xi])
    if L["fillet"]:
        half = fillet_profile(half, 0.0010, 2, min_turn=60.0)
    if abs(half[-1, 0]) > 1e-9:
        half = np.vstack([half, [0.0, half[-1, 1]]])
    prof = np.vstack([half, half[::-1][1:] * np.array([-1.0, 1.0]), half[:1]])
    return prof, {"groove_x": gx, "groove_w": gw, "groove_d": gd, "crown_radius": float(half[-1, 1]),
                  "x_tread": fit.W / 2 * 0.896}


def build_tyre(mb, fit, meas, lod):
    L = LODS[lod]
    seg = L["tyre_seg"]
    prof, info = tyre_profile(fit, meas, lod)
    nprof = len(prof)
    crown_r, xt = info["crown_radius"], info["x_tread"]
    spr = seg // TREAD_REPEATS
    side_v = SIDE_RIBS_V if L["ribs"] == "texture" else SIDE_PLAIN_V
    r_lo = fit.r_ft
    liner = nprof - 2                                  # last segment: the inner liner

    def region(i_seg):
        if i_seg == liner:
            return "liner"
        m = 0.5 * (prof[i_seg] + prof[i_seg + 1])
        return "tread" if (abs(m[0]) <= xt and m[1] > crown_r - 0.025) else "side"

    def uv_fn(k, i, side, i_seg):
        u = ((k % spr) + side) / spr
        x, r = prof[i]
        reg = region(i_seg)
        if reg == "liner":
            return (u, SIDE_PLAIN_V[0] + 0.004)
        if reg == "tread":
            t = float(np.clip((x + xt) / (2 * xt), 0, 1))
            return (u, TREAD_V[0] + (TREAD_V[1] - TREAD_V[0]) * t)
        t = float(np.clip((r - r_lo) / (crown_r - r_lo), 0, 1))
        return (u, side_v[0] + (side_v[1] - side_v[0]) * t)
    sharp = auto_sharp(prof, 50.0) | {0, liner, liner + 1}
    lathe(mb, prof, seg, "rubber", outward=1, sharp=sharp, uv_fn=uv_fn)
    info["profile"] = prof
    return info


# ======================================================================= face geometry
class FaceSpec:
    def __init__(self, fit, d):
        self.fit, self.d = fit, d
        s = fit.r_seat / (8 * INCH)                     # 1.0 at 16 in
        self.s = s
        self.face = d["face"]
        sp = d.get("spoke", {})
        self.sp = sp
        self.r_bore = d["bore_mm"] / 2000.0 + 0.006
        self.pcd_r = d["pcd_mm"] / 2000.0
        self.n_lugs = d["lugs"]
        if self.face == "tri":
            self.n = 3
            self.r_hub = 0.078 * s
            self.r_out = fit.r_barrel - 0.012
            self.x_hub = fit.x_m + 0.040
            self.x_rim = fit.x_m + 0.048
            self.crown, self.crown_w, self.round = 0.0040, 0.012, 0.0065
        elif self.face in ("five", "spoke"):
            self.n = int(sp.get("n", 5))
            self.r_hub = sp.get("r_hub", 0.090) * s
            self.r_out = fit.r_barrel - 0.010
            self.x_hub = fit.x_m + 0.034
            self.x_rim = fit.x_m + 0.034 + sp.get("dish_m", 0.0)
            self.crown, self.crown_w, self.round = 0.0025, 0.008, 0.0045
        else:
            self.n = int(d.get("mesh_n", 24))
            self.r_hub = 0.084 * s
            self.r_out = fit.r_barrel - 0.008
            self.x_hub = fit.x_m + 0.030
            self.x_rim = fit.x_m + 0.026
            self.crown, self.crown_w, self.round = 0.0016, 0.0035, 0.0016
        self.r_split = self.r_hub - 0.004
        self.x_back = fit.x_m + 0.003                   # back of the hub / spokes
        # the mesh lattice is a thin web (14 mm), the cast spokes are deep
        self.x_back_ann = self.x_rim - 0.014 if self.face == "mesh" else self.x_back
        self.seat_x = self.x_hub - 0.020
        self.lug_rr = 0.0125 if self.n_lugs == 4 else 0.0118

    def base(self, r):
        r = np.asarray(r, np.float64)
        t = smoothstep(self.r_hub, self.r_out, r)
        if self.face == "tri":
            return self.x_hub + (self.x_rim - self.x_hub) * t + 0.005 * np.sin(np.pi * t)
        if self.face == "five":
            return np.full_like(r, self.x_hub)
        if self.face == "spoke":
            return self.x_hub + (self.x_rim - self.x_hub) * t
        return self.x_hub + (self.x_rim - self.x_hub) * t - 0.004 * np.sin(np.pi * t)


def polygon_area(P):
    x, y = P[:, 0], P[:, 1]
    return 0.5 * float(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1)))


def arc_points(c, r, a0, a1, step):
    da = (a1 - a0 + math.pi) % TAU - math.pi
    n = max(int(math.ceil(abs(da) * r / step)), 2)
    return [np.asarray(c, np.float64) + r * np.array([math.cos(a0 + da * j / n), math.sin(a0 + da * j / n)])
            for j in range(n + 1)]


def line_circle(p0, d, R, near):
    b = float(np.dot(p0, d))
    cc = float(np.dot(p0, p0)) - R * R
    disc = b * b - cc
    if disc < 0:
        raise ValueError("line misses circle")
    pts = [p0 + t * d for t in (-b - math.sqrt(disc), -b + math.sqrt(disc))]
    return min(pts, key=lambda p: float(np.linalg.norm(p - near)))


def spoke_window(fs, hw_in, hw_out, r_in, r_out, f_in, f_out, sweep, step):
    """Window between spoke 0 (centre line from (r_split, 0 deg) to r_out at
    angle `sweep`) and spoke 1; straight edges with circular fillets."""
    period = TAU / fs.n
    c0 = np.array([fs.r_split, 0.0])
    c1 = fs.r_out * np.array([math.cos(sweep), math.sin(sweep)])

    def edge(k, side):
        R = rot2(period * k)
        a, b = R @ c0, R @ c1
        d = (b - a) / np.linalg.norm(b - a)
        n = np.array([-d[1], d[0]]) * side
        p_in = line_circle(a, d, r_in, a)
        p_out = line_circle(a, d, r_out, b)
        e0, e1 = p_in + n * hw_in, p_out + n * hw_out
        return e0, (e1 - e0) / np.linalg.norm(e1 - e0)
    eA, dA = edge(0, +1)
    eB, dB = edge(1, -1)
    nA = np.array([-dA[1], dA[0]])
    nB = -np.array([-dB[1], dB[0]])

    def fillet(e, d, n, R, rad, inner):
        cen = line_circle(e + n * rad, d, R + rad if inner else R - rad, e if inner else e + d)
        return cen, cen - n * rad, cen / np.linalg.norm(cen) * R

    cAi, lAi, qAi = fillet(eA, dA, nA, r_in, f_in, True)
    cAo, lAo, qAo = fillet(eA, dA, nA, r_out, f_out, False)
    cBo, lBo, qBo = fillet(eB, dB, nB, r_out, f_out, False)
    cBi, lBi, qBi = fillet(eB, dB, nB, r_in, f_in, True)

    def ang(p, c=(0.0, 0.0)):
        return math.atan2(p[1] - c[1], p[0] - c[0])

    def line(a, b):
        n = max(int(np.linalg.norm(b - a) / step), 1)
        return [a + (b - a) * t for t in np.linspace(0, 1, n + 1)][1:-1]
    pts = []
    pts += arc_points(cAi, f_in, ang(qAi, cAi), ang(lAi, cAi), step * 0.5)
    pts += line(lAi, lAo)
    pts += arc_points(cAo, f_out, ang(lAo, cAo), ang(qAo, cAo), step * 0.5)
    pts += arc_points((0, 0), r_out, ang(qAo), ang(qBo), step)[1:-1]
    pts += arc_points(cBo, f_out, ang(qBo, cBo), ang(lBo, cBo), step * 0.5)
    pts += line(lBo, lBi)
    pts += arc_points(cBi, f_in, ang(lBi, cBi), ang(qBi, cBi), step * 0.5)
    pts += arc_points((0, 0), r_in, ang(qBi), ang(qAi), step)[1:-1]
    P = np.asarray(pts)
    keep = np.r_[True, np.linalg.norm(np.diff(P, axis=0), axis=1) > step * 0.2]
    P = P[keep]
    if np.linalg.norm(P[0] - P[-1]) < step * 0.2:
        P = P[:-1]
    if polygon_area(P) < 0:
        P = P[::-1]
    return P, c0, c1


def rounded_convex(corners, radius, k):
    """Polygon with circular fillets; radius is a number or one per corner
    (0 keeps that corner sharp)."""
    C = np.asarray(corners, np.float64)
    n = len(C)
    rad = np.broadcast_to(np.asarray(radius, np.float64), (n,)).copy()
    if polygon_area(C) < 0:
        C, rad = C[::-1], rad[::-1]
    if k <= 0 or rad.max() <= 0:
        return C
    out = []
    for i in range(n):
        p0, p1, p2 = C[i - 1], C[i], C[(i + 1) % n]
        a, b = p0 - p1, p2 - p1
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        if la < 1e-9 or lb < 1e-9:
            continue
        a, b = a / la, b / lb
        ang = math.acos(max(-1.0, min(1.0, float(np.dot(a, b)))))
        if ang > math.pi - 1e-3 or rad[i] <= 0:
            out.append(p1)
            continue
        rr = min(rad[i], 0.45 * min(la, lb) * math.tan(ang / 2))
        dd = rr / math.tan(ang / 2)
        s0, e0 = p1 + a * dd, p1 + b * dd
        bis = (a + b) / np.linalg.norm(a + b)
        cen = p1 + bis * (rr / math.sin(ang / 2))
        a0 = math.atan2(s0[1] - cen[1], s0[0] - cen[0])
        a1 = math.atan2(e0[1] - cen[1], e0[0] - cen[0])
        da = (a1 - a0 + math.pi) % TAU - math.pi
        for j in range(k + 1):
            t = a0 + da * j / k
            out.append(cen + rr * np.array([math.cos(t), math.sin(t)]))
    return np.asarray(out)


def clip_band(poly, lo, hi):
    def clip(P, keep, val):
        out = []
        for i in range(len(P)):
            a, b = P[i], P[(i + 1) % len(P)]
            ka, kb = keep(a), keep(b)
            if ka:
                out.append(a)
            if ka != kb:
                t = (val - a[1]) / (b[1] - a[1])
                out.append((a[0] + (b[0] - a[0]) * t, val))
        return out
    P = clip(poly, lambda p: p[1] >= lo, lo)
    if len(P) < 3:
        return None
    P = clip(P, lambda p: p[1] <= hi, hi)
    return P if len(P) >= 3 else None


def resample_closed(P, step):
    P = np.asarray(P, np.float64)
    Q = np.vstack([P, P[:1]])
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]
    n = max(int(round(d[-1] / step)), 6)
    s = np.linspace(0, d[-1], n, endpoint=False)
    return np.c_[np.interp(s, d, Q[:, 0]), np.interp(s, d, Q[:, 1])]


def logpolar_to_plane(tr):
    tr = np.asarray(tr)
    return np.c_[np.exp(tr[:, 1]) * np.cos(tr[:, 0]), np.exp(tr[:, 1]) * np.sin(tr[:, 0])]


def mesh_lattice(fs, step, round_k, densify):
    """Cross-laced lattice in log-polar (theta, rho = ln r) space: bars along
    theta +- rho = const, so the diamonds keep their shape and shrink towards
    the hub like a real mesh wheel (conformal map). Returns the windows around
    the canonical sector, the sector boundary (a zigzag along bar centre
    lines, inner -> outer, ending at angle 0) and the period."""
    M = fs.n
    dth = TAU / M
    hw = dth / 2
    rho_in, rho_out = math.log(fs.r_split), math.log(fs.r_out)
    bar = 0.0060
    rho0 = rho_in - 2 * hw
    nodes = []
    j = 0
    while rho0 + (j - 1) * hw < rho_out + 2 * hw:
        nodes.append((hw if j % 2 == 0 else 0.0, rho0 + j * hw))
        j += 1
    nodes = np.asarray(nodes)

    def at_rho(rv):
        for i in range(len(nodes) - 1):
            a, b = nodes[i], nodes[i + 1]
            if a[1] <= rv <= b[1]:
                return a + (b - a) * (rv - a[1]) / (b[1] - a[1]), i
        raise ValueError(rv)
    p_in, i_in = at_rho(rho_in)
    p_out, i_out = at_rho(rho_out)
    shift = -p_out[0]
    path = [p_in] + [nodes[i] for i in range(i_in + 1, i_out + 1)] + [p_out]
    path = [np.array([p[0] + shift, p[1]]) for p in path]
    dense = []
    for a, b in zip(path[:-1], path[1:]):
        n = max(int(math.ceil(abs(b[1] - a[1]) * math.exp(b[1]) * 1.42 / step)), 1)
        for t in np.linspace(0, 1, n, endpoint=False):
            dense.append(a + (b - a) * t)
    dense.append(path[-1])
    boundary = logpolar_to_plane(dense)
    lo = rho_in + (bar * 0.85) / fs.r_split
    hi = rho_out - (bar * 0.85) / fs.r_out
    wins = []
    # cell centres: rho = rho0 + (2i+1) hw -> theta = hw ; rho = rho0 + 2i hw -> theta = 0 (mod dth)
    jmax = int((rho_out - rho0) / hw) + 2
    for jj in range(0, jmax + 1):
        rho_c = rho0 + jj * hw
        th_c = (hw if jj % 2 == 1 else 0.0) + shift
        r_c = math.exp(rho_c)
        ins = (bar / r_c) * 0.5 * math.sqrt(2)
        for kk in (-1, 0, 1):
            tc = th_c + kk * dth
            dia = [(tc + hw - ins, rho_c), (tc, rho_c + hw - ins), (tc - hw + ins, rho_c), (tc, rho_c - hw + ins)]
            poly = clip_band(dia, lo, hi)
            if poly is None:
                continue
            Pp = np.asarray(poly)
            if abs(polygon_area(Pp)) < (0.10 * dth) ** 2:
                continue
            rp = rounded_convex(Pp, 0.16 * hw, round_k)
            if densify:
                dd = []
                for a, b in zip(rp, np.roll(rp, -1, axis=0)):
                    seglen = math.exp(0.5 * (a[1] + b[1])) * float(np.hypot(*(b - a)))
                    n = max(int(math.ceil(seglen / step)), 1)
                    for t in np.linspace(0, 1, n, endpoint=False):
                        dd.append(a + (b - a) * t)
                rp = np.asarray(dd)
            pl = logpolar_to_plane(rp)
            if polygon_area(pl) < 0:
                pl = pl[::-1]
            wins.append(pl)
    return wins, boundary, dth


def sector_loop(boundary, period, n_out_sector, n_in_sector, r_out, r_in):
    """Closed loop of one sector: boundary B (inner -> outer), outer arc,
    rotated boundary reversed, inner arc."""
    B = np.asarray(boundary)
    RB = B @ rot2(period).T
    a_out = math.atan2(B[-1, 1], B[-1, 0])
    a_in = math.atan2(B[0, 1], B[0, 0])
    outer = [r_out * np.array([math.cos(a_out + period * j / n_out_sector), math.sin(a_out + period * j / n_out_sector)])
             for j in range(1, n_out_sector)]
    inner = [r_in * np.array([math.cos(a_in + period * j / n_in_sector), math.sin(a_in + period * j / n_in_sector)])
             for j in range(n_in_sector - 1, 0, -1)]
    parts = [B]
    if outer:
        parts.append(np.asarray(outer))
    parts.append(RB[::-1])
    if inner:
        parts.append(np.asarray(inner))
    return np.vstack(parts), a_out, a_in


def contains(poly, Q):
    return MplPath(np.asarray(poly)).contains_points(np.atleast_2d(Q))


def cdt(loops, steiner):
    verts, edges = [], []
    for L in loops:
        base = len(verts)
        verts.extend([Vector((float(p[0]), float(p[1]))) for p in L])
        n = len(L)
        edges.extend([(base + i, base + (i + 1) % n) for i in range(n)])
    verts.extend([Vector((float(p[0]), float(p[1]))) for p in steiner])
    res = delaunay_2d_cdt(verts, edges, [], 0, 1e-10)
    pts = np.array([[v.x, v.y] for v in res[0]])
    return pts, [tuple(f) for f in res[2]]


def triangulate_region(loop, holes, spacing, r_min, r_max):
    """CDT of `loop` minus `holes` with Steiner points on staggered rings."""
    st = []
    if spacing > 0:
        allb = np.vstack([resample_closed(loop, spacing * 0.25)] + [np.asarray(h) for h in holes])
        tree = cKDTree(allb)
        r = r_min + spacing * 0.5
        ring = 0
        cand = []
        while r < r_max - spacing * 0.3:
            n = max(int(TAU * r / spacing), 6)
            off = 0.5 * (ring % 2)
            a = TAU * (np.arange(n) + off) / n
            cand.append(np.c_[r * np.cos(a), r * np.sin(a)])
            r += spacing
            ring += 1
        if cand:
            C = np.vstack(cand)
            ok = contains(loop, C)
            for h in holes:
                ok &= ~contains(h, C)
            ok &= tree.query(C)[0] > spacing * 0.45
            st = C[ok]
    pts, tris = cdt([loop] + list(holes), st)
    T = np.asarray(tris)
    cen = pts[T].mean(1)
    e1 = pts[T[:, 1]] - pts[T[:, 0]]
    e2 = pts[T[:, 2]] - pts[T[:, 0]]
    area = 0.5 * np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0])
    ok = contains(loop, cen) & (area > 1e-11)       # CDT may emit slivers along collinear hull edges
    for h in holes:
        ok &= ~contains(h, cen)
    return pts, [tuple(t) for t in T[ok]]


class HeightField:
    """Front surface x(y, z). 'annulus': design base + pillow crown away from
    the window edges, forced to the full crown towards the hub and faded at the
    outer ring. 'hub': flat plateau at base + crown. Both agree on the split
    ring, so the regions join exactly."""

    def __init__(self, fs, windows, mode):
        self.fs, self.mode = fs, mode
        if mode == "annulus":
            dense = np.vstack([resample_closed(w, 0.0006) for w in windows])
            self.tree = cKDTree(dense)

    def x(self, Q):
        fs = self.fs
        Q = np.atleast_2d(Q)
        r = np.hypot(Q[:, 0], Q[:, 1])
        if self.mode == "hub":
            return fs.base(r) + fs.crown
        dd, _ = self.tree.query(Q)
        pill = smoothstep(0.0, fs.crown_w, dd)
        pill = np.maximum(pill, 1.0 - smoothstep(fs.r_split + 0.002, fs.r_split + 0.016, r))
        fade = smoothstep(fs.r_out, fs.r_out - 0.014, r)
        return fs.base(r) + fs.crown * pill * fade

    def normal(self, Q, h=1.2e-4):
        Q = np.atleast_2d(Q)
        gy = (self.x(Q + [h, 0]) - self.x(Q - [h, 0])) / (2 * h)
        gz = (self.x(Q + [0, h]) - self.x(Q - [0, h])) / (2 * h)
        n = np.c_[np.ones(len(Q)), -gy, -gz]
        return n / np.linalg.norm(n, axis=1, keepdims=True)


def face_layout(fs, lod):
    """Windows, sector boundaries, ring counts and lug holes for one LOD."""
    L = LODS[lod] if LODS[lod]["face"] == "geo" else LODS["HQ"]
    step = L["outline"]
    s = fs.s
    if fs.face == "mesh":
        wins_c, boundary, period = mesh_lattice(fs, step, 2 if L["mesh_round"] else 0, False)
    else:
        if fs.face == "tri":
            w, c0, c1 = spoke_window(fs, 0.030 * s, 0.022 * s, fs.r_hub + 0.006, fs.r_out - 0.006,
                                     0.018 * s, 0.030 * s, math.radians(-10.0), step)
        elif fs.face == "spoke":
            sp = fs.sp
            w, c0, c1 = spoke_window(fs, sp.get("hw_in", 0.026) * s, sp.get("hw_out", 0.020) * s,
                                     fs.r_hub + 0.004, fs.r_out - 0.005, sp.get("f_in", 0.015) * s,
                                     sp.get("f_out", 0.013) * s, math.radians(sp.get("sweep_deg", 0.0)), step)
        else:
            w, c0, c1 = spoke_window(fs, 0.026 * s, 0.020 * s, fs.r_hub + 0.004, fs.r_out - 0.005,
                                     0.015 * s, 0.013 * s, 0.0, step)
        period = TAU / fs.n
        nb = max(int(np.linalg.norm(c1 - c0) / (step * 0.8)), 2)
        boundary = np.array([c0 + (c1 - c0) * t for t in np.linspace(0, 1, nb + 1)])
        wins_c = [w]
    n_out_sector = max(int(L["rim_seg"] / fs.n), 1)
    n_split_sector = max(int(math.ceil(TAU * fs.r_split / (step * 1.1) / fs.n)), 1)
    while (n_split_sector * fs.n) % (2 * fs.n_lugs):
        n_split_sector += 1
    n_split = n_split_sector * fs.n
    loop, a_out, a_split = sector_loop(boundary, period, n_out_sector, n_split_sector, fs.r_out, fs.r_split)
    # the canonical sector's own windows; the full set = its exact rotations
    wins_sector = [w for w in wins_c if contains(loop, w.mean(0)[None, :])[0]]
    all_windows = [w @ rot2(period * k).T for k in range(fs.n) for w in wins_sector]
    lug_period = TAU / fs.n_lugs
    grid = TAU / n_split
    on_spoke = fs.face == "five" or (fs.face == "spoke" and fs.n == fs.n_lugs)
    target = lug_period / 2 if on_spoke else math.pi / 4
    a_b = a_split + grid * round(target / grid)
    lug_phase = a_b - lug_period / 2
    nh = {"HQ": 28, "LOD0": 8}.get(lod, 28)
    holes = []
    for k in range(fs.n_lugs):
        a = lug_phase + lug_period * k
        c = fs.pcd_r * np.array([math.cos(a), math.sin(a)])
        holes.append(np.array([c + fs.lug_rr * np.array([math.cos(t), math.sin(t)])
                               for t in np.linspace(0, TAU, nh, endpoint=False)]))
    return {"period": period, "wins_sector": wins_sector, "all_windows": all_windows, "loop": loop,
            "a_out": a_out, "n_out": n_out_sector * fs.n, "a_split": a_split, "n_split": n_split,
            "a_b": a_b, "lug_phase": lug_phase, "lug_period": lug_period, "holes": holes, "step": step}


def wall(mb, loop, hf, x_bottom, rad, nround, key_top, key_wall):
    """Rounded edge + wall along a closed outline (CCW: hole interior on the
    left). The front surface ends on `loop`; the round curls into the hole,
    then the wall drops to x_bottom."""
    loop = np.asarray(loop)
    n = len(loop)
    nf = hf.normal(loop)
    xf = hf.x(loop)
    tang = np.roll(loop, -1, axis=0) - np.roll(loop, 1, axis=0)
    tang /= np.maximum(np.linalg.norm(tang, axis=1, keepdims=True), 1e-12)
    into = np.c_[-tang[:, 1], tang[:, 0]]
    rows, nrm = [], []
    steps = nround if (nround and rad > 0) else 0
    for j in range(steps + 1):
        phi = (math.pi / 2) * j / steps if steps else 0.0
        off, drop = rad * math.sin(phi), rad * (1 - math.cos(phi))
        rows.append(np.c_[xf - drop, loop + into * off])
        v = nf * math.cos(phi) + np.c_[np.zeros(n), into] * math.sin(phi)
        nrm.append(v / np.linalg.norm(v, axis=1, keepdims=True))
    last = rad if steps else 0.0
    rows.append(np.c_[np.minimum(np.full(n, x_bottom), xf - last - 0.001), loop + into * last])
    nrm.append(np.c_[np.zeros(n), into])
    bases = [mb.verts(R) for R in rows]
    for j in range(len(rows) - 1):
        key = key_top if (steps and j < len(rows) - 2) else key_wall
        for i in range(n):
            i2 = (i + 1) % n
            idx = [bases[j] + i, bases[j] + i2, bases[j + 1] + i2, bases[j + 1] + i]
            pts = [rows[j][i], rows[j][i2], rows[j + 1][i2], rows[j + 1][i]]
            nr = [nrm[j][i], nrm[j][i2], nrm[j + 1][i2], nrm[j + 1][i]]
            mb.poly(idx, pts, nr, key)


def build_face(mb, fs, lod, keys):
    """Spoke / lattice annulus (period N) + hub disc (lug period) + walls and
    lug seats. Returns the ring parameters for the rim and cap lathes."""
    L = LODS[lod]
    lay = face_layout(fs, lod)
    period = lay["period"]
    hfa = HeightField(fs, lay["all_windows"], "annulus")
    hfh = HeightField(fs, [], "hub")
    walls = L["mesh_walls"] if fs.face == "mesh" else L["walls"]
    rnd = L["mesh_round"] if fs.face == "mesh" else L["round"]
    # ---- annulus sector
    pts, tris = triangulate_region(lay["loop"], lay["wins_sector"], L["steiner"], fs.r_split, fs.r_out)
    sector = MB()
    P3 = np.c_[hfa.x(pts), pts]
    N3 = hfa.normal(pts)
    b = sector.verts(P3)
    for t in tris:
        sector.poly([b + i for i in t], P3[list(t)], N3[list(t)], keys["face"])
    if L["back"] and fs.face != "mesh":           # the web's back is only visible from inside the car
        Pb = np.c_[np.full(len(pts), fs.x_back_ann), pts]
        bb = sector.verts(Pb)
        for t in tris:
            sector.poly([bb + i for i in t], Pb[list(t)], [(-1.0, 0, 0)] * 3, keys["shade"])
    if walls:
        for w in lay["wins_sector"]:
            wall(sector, w, hfa, fs.x_back_ann, fs.round if rnd else 0.0, rnd, keys["face"], keys["shade"])
    for k in range(fs.n):
        mb.append_transformed(sector, rot_x(period * k))
    # ---- hub sector (lug periodicity)
    lp = lay["lug_period"]
    n_bore = max(int(math.ceil(TAU * fs.r_bore / lay["step"] / fs.n_lugs)), 2) * fs.n_lugs
    ray_n = max(int((fs.r_split - fs.r_bore) / (lay["step"] * 0.8)), 1)
    a_b = lay["a_b"]
    ray = np.array([r * np.array([math.cos(a_b), math.sin(a_b)]) for r in np.linspace(fs.r_bore, fs.r_split, ray_n + 1)])
    hloop, _, _ = sector_loop(ray, lp, lay["n_split"] // fs.n_lugs, n_bore // fs.n_lugs, fs.r_split, fs.r_bore)
    hub_holes = [h for h in lay["holes"] if contains(hloop, h.mean(0)[None, :])[0]]
    hp, ht = triangulate_region(hloop, hub_holes, L["steiner"] * 0.7, fs.r_bore, fs.r_split)
    hub = MB()
    H3 = np.c_[hfh.x(hp), hp]
    HN = hfh.normal(hp)
    hb = hub.verts(H3)
    for t in ht:
        hub.poly([hb + i for i in t], H3[list(t)], HN[list(t)], keys["face"])
    if L["back"]:
        Hb = np.c_[np.full(len(hp), fs.x_back), hp]
        hbb = hub.verts(Hb)
        for t in ht:
            hub.poly([hbb + i for i in t], Hb[list(t)], [(-1.0, 0, 0)] * 3, keys["shade"])
    for h in hub_holes:
        hq = lod == "HQ"
        wall(hub, h, hfh, fs.seat_x, 0.0015 if hq else 0.0, 1 if hq else 0, keys["face"], "cavity")
        c = h.mean(0)
        P = np.c_[np.full(len(h), fs.seat_x), h]
        b0 = hub.verts(P)
        cb = hub.verts([[fs.seat_x, c[0], c[1]]])
        for i in range(len(h)):
            hub.poly([cb, b0 + i, b0 + (i + 1) % len(h)], [[fs.seat_x, c[0], c[1]], P[i], P[(i + 1) % len(h)]],
                     [(1.0, 0, 0)] * 3, "cavity")
    for k in range(fs.n_lugs):
        mb.append_transformed(hub, rot_x(lp * k))
    if L["back"] and fs.x_back_ann > fs.x_back + 1e-6:
        # step between the thin lattice web and the deeper hub (seen from behind)
        lathe(mb, [(fs.x_back_ann, fs.r_split), (fs.x_back, fs.r_split)], lay["n_split"], keys["shade"],
              outward=1, start=lay["a_split"])
    return {"a_out": lay["a_out"], "n_out": lay["n_out"], "x_out": float(hfa.x(np.array([[fs.r_out, 0.0]]))[0]),
            "a_bore": a_b, "n_bore": n_bore, "x_bore": float(hfh.x(np.array([[fs.r_bore, 0.0]]))[0]),
            "windows": len(lay["wins_sector"]) * fs.n, "lug_phase": lay["lug_phase"],
            "period_deg": math.degrees(period), "n_split": lay["n_split"], "face": "geo"}


def build_disc(mb, fs, d, lod):
    """LOD1 / LOD2 face: a flat disc carrying the HQ face bake."""
    L = LODS[lod]
    seg = L["rim_seg"]
    xf = float(fs.base(np.array([fs.r_out]))[0])
    u0, v0, size = slot_rect(d["slot"])
    E = fs.r_out * 1.02
    th = TAU * np.arange(seg) / seg
    ring = np.c_[np.full(seg, xf), fs.r_out * np.cos(th), fs.r_out * np.sin(th)]

    def uv(p):
        return (u0 + size * (p[1] + E) / (2 * E), v0 + size * (p[2] + E) / (2 * E))
    b = mb.verts(ring)
    cb = mb.verts([[xf, 0.0, 0.0]])
    for k in range(seg):
        k2 = (k + 1) % seg
        pts = [np.array([xf, 0.0, 0.0]), ring[k], ring[k2]]
        mb.poly([cb, b + k, b + k2], pts, [(1.0, 0, 0)] * 3, None, [uv(p) for p in pts])
    return {"a_out": 0.0, "n_out": seg, "x_out": xf, "face": "disc"}


# ======================================================================= rim
def build_rim(mb, fit, d, fs, ring, lod):
    L = LODS[lod]
    k = d["keys"]
    xf, rf = ring["x_out"], fs.r_out
    rr = fit.rr_fl
    seg, start = ring["n_out"], ring["a_out"]
    c29 = rr * (1 - math.sqrt(0.5))
    flange = [(fit.x_fi, fit.r_ft - 0.006), (fit.x_fi, fit.r_ft - rr), (fit.x_fi + c29, fit.r_ft - c29),
              (fit.x_fi + rr, fit.r_ft), (fit.x_fo - rr, fit.r_ft), (fit.x_fo - c29, fit.r_ft - c29),
              (fit.x_fo, fit.r_ft - rr)]
    if d["lip"] == "step_polished":
        r_lip = fit.r_seat - 0.012
        tail = [(fit.x_fo, r_lip + 0.0025), (fit.x_fo - 0.0007, r_lip + 0.0007), (fit.x_fo - 0.0025, r_lip),
                (fit.x_fo - 0.0060, r_lip), (fit.x_fo - 0.0068, r_lip - 0.0030),
                (xf + 0.012, rf + 0.0045), (xf + 0.003, rf + 0.0008), (xf, rf)]
        prof = flange + tail
        n_lip = len(flange) + 3                     # segments in the lip finish
        keys = [k["lip"]] * n_lip + [k["dish"]] * (len(prof) - 1 - n_lip)
    else:
        r_lip = fit.r_seat - 0.006
        tail = [(fit.x_fo, r_lip + 0.004), (fit.x_fo - 0.0012, r_lip + 0.0008), (fit.x_fo - 0.003, r_lip),
                (fit.x_fo - 0.010, r_lip - 0.003), (xf + 0.010, rf + 0.0055), (xf + 0.002, rf + 0.0008), (xf, rf)]
        prof = flange + tail
        keys = [k["lip"]] * (len(prof) - 1)
    prof = np.asarray(prof)
    if L["rim_tol"] > 0:
        sel = dp_keep(prof, L["rim_tol"])
        keys = [keys[i] for i in sel[:-1]]
        prof = prof[sel]
    lathe(mb, prof, seg, k["lip"], outward=-1, start=start, keys=keys)
    if ring["face"] == "geo":
        xb = fs.x_back_ann
        inner = [(xf, rf), (xb, rf), (xb - 0.006, fit.r_barrel), (-fit.x_fo + 0.006, fit.r_barrel),
                 (-fit.x_fo, fit.r_barrel + 0.006), (-fit.x_fo, fit.r_ft - rr), (-fit.x_fo + c29, fit.r_ft - c29),
                 (-fit.x_fo + rr, fit.r_ft), (-fit.x_fi - rr, fit.r_ft), (-fit.x_fi - c29, fit.r_ft - c29),
                 (-fit.x_fi, fit.r_ft - rr), (-fit.x_fi, fit.r_ft - 0.006)]
        inner = np.asarray(inner)
        if L["rim_tol"] > 0:                         # coarse LOD: barrel seen through the windows only
            inner = np.asarray([(xf, rf), (xb - 0.006, fit.r_barrel), (-fit.x_fo, fit.r_barrel),
                                (-fit.x_fo, fit.r_ft)])
        lathe(mb, inner, seg, k["shade"], outward=-1, start=start)
    return {"r_lip": r_lip, "profile": prof}


# ======================================================================= hub parts
def build_cap(mb, fs, ring, d, lod):
    L = LODS[lod]
    if not L["cap"]:
        return
    k = d["keys"]
    xb, rb = ring["x_bore"], fs.r_bore
    lathe(mb, [(xb, rb), (xb - 0.010, rb - 0.0005)], ring["n_bore"], "cavity", outward=-1, start=ring["a_bore"])
    cap_r = rb - 0.003
    prof = [(xb - 0.008, cap_r), (xb + 0.003, cap_r), (xb + 0.0045, cap_r - 0.0012), (xb + 0.0065, cap_r * 0.86),
            (xb + 0.010, cap_r * 0.58), (xb + 0.0118, cap_r * 0.28), (xb + 0.0124, 0.0)]
    keys = [k["cap_ring"], k["cap_ring"], k["cap_ring"], k["cap"], k["cap"], k["cap"]]
    if not L["fillet"]:
        prof = [prof[0], prof[1], prof[3], prof[5], prof[6]]
        keys = [k["cap_ring"], k["cap_ring"], k["cap"], k["cap"]]
    seg = fs.n_lugs * max(2, math.ceil(L["cap"] / fs.n_lugs))     # lug-periodic like the hub
    lathe(mb, prof, seg, k["cap"], outward=1, keys=keys)


def build_nuts(mb, fs, ring, d, lod):
    L = LODS[lod]
    if not L["nut"]:
        return
    k = d["keys"]["nut"]
    hexr = 0.0108
    for j in range(fs.n_lugs):
        a = ring["lug_phase"] + TAU * j / fs.n_lugs
        M = np.eye(4)
        M[:3, 3] = (fs.seat_x, fs.pcd_r * math.cos(a), fs.pcd_r * math.sin(a))
        Mh = M @ rot_x(a + math.pi / 6)
        if L["nut"] == "full":
            Mr = M @ rot_x(a)                       # round parts turn with the lug (lug symmetry)
            lathe(mb, [(0.0, 0.0094), (0.0045, 0.0104)], 24, k, outward=1, matrix=Mr)
            body = [(0.0045, hexr), (0.0200, hexr), (0.0222, hexr * 0.88)]
            lathe(mb, body, 6, k, outward=1, flat=True, matrix=Mh)
            top = [(0.0222, hexr * 0.88), (0.0232, 0.0078), (0.0246, 0.0050), (0.0252, 0.0)]
            lathe(mb, top, 24, k, outward=1, matrix=Mr)
        else:
            body = [(0.0, hexr), (0.0215, hexr), (0.0235, 0.0060), (0.0240, 0.0)]
            lathe(mb, body, 6, k, outward=1, flat=True, matrix=Mh)


def build_rotor(mb, fit, fs, lod):
    """Rotating brake disc: vented (two plates + vanes in the edge gap) and hat."""
    L = LODS[lod]
    if not L["rotor"]:
        return
    seg = L["rotor_seg"]
    ro, ri = fit.rotor_r, fit.rotor_r * 0.60
    xc = fit.x_m - 0.048
    t = 0.026
    vent = 0.008
    hat = [(xc + t / 2, ri), (xc + t / 2 + 0.004, ri - 0.004), (fit.x_m - 0.006, ri - 0.006),
           (fit.x_m - 0.002, ri - 0.010), (fit.x_m - 0.002, fs.r_bore + 0.002)]
    if L["rotor"] == "simple":
        lathe(mb, [(xc + t / 2, ri), (xc + t / 2, ro), (xc - t / 2, ro)], seg, "rotor", outward=-1,
              keys=["rotor", "rotor_edge"])
        lathe(mb, [hat[0], hat[2], hat[4]], seg, "rotor_hat", outward=-1)
        return
    lathe(mb, [(xc + t / 2, ri), (xc + t / 2, ro - 0.002), (xc + t / 2 - 0.002, ro), (xc + vent / 2, ro)], seg,
          "rotor", outward=-1, keys=["rotor", "rotor_edge", "rotor_edge"])
    lathe(mb, [(xc + vent / 2, ro), (xc + vent / 2, ro - 0.003), (xc - vent / 2, ro - 0.003), (xc - vent / 2, ro)],
          seg, "cavity", outward=1)
    lathe(mb, [(xc - vent / 2, ro), (xc - t / 2 + 0.002, ro), (xc - t / 2, ro - 0.002), (xc - t / 2, ri)], seg,
          "rotor", outward=-1, keys=["rotor_edge", "rotor_edge", "rotor"])
    lathe(mb, hat, seg, "rotor_hat", outward=-1)
    nv = 36
    for j in range(nv):
        a = TAU * (j + 0.5) / nv
        ca, sa = math.cos(a), math.sin(a)
        tdir = np.array([0.0, -sa, ca])
        rdir = np.array([0.0, ca, sa])
        P = []
        for x in (xc - vent / 2, xc + vent / 2):
            for rr in (ro - 0.003, ro - 0.0008):
                for side in (-1, 1):
                    P.append(np.array([x, rr * ca, rr * sa]) + tdir * side * 0.0016)
        P = np.asarray(P)
        b = mb.verts(P)
        for quad, nrm in (([1, 3, 7, 5], rdir), ([0, 1, 5, 4], -tdir), ([2, 6, 7, 3], tdir)):
            mb.poly([b + q for q in quad], P[quad], [nrm] * 4, "rotor_edge")
    for j in range(6):
        a0 = TAU * j / 6
        samples = [(ri + 0.010 + (ro - ri - 0.020) * tt, a0 + 0.35 * tt) for tt in np.linspace(0, 1, 7)]
        for (r1, a1), (r2, a2) in zip(samples[:-1], samples[1:]):
            P = []
            for rr, aa in ((r1, a1), (r2, a2)):
                cdir = np.array([math.cos(aa), math.sin(aa)])
                ndir = np.array([-math.sin(aa), math.cos(aa)])
                for side in (-1, 1):
                    q = cdir * rr + ndir * side * 0.0012
                    P.append([xc + t / 2 + 0.0002, q[0], q[1]])
            P = np.asarray(P)
            b = mb.verts(P)
            mb.poly([b, b + 1, b + 3, b + 2], P[[0, 1, 3, 2]], [(1.0, 0, 0)] * 4, "rotor_edge")


def build_caliper(fit, lod, side):
    """Non-rotating caliper straddling the rotor edge, trailing the axle
    (Blender -Y = rearwards), slightly above the hub: an arc-shaped body with
    a rounded section that tapers into rounded ends. side +1: right wheel
    (outer face +X); -1: left wheel (geometry mirrored in X, no runtime
    rotation needed)."""
    L = LODS[lod]
    if not L["cal"]:
        return None
    mb = MB()
    key = fit.f["caliper"]
    ro = fit.rotor_r
    xc = fit.x_m - 0.048
    span = 0.50
    centre = math.radians(165.0)                     # (y, z) = (cos, sin): rear, above centre
    nseg = L["cal"]
    r_lo, r_hi = ro - 0.034, ro + 0.014
    x_lo, x_hi = xc - 0.034, min(xc + 0.036, fit.x_m - 0.006)
    hq = lod == "HQ"
    t_rot = 0.026                                     # rotor thickness (build_rotor)
    gap = 0.002
    # U section: outboard and inboard halves bridged over the rotor edge, so
    # the rotor runs through a real slot (no intersection with the disc)
    slot_lo, slot_hi, bridge, m_min = xc - t_rot / 2 - gap, xc + t_rot / 2 + gap, ro + 0.003, 0.004
    corners = [(x_lo, r_lo), (slot_lo, r_lo), (slot_lo, bridge), (slot_hi, bridge), (slot_hi, r_lo),
               (x_hi, r_lo), (x_hi, r_hi), (x_lo, r_hi)]
    # the slot's concave top corners stay sharp: a fillet there would reach into the rotor gap
    sect = rounded_convex(corners, [0.007, 0.004, 0.0, 0.0, 0.004, 0.007, 0.007, 0.007], 3 if hq else 1)
    m = len(sect)
    cx, cr = float(np.mean(sect[:, 0])), float(np.mean(sect[:, 1]))
    cap_pts, cap_tris = cdt([sect], [])
    cap_pts = sect[cKDTree(sect).query(cap_pts)[1]]  # mathutils is float32: snap back to the exact section
    cen = cap_pts[np.asarray(cap_tris)].mean(1)
    cap_tris = [tuple(tr) for tr, ok in zip(cap_tris, contains(sect, cen)) if ok]
    sn = []
    for i in range(m):
        t = sect[(i + 1) % m] - sect[i - 1]
        t /= np.linalg.norm(t)
        sn.append(np.array([t[1], -t[0]]))           # CCW section -> outward = (t_y, -t_x)
    sn = np.asarray(sn)
    # sweep parameter with rounded ends: the section shrinks towards both ends
    u = np.linspace(0.0, 1.0, nseg + 1)
    ang = centre - span / 2 + span * u
    tap = np.sin(np.pi * np.clip(u, 0, 1)) ** 0.35 if hq else np.ones_like(u)
    tap = 0.55 + 0.45 * tap
    def taper(P, sc):
        """Shrink towards the centroid but never into the rotor slot (walls
        and bridge stay put, at least m_min of material stays round it)."""
        x = cx + (P[:, 0] - cx) * sc
        r = cr + (P[:, 1] - cr) * sc
        lft, rgt, top = P[:, 0] <= slot_lo + 1e-7, P[:, 0] >= slot_hi - 1e-7, P[:, 1] >= bridge - 1e-7
        x = np.where(lft, np.minimum(x, slot_lo - np.minimum(m_min, slot_lo - P[:, 0])), x)
        x = np.where(rgt, np.maximum(x, slot_hi + np.minimum(m_min, P[:, 0] - slot_hi)), x)
        r = np.where(top, np.maximum(r, bridge + np.minimum(m_min, P[:, 1] - bridge)), r)
        return np.c_[x, r]
    rows, nrows = [], []
    for a, sc in zip(ang, tap):
        loc = taper(sect, sc)
        rows.append(np.c_[loc[:, 0], loc[:, 1] * math.cos(a), loc[:, 1] * math.sin(a)])
        nrows.append(np.c_[sn[:, 0], sn[:, 1] * math.cos(a), sn[:, 1] * math.sin(a)])
    base = [mb.verts(R) for R in rows]
    for j in range(nseg):
        for i in range(m):
            i2 = (i + 1) % m
            pts = [rows[j][i], rows[j][i2], rows[j + 1][i2], rows[j + 1][i]]
            nr = [nrows[j][i], nrows[j][i2], nrows[j + 1][i2], nrows[j + 1][i]]
            mb.poly([base[j] + i, base[j] + i2, base[j + 1] + i2, base[j + 1] + i], pts, nr, key)
    for j, sgn in ((0, -1), (nseg, 1)):
        a = ang[j]
        sc = tap[j]
        tdir = np.array([0.0, -math.sin(a), math.cos(a)]) * sgn
        loc = taper(np.asarray(cap_pts, np.float64), sc)
        P = np.c_[loc[:, 0], loc[:, 1] * math.cos(a), loc[:, 1] * math.sin(a)]
        cb = mb.verts(P)
        for tr in cap_tris:
            mb.poly([cb + q for q in tr], P[list(tr)], [tdir] * 3, key)
    if side < 0:
        mirror = np.diag([-1.0, 1.0, 1.0])
        mb.chunks = [ch @ mirror for ch in mb.chunks]
        newF, newN, newUV, c = [], [], [], 0
        for f in mb.F:
            n = len(f)
            newF.append(list(reversed(f)))
            newN.extend([(-q[0], q[1], q[2]) for q in reversed(mb.N[c:c + n])])
            newUV.extend(list(reversed(mb.UV[c:c + n])))
            c += n
        mb.F, mb.N, mb.UV = newF, newN, newUV
    return mb


# ======================================================================= textures
def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float64) / 255.0


def srgb_to_lin(c):
    c = np.asarray(c, np.float64)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lin_to_srgb(c):
    c = np.clip(np.asarray(c, np.float64), 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def face_bake(design_id, meas, S=256, ss=2):
    """Bake the HQ face (albedo, ORM, tangent-space normal) into a square
    covering [-1.02 r_out, 1.02 r_out]^2, for the LOD1 / LOD2 disc."""
    d = DESIGNS[design_id]
    fit = Fit(d["bake_fit"])
    fs = FaceSpec(fit, d)
    lay = face_layout(fs, "HQ")
    hfa = HeightField(fs, lay["all_windows"], "annulus")
    N = S * ss
    E = fs.r_out * 1.02
    c = (np.arange(N) + 0.5) / N * 2 * E - E
    Y, Z = np.meshgrid(c, -c)                        # row 0 = +z (top of the image)
    Q = np.c_[Y.ravel(), Z.ravel()]
    r = np.hypot(Q[:, 0], Q[:, 1])
    keys = d["keys"]
    alb = np.zeros((len(Q), 3))
    orm = np.zeros((len(Q), 3))
    nrm = np.tile([0.0, 0.0, 1.0], (len(Q), 1))
    paint = np.zeros((len(Q), 1))

    def put(mask, key, ao=1.0):
        hx, rough, metal = SWATCHES[key]
        alb[mask] = srgb_to_lin(hex_rgb(hx))
        orm[mask] = (ao, rough, metal)
        paint[mask] = 1.0 if key in PAINT_KEYS else 0.0
    ann = (r >= fs.r_split) & (r <= fs.r_out)
    put(r <= fs.r_out, keys["face"])
    n_ann = hfa.normal(Q[ann])
    nrm[ann] = np.c_[n_ann[:, 1], n_ann[:, 2], n_ann[:, 0]]
    path = MplPath.make_compound_path(*[MplPath(np.vstack([w, w[:1]]), closed=True) for w in lay["all_windows"]])
    win = path.contains_points(Q)
    rot_mask = win & (r > fit.rotor_r * 0.62) & (r < fit.rotor_r)
    put(win, "cavity", 0.35)
    alb[rot_mask] = srgb_to_lin(hex_rgb(SWATCHES["rotor"][0])) * 0.45
    orm[rot_mask] = (0.45, 0.55, 0.6)
    paint[rot_mask] = 0.0
    nrm[win] = (0.0, 0.0, 1.0)
    dense = np.vstack([resample_closed(w, 0.0008) for w in lay["all_windows"]])
    sel = ~win & (r <= fs.r_out)
    dd = cKDTree(dense).query(Q[sel])[0]
    orm[sel, 0] *= 1.0 - 0.35 * smoothstep(0.006, 0.0, dd)
    for k in range(fs.n_lugs):
        a = lay["lug_phase"] + lay["lug_period"] * k
        cc = fs.pcd_r * np.array([math.cos(a), math.sin(a)])
        dq = np.linalg.norm(Q - cc, axis=1)
        put(dq < fs.lug_rr, "cavity", 0.3)
        nut = dq < 0.0104
        put(nut, keys["nut"])
        rn = np.clip(dq[nut] / 0.0104, 0, 1)
        dirn = (Q[nut] - cc) / np.maximum(dq[nut, None], 1e-9)
        tilt = 0.55 * rn ** 2
        nrm[nut] = np.c_[dirn * tilt[:, None], np.sqrt(1 - tilt ** 2)]
    put(r < fs.r_bore, keys["cap_ring"])
    cap = r < fs.r_bore - 0.003
    put(cap, keys["cap"])
    rc = np.clip(r[cap] / (fs.r_bore - 0.003), 0, 1)
    dirc = Q[cap] / np.maximum(r[cap, None], 1e-9)
    tilt = 0.7 * rc ** 1.5
    nrm[cap] = np.c_[dirc * tilt[:, None], np.sqrt(1 - tilt ** 2)]
    put(r > fs.r_out, keys["dish"])

    def down(a):
        return a.reshape(N, N, -1).reshape(S, ss, S, ss, -1).mean((1, 3))
    nrm_d = down(nrm)
    nrm_d /= np.linalg.norm(nrm_d, axis=-1, keepdims=True)
    return lin_to_srgb(down(alb)), down(orm), nrm_d * 0.5 + 0.5, down(paint)[..., 0]


def tread_and_side(meas):
    """Tread strip (1024 x 256: one repeat x tread width) and the sidewall
    rib strip, authored on REF_FIT and mapped by normalised coordinates."""
    fit = Fit(REF_FIT)
    _, info = tyre_profile(fit, meas, "HQ")
    R = info["crown_radius"]
    L_rep = TAU * R / TREAD_REPEATS
    xt = info["x_tread"]
    W, H = TEX_SIZE, 256
    s_m = (np.arange(W) + 0.5) / W * L_rep
    x_m = xt - (np.arange(H) + 0.5) / H * 2 * xt           # row 0 = +x (v max)
    S_, X_ = np.meshgrid(s_m, x_m)
    pitch = L_rep / PITCHES_PER_REPEAT
    gx, gw = info["groove_x"], info["groove_w"]
    circ = np.zeros_like(S_)
    for sgn in (1, -1):
        circ = np.maximum(circ, smoothstep(gw / 2 + 0.0010, gw / 2 - 0.0004, np.abs(X_ - sgn * gx)))
    relief = np.zeros_like(S_)

    def wrap(ds):                                    # periodic along the repeat
        return (ds + L_rep / 2) % L_rep - L_rep / 2
    rib = gx - gw / 2 - 0.003
    ang = math.radians(55.0)
    ds, dx = math.cos(ang), math.sin(ang)
    half_len = 0.80 * rib / dx
    for kk in range(PITCHES_PER_REPEAT):
        rs = wrap(S_ - kk * pitch)
        tp = np.clip(rs * ds + X_ * dx, -half_len, half_len)
        dist = np.hypot(rs - tp * ds, X_ - tp * dx)
        width = 0.0040 * (1.0 - 0.6 * (np.abs(tp) / half_len) ** 2)
        relief = np.maximum(relief, smoothstep(width / 2 + 0.0009, width / 2 - 0.0002, dist) *
                            (np.abs(X_) < rib + 0.001))
    x_in = gx + gw / 2 + 0.009
    for kk in range(PITCHES_PER_REPEAT):
        for sgn in (1, -1):
            s0 = sgn * (kk * pitch + pitch / 4)        # point symmetry: (s, x) -> (-s, -x)
            xs = sgn * X_
            cs = s0 + 0.12 * sgn * (xs - x_in)
            slot = smoothstep(0.0032, 0.0019, np.abs(wrap(S_ - cs))) * smoothstep(x_in, x_in + 0.005, xs)
            relief = np.maximum(relief, slot * 0.9)
    depth = 0.006
    h = -relief * depth
    dhs = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * L_rep / W)
    dhrow = np.zeros_like(h)
    dhrow[1:-1] = (h[2:] - h[:-2]) / (2 * 2 * xt / H)
    dhx = -dhrow
    n = np.stack([-dhs, -dhx, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    cav = np.maximum(relief, circ)
    ao = 1.0 - 0.6 * cav
    rough = 0.86 + 0.08 * cav
    base = hex_rgb("#1B1B1D")
    wear = 0.03 * smoothstep(xt * 0.95, 0.0, np.abs(X_))
    alb = base[None, None, :] * (1.0 - 0.5 * cav[..., None]) + wear[..., None] * (1 - cav[..., None])
    tread = (np.clip(alb, 0, 1), np.stack([ao, rough, np.zeros_like(ao)], -1), n * 0.5 + 0.5)
    half_hq = tyre_half_profile(fit, meas)
    half_lo = half_hq[dp_keep(half_hq, LODS["LOD0"]["prof_tol"])]
    r_lo, r_hi = fit.r_ft, R
    Hs = 120
    rows_r = r_lo + (1.0 - (np.arange(Hs) + 0.5) / Hs) * (r_hi - r_lo)

    def x_of(P, rq):
        Q = P[(P[:, 0] > fit.x_fo - 0.002)]
        Q = Q[np.argsort(Q[:, 1])]
        return np.interp(rq, Q[:, 1], Q[:, 0])
    ddx = x_of(half_hq, rows_r) - x_of(half_lo, rows_r)
    slope = np.gradient(ddx, rows_r)
    nv = np.stack([np.zeros_like(slope), -slope, np.ones_like(slope)], -1)
    nv /= np.linalg.norm(nv, axis=-1, keepdims=True)
    ribs_n = np.repeat((nv * 0.5 + 0.5)[:, None, :], W, 1)
    ribs_ao = np.repeat((1.0 - np.clip(np.abs(ddx) * 30, 0, 0.2))[:, None], W, 1)
    return tread, (ribs_n, ribs_ao)


def atlas_blocks():
    """Atlas height in 1024 px blocks: ATLAS_BLOCKS, asserted large enough for every design slot."""
    need = 1
    for d in DESIGNS.values():
        u0, v0, size = slot_rect(d["slot"])
        need = max(need, int(math.ceil(v0 + size - 1e-9)))
    assert need <= ATLAS_BLOCKS, "face slots need %d atlas blocks, ATLAS_BLOCKS is %d" % (need, ATLAS_BLOCKS)
    slots = [d["slot"] for d in DESIGNS.values()]
    assert len(set(slots)) == len(slots), "duplicate atlas slot"
    return ATLAS_BLOCKS


def make_shared_textures(meas, out_dir, stem="nw_wheel"):
    """Write the shared NW_Wheel albedo / ORM / normal PNGs (1024 px wide, ATLAS_BLOCKS x 1024 tall) and the
    paint mask nw_wheel_paint.png (white = recolourable paint, used by the garage wheel-colour editor)."""
    from PIL import Image
    S = TEX_SIZE
    H = S * atlas_blocks()
    alb = np.zeros((H, S, 3))
    orm = np.zeros((H, S, 3))
    nrm = np.zeros((H, S, 3))
    mask = np.zeros((H, S))
    alb[...] = hex_rgb("#1B1B1D")
    orm[...] = (1.0, 0.85, 0.0)
    nrm[...] = (0.5, 0.5, 1.0)

    def rows(v0, v1):
        """Image rows (top-down) of the old-space v range."""
        return int(round(H - S * v1)), int(round(H - S * v0))
    cpx = S // 16
    for key, (hx, rough, metal) in SWATCHES.items():
        col, row = swatch_pixel_cell(key)
        y0 = H - (row + 1) * cpx
        x0 = col * cpx
        alb[y0:y0 + cpx, x0:x0 + cpx] = hex_rgb(hx)
        orm[y0:y0 + cpx, x0:x0 + cpx] = (1.0, rough, metal)
        mask[y0:y0 + cpx, x0:x0 + cpx] = 1.0 if key in PAINT_KEYS else 0.0
    tread, (ribs_n, ribs_ao) = tread_and_side(meas)
    a, b = rows(*TREAD_V)
    a0, b0 = rows(0.75, 1.0)
    src_rows = tread[0].shape[0]
    # strip rows a..b hold the pattern; the 0.75..1.0 margins repeat the edge rows
    idx = np.clip(((np.arange(a0, b0) - a + 0.5) / (b - a) * src_rows).astype(int), 0, src_rows - 1)
    for arr, src in ((alb, tread[0]), (orm, tread[1]), (nrm, tread[2])):
        arr[a0:b0] = src[idx]
    for (v0, v1), ribs in (((0.5, 0.625), False), ((0.625, 0.75), True)):
        ya, yb = rows(v0, v1)
        alb[ya:yb] = hex_rgb("#1E1E21")
        orm[ya:yb] = (1.0, 0.80, 0.0)
        nrm[ya:yb] = (0.5, 0.5, 1.0)
        if ribs:
            ra, rb = rows(*SIDE_RIBS_V)
            idx = np.clip(((np.arange(ya, yb) - ra + 0.5) / (rb - ra) * ribs_n.shape[0]).astype(int), 0,
                          ribs_n.shape[0] - 1)
            nrm[ya:yb] = ribs_n[idx]
            orm[ya:yb, :, 0] = ribs_ao[idx]
    for design_id, d in DESIGNS.items():
        fa, fo, fn, fm = face_bake(design_id, meas)
        u0, v0, size = slot_rect(d["slot"])
        ya, yb = rows(v0, v0 + size)
        xa = int(round(u0 * S))
        alb[ya:yb, xa:xa + fa.shape[1]] = fa
        orm[ya:yb, xa:xa + fa.shape[1]] = fo
        nrm[ya:yb, xa:xa + fa.shape[1]] = fn
        mask[ya:yb, xa:xa + fa.shape[1]] = fm
    os.makedirs(out_dir, exist_ok=True)
    paths = {}
    for name, arr in (("albedo", alb), ("orm", orm), ("normal", nrm)):
        img = Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")
        p = os.path.join(out_dir, "%s_%s.png" % (stem, name))
        img.save(p, optimize=False, compress_level=9)
        paths[name] = p
    img = Image.fromarray((np.clip(mask, 0, 1) * 255 + 0.5).astype(np.uint8), "L")
    p = os.path.join(out_dir, "%s_paint.png" % stem)
    img.save(p, optimize=False, compress_level=9)
    paths["paint"] = p
    return paths


# ======================================================================= material / export
def make_material(tex, name="NW_Wheel"):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    try:
        mat.use_nodes = True
    except (AttributeError, TypeError):
        pass
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def img(path, non_color):
        im = bpy.data.images.load(path, check_existing=True)
        if non_color:
            im.colorspace_settings.name = "Non-Color"
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = im
        return node
    a = img(tex["albedo"], False)
    nt.links.new(a.outputs["Color"], bsdf.inputs["Base Color"])
    o = img(tex["orm"], True)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(o.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    nm_img = img(tex["normal"], True)
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nm_img.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def export_glb(path, objects):
    for o in bpy.context.scene.objects:
        o.select_set(o in objects)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_texcoords=True, export_normals=True,
                              export_tangents=False, export_materials="EXPORT", export_image_format="NONE",
                              export_extras=True, export_cameras=False, export_lights=False,
                              export_animations=False)
    return path


def mesh_stats(obj):
    me = obj.data
    me.calc_loop_triangles()
    return {"triangles": len(me.loop_triangles), "vertices": len(me.vertices)}


def build_objects(design_id, fit_key, meas, mat, lods=LOD_ORDER, calipers=True):
    """Create the LOD objects of one wheel in the current scene."""
    d = DESIGNS[design_id]
    fit = Fit(fit_key)
    fs = FaceSpec(fit, d)
    objects, rep = [], {"lods": {}, "components": {}, "rings": {}}
    for lod in lods:
        L = LODS[lod]
        mb = MB()
        comp = {}
        n0 = mb.tris()
        tinfo = build_tyre(mb, fit, meas, lod)
        comp["tyre"] = mb.tris() - n0
        n0 = mb.tris()
        ring = build_face(mb, fs, lod, d["keys"]) if L["face"] == "geo" else build_disc(mb, fs, d, lod)
        comp["face"] = mb.tris() - n0
        n0 = mb.tris()
        rim = build_rim(mb, fit, d, fs, ring, lod)
        comp["rim"] = mb.tris() - n0
        n0 = mb.tris()
        if L["face"] == "geo":
            build_cap(mb, fs, ring, d, lod)
            build_nuts(mb, fs, ring, d, lod)
        comp["cap_nuts"] = mb.tris() - n0
        n0 = mb.tris()
        build_rotor(mb, fit, fs, lod)
        comp["rotor"] = mb.tris() - n0
        obj = mb.to_object("Wheel_" + lod, mat)
        obj["nw_lod"] = lod
        objects.append(obj)
        rep["lods"]["Wheel_" + lod] = mesh_stats(obj)
        rep["components"][lod] = comp
        rep["rings"][lod] = {k: (round(v, 6) if isinstance(v, float) else v) for k, v in ring.items()}
        if lod == "HQ":
            rep["tyre_profile_hq"] = np.round(tinfo["profile"], 6).tolist()
            rep["rim_profile_hq"] = np.round(rim["profile"], 6).tolist()
            rep["crown_radius_m"] = round(tinfo["crown_radius"], 6)
        if calipers and L["cal"]:
            for side, nm in ((1, "R"), (-1, "L")):
                cm = build_caliper(fit, lod, side)
                co = cm.to_object("Caliper_%s_%s" % (nm, lod), mat)
                co["nw_lod"] = lod
                objects.append(co)
                rep["lods"]["Caliper_%s_%s" % (nm, lod)] = mesh_stats(co)
    return objects, rep, fit, fs


def build_wheel(design_id, fit_key, out_path, meas, tex):
    """Build one wheel GLB (design x fitment); returns its report entry."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = make_material(tex)
    objects, rep, fit, fs = build_objects(design_id, fit_key, meas, mat)
    export_glb(out_path, objects)
    hq = next(o for o in objects if o.name == "Wheel_HQ")
    V = np.array([v.co[:] for v in hq.data.vertices])
    r = np.hypot(V[:, 1], V[:, 2])
    tyre_mask = r > fit.r_ft + 0.012
    d = DESIGNS[design_id]
    entry = {
        "design": design_id, "fitment": fit_key, "label": fit.f["label"], "file": os.path.basename(out_path),
        "glb_bytes": os.path.getsize(out_path),
        "tyre_radius_m": round(float(r.max()), 5),
        "rolling_radius_m": round(float(r.max()) * 0.97, 5),
        "tyre_width_m": round(float(V[tyre_mask, 0].max() - V[tyre_mask, 0].min()), 5),
        "overall_width_m": round(float(V[:, 0].max() - V[:, 0].min()), 5),
        "rim_radius_m": round(fit.r_seat, 5), "rim_half_width_m": round(fit.x_fo, 5),
        "outer_face_offset_m": round(float(V[:, 0].max()), 5),
        "inner_face_offset_m": round(float(-V[:, 0].min()), 5),
        "section_mm": fit.f["section_mm"], "aspect": fit.f["aspect"], "rim_in": fit.f["rim_in"],
        "rim_width_in": fit.f["width_in"], "et_mm": fit.f["et_mm"], "pcd_mm": d["pcd_mm"], "lugs": d["lugs"],
        "nominal_overall_diameter_mm": round(2000 * fit.R, 1),
        "lip_depth_mm": round(1000 * (fit.x_fo - rep["rings"]["HQ"]["x_out"]), 1),
        "caliper": fit.f["caliper"], "rotor_mm": fit.f["rotor_mm"],
        "caliper_mount": {"angle_deg_from_forward_towards_up": 165.0, "x_m": round(fit.x_m - 0.048, 4)},
    }
    entry.update(rep)
    return entry
