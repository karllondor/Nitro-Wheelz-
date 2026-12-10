# "No auto-drift." — Neon Tubes Reel (9:16, 26 s, silent)

A frame-deterministic page: `window.render(t)` draws time t only. It is rendered with the Lemo-Opuscar tools
(Playwright + ffmpeg; see CREDITS.md).

```bash
# in a clone of github.com/lemomo-ai/lemo-opuscar (npm install done)
export LEMO_ANGLE=swiftshader            # cloud VMs without a GPU
export PLAYWRIGHT_CHROME=/path/to/chrome-headless-shell   # optional, if the library's browser is not installed
node core/render/still.mjs <this folder> 1 5 14.5 25.9 --size 1080x1920 --out /tmp/stills
node core/render/video.mjs <this folder> --fps 30 --workers 3 --size 1080x1920 --out /tmp/nitro_wheelz_neon_no_auto_drift_v1.mp4
node core/render/readcheck.mjs <this folder> --size 1080x1920
```

Treatment and shot list: TREATMENT.md. Timeline constants are at the top of film.js (`T`).
