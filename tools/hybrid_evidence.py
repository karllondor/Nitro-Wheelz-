"""Level-match #135 Hybrid auditions and report band and timing measurements."""
import argparse
import hashlib
import json
import zipfile
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import welch

from engine_final_evidence import RATE, loudness, read

CARS = {"a86_kaiju": "KAIJU", "a86_kitsune": "KITSUNE", "red": "LADA-13B",
        "blue": "RYU", "e30": "BMW-E30"}

def matched(out, files):
    signals = [read(p) for p in files]
    levels = [loudness(w) for w in signals]
    reference = min(-21.0, *(level + 20*np.log10(.94/abs(w).max())
                            for level, w in zip(levels, signals)))
    silence = np.zeros((8820, 2), np.int16)
    clips, notes = [], []
    for file, pcm, level in zip(files, signals, levels):
        gain = float(reference-level)
        buf = np.rint(pcm*10**(gain/20)*32768).astype("<i2")
        actual = loudness(buf.astype(float)/32768)
        assert abs(actual-reference) <= 0.3
        clips.extend((buf, silence))
        notes.append({"source": file.name, "seconds": len(buf)/RATE, "gain_db": gain, "LUFS": actual})
    wavfile.write(out, RATE, np.concatenate(clips[:-1]))
    return notes

def measure(file, log_file):
    audio = read(file)
    log = np.genfromtxt(log_file,delimiter=",",names=True)
    bands = {}
    for name, start, end in [("idle",0.25,0.8),("loaded",2.1,4.8),("high",5.25,5.93),("lift",6.0,7.5)]:
        region = audio[round(start*RATE):round(end*RATE)].mean(axis=1)
        f, psd = welch(region,RATE,nperseg=2048)
        reference = psd[(f >= 40)&(f < 8000)].sum()
        bands[name] = [float(10*np.log10(psd[(f >= a)&(f < b)].sum()/reference))
                       for a,b in [(40,180),(180,1000),(2000,6000)]]
    return {"peak":float(abs(audio).max()),"render_p95_ms":float(np.quantile(log["render_us"],.95)/1000),
            "render_p99_ms":float(np.quantile(log["render_us"],.99)/1000),
            "shifts":int(np.count_nonzero(np.diff(log["gear"]))),"rpm_peak":float(max(log["rpm"])),
            "bands_relative_db":bands}

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("raw",type=Path)
    parser.add_argument("output",type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    matches, report = {}, {}
    for key, name in CARS.items():
        report[name] = {}
        for kind in ("run","start"):
            files = [args.raw/f"{key}_{mode}_{kind}.wav" for mode in "ABC"]
            target = f"{name}_{kind}_ABC.wav"
            matches[target] = matched(args.output/target,files)
        for mode in "ABC":
            report[name][mode] = measure(args.raw/f"{key}_{mode}_run.wav",args.raw/f"{key}_{mode}.csv")
    (args.output/"listening-order.json").write_text(json.dumps(matches,indent=2)+"\n")
    hashes = {p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(args.raw.glob("*.wav"))}
    (args.output/"hybrid-metrics.json").write_text(json.dumps({"raw_WAV_SHA256":hashes,"cars":report},indent=2)+"\n")
    with zipfile.ZipFile(args.output/"raw-WAV-and-telemetry.zip","w",zipfile.ZIP_DEFLATED) as bundle:
        for path in sorted(args.raw.iterdir()):
            bundle.write(path,path.name)

if __name__=="__main__":
    main()
