# 1280×720 performance

Each run took 120 ordinary process-frame samples per surface after 16 settling frames, with an isolated user profile and VSync-off requested. The dummy display driver reported that it could not change the VSync mode. The environments used Debian Linux on the Intel Xeon Platinum 8573C Cloud machine and OpenGL Compatibility with Mesa llvmpipe. Terrain used Tatry seed 3 and generated loop 5. The Node Editor used the stock editable circuit and a duplicate-knot negative control. Both Garage runs rendered a single viewport with the same vehicle model. The fixture script runs against either checkout.

| Surface | Task 01 p50 / p95 ms | Task 02 p50 / p95 ms | Median draw calls |
|---|---:|---:|---:|
| Node Editor | 39.27 / 61.24 | 43.14 / 71.59 | 114 → 217 |
| Node Editor, invalid circuit | 43.73 / 83.27 | 47.22 / 72.86 | 209 → 309 |
| Terrain Builder, Tatry loop | 250.57 / 405.39 | 249.05 / 371.60 | 249 → 377 |
| RYU-32 preview | 72.18 / 111.43 | 65.31 / 93.08 | 199 → 124 |
| E30 preview | 67.56 / 85.85 | 47.79 / 80.45 | 199 → 123 |

Texture memory readings are in the JSON files where the Compatibility renderer reports them. These figures describe this software-rendered setup. Physical device performance is pending.
