"""Measure a translated spectral line by instrumenting the actual chamber loop."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
VOICE = ROOT / "game/scripts/audio/variants/astra21/voice.gd"

def main():
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        probe = directory / "voice_probe.gd"
        text = VOICE.read_text().replace("func render(frames:", "var probe_frame := 0\nfunc render(frames:")
        text = text.replace("var x: float = h+noise*pop*1.4", "var x: float = 0.0001*sin(TAU*7000*probe_frame/SAMPLE_RATE)\n        probe_frame += 1\n        var wet_probe := 0.0")
        text = text.replace("var lv_ex: float", "wet_probe = hs\n            var lv_ex: float")
        text = text.replace("out[i] = Vector2(left,right)", "out[i] = Vector2(wet_probe,wet_probe)")
        probe.write_text(text)
        script = directory / "measure.gd"
        script.write_text('''extends SceneTree
func _initialize() -> void:
    for key in ["a86_kitsune","a86_kaiju"]:
        var car: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/"+key+".json"))
        for full in [false,true]:
            var v = load("%s").new()
            v.configure_car(car,key,full)
            v.dynamics = false
            v.rpm = v.idle_rpm
            var f := FileAccess.open("%s/"+key+str(full),FileAccess.WRITE)
            for j in 60:
                for sample_value in v.render(735):
                    f.store_float(sample_value.x)
    quit()
''' % (probe, directory))
        run = subprocess.run(["godot", "--headless", "--path", str(ROOT/"game"), "--script", str(script)],
                             capture_output=True, text=True, timeout=90)
        if run.returncode or "SCRIPT ERROR" in run.stderr:
            raise RuntimeError(run.stderr)
        results = {}
        for key in ("a86_kitsune","a86_kaiju"):
            for full in ("false","true"):
                wave = np.fromfile(directory/(key+full),dtype="<f4")[-22050:]
                fft = np.abs(np.fft.rfft(wave*np.hanning(len(wave))))
                results[key+"_"+full] = 20*np.log10(max(fft[4025],1e-15)/fft[7000])
        Path(sys.argv[1]).write_text(json.dumps(results, indent=2))
        assert all(results[k+"_true"] < results[k+"_false"]-50 for k in ("a86_kitsune","a86_kaiju"))

if __name__ == "__main__":
    main()
