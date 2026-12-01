# Task 01R reproduction

Linux x86-64 with Xvfb, Mesa (any GL 3.3+ driver), Python 3 with NumPy and Pillow, and the pinned Godot `4.7.2-stable` official build. Software GL timings are only comparable inside one session on one machine.

```bash
set -eu
REPO=$(pwd -P)                       # this branch, at the implementation commit
LAB=$(mktemp -d)
G=/path/to/Godot_v4.7.2-stable_linux.x86_64
git worktree add --detach "$LAB/base" c7e1ebcb96659e44da8bee48c31e1bb0d998f06a
git worktree add --detach "$LAB/cand" f570a9a      # chase and top-down unblended (first candidate)
git worktree add --detach "$LAB/cand2" 8e33cac     # final candidate: split rule per camera
cp game/tests/task01r_shadow_capture.gd "$LAB/base/game/tests/"   # same harness for both
export XDG_DATA_HOME="$LAB/data" XDG_CONFIG_HOME="$LAB/config" XDG_CACHE_HOME="$LAB/cache" LP_NUM_THREADS=4
for t in base cand cand2; do "$G" --headless --path "$LAB/$t/game" --editor --import; done

capture() {   # tree label atlas circuit cams presets [VAR=value ...]
    local tree=$1 label=$2 atlas=$3 circuit=$4 cams=$5 presets=$6; shift 6
    local track=touge arc=942.657098650887 motion=chase-golden-hour
    if [ "$circuit" = fuji ]; then track=res://tracks/fuji_speedway_short.json; arc=822.019679314659; motion=; fi
    local res=${RES:-960x540}
    env "$@" OUT_DIR="$LAB/raw" LABEL="$label" PROFILE="${QUALITY:-HIGH}" TRACK="$track" \
        KERB_ARC_M="$arc" MOTION_VIEW="${MOTION:-$motion}" ATLAS="$atlas" CAMS="$cams" PRESETS="$presets" TREES=1 QUICK=1 \
        xvfb-run -a -s "-screen 0 ${res}x24" "$G" --path "$tree/game" --audio-driver Dummy \
        --rendering-driver opengl3 --resolution "$res" --fixed-fps 60 \
        --script res://tests/task01r_shadow_capture.gd > "$LAB/$label-$circuit.log" 2>&1
}
```

`ATLAS=''` uses the profile's own atlas. Matched runs used here (sequential, one process at a time):

```bash
capture "$LAB/base" base  ''    touge chase,top 'GOLDEN HOUR,DAY'
capture "$LAB/cand" cand  ''    touge chase,top 'GOLDEN HOUR,DAY'
capture "$LAB/base" base8 8192  touge chase 'GOLDEN HOUR'          # 01C atlas-only row
capture "$LAB/cand" cand8 8192  touge chase 'GOLDEN HOUR'
capture "$LAB/cand" cand16 16384 touge chase 'GOLDEN HOUR'         # reference, 512 MiB D16
QUALITY=ULTRA capture "$LAB/base" ubase '' touge chase 'GOLDEN HOUR'
QUALITY=ULTRA capture "$LAB/cand" ucand '' touge chase 'GOLDEN HOUR'
MOTION=top-golden-hour capture "$LAB/base" tbase '' touge top 'GOLDEN HOUR'
MOTION=top-golden-hour capture "$LAB/cand" tcand '' touge top 'GOLDEN HOUR'
MOTION=top-golden-hour capture "$LAB/cand" tcand16 16384 touge top 'GOLDEN HOUR'
capture "$LAB/base" fbase '' fuji chase,top 'GOLDEN HOUR,DAY'
capture "$LAB/cand" fcand '' fuji chase,top 'GOLDEN HOUR,DAY'
export RES=1080x2400                                              # owner's portrait phone aspect
MOTION=top-golden-hour capture "$LAB/base" pbase  '' touge top 'GOLDEN HOUR,DAY'
MOTION=top-golden-hour capture "$LAB/cand" pcand  '' touge top 'GOLDEN HOUR,DAY'
MOTION=top-golden-hour capture "$LAB/cand" pcand8 8192 touge top 'GOLDEN HOUR'
MOTION=top-golden-hour capture "$LAB/cand" pcand16 16384 touge top 'GOLDEN HOUR'
MOTION=chase-golden-hour capture "$LAB/base" pcbase '' touge chase 'GOLDEN HOUR'
MOTION=chase-golden-hour capture "$LAB/cand" pccand '' touge chase 'GOLDEN HOUR'
MOTION=top-golden-hour capture "$LAB/base" pfbase '' fuji top 'GOLDEN HOUR'
MOTION=top-golden-hour capture "$LAB/cand" pfcand '' fuji top 'GOLDEN HOUR'
MOTION=top-golden-hour capture "$LAB/base" pbase8 8192 touge top 'GOLDEN HOUR'     # event top-down ULTRA (blended)
# Final candidate: chase must equal cand, event top-down must equal base, byte for byte
MOTION=top-golden-hour capture "$LAB/cand2" pc2 '' touge top 'GOLDEN HOUR,DAY'
MOTION=chase-golden-hour capture "$LAB/cand2" pcc2 '' touge chase 'GOLDEN HOUR'
# Experiment E (capture-only knob, harness from 8e33cac copied into the cand tree): drone camera 50 m instead of 82 m along its axis
MOTION=top-golden-hour capture "$LAB/cand" pexp50 '' touge top 'GOLDEN HOUR' TOP_DIST=50
unset RES
capture "$LAB/cand2" c2  '' touge chase,top 'GOLDEN HOUR,DAY'
MOTION=top-golden-hour capture "$LAB/cand2" tc2 '' touge top 'GOLDEN HOUR'
capture "$LAB/cand2" fc2 '' fuji chase,top 'GOLDEN HOUR,DAY'
for q in MEDIUM LOW; do                                   # must be byte-identical base vs candidate
  QUALITY=$q capture "$LAB/base" ${q}base '' touge chase,top 'GOLDEN HOUR'
  QUALITY=$q capture "$LAB/cand" ${q}cand '' touge chase,top 'GOLDEN HOUR'
done
```

Comparison trees (read-only use of the other branches):

```bash
# 01C as published, with its own capture script and its 36 m HIGH/8192 fit
git worktree add --detach "$LAB/astra" 36cf39d97e383d5a7283ebf2545bec5ac869e03b
"$G" --headless --path "$LAB/astra/game" --editor --import
# capture() with --script res://tests/task01c_shadow_capture.gd instead:
#   label astra8, ATLAS=8192, touge chase 'GOLDEN HOUR'
# 01D hook applied to the base (desktop ULTRA = 2.0x supersampling + 2x MSAA)
git worktree add --detach "$LAB/sonnet" c7e1ebcb96659e44da8bee48c31e1bb0d998f06a
git -C "$LAB/sonnet" checkout b9244d0 -- game/scripts/lighting/image_quality.gd game/scripts/lighting/image_quality.gd.uid
git -C "$LAB/sonnet" show b9244d0:docs/dev/integration/task01d-image-quality-hook.patch | git -C "$LAB/sonnet" apply
cp game/tests/task01r_shadow_capture.gd "$LAB/sonnet/game/tests/"
"$G" --headless --path "$LAB/sonnet/game" --editor --import
QUALITY=ULTRA capture "$LAB/sonnet" sultra '' touge chase 'GOLDEN HOUR'
QUALITY=HIGH  capture "$LAB/sonnet" shigh  '' touge chase 'GOLDEN HOUR'
```

Timing repeats (alternating, no other process running): `MOTION=none`, labels `tA1 tB1 tA2 tB2 tA3 tB3` for base/candidate, `touge chase,top 'GOLDEN HOUR'`, written to a separate directory.

Park, top-down and chase, portrait, Golden Hour (the Park has no kerb station, so the base 01B harness is used):

```bash
OUT_DIR="$LAB/park" LABEL=parkbase PROFILE=HIGH TRACK=park TREES=1 QUICK=1 CAMS=top,chase PRESETS="GOLDEN HOUR" \
  xvfb-run -a -s "-screen 0 1080x2400x24" "$G" --path "$LAB/base/game" --audio-driver Dummy \
  --rendering-driver opengl3 --resolution 1080x2400 --fixed-fps 60 --script res://tests/capture_rendering_quality.gd
# the same with LABEL=parkcand --path "$LAB/cand/game", and LABEL=parkc2 --path "$LAB/cand2/game"
```

Issue #48 zoom breathing at HIGH (Touge, trees off), base and candidate:

```bash
for t in base cand; do
  mkdir -p "$LAB/br_$t/godot/app_userdata/Nitro Wheelz" "$LAB/breathing/$t"
  printf '[developer]\nshadow_quality=8\ntree_shadows=false\n' > "$LAB/br_$t/godot/app_userdata/Nitro Wheelz/nitro_dev.cfg"
  XDG_DATA_HOME="$LAB/br_$t" OUT_DIR="$LAB/breathing/$t" TRACK=touge xvfb-run -a -s "-screen 0 1200x540x24" "$G" \
    --path "$LAB/$t/game" --audio-driver Dummy --rendering-driver opengl3 --resolution 1200x540 \
    --script res://tests/diagnose_shadow_breathing.gd | grep BREATHING
done
```

Analysis and figures (`TIMING_DIR` holds the `tA*`/`tB*` runs, `PARK_DIR` the Park runs):

```bash
python3 -I -B docs/dev/handoffs/v0164-task01r-evidence/analyze.py "$LAB/raw" "$LAB/out" "$TIMING_DIR"
python3 -I -B docs/dev/handoffs/v0164-task01r-evidence/figures.py "$LAB/raw" "$LAB/out" "$PARK_DIR"
```

Checks:

```bash
"$G" --headless --audio-driver Dummy --path game --script res://tests/render_quality_test.gd
"$G" --headless --audio-driver Dummy --path game --script res://tests/production_lighting_test.gd
for option in 8 9; do   # HIGH, ULTRA
  mkdir -p "$LAB/rx$option/godot/app_userdata/Nitro Wheelz"
  printf '[developer]\nshadow_quality=%s\ntree_shadows=true\n' $option > "$LAB/rx$option/godot/app_userdata/Nitro Wheelz/nitro_dev.cfg"
  XDG_DATA_HOME="$LAB/rx$option" xvfb-run -a -s "-screen 0 960x540x24" "$G" --path game --audio-driver Dummy \
    --rendering-driver opengl3 --resolution 960x540 --script res://tests/capture_shadow_receivers.gd
done
python3 tools/check_project.py --base-ref c7e1ebcb96659e44da8bee48c31e1bb0d998f06a
python3 tools/check_project.py --base-ref origin/main
python3 -m unittest discover -s tests && python3 tools/test_release_channel.py
```

Negative controls (each applied alone, then reverted): in `fit_perspective` replace `var blend: bool = bool(s.get("blend", true))` with `var blend: bool = true` (expected FAIL in `render_quality_test` and `production_lighting_test`: cascade radii drift while zooming); set HIGH/ULTRA `"blend": true` (expected FAIL: policy assertions); in `split_blend` return `ortho` instead of `ortho and coarse_ratio <= TOP_BLEND_MAX_RATIO` (expected FAIL: top-down must unblend at a 4000 m far plane).
