#!/usr/bin/env python3
"""NITRO REFERENCE DRIFT PACK 1.0 (#164): verify an Owner Training Recorder export ZIP outside the game.

    python3 tools/track_intel/reference/verify_export.py export.zip [--json report.json]

Checks, per run folder in the ZIP: every file listed in manifest.json exists and matches its SHA-256; the
EXPORT.json entry hashes; inputs.csv.gz / telemetry.csv.gz decompress, have the documented columns, the same
number of rows, identical tick columns (alignment), contiguous run_tick and dt = 1/120 s; run.nwr starts
with the NWRP magic; events.json / report.json parse; owner.json classification is valid. Exit 1 on any
failure. Reads only; nothing is uploaded.
"""
import csv
import gzip
import hashlib
import io
import json
import sys
import zipfile

INPUT_COLUMNS = "tick,run_tick,dt_s,run_time_s,race_started,steer,gas,brake,handbrake,source,touch_visible,touch_joystick".split(",")
CLASSES = {"UNCLASSIFIED", "GOOD", "RETRY", "DIFFICULT"}


def sha(b):
    return hashlib.sha256(b).hexdigest()


def rows(b):
    text = gzip.decompress(b).decode("utf-8")
    r = list(csv.reader(io.StringIO(text)))
    return r[0], r[1:]


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    zpath = sys.argv[1]
    out = {"zip": zpath, "zip_sha256": sha(open(zpath, "rb").read()), "runs": [], "problems": []}
    z = zipfile.ZipFile(zpath)
    names = set(z.namelist())
    if "EXPORT.json" in names:
        exp = json.loads(z.read("EXPORT.json"))
        for e in exp.get("entries", []):
            if e["entry"] not in names or sha(z.read(e["entry"])) != e["sha256"]:
                out["problems"].append("EXPORT.json entry mismatch: " + e["entry"])
    else:
        out["problems"].append("EXPORT.json missing")
    runs = sorted({n.split("/")[0] for n in names if "/" in n})
    for run in runs:
        p = []
        m = json.loads(z.read(run + "/manifest.json"))
        for f, meta in m.get("files", {}).items():
            key = run + "/" + f
            if key not in names:
                p.append("missing " + f)
            elif sha(z.read(key)) != meta["sha256"] or len(z.read(key)) != meta["bytes"]:
                p.append("hash/size mismatch " + f)
        hi, ri = rows(z.read(run + "/inputs.csv.gz"))
        ht, rt = rows(z.read(run + "/telemetry.csv.gz"))
        tel_cols = m.get("telemetry_columns")
        if hi != INPUT_COLUMNS:
            p.append("inputs columns differ")
        if ht[:3] != ["tick", "run_tick", "run_time_s"]:
            p.append("telemetry columns differ")
        if len(ri) != len(rt):
            p.append("row count inputs %d != telemetry %d" % (len(ri), len(rt)))
        bad_align = sum(1 for a, b in zip(ri, rt) if a[0] != b[0] or a[1] != b[1])
        bad_step = sum(1 for k in range(1, len(ri)) if int(ri[k][1]) != int(ri[k - 1][1]) + 1)
        bad_dt = sum(1 for r in ri if abs(float(r[2]) - 1.0 / 120.0) > 1e-6)
        if bad_align or bad_step or bad_dt:
            p.append("alignment %d, run_tick gaps %d, dt %d" % (bad_align, bad_step, bad_dt))
        nwr = z.read(run + "/run.nwr") if run + "/run.nwr" in names else b""
        if nwr[:4] != b"NWRP":
            p.append("run.nwr missing or not NWRP")
        ev = json.loads(z.read(run + "/events.json"))
        rep = json.loads(z.read(run + "/report.json"))
        own = json.loads(z.read(run + "/owner.json"))
        if own.get("classification") not in CLASSES:
            p.append("bad classification")
        out["runs"].append({"run_id": run, "track": m["track"]["ref_id"], "car": m["car"]["variant"], "end": m["completion"]["status"],
                            "reference_status": m["completion"]["reference_status"], "rows": len(ri), "telemetry_columns": len(ht),
                            "events": len(ev.get("events", [])), "nitro_classic": rep["nitro_classic"]["total"],
                            "reference_score": rep["reference_score"]["total"], "classification": own.get("classification"),
                            "nwr_bytes": len(nwr), "problems": p})
        out["problems"] += ["%s: %s" % (run, x) for x in p]
    if "--json" in sys.argv:
        json.dump(out, open(sys.argv[sys.argv.index("--json") + 1], "w"), indent=1)
    for r in out["runs"]:
        print("%s %s %s %s/%s rows=%d events=%d classic=%s ref=%s nwr=%dB %s" % (r["run_id"], r["track"], r["car"], r["end"],
              r["reference_status"], r["rows"], r["events"], r["nitro_classic"], r["reference_score"], r["nwr_bytes"],
              "OK" if not r["problems"] else r["problems"]))
    print("VERIFY %s: %d runs, %d problems" % ("PASS" if not out["problems"] else "FAIL", len(out["runs"]), len(out["problems"])))
    return 0 if not out["problems"] else 1


if __name__ == "__main__":
    sys.exit(main())
