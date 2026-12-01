#!/usr/bin/env python3
"""Compare real lab captures; no automatic visual acceptance or GPU claims."""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image

def read(path):
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.int16)

def shadow(flat, lit):
    return np.maximum(0, (flat-lit) @ np.array([.2126,.7152,.0722])) / 255

def compare(folder, manifest):
    rows=manifest["task01r_cases"]
    groups={}
    for r in rows:
        if r["status"] == "CAPTURED":
            groups.setdefault((r["view"],r["pose"]),{})[r["variant"]]=r
    expected={("top-day","stationary"),("top-golden-hour","stationary"),
              ("top-golden-hour","crawl"),("top-golden-hour","wide")}
    if set(groups) != expected:
        raise ValueError(f"missing required views/poses: {expected-set(groups)}")
    result=[]
    for key, variants in groups.items():
        if not {"pssm4k","no_blend4k","square_fit4k","pssm8k"}.issubset(variants):
            raise ValueError(f"{key} missing comparison cases")
        def load(r):
            prefix=folder/r["prefix"]
            return read(str(prefix)+"-flat.png"),read(str(prefix)+"-lit.png")
        base=variants["pssm4k"]
        base_flat,base_lit=load(base)
        base_mask=shadow(base_flat,base_lit)
        ref_flat,ref_lit=load(variants["pssm8k"])
        ref_mask=shadow(ref_flat,ref_lit)
        h,w=base_mask.shape
        vw,vh=manifest["viewport"]
        x0,y0,x1,y1=base["car_rect"]
        roi=(slice(max(0,int(y0*h/vh)),min(h,int(np.ceil(y1*h/vh)))),
             slice(max(0,int(x0*w/vw)),min(w,int(np.ceil(x1*w/vw)))))
        if base_mask[roi].size==0:
            raise ValueError(f"{key}: empty car region")
        ref_matched=np.array_equal(ref_flat,base_flat)
        baseline_mae=float(np.mean(np.abs(base_mask[roi]-ref_mask[roi])))
        for name,r in variants.items():
            flat,lit=load(r)
            if flat.shape!=base_flat.shape or lit.shape!=base_flat.shape:
                raise ValueError(f"{key} {name}: dimensions differ")
            mask=shadow(flat,lit)
            matched=np.array_equal(flat,base_flat)
            row=dict(view=key[0],pose=key[1],variant=name,
                atlas_submitted_px=r["atlas_submitted_px"],atlas_observed_px=None,
                flat_equal=bool(matched),flat_changed_pixels=int(np.any(flat!=base_flat,axis=2).sum()),
                flat_rgb_mae=float(np.abs(flat-base_flat).mean()),
                shadow_mass_ratio=float(mask.sum()/max(base_mask.sum(),1e-12)),
                shadow_loss_vs_8k_fraction=float(np.maximum(ref_mask-mask,0).sum()/max(ref_mask.sum(),1e-12)) if matched and ref_matched else None,
                car_mae_vs_8k=float(np.abs(mask[roi]-ref_mask[roi]).mean()) if matched and ref_matched else None,
                baseline_car_mae_vs_8k=baseline_mae if ref_matched else None,
                benchmark=r.get("bench"),
                verdict="REVIEW_REQUIRED" if matched and ref_matched else "REJECT_UNMATCHED_CONTROL")
            result.append(row)
    return {"adapter":manifest.get("adapter"),"window":manifest["window"],
            "reference":"matched 8192 two-split capture, not ground truth",
            "limits":"Software render only; compare masks, inspect clips and all frames; no automatic promotion.",
            "results":result,"timing_repeats":[r for r in rows if r["status"]=="TIMING ONLY"]}

def main():
    p=argparse.ArgumentParser()
    p.add_argument("folder",type=Path)
    a=p.parse_args()
    manifests=sorted(a.folder.glob("lab-*.json"))
    if not manifests:
        raise SystemExit("No lab manifest")
    for path in manifests:
        data=compare(a.folder,json.loads(path.read_text()))
        dest=path.with_name("compare-"+path.name)
        dest.write_text(json.dumps(data,indent=2,allow_nan=False)+"\n")
        print(dest)
        for r in data["results"]:
            print(r["view"],r["pose"],r["variant"],"flat_equal",r["flat_equal"],
                  "car_MAE_8K",r["car_mae_vs_8k"],"shadow_mass_ratio",round(r["shadow_mass_ratio"],4))
if __name__=="__main__":
    main()
