"""Check causal controls and assemble lossless, blinded phone auditions from Godot WAVs."""
import argparse
import hashlib
import json
import math
import random
import zipfile
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from scipy.io import wavfile
from scipy.signal import lfilter

CARS = ("a86_kitsune", "a86_kaiju")
SEEDS = (2106, 4107, 8128)
RATE = 22050

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def read_log(root, key, seed, scene, version):
    return np.genfromtxt(root / f"{key}_{seed}_{scene}_{version}.csv", delimiter=",", names=True)

def loudness(pcm):
    # BS.1770 K weighting at the actual source rate, using the De Man
    # coefficients. Stereo channels both have unit gain. Gate 400 ms blocks.
    k = np.tan(np.pi * 1681.974450955533 / RATE)
    q = 0.7071752369554196
    high = 10**(3.999843853973347/20)
    mid = high**0.4996667741545416
    a0 = 1+k/q+k*k
    b = np.array([high+mid*k/q+k*k, 2*(k*k-high), high-mid*k/q+k*k])/a0
    a = [1, 2*(k*k-1)/a0, (1-k/q+k*k)/a0]
    y = lfilter(b,a,pcm,axis=0)
    k = np.tan(np.pi*38.13547087602444/RATE)
    q = 0.5003270373238773
    a0 = 1+k/q+k*k
    y = lfilter([1,-2,1],[1,2*(k*k-1)/a0,(1-k/q+k*k)/a0],y,axis=0)
    power = np.sum(y*y,axis=1)
    n = round(RATE*0.4)
    starts = np.arange(0,len(power)-n+1,round(RATE*0.1))
    c = np.r_[0.0,np.cumsum(power)]
    blocks = (c[starts+n]-c[starts])/n
    blocks = blocks[blocks > 10**((-70+0.691)/10)]
    gated = blocks[blocks >= blocks.mean()*0.1]
    return -0.691+10*np.log10(gated.mean())

def audition(paths, target):
    waves = [wavfile.read(p)[1].astype(float)/32768 for p in paths]
    levels = [loudness(w) for w in waves]
    # One gain per complete excerpt and a common target below peak headroom.
    goal = min([-21]+[level+20*math.log10(0.94/np.max(np.abs(w))) for level,w in zip(levels,waves)])
    tracks = []
    mapping = []
    for p,w,level in zip(paths,waves,levels):
        gain = goal-level
        pcm = np.rint(w*(10**(gain/20))*32768).astype(np.int16)
        tracks += [pcm,np.zeros((round(RATE*0.40),2),np.int16)]
        actual = loudness(pcm.astype(float)/32768)
        assert abs(actual-goal) < 0.3
        mapping.append(dict(raw=p.name,gain_db=gain,lufs=actual,seconds=len(w)/RATE))
    wavfile.write(target,RATE,np.concatenate(tracks[:-1]))
    return mapping

def files_zip(destination, paths):
    with zipfile.ZipFile(destination, "w", zipfile.ZIP_DEFLATED, compresslevel=4) as z:
        for p in sorted(paths):
            z.write(p,p.name)

def main():
    parser = argparse.ArgumentParser()
    for name in ["raw","output","report"]:
        parser.add_argument(name,type=Path)
    args = parser.parse_args()
    raw,out = args.raw,args.output
    out.mkdir(parents=True,exist_ok=True)
    data, key_map = {}, {}
    rng = random.Random(64109)
    controls = {}
    control_dir = out/"controls"
    control_dir.mkdir(exist_ok=True)
    for car in CARS:
        fig, axes = plt.subplots(3,1,sharex=True,figsize=(8,6),layout="constrained")
        data[car] = []
        for seed in SEEDS:
            def get(scene,ver="C"):
                return read_log(raw,car,seed,scene,ver)
            loaded, fixed = get("regrip"), get("no_regrip")
            opened, open_fixed = get("open"), get("open_flat")
            mask = (loaded["time"] >= 2)&(loaded["time"] < 3)
            assert np.all(loaded["gear"][mask] == 2) and np.ptp(loaded["gas"]) == 0
            assert np.array_equal(loaded["rpm"][loaded["time"] < 2], fixed["rpm"][fixed["time"] < 2])
            diff = np.max(abs(loaded["rpm"][mask]-fixed["rpm"][mask]))
            open_diff = np.max(abs(opened["rpm"]-open_fixed["rpm"]))
            assert diff > 80 and open_diff == 0 and max(abs(opened["shaft_Nm"])) == 0
            def wav(scene,v):
                return raw / f"{car}_{seed}_{scene}_{v}.wav"
            assert digest(wav("open","C")) == digest(wav("open_flat","C"))
            assert digest(wav("acoustic","A")) == digest(wav("acoustic","B"))
            assert digest(wav("acoustic","A")) != digest(wav("acoustic","C"))
            for scene in ["start_tap","start_hold","gears","regrip","limiter","free"]:
                assert np.array_equal(get(scene,"B")["rpm"],get(scene,"C")["rpm"])
            free = get("free")
            limiter = get("limiter")
            assert max(free["rpm"])-max(get("free","A")["rpm"]) > 1200
            assert np.any(limiter["cut"])
            assert max(get("gears")["gear"]) >= 5
            data[car].append(dict(seed=seed,clutched_delta_rpm=diff,open_delta_rpm=open_diff,
                rigid_delta_rpm=np.max(abs(get("rigid")["rpm"][mask]-loaded["rpm"][mask])),
                free_peak_rpm=max(free["rpm"]),limiter_entries=int(np.sum(np.diff(limiter["cut"])>0)),
                idle_endpoint_rpm=get("start_tap")["rpm"][-1]))
            if seed == SEEDS[0]:
                for ax,field,label in zip(axes,["rpm","shaft_Nm","grip"],["Shaft RPM","Shaft torque (Nm)","Rear traction"]):
                    for scene,title in [("regrip","Regrip"),("no_regrip","Continued slide"),("open","Clutch open")]:
                        t = get(scene)
                        ax.plot(t["time"],t[field],label=title,lw=1.4)
                    ax.set_ylabel(label)
                    ax.axvline(2.0,color="0.55",ls=":")
                axes[0].legend(ncols=3,fontsize=8)
                axes[0].set_title(car.replace("a86_","").upper()+" · constant throttle, second gear")
                axes[-1].set_xlabel("Seconds")
            scenes = ["start_tap","start_hold","free","gears","lift","limiter","drift","regrip","open","acoustic","race"]
            for scene in scenes:
                paths = [wav(scene,v) for v in "ABC"]
                if not paths[0].exists():
                    if scene == "race":
                        continue
                    raise FileNotFoundError(paths[0])
                rng.shuffle(paths)
                name = f"{car}_{seed}_{scene}.wav"
                key_map[name] = audition(paths,out/name)
            for pair in [("regrip","rigid"),("open","open_flat"),("regrip","no_regrip")]:
                paths = [wav(scene,"C") for scene in pair]
                if seed != 4107:
                    paths.reverse()
                name = f"{car}_{seed}_{pair[0]}_{pair[1]}.wav"
                controls[name] = audition(paths,control_dir/name)
            # Preserve every raw file and corresponding tick-by-tick telemetry.
            files_zip(out/f"raw_{car}_{seed}.zip",raw.glob(f"{car}_{seed}_*"))
        fig.savefig(out/f"{car}_regrip.png",dpi=180)
        plt.close(fig)
    files_zip(out/"raw_other_profiles.zip",[p for p in raw.iterdir() if not p.name.startswith("a86_")])
    (out/"listening_key.json").write_text(json.dumps(key_map,indent=2))
    (out/"raw_sha256.json").write_text(json.dumps({p.name:digest(p) for p in sorted(raw.glob("*.wav"))},indent=2))
    for seed in SEEDS:
        files_zip(out/f"phone_{seed}.zip",out.glob(f"a86_*_{seed}_*.wav"))
    (control_dir/"order_and_gains.json").write_text(json.dumps(controls,indent=2))
    files_zip(out/"clutch_torsion_controls.zip",control_dir.glob("*"))
    args.report.write_text(json.dumps(data,indent=2)+"\n")
    print("PASS",len(key_map),"matched auditions;",len(list(raw.glob("*.wav"))),"originals")

if __name__ == "__main__":
    main()
