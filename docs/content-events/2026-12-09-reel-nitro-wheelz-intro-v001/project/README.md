# Reel project: Nitro Wheelz intro (kinetic text style)

1080×1920, 30 fps, 25 s, no audio (add music in Instagram).
Each frame is computed from time by `window.renderFrame(t)` in `index.html`
(the same frame-driven model Remotion uses); `render.js` screenshots every
frame with the pre-installed Playwright Chromium and pipes PNGs to ffmpeg.

```bash
python3 docs/content-events/2026-12-09-reel-nitro-wheelz-intro-v001/project/prepare_assets.py
node docs/content-events/2026-12-09-reel-nitro-wheelz-intro-v001/project/render.js video 25 /path/to/out.mp4
node docs/content-events/2026-12-09-reel-nitro-wheelz-intro-v001/project/render.js stills 1.6,10,17 /path/to/stills-dir
```

Fonts used are system fonts: Inter, Inter Display, JetBrains Mono, Caladea Italic, IPAPGothic.
Different fonts on another machine change the layout: check stills before rendering.
