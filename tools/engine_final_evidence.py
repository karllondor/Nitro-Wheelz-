"""Create #135 level-matched PCM excerpts and measure the shared RPM sweep."""
import argparse
import hashlib
import json
import re
import subprocess
import zipfile
from pathlib import Path

import numpy as np
from scipy.io import wavfile

RATE = 22050
BLOCK = 368
CARS = {"blue": "RYU", "a86_kaiju": "KAIJU", "red": "LADA-13B"}

def loudness(samples):
    result = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le",
                             "-ac", "2", "-ar", str(RATE), "-i", "pipe:0",
                             "-af", "ebur128", "-f", "null", "-"],
                            input=samples.astype("<f4").tobytes(), capture_output=True, check=True)
    return float(re.findall(rb"I:\s+(-?[\d.]+) LUFS", result.stderr)[-1])

def pair(out, name, tracks):
    levels = [loudness(w) for _, w in tracks]
    floor = min(-21.0, *(level + 20*np.log10(0.94/np.abs(w).max()) for (_, w), level in zip(tracks, levels)))
    gain = [float(floor-level) for level in levels]
    normalized = [np.rint(w*10**(db/20)*32768).astype("<i2") for (_, w), db in zip(tracks, gain)]
    actual = [loudness(w.astype(float)/32768) for w in normalized]
    assert abs(actual[0]-actual[1]) <= 0.3
    wavfile.write(out/name, RATE, np.concatenate([normalized[0], np.zeros((8820, 2), np.int16), normalized[1]]))
    return [{"source": file, "gain_db": db, "lufs": level, "seconds": len(w)/RATE}
            for (file,w),db,level in zip(tracks,gain,actual)]

def measure(log, signal):
    crossing = np.flatnonzero((log["stage"] == 6) & (log["rpm"] >= 3600))[0]
    series = []
    for at in [crossing-7,crossing+1]:
        mono = signal[at*BLOCK:(at+6)*BLOCK].mean(axis=1)
        energy = abs(np.fft.rfft(mono*np.hanning(len(mono))))**2
        freq = np.fft.rfftfreq(len(mono),1/RATE)
        series.append([20*np.log10(np.sqrt(np.mean(mono**2))), 10*np.log10(energy[freq>=1000].sum()/energy.sum())])
    return {"p95_ms": float(np.quantile(log["us"],.95))/1000,
            "p99_ms":float(np.quantile(log["us"],.99))/1000,
            "peak":float(abs(signal).max()),"delta_at_3600":float(log["delta"][crossing-6:crossing+7].max()),
            "rms_step_3600_db": float(series[1][0]-series[0][0]),
            "upper_band_step_3600_db": float(series[1][1]-series[0][1])}

def read(path):
    rate, pcm = wavfile.read(path)
    assert rate == RATE
    return pcm.astype(float)/32768

def main():
    cli = argparse.ArgumentParser()
    for key in ["raw","race","output"]:
        cli.add_argument(key,type=Path)
    args = cli.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    notes, stats = {}, {}
    for path in sorted(args.raw.glob("*.csv")):
        log = np.genfromtxt(path,delimiter=",",names=True)
        stats[path.stem] = measure(log, read(path.with_suffix(".wav")))
    for car, title in CARS.items():
        for voice in ("OPUS","ASTRA21"):
            tracks = []
            for variant in ["before","after"]:
                name = f"{car}_{voice}_{variant}"
                log = np.genfromtxt(args.raw/(name+".csv"),delimiter=",",names=True)
                indexes = np.flatnonzero(log["stage"] >= 5)
                tracks.append((name+".wav",read(args.raw/(name+".wav"))[indexes[0]*BLOCK:]))
            name = f"{title}_{voice}_01-02.wav"
            notes[name] = pair(args.output,name,tracks)
    for name, files in {"13B_START_01-02.wav":["red_OPUS_before_start.wav","red_OPUS_after_start.wav"],
                        "KAIJU_STOCK_01-02.wav":["STOCK_MAP.wav","STOCK_DYNAMICS.wav"]}.items():
        notes[name] = pair(args.output,name,[(p,read(args.raw/p)) for p in files])
    (args.output/"listening-order.json").write_text(json.dumps(notes,indent=2)+"\n")
    race = {}
    for p in sorted(args.race.glob("*.json")):
        r = json.loads(p.read_text())
        r.pop("trace")
        race[p.stem] = r
    raw_hashes = {p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(args.raw.glob("*.wav"))}
    result = {"wav_sha256":raw_hashes,"common_rpm_render":stats,"live_race":race}
    (args.output/"engine-metrics.json").write_text(json.dumps(result,indent=2)+"\n")
    with zipfile.ZipFile(args.output/"originals-PCM-and-telemetry.zip","w",zipfile.ZIP_DEFLATED) as zip_file:
        for directory, paths in [("audio",args.raw.iterdir()),("race",args.race.iterdir())]:
            for path in sorted(paths):
                zip_file.write(path, f"{directory}/{path.name}")

if __name__ == "__main__":
    main()
