# Reference run export example (#164)

Text parts of a real **EXPORT RUN** ZIP from the REF LAB recorder. The run (`20261212-002029_ref04-mondello_a86-kaiju_01`) is REF-04 Mondello Park with A86 KAIJU, 44.0 s, FINISHED / COMPLETE, 5282 input rows and 5282 telemetry rows at 120 Hz.
It was driven by the **LAB scripted test driver** (pure pursuit on the official reference line, grip only) inside `nti_reference_test.gd`. It is a **format example: not Owner driving and not training data** (see `owner.json`).
NITRO CLASSIC 0 and PRO 10.3 only show that a grip lap scores almost nothing.

| file | here |
|---|---|
| `manifest.json`, `report.json`, `events.json`, `owner.json`, `index.csv`, `EXPORT.json` | complete, as exported |
| `inputs_first120.csv`, `telemetry_first120.csv` | header + first 120 rows (1 s) of `inputs.csv.gz` / `telemetry.csv.gz` |
| `run.nwr`, `track.json`, `reference_layout.json`, full CSVs | in the ZIP only |

Full ZIP `sample_export_ref-04.zip` (652,322 bytes, SHA-256 `1c8e0317b621265b4decbd87c3c82301847937c5d67006b61096435fe2bb567d`): in the #164 Content Lab Drive package. `python3 -I tools/track_intel/reference/verify_export.py sample_export_ref-04.zip` → `VERIFY PASS: 1 runs, 0 problems`.
Format and column meanings: `docs/dev/track_intel/REFERENCE_PACK_1_0.md`.
