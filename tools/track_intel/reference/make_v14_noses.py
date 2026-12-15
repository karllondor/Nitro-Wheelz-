#!/usr/bin/env python3
"""REF LAB 1.4 (#164 owner feedback 2026-12-15): write the v14 Warsaw / Mondello track files.

Each v14 file is the accepted 1.3 (Warsaw, v13) or 1.1 (Mondello, v11) file plus a `junction_fillets`
list: where two passes of the physical union meet in a sharp infield tip, nti_reference_track.gd rounds
the tip with a circle tangent to both road edges (asphalt, verge, kerb, edge line, wall and collision
all from that one arc). Radii are read from the official maps (APPROXIMATE, like the whole digitisation).
The source files are not touched (old runs keep their geometry); their sha256 is recorded.

    python3 tools/track_intel/reference/make_v14_noses.py      # rewrites game/tracks/reference/v14/
"""
import collections
import hashlib
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
B = os.path.join(ROOT, "game", "tracks", "reference")
SPECS = {
    "ref05_warsaw": ("v13/ref05_warsaw_v13", [
        {"near": [80.2, 9.2], "radius_m": 7.0, "match_m": 6.0,
         "source": "official map: island corner west of the start straight, rounded about R 7 m"},
        {"near": [68.5, -34.7], "radius_m": 9.0, "match_m": 6.0,
         "source": "official map: IZ3 waist infield corner, rounded about R 8-10 m"}]),
    "ref04_mondello": ("v11/ref04_mondello_v11", [
        {"near": [-40.1, 117.8], "radius_m": 5.0, "match_m": 6.0,
         "source": "official map: paved apron at the infield split, rounded about R 5 m"}]),
}
NOTE = (" 1.4 (#164 Owner feedback 2026-12-15): protruding union junction tips rounded with circular fillets"
        " (asphalt, kerb, edge line, wall and collision from one shape); radii read from the official map, APPROXIMATE.")


def sha(p):
    with open(p, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def load(p):
    with open(p) as f:
        return json.load(f, object_pairs_hook=collections.OrderedDict)


def main():
    os.makedirs(os.path.join(B, "v14"), exist_ok=True)
    for name, (src, fillets) in SPECS.items():
        t = load(os.path.join(B, src + ".json"))
        lay = load(os.path.join(B, src + ".layout.json"))
        nid = name + "_v14"
        t["id"] = nid
        nr = t["nti_reference"]
        nr["layout"] = nid + ".layout.json"
        nr["revision"] = "1.4"
        key = "v13" if "/v13/" in "/" + src else "v11"
        nr[key + "_track"] = "res://tracks/reference/" + src + ".json"
        nr[key + "_track_sha256"] = sha(os.path.join(B, src + ".json"))
        nr[key + "_layout_sha256"] = sha(os.path.join(B, src + ".layout.json"))
        nr["junction_fillets"] = fillets
        nr["note"] = nr["note"] + NOTE
        lay["revision"] = "1.4"
        lay["track_id"] = nid
        for obj, suffix in ((t, ".json"), (lay, ".layout.json")):
            with open(os.path.join(B, "v14", nid + suffix), "w") as f:
                json.dump(obj, f, indent=1)
        print(nid, "noses", len(fillets))


if __name__ == "__main__":
    main()
