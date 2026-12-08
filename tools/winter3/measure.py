"""Run identical 120 Hz wheel inputs in two Godot projects, recording process CPU/RSS."""
from pathlib import Path
import argparse, json, os, subprocess, time

def cpu_rss(pid):
    fields = Path(f"/proc/{pid}/stat").read_text().rsplit(")",1)[1].split()
    pages = int(Path(f"/proc/{pid}/statm").read_text().split()[1])
    return (int(fields[11])+int(fields[12]))/os.sysconf("SC_CLK_TCK"), pages*os.sysconf("SC_PAGE_SIZE")

def trial(args, mode, repetition):
    path = args.out/f"{repetition}-{mode}"
    path.mkdir(parents=True)
    project = args.baseline if mode == "Winter2" else args.candidate
    env = dict(os.environ, SCENARIO="motion",PERF_ONLY="1",OUT_DIR=str(path.resolve()),
               WINTER3_MODE=mode,WINTER3_DEPTH="55",SNOW_QUALITY="LOW")
    argv=[args.engine,"--path",str(project),"--audio-driver","Dummy","--disable-vsync",
          "--resolution",args.resolution,"--script","res://tests/winter2_capture.gd"]
    samples=[]
    with (path/"godot.log").open("w") as log:
        proc=subprocess.Popen(argv,env=env,stdout=log,stderr=subprocess.STDOUT)
        while proc.poll() is None:
            try:
                cpu, rss = cpu_rss(proc.pid)
                samples.append([time.monotonic(),cpu,rss])
            except (OSError,IndexError):
                pass
            time.sleep(0.15)
    report=json.loads((path/"metrics.json").read_text())
    log=(path/"godot.log").read_text()
    teardown = [line for line in log.splitlines() if line.startswith("ERROR:") and "resources still in use at exit" in line]
    faults = [line for line in log.splitlines() if "ERROR:" in line and line not in teardown]
    if proc.returncode or faults or "failed=false" not in log or len(report["moving_ms"]["samples_ms"])!=56:
        raise RuntimeError(path)
    first,last=samples[0],samples[-1]
    result=dict(mode=mode,repeat=repetition,frame=report["moving_ms"],draw_calls=report["draw_calls"],
                cpu_process_percent=100*(last[1]-first[1])/(last[0]-first[0]),
                peak_rss_mib=max(s[2] for s in samples)/1048576,physics=report["physics_cpu_ms"],
                presentation=report["presentation_cpu_ms"],snow=report["snow_map"],atlas=report["atlas"],
                teardown_errors=teardown,digest=report["final_digest"],patches=report.get("patch_count",0),gpu=None,mesh_build_us=report.get("mesh_build_us",0),
                mesh_update_us=report.get("mesh_update_us",0),cache_misses=report.get("cache_misses",0),
                sampling="RSS and CPU cover the process lifetime; frame metrics cover frames 16–71.")
    (path/"process.json").write_text(json.dumps(samples))
    print(mode,repetition,result["frame"]["p95_ms"],flush=True)
    return result

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    for k in ["baseline","candidate","out"]:
        parser.add_argument("--"+k,type=Path,required=True)
    parser.add_argument("--engine",default="godot")
    parser.add_argument("--resolution",default="360x640")
    args=parser.parse_args()
    rows=[]
    for rep,order in enumerate([["Winter2","A","B","C"],["C","B","A","Winter2"]],1):
        for mode in order:
            rows.append(trial(args,mode,rep))
            (args.out/"matrix.json").write_text(json.dumps(rows,indent=2))
