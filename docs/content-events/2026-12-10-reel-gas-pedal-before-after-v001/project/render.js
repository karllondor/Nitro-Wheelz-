// Usage: node video_render.js stills <t1,t2,...> <outdir>
//        node video_render.js video <seconds> <out.mp4>
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');

const FPS = 30;
const page_url = 'file://' + path.resolve(__dirname, 'index.html');

(async () => {
  const [mode, arg, out] = process.argv.slice(2);
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1080, height: 1920 }, deviceScaleFactor: 1 });
  await page.goto(page_url);
  await page.evaluate(() => document.fonts.ready);
  await page.waitForLoadState('networkidle');

  if (mode === 'stills') {
    for (const t of arg.split(',').map(Number)) {
      await page.evaluate((tt) => window.renderFrame(tt), t);
      await page.screenshot({ path: `${out}/t${String(t).padStart(5, '0')}.png` });
    }
  } else {
    const total = Math.round(Number(arg) * FPS);
    const ff = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', String(FPS), '-c:v', 'png', '-i', '-',
      '-c:v', 'libx264', '-preset', 'slow', '-crf', '16', '-pix_fmt', 'yuv420p', '-profile:v', 'high', '-movflags', '+faststart', out],
      { stdio: ['pipe', 'inherit', 'inherit'] });
    for (let f = 0; f < total; f++) {
      await page.evaluate((tt) => window.renderFrame(tt), f / FPS);
      const buf = await page.screenshot({ type: 'png' });
      if (!ff.stdin.write(buf)) await new Promise((r) => ff.stdin.once('drain', r));
      if (f % 90 === 0) console.log(`frame ${f}/${total}`);
    }
    ff.stdin.end();
    await new Promise((r) => ff.on('close', r));
  }
  await browser.close();
})();
