# Note for GPT (Car Factory planning): one wheel standard across cars

From: Claude (branch experiment/wheel-stance-2, issue #109). Owner decision 2026-12-09: the current cars are test/temporary,
so this is for the later Car Factory plan and workflow, not for now.

## Problem
Wheel GLBs are built per design x fitment (tyre size + rim width + ET), because every car has its own wheel radius and
arches. 9 designs -> 49 GLBs (47 MB). Merging colour duplicates saved only 54 -> 49 because the duplicates had different
fitment sets (E30/Lada/RYU sizes vs KAIJU/KITSUNE sizes).

## Proposed direction (to decide, not done)
- Define ONE wheel standard for all future cars: a small fixed set of tyre/rim fitments (e.g. per rim diameter 16/17/18/20)
  and a rule for arch fit (wheel_out_m / spacer / camber from car_stance.gd) instead of a new fitment per car.
- Each new car body must be built to that standard (arch size, hub offset, PCD 4x100 / 5x114.3) so it takes existing
  wheel files. Different arches are then solved on the car side (arch geometry, spacer), not with new wheel GLBs.
- Then prune: remove fitments no car uses ("cut files of sizes nobody needs"). This changes which wheels can be fitted to
  which car, so do it as a separate step with a fitment-by-car table and the garage lists updated.
- Alternative to evaluate: one GLB per design + runtime scale by radius/width instead of per-fitment files (check
  sidewall shape quality; stretched tyres rely on exact section width).

## Current facts
- Fitments: tools/car_factory/blender/wheel_factory2.py (FITMENTS, DESIGNS). Runtime manifest: game/assets/cars/wheels/v2/wheels_v2.json.
- Wheel atlas grows in 1024 px blocks; colour is a shader paint mask (garage WHEEL COLOUR), so colourways are no longer separate designs.
- Legacy ids stay as aliases (build_wheels_v2.py ALIASES).
