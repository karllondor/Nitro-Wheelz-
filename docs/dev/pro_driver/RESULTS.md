# NITRO PRO DRIVER 1.0 — matrix results (issue #157)

Tested code SHA: `9a498176da5c51536ebe003395f8b898112da486` (feedback baseline: `31b8fb1c819d0946306a4e9d8c9ce64cdc29c386`). Trials: 336 (every trial listed in `docs/dev/pro_driver/results/matrix_results.json`; failures are kept). Metric definitions and the unchanged acceptance thresholds: `METRICS.md`. Seeds 1, 2, 3 per group. `human_visual_review` = REQUIRED for every run: ACCEPTED is a machine gate, not a style verdict.

## Coverage — anticipatory driver (`mpc`), accepted / clean / completed of 3 seeds

| Course | Car | PRO | CONTENT | SAFE |
|---|---|---|---|---|
| sweepers | red | **PARTIAL** 1/2/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| sweepers | white | **PARTIAL** 1/2/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| sweepers | e30 | **FAIL** 0/3/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| sweepers | blue | **PARTIAL** 1/3/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| sweepers | flame | **PARTIAL** 1/3/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| sweepers | a86_kitsune | **FAIL** 0/3/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| sweepers | a86_kaiju | **FAIL** 0/3/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| fuji | red | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| fuji | white | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| fuji | e30 | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| fuji | blue | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| fuji | flame | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| fuji | a86_kitsune | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| fuji | a86_kaiju | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| cargo | red | **FAIL** 0/3/3 | **FAIL** 0/0/1 | **PASS** 3/3/3 |
| cargo | white | **PARTIAL** 1/2/3 | **FAIL** 0/0/1 | **PASS** 3/3/3 |
| cargo | e30 | **FAIL** 0/2/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| cargo | blue | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PARTIAL** 2/2/3 |
| cargo | flame | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PARTIAL** 2/2/3 |
| cargo | a86_kitsune | **FAIL** 0/0/2 | **FAIL** 0/0/1 | **PARTIAL** 2/2/3 |
| cargo | a86_kaiju | **FAIL** 0/0/0 | **FAIL** 0/0/0 | **PASS** 3/3/3 |
| touge | red | **FAIL** 0/3/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| touge | white | **FAIL** 0/2/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| touge | e30 | **FAIL** 0/3/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| touge | blue | **FAIL** 0/2/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| touge | flame | **FAIL** 0/2/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| touge | a86_kitsune | **FAIL** 0/0/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |
| touge | a86_kaiju | **FAIL** 0/1/3 | **FAIL** 0/0/3 | **PASS** 3/3/3 |

## Totals per profile (`mpc`)

| Profile | trials | completed | clean | accepted | groups PASS / PARTIAL / FAIL |
|---|---|---|---|---|---|
| PRO | 84 | 80 | 39 | 5 | 0 / 5 / 23 |
| CONTENT | 84 | 75 | 0 | 0 | 0 / 0 / 28 |
| SAFE | 84 | 84 | 81 | 81 | 25 / 3 / 0 |

## PRO — best / median / worst per course × car (`mpc`)

### sweepers

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | PARTIAL | 0.70 | 23.2 | 1 | 0 | 54.7 | sweepers_red_PRO_mpc_s3 · sweepers_red_PRO_mpc_s2 · sweepers_red_PRO_mpc_s1 |
| white | PARTIAL | 0.72 | 23.8 | 1 | 0 | 51.2 | sweepers_white_PRO_mpc_s3 · sweepers_white_PRO_mpc_s2 · sweepers_white_PRO_mpc_s1 |
| e30 | FAIL | 0.78 | 21.0 | 0 | 0 | 53.6 | sweepers_e30_PRO_mpc_s1 · sweepers_e30_PRO_mpc_s2 · sweepers_e30_PRO_mpc_s3 |
| blue | PARTIAL | 0.67 | 23.0 | 0 | 0 | 51.0 | sweepers_blue_PRO_mpc_s3 · sweepers_blue_PRO_mpc_s1 · sweepers_blue_PRO_mpc_s2 |
| flame | PARTIAL | 0.67 | 23.0 | 0 | 0 | 51.0 | sweepers_flame_PRO_mpc_s3 · sweepers_flame_PRO_mpc_s1 · sweepers_flame_PRO_mpc_s2 |
| a86_kitsune | FAIL | 0.75 | 20.7 | 0 | 0 | 48.6 | sweepers_a86_kitsune_PRO_mpc_s3 · sweepers_a86_kitsune_PRO_mpc_s2 · sweepers_a86_kitsune_PRO_mpc_s1 |
| a86_kaiju | FAIL | 0.79 | 20.7 | 0 | 0 | 43.1 | sweepers_a86_kaiju_PRO_mpc_s1 · sweepers_a86_kaiju_PRO_mpc_s2 · sweepers_a86_kaiju_PRO_mpc_s3 |

### fuji

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | FAIL | 0.66 | 19.2 | 23 | 6 | 206.3 | fuji_red_PRO_mpc_s1 · fuji_red_PRO_mpc_s2 · fuji_red_PRO_mpc_s3 |
| white | FAIL | 0.65 | 19.8 | 35 | 2 | 207.5 | fuji_white_PRO_mpc_s2 · fuji_white_PRO_mpc_s3 · fuji_white_PRO_mpc_s1 |
| e30 | FAIL | 0.63 | 19.2 | 6 | 3 | 209.0 | fuji_e30_PRO_mpc_s3 · fuji_e30_PRO_mpc_s1 · fuji_e30_PRO_mpc_s2 |
| blue | FAIL | 0.62 | 19.0 | 24 | 3 | 193.0 | fuji_blue_PRO_mpc_s3 · fuji_blue_PRO_mpc_s2 · fuji_blue_PRO_mpc_s1 |
| flame | FAIL | 0.62 | 19.0 | 24 | 3 | 193.0 | fuji_flame_PRO_mpc_s3 · fuji_flame_PRO_mpc_s2 · fuji_flame_PRO_mpc_s1 |
| a86_kitsune | FAIL | 0.65 | 18.0 | 45 | 2 | 187.1 | fuji_a86_kitsune_PRO_mpc_s1 · fuji_a86_kitsune_PRO_mpc_s3 · fuji_a86_kitsune_PRO_mpc_s2 |
| a86_kaiju | FAIL | 0.75 | 16.1 | 28 | 2 | 167.1 | fuji_a86_kaiju_PRO_mpc_s2 · fuji_a86_kaiju_PRO_mpc_s3 · fuji_a86_kaiju_PRO_mpc_s1 |

### cargo

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | FAIL | 0.72 | 21.4 | 0 | 0 | 96.7 | cargo_red_PRO_mpc_s3 · cargo_red_PRO_mpc_s1 · cargo_red_PRO_mpc_s2 |
| white | PARTIAL | 0.70 | 23.4 | 0 | 0 | 95.6 | cargo_white_PRO_mpc_s1 · cargo_white_PRO_mpc_s3 · cargo_white_PRO_mpc_s2 |
| e30 | FAIL | 0.74 | 19.5 | 0 | 0 | 99.8 | cargo_e30_PRO_mpc_s3 · cargo_e30_PRO_mpc_s2 · cargo_e30_PRO_mpc_s1 |
| blue | FAIL | 0.65 | 20.6 | 0 | 1 | 96.2 | cargo_blue_PRO_mpc_s1 · cargo_blue_PRO_mpc_s2 · cargo_blue_PRO_mpc_s3 |
| flame | FAIL | 0.65 | 20.6 | 0 | 1 | 96.2 | cargo_flame_PRO_mpc_s1 · cargo_flame_PRO_mpc_s2 · cargo_flame_PRO_mpc_s3 |
| a86_kitsune | FAIL | 0.70 | 21.8 | 0 | 3 | 95.4 | cargo_a86_kitsune_PRO_mpc_s3 · cargo_a86_kitsune_PRO_mpc_s2 · cargo_a86_kitsune_PRO_mpc_s1 |
| a86_kaiju | FAIL | 0.66 | 19.6 | 5239 | 81 | 116.5 | cargo_a86_kaiju_PRO_mpc_s2 · cargo_a86_kaiju_PRO_mpc_s3 · cargo_a86_kaiju_PRO_mpc_s1 |

### touge

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | FAIL | 0.69 | 21.3 | 0 | 0 | 39.2 | touge_red_PRO_mpc_s2 · touge_red_PRO_mpc_s3 · touge_red_PRO_mpc_s1 |
| white | FAIL | 0.67 | 21.0 | 1 | 0 | 37.6 | touge_white_PRO_mpc_s2 · touge_white_PRO_mpc_s3 · touge_white_PRO_mpc_s1 |
| e30 | FAIL | 0.64 | 21.0 | 0 | 0 | 40.7 | touge_e30_PRO_mpc_s1 · touge_e30_PRO_mpc_s2 · touge_e30_PRO_mpc_s3 |
| blue | FAIL | 0.63 | 21.5 | 4 | 0 | 38.1 | touge_blue_PRO_mpc_s2 · touge_blue_PRO_mpc_s3 · touge_blue_PRO_mpc_s1 |
| flame | FAIL | 0.63 | 21.5 | 4 | 0 | 38.1 | touge_flame_PRO_mpc_s2 · touge_flame_PRO_mpc_s3 · touge_flame_PRO_mpc_s1 |
| a86_kitsune | FAIL | 0.69 | 18.2 | 5 | 0 | 34.4 | touge_a86_kitsune_PRO_mpc_s2 · touge_a86_kitsune_PRO_mpc_s3 · touge_a86_kitsune_PRO_mpc_s1 |
| a86_kaiju | FAIL | 0.69 | 14.3 | 1 | 0 | 30.6 | touge_a86_kaiju_PRO_mpc_s3 · touge_a86_kaiju_PRO_mpc_s1 · touge_a86_kaiju_PRO_mpc_s2 |


## CONTENT — best / median / worst per course × car (`mpc`)

### sweepers

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | FAIL | 0.62 | 24.2 | 13 | 3 | 68.9 | sweepers_red_CONTENT_mpc_s3 · sweepers_red_CONTENT_mpc_s1 · sweepers_red_CONTENT_mpc_s2 |
| white | FAIL | 0.68 | 25.0 | 15 | 6 | 65.2 | sweepers_white_CONTENT_mpc_s2 · sweepers_white_CONTENT_mpc_s3 · sweepers_white_CONTENT_mpc_s1 |
| e30 | FAIL | 0.66 | 25.9 | 16 | 8 | 74.8 | sweepers_e30_CONTENT_mpc_s1 · sweepers_e30_CONTENT_mpc_s3 · sweepers_e30_CONTENT_mpc_s2 |
| blue | FAIL | 0.69 | 23.1 | 11 | 1 | 56.9 | sweepers_blue_CONTENT_mpc_s3 · sweepers_blue_CONTENT_mpc_s1 · sweepers_blue_CONTENT_mpc_s2 |
| flame | FAIL | 0.69 | 23.1 | 11 | 1 | 56.9 | sweepers_flame_CONTENT_mpc_s3 · sweepers_flame_CONTENT_mpc_s1 · sweepers_flame_CONTENT_mpc_s2 |
| a86_kitsune | FAIL | 0.68 | 21.8 | 17 | 4 | 56.1 | sweepers_a86_kitsune_CONTENT_mpc_s1 · sweepers_a86_kitsune_CONTENT_mpc_s3 · sweepers_a86_kitsune_CONTENT_mpc_s2 |
| a86_kaiju | FAIL | 0.74 | 23.0 | 19 | 2 | 54.6 | sweepers_a86_kaiju_CONTENT_mpc_s2 · sweepers_a86_kaiju_CONTENT_mpc_s1 · sweepers_a86_kaiju_CONTENT_mpc_s3 |

### fuji

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | FAIL | 0.61 | 23.1 | 90 | 29 | 258.8 | fuji_red_CONTENT_mpc_s3 · fuji_red_CONTENT_mpc_s1 · fuji_red_CONTENT_mpc_s2 |
| white | FAIL | 0.61 | 22.7 | 86 | 18 | 244.2 | fuji_white_CONTENT_mpc_s2 · fuji_white_CONTENT_mpc_s3 · fuji_white_CONTENT_mpc_s1 |
| e30 | FAIL | 0.60 | 22.5 | 72 | 22 | 259.8 | fuji_e30_CONTENT_mpc_s3 · fuji_e30_CONTENT_mpc_s2 · fuji_e30_CONTENT_mpc_s1 |
| blue | FAIL | 0.60 | 20.2 | 56 | 13 | 221.1 | fuji_blue_CONTENT_mpc_s1 · fuji_blue_CONTENT_mpc_s3 · fuji_blue_CONTENT_mpc_s2 |
| flame | FAIL | 0.60 | 20.2 | 56 | 13 | 221.1 | fuji_flame_CONTENT_mpc_s1 · fuji_flame_CONTENT_mpc_s3 · fuji_flame_CONTENT_mpc_s2 |
| a86_kitsune | FAIL | 0.62 | 21.2 | 95 | 18 | 210.7 | fuji_a86_kitsune_CONTENT_mpc_s1 · fuji_a86_kitsune_CONTENT_mpc_s3 · fuji_a86_kitsune_CONTENT_mpc_s2 |
| a86_kaiju | FAIL | 0.68 | 20.6 | 104 | 12 | 199.8 | fuji_a86_kaiju_CONTENT_mpc_s2 · fuji_a86_kaiju_CONTENT_mpc_s1 · fuji_a86_kaiju_CONTENT_mpc_s3 |

### cargo

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | FAIL | 0.62 | 27.1 | 0 | 4 | 108.5 | cargo_red_CONTENT_mpc_s2 · cargo_red_CONTENT_mpc_s1 · cargo_red_CONTENT_mpc_s3 |
| white | FAIL | 0.61 | 26.2 | 0 | 9 | 122.1 | cargo_white_CONTENT_mpc_s2 · cargo_white_CONTENT_mpc_s3 · cargo_white_CONTENT_mpc_s1 |
| e30 | FAIL | 0.67 | 25.9 | 1 | 1 | 105.3 | cargo_e30_CONTENT_mpc_s2 · cargo_e30_CONTENT_mpc_s1 · cargo_e30_CONTENT_mpc_s3 |
| blue | FAIL | 0.68 | 26.1 | 1 | 9 | 108.7 | cargo_blue_CONTENT_mpc_s2 · cargo_blue_CONTENT_mpc_s3 · cargo_blue_CONTENT_mpc_s1 |
| flame | FAIL | 0.68 | 26.1 | 1 | 9 | 108.7 | cargo_flame_CONTENT_mpc_s2 · cargo_flame_CONTENT_mpc_s3 · cargo_flame_CONTENT_mpc_s1 |
| a86_kitsune | FAIL | 0.67 | 25.8 | 1 | 15 | 104.5 | cargo_a86_kitsune_CONTENT_mpc_s2 · cargo_a86_kitsune_CONTENT_mpc_s3 · cargo_a86_kitsune_CONTENT_mpc_s1 |
| a86_kaiju | FAIL | 0.72 | 24.2 | 5429 | 85 | 114.8 | cargo_a86_kaiju_CONTENT_mpc_s2 · cargo_a86_kaiju_CONTENT_mpc_s3 · cargo_a86_kaiju_CONTENT_mpc_s1 |

### touge

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | FAIL | 0.62 | 24.9 | 6 | 0 | 42.5 | touge_red_CONTENT_mpc_s1 · touge_red_CONTENT_mpc_s3 · touge_red_CONTENT_mpc_s2 |
| white | FAIL | 0.61 | 22.5 | 12 | 0 | 42.3 | touge_white_CONTENT_mpc_s3 · touge_white_CONTENT_mpc_s2 · touge_white_CONTENT_mpc_s1 |
| e30 | FAIL | 0.61 | 23.4 | 6 | 0 | 44.0 | touge_e30_CONTENT_mpc_s1 · touge_e30_CONTENT_mpc_s3 · touge_e30_CONTENT_mpc_s2 |
| blue | FAIL | 0.64 | 23.5 | 9 | 0 | 40.3 | touge_blue_CONTENT_mpc_s1 · touge_blue_CONTENT_mpc_s3 · touge_blue_CONTENT_mpc_s2 |
| flame | FAIL | 0.64 | 23.5 | 9 | 0 | 40.3 | touge_flame_CONTENT_mpc_s1 · touge_flame_CONTENT_mpc_s3 · touge_flame_CONTENT_mpc_s2 |
| a86_kitsune | FAIL | 0.60 | 24.2 | 20 | 2 | 38.0 | touge_a86_kitsune_CONTENT_mpc_s2 · touge_a86_kitsune_CONTENT_mpc_s3 · touge_a86_kitsune_CONTENT_mpc_s1 |
| a86_kaiju | FAIL | 0.69 | 18.5 | 8 | 0 | 33.9 | touge_a86_kaiju_CONTENT_mpc_s2 · touge_a86_kaiju_CONTENT_mpc_s1 · touge_a86_kaiju_CONTENT_mpc_s3 |


## SAFE — best / median / worst per course × car (`mpc`)

### sweepers

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | PASS | 0.00 | 10.4 | 0 | 0 | 52.5 | sweepers_red_SAFE_mpc_s1 · sweepers_red_SAFE_mpc_s3 · sweepers_red_SAFE_mpc_s2 |
| white | PASS | 0.00 | 11.3 | 0 | 0 | 52.0 | sweepers_white_SAFE_mpc_s3 · sweepers_white_SAFE_mpc_s1 · sweepers_white_SAFE_mpc_s2 |
| e30 | PASS | 0.00 | 10.3 | 0 | 0 | 53.3 | sweepers_e30_SAFE_mpc_s1 · sweepers_e30_SAFE_mpc_s2 · sweepers_e30_SAFE_mpc_s3 |
| blue | PASS | 0.00 | 10.7 | 0 | 0 | 51.4 | sweepers_blue_SAFE_mpc_s1 · sweepers_blue_SAFE_mpc_s3 · sweepers_blue_SAFE_mpc_s2 |
| flame | PASS | 0.00 | 10.7 | 0 | 0 | 51.4 | sweepers_flame_SAFE_mpc_s1 · sweepers_flame_SAFE_mpc_s3 · sweepers_flame_SAFE_mpc_s2 |
| a86_kitsune | PASS | 0.00 | 10.5 | 0 | 0 | 50.1 | sweepers_a86_kitsune_SAFE_mpc_s3 · sweepers_a86_kitsune_SAFE_mpc_s2 · sweepers_a86_kitsune_SAFE_mpc_s1 |
| a86_kaiju | PASS | 0.00 | 10.6 | 0 | 0 | 50.3 | sweepers_a86_kaiju_SAFE_mpc_s2 · sweepers_a86_kaiju_SAFE_mpc_s3 · sweepers_a86_kaiju_SAFE_mpc_s1 |

### fuji

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | PASS | 0.00 | 11.0 | 0 | 0 | 176.3 | fuji_red_SAFE_mpc_s3 · fuji_red_SAFE_mpc_s1 · fuji_red_SAFE_mpc_s2 |
| white | PASS | 0.00 | 11.3 | 0 | 0 | 173.0 | fuji_white_SAFE_mpc_s3 · fuji_white_SAFE_mpc_s2 · fuji_white_SAFE_mpc_s1 |
| e30 | PASS | 0.00 | 11.2 | 0 | 0 | 181.2 | fuji_e30_SAFE_mpc_s1 · fuji_e30_SAFE_mpc_s3 · fuji_e30_SAFE_mpc_s2 |
| blue | PASS | 0.00 | 10.9 | 0 | 0 | 170.8 | fuji_blue_SAFE_mpc_s3 · fuji_blue_SAFE_mpc_s1 · fuji_blue_SAFE_mpc_s2 |
| flame | PASS | 0.00 | 10.9 | 0 | 0 | 170.8 | fuji_flame_SAFE_mpc_s3 · fuji_flame_SAFE_mpc_s1 · fuji_flame_SAFE_mpc_s2 |
| a86_kitsune | PASS | 0.00 | 10.1 | 0 | 0 | 165.8 | fuji_a86_kitsune_SAFE_mpc_s2 · fuji_a86_kitsune_SAFE_mpc_s3 · fuji_a86_kitsune_SAFE_mpc_s1 |
| a86_kaiju | PASS | 0.00 | 10.2 | 0 | 0 | 166.9 | fuji_a86_kaiju_SAFE_mpc_s3 · fuji_a86_kaiju_SAFE_mpc_s2 · fuji_a86_kaiju_SAFE_mpc_s1 |

### cargo

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | PASS | 0.00 | 11.3 | 0 | 0 | 101.0 | cargo_red_SAFE_mpc_s1 · cargo_red_SAFE_mpc_s2 · cargo_red_SAFE_mpc_s3 |
| white | PASS | 0.00 | 11.2 | 0 | 0 | 99.7 | cargo_white_SAFE_mpc_s3 · cargo_white_SAFE_mpc_s1 · cargo_white_SAFE_mpc_s2 |
| e30 | PASS | 0.00 | 11.8 | 0 | 0 | 102.7 | cargo_e30_SAFE_mpc_s3 · cargo_e30_SAFE_mpc_s1 · cargo_e30_SAFE_mpc_s2 |
| blue | PARTIAL | 0.00 | 11.9 | 1 | 0 | 100.2 | cargo_blue_SAFE_mpc_s1 · cargo_blue_SAFE_mpc_s2 · cargo_blue_SAFE_mpc_s3 |
| flame | PARTIAL | 0.00 | 11.9 | 1 | 0 | 100.2 | cargo_flame_SAFE_mpc_s1 · cargo_flame_SAFE_mpc_s2 · cargo_flame_SAFE_mpc_s3 |
| a86_kitsune | PARTIAL | 0.00 | 11.7 | 0 | 0 | 95.8 | cargo_a86_kitsune_SAFE_mpc_s1 · cargo_a86_kitsune_SAFE_mpc_s2 · cargo_a86_kitsune_SAFE_mpc_s3 |
| a86_kaiju | PASS | 0.00 | 11.5 | 0 | 0 | 95.6 | cargo_a86_kaiju_SAFE_mpc_s1 · cargo_a86_kaiju_SAFE_mpc_s2 · cargo_a86_kaiju_SAFE_mpc_s3 |

### touge

| Car | verdict | drift frac (median) | angle p50 (median) | contacts (sum) | recoveries (sum) | time median s | best · median · worst |
|---|---|---|---|---|---|---|---|
| red | PASS | 0.00 | 0.0 | 0 | 0 | 38.9 | touge_red_SAFE_mpc_s3 · touge_red_SAFE_mpc_s1 · touge_red_SAFE_mpc_s2 |
| white | PASS | 0.00 | 0.0 | 0 | 0 | 38.5 | touge_white_SAFE_mpc_s1 · touge_white_SAFE_mpc_s2 · touge_white_SAFE_mpc_s3 |
| e30 | PASS | 0.00 | 0.0 | 0 | 0 | 39.9 | touge_e30_SAFE_mpc_s2 · touge_e30_SAFE_mpc_s1 · touge_e30_SAFE_mpc_s3 |
| blue | PASS | 0.00 | 0.0 | 0 | 0 | 38.2 | touge_blue_SAFE_mpc_s1 · touge_blue_SAFE_mpc_s2 · touge_blue_SAFE_mpc_s3 |
| flame | PASS | 0.00 | 0.0 | 0 | 0 | 38.2 | touge_flame_SAFE_mpc_s1 · touge_flame_SAFE_mpc_s2 · touge_flame_SAFE_mpc_s3 |
| a86_kitsune | PASS | 0.00 | 0.0 | 0 | 0 | 36.2 | touge_a86_kitsune_SAFE_mpc_s1 · touge_a86_kitsune_SAFE_mpc_s2 · touge_a86_kitsune_SAFE_mpc_s3 |
| a86_kaiju | PASS | 0.00 | 0.0 | 0 | 0 | 35.4 | touge_a86_kaiju_SAFE_mpc_s3 · touge_a86_kaiju_SAFE_mpc_s1 · touge_a86_kaiju_SAFE_mpc_s2 |


## Feedback baseline vs anticipatory policy search (PRO, 3 seeds each)

| Course | Car | feedback acc/clean/compl | mpc acc/clean/compl | contacts fb → mpc | recoveries fb → mpc | drift fb → mpc | time fb → mpc | ctrl p95 µs fb → mpc |
|---|---|---|---|---|---|---|---|---|
| sweepers | red | 0/0/3 | 1/2/3 | 37 → 1 | 9 → 0 | 0.63 → 0.70 | 78.4 → 54.7 | 79 → 6170 |
| sweepers | white | 0/0/3 | 1/2/3 | 30 → 1 | 12 → 0 | 0.66 → 0.72 | 74.5 → 51.2 | 80 → 5994 |
| sweepers | e30 | 0/0/3 | 0/3/3 | 27 → 0 | 11 → 0 | 0.62 → 0.78 | 77.3 → 53.6 | 78 → 6063 |
| sweepers | blue | 0/0/3 | 1/3/3 | 28 → 0 | 4 → 0 | 0.65 → 0.67 | 59.6 → 51.0 | 82 → 9432 |
| sweepers | flame | 0/0/3 | 1/3/3 | 28 → 0 | 4 → 0 | 0.65 → 0.67 | 59.6 → 51.0 | 78 → 5874 |
| sweepers | a86_kitsune | 0/0/3 | 0/3/3 | 33 → 0 | 7 → 0 | 0.74 → 0.75 | 61.7 → 48.6 | 92 → 5885 |
| sweepers | a86_kaiju | 0/0/3 | 0/3/3 | 58 → 0 | 9 → 0 | 0.69 → 0.79 | 62.9 → 43.1 | 81 → 6095 |
| fuji | red | 0/0/3 | 0/0/3 | 161 → 23 | 25 → 6 | 0.55 → 0.66 | 275.7 → 206.3 | 79 → 6075 |
| fuji | white | 0/0/3 | 0/0/3 | 161 → 35 | 35 → 2 | 0.58 → 0.65 | 274.5 → 207.5 | 80 → 5794 |
| fuji | e30 | 0/0/3 | 0/0/3 | 127 → 6 | 32 → 3 | 0.54 → 0.63 | 297.7 → 209.0 | 77 → 5922 |
| fuji | blue | 0/0/3 | 0/0/3 | 162 → 24 | 17 → 3 | 0.56 → 0.62 | 235.6 → 193.0 | 81 → 5788 |
| fuji | flame | 0/0/3 | 0/0/3 | 162 → 24 | 17 → 3 | 0.56 → 0.62 | 235.6 → 193.0 | 82 → 5800 |
| fuji | a86_kitsune | 0/0/3 | 0/0/3 | 182 → 45 | 21 → 2 | 0.66 → 0.65 | 225.2 → 187.1 | 85 → 5779 |
| fuji | a86_kaiju | 0/0/3 | 0/0/3 | 200 → 28 | 23 → 2 | 0.64 → 0.75 | 213.7 → 167.1 | 86 → 5801 |
| cargo | red | 0/0/1 | 0/3/3 | 0 → 0 | 97 → 0 | 0.72 → 0.72 | 133.1 → 96.7 | 75 → 5821 |
| cargo | white | 0/0/0 | 1/2/3 | 4166 → 0 | 236 → 0 | 0.69 → 0.70 | 420.0 → 95.6 | 72 → 6076 |
| cargo | e30 | 0/0/1 | 0/2/3 | 0 → 0 | 92 → 0 | 0.76 → 0.74 | 131.6 → 99.8 | 70 → 6055 |
| cargo | blue | 0/0/0 | 0/0/3 | 8468 → 0 | 150 → 1 | 0.74 → 0.65 | 420.0 → 96.2 | 70 → 5913 |
| cargo | flame | 0/0/0 | 0/0/3 | 8468 → 0 | 150 → 1 | 0.74 → 0.65 | 420.0 → 96.2 | 67 → 5973 |
| cargo | a86_kitsune | 0/0/0 | 0/0/2 | 58 → 0 | 40 → 3 | 0.77 → 0.70 | 420.0 → 95.4 | 71 → 6001 |
| cargo | a86_kaiju | 0/0/0 | 0/0/0 | 53 → 5239 | 96 → 81 | 0.76 → 0.66 | 162.5 → 116.5 | 69 → 5822 |
| touge | red | 0/0/3 | 0/3/3 | 49 → 0 | 0 → 0 | 0.54 → 0.69 | 48.8 → 39.2 | 80 → 5967 |
| touge | white | 0/0/3 | 0/2/3 | 50 → 1 | 0 → 0 | 0.66 → 0.67 | 46.2 → 37.6 | 72 → 5805 |
| touge | e30 | 0/0/3 | 0/3/3 | 39 → 0 | 0 → 0 | 0.53 → 0.64 | 51.2 → 40.7 | 73 → 5834 |
| touge | blue | 0/0/3 | 0/2/3 | 40 → 4 | 0 → 0 | 0.61 → 0.63 | 42.7 → 38.1 | 81 → 5464 |
| touge | flame | 0/0/3 | 0/2/3 | 40 → 4 | 0 → 0 | 0.61 → 0.63 | 42.7 → 38.1 | 76 → 5580 |
| touge | a86_kitsune | 0/0/3 | 0/0/3 | 53 → 5 | 0 → 0 | 0.62 → 0.69 | 38.3 → 34.4 | 76 → 5743 |
| touge | a86_kaiju | 0/0/3 | 0/1/3 | 50 → 1 | 0 → 0 | 0.56 → 0.69 | 36.5 → 30.6 | 77 → 5885 |
| **all** | | 0/0/65 | 5/39/80 | 22930 → 5441 | 1087 → 107 | | | |

## Why runs were rejected (count of trials per reason, `mpc`)

* PRO: median_angle<22 65, drift_fraction<0.70 52, contact 43, recovery 23, reversal 21, transitions<0.75 15, offtrack 13, incomplete_or_invalid 4
* CONTENT: contact 83, drift_fraction<0.75 82, median_angle<26 68, recovery 55, reversal 54, transitions<0.75 35, offtrack 20, incomplete_or_invalid 9
* SAFE: contact 3, offtrack 2

## Controller CPU in the matrix (`mpc`, all trials)

* controller tick mean (median of trials): 884 µs; p95 (median / max of trials): 5616 / 9432 µs; replan mean (median): 5151 µs, max 70215 µs
* feedback baseline tick p95 (median / max): 74 / 92 µs
* Measured on the cloud container's CPU with 4 trials in parallel; not a phone measurement.

## Driver OFF vs ON — `sweepers` (identical scene and settings, headless, one process)

Course `sweepers`, car `red`, 4800 ticks at 120 Hz, Intel(R) Xeon(R) Processor @ 2.30GHz ×4, Godot 4.7.2-stable (official).

| Mode | frame ms p50 | p95 | p99 | max | ticks over 8.33 ms | controller µs mean / p95 | replan µs mean / max | static MB max | objects max | distance m |
|---|---|---|---|---|---|---|---|---|---|---|
| off | 0.451 | 0.795 | 1.1 | 5.238 | 0 (0.00 %) | – / – | – / – | 123.81 | 2340 | 0.0 |
| feedback | 1.084 | 1.539 | 3.327 | 6.889 | 0 (0.00 %) | 44 / 71 | 0 / 0 | 139.62 | 2505 | 446.1 |
| mpc | 1.095 | 7.221 | 9.08 | 15.66 | 76 (1.58 %) | 986 / 6033 | 5678 / 9400 | 139.65 | 2505 | 588.9 |

Frame ms = wall time of the whole engine frame per 120 Hz tick (headless, so no rendering). In `off` nobody drives and the car stays at the start; the driver's own cost is the controller column.

## Driver OFF vs ON — `touge` (identical scene and settings, headless, one process)

Course `touge`, car `red`, 4800 ticks at 120 Hz, Intel(R) Xeon(R) Processor @ 2.30GHz ×4, Godot 4.7.2-stable (official).

| Mode | frame ms p50 | p95 | p99 | max | ticks over 8.33 ms | controller µs mean / p95 | replan µs mean / max | static MB max | objects max | distance m |
|---|---|---|---|---|---|---|---|---|---|---|
| off | 0.548 | 0.632 | 0.902 | 3.156 | 0 (0.00 %) | – / – | – / – | 134.25 | 3102 | 0.0 |
| feedback | 1.516 | 2.281 | 4.182 | 9.489 | 2 (0.04 %) | 52 / 81 | 0 / 0 | 149.34 | 3259 | 594.3 |
| mpc | 1.513 | 7.46 | 9.757 | 19.205 | 100 (2.08 %) | 955 / 5711 | 5448 / 16858 | 150.49 | 3267 | 703.4 |

Frame ms = wall time of the whole engine frame per 120 Hz tick (headless, so no rendering). In `off` nobody drives and the car stays at the start; the driver's own cost is the controller column.

## All accepted runs (`mpc`): 86

* cargo_white_PRO_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.73 · angle p50 23.5 · time 95.6
* cargo_a86_kaiju_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 12.0 · time 95.6
* cargo_a86_kitsune_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.9 · time 95.1
* cargo_a86_kitsune_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.7 · time 96.0
* cargo_blue_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 12.0 · time 99.8
* cargo_flame_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 12.0 · time 99.8
* cargo_a86_kaiju_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.5 · time 96.1
* cargo_blue_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.9 · time 100.2
* cargo_flame_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.9 · time 100.2
* cargo_a86_kaiju_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.4 · time 95.5
* cargo_e30_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.9 · time 102.7
* cargo_e30_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.7 · time 102.3
* cargo_e30_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.8 · time 103.7
* cargo_white_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.3 · time 99.7
* cargo_white_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.2 · time 99.2
* cargo_red_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.4 · time 101.3
* cargo_red_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.3 · time 101.0
* cargo_white_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.2 · time 100.3
* cargo_red_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.2 · time 100.8
* fuji_blue_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 13.1 · laps [57.85, 56.475, 56.275]
* fuji_flame_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 13.1 · laps [57.85, 56.475, 56.275]
* fuji_a86_kaiju_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.3 · laps [56.283, 55.4, 55.242]
* fuji_white_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.4 · laps [58.85, 57.008, 56.958]
* fuji_white_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.3 · laps [58.883, 57.167, 57.0]
* fuji_blue_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.9 · laps [58.017, 56.308, 56.2]
* fuji_flame_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.9 · laps [58.017, 56.308, 56.2]
* fuji_e30_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.8 · laps [61.917, 59.325, 59.575]
* fuji_blue_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.8 · laps [58.225, 56.425, 56.192]
* fuji_flame_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.8 · laps [58.225, 56.425, 56.192]
* fuji_a86_kitsune_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.2 · laps [56.308, 54.558, 54.933]
* fuji_red_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.2 · laps [59.742, 58.275, 58.058]
* fuji_a86_kitsune_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.1 · laps [55.875, 54.75, 54.792]
* fuji_a86_kaiju_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.2 · laps [55.675, 55.425, 55.4]
* fuji_white_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.8 · laps [58.558, 56.875, 57.225]
* fuji_red_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.0 · laps [59.533, 57.833, 57.767]
* fuji_e30_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.2 · laps [61.742, 59.725, 59.508]
* fuji_e30_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.0 · laps [61.375, 59.683, 59.875]
* fuji_a86_kitsune_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [55.7, 54.783, 55.167]
* fuji_a86_kaiju_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [56.108, 55.342, 55.333]
* fuji_red_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [59.883, 58.008, 58.375]
* sweepers_white_PRO_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.79 · angle p50 23.6 · laps [16.617, 15.4, 16.658]
* sweepers_blue_PRO_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.71 · angle p50 23.4 · laps [17.075, 16.133, 16.8]
* sweepers_flame_PRO_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.71 · angle p50 23.4 · laps [17.075, 16.133, 16.8]
* sweepers_red_PRO_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.70 · angle p50 23.4 · laps [17.792, 17.767, 18.442]
* sweepers_blue_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.6 · laps [17.817, 16.817, 16.608]
* sweepers_flame_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.6 · laps [17.817, 16.817, 16.608]
* sweepers_white_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.5 · laps [18.075, 16.9, 16.867]
* sweepers_a86_kitsune_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.3 · laps [17.375, 16.533, 16.192]
* sweepers_a86_kaiju_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.2 · laps [17.092, 16.708, 16.6]
* sweepers_white_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.3 · laps [18.033, 16.908, 16.75]
* sweepers_red_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.1 · laps [18.183, 16.925, 17.217]
* sweepers_e30_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.1 · laps [18.875, 17.2, 17.108]
* sweepers_a86_kaiju_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.6 · laps [17.192, 16.467, 16.408]
* sweepers_blue_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.7 · laps [17.75, 16.708, 16.767]
* sweepers_flame_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.7 · laps [17.75, 16.708, 16.767]
* sweepers_white_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.7 · laps [18.175, 16.9, 16.7]
* sweepers_a86_kitsune_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.5 · laps [17.025, 16.55, 16.3]
* sweepers_a86_kitsune_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.5 · laps [17.233, 16.325, 16.442]
* sweepers_red_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.4 · laps [18.458, 16.892, 16.95]
* sweepers_red_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.3 · laps [18.408, 16.942, 17.117]
* sweepers_e30_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 10.3 · laps [18.917, 17.317, 17.2]
* sweepers_a86_kaiju_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [17.108, 16.425, 16.158]
* sweepers_blue_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [18.067, 16.825, 16.542]
* sweepers_flame_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [18.067, 16.825, 16.542]
* sweepers_e30_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [18.733, 17.175, 17.117]
* touge_e30_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 11.4 · laps [39.6]
* touge_a86_kaiju_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [35.017]
* touge_a86_kaiju_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [35.283]
* touge_a86_kaiju_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [35.267]
* touge_a86_kitsune_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [35.667]
* touge_a86_kitsune_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [35.933]
* touge_a86_kitsune_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [36.083]
* touge_blue_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [37.8]
* touge_flame_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [37.8]
* touge_white_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [37.867]
* touge_blue_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [37.933]
* touge_flame_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [37.933]
* touge_blue_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [38.108]
* touge_flame_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [38.108]
* touge_white_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [38.208]
* touge_white_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [38.283]
* touge_red_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [38.5]
* touge_red_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [38.75]
* touge_red_SAFE_mpc_s2 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [38.758]
* touge_e30_SAFE_mpc_s1 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [39.708]
* touge_e30_SAFE_mpc_s3 · ACCEPTED · contacts 0/0 · rec 0 · drift 0.00 · angle p50 0.0 · laps [39.825]
