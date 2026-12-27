// Serve a Godot Web export of the audio race probe and run it in headless Chromium.
// usage: node web_probe.js <export_dir> [timeout_s] [query]
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const dir = path.resolve(process.argv[2]);
const timeoutS = parseInt(process.argv[3] || '240', 10);
const query = process.argv[4] || '';
const vw = parseInt(process.argv[5] || '1280', 10), vh = parseInt(process.argv[6] || '720', 10);
const MIME = { '.html': 'text/html', '.js': 'application/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png' };

const server = http.createServer((req, res) => {
  const p = path.join(dir, decodeURIComponent(req.url.split('?')[0]).replace(/^\/$/, '/index.html'));
  fs.readFile(p, (err, data) => {
    if (err) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'Content-Type': MIME[path.extname(p)] || 'application/octet-stream', 'Cross-Origin-Opener-Policy': 'same-origin', 'Cross-Origin-Embedder-Policy': 'require-corp' });
    res.end(data);
  });
});

(async () => {
  await new Promise(r => server.listen(0, '127.0.0.1', r));
  const port = server.address().port;
  const browser = await chromium.launch({
    headless: true,
    args: ['--no-sandbox', '--disable-dev-shm-usage', '--enable-webgl', '--ignore-gpu-blocklist',
      '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader',
      '--autoplay-policy=no-user-gesture-required'],
  });
  const page = await browser.newPage({ viewport: { width: vw, height: vh } });
  const lines = [];
  page.on('console', m => { const t = m.text(); if (t.includes('NW_PROBE') || t.includes('NW_AUDIO')) { lines.push(t); console.log(t); } });
  page.on('pageerror', e => console.log('PAGEERROR ' + e));
  await page.addInitScript(() => {
    window.__longtasks = [];
    window.__ctxs = [];

    // Tap the real audio output: count silent 128-sample quanta (the driver starving).
    const code = `class D extends AudioWorkletProcessor{constructor(){super();this.q=0;this.sil=0;this.run=0;this.maxrun=0;this.runs=0;}
      process(i){const ch=i[0];if(!ch||!ch.length){return true;}const a=ch[0];let m=0;for(let k=0;k<a.length;k++){const v=Math.abs(a[k]);if(v>m)m=v;}
      this.q++;if(m<1e-7){this.sil++;this.run++;if(this.run===1)this.runs++;if(this.run>this.maxrun)this.maxrun=this.run;}else{this.run=0;}
      if((this.q&63)===0)this.port.postMessage({q:this.q,sil:this.sil,runs:this.runs,maxrun:this.maxrun});return true;}}
      registerProcessor('nwdet',D);`;
    const url = URL.createObjectURL(new Blob([code], { type: 'application/javascript' }));
    const OrigC = window.AudioContext;
    window.AudioContext = function (...a) {
      const c = new OrigC(...a); window.__ctxs.push(c); c.__srcs = [];
      c.audioWorklet.addModule(url).then(() => {
        c.__det = new AudioWorkletNode(c, 'nwdet', { numberOfOutputs: 0 });
        c.__det.port.onmessage = e => { window.__det = e.data; };
        for (const n of c.__srcs) { try { origConnect.call(n, c.__det); } catch (e) {} }   // sources connected before the detector was ready
      });
      return c;
    };
    window.AudioContext.prototype = OrigC.prototype;
    const origConnect = AudioNode.prototype.connect;
    AudioNode.prototype.connect = function (dest, ...r) {
      const res = origConnect.call(this, dest, ...r);
      try {
        // Tap only Godot's audio worklet (the driver output); other nodes (keep-alive gains) would mask silence.
        if (dest === this.context.destination && this instanceof AudioWorkletNode && this !== this.context.__det) {
          if (this.context.__det) origConnect.call(this, this.context.__det);
          else if (this.context.__srcs) this.context.__srcs.push(this);
        }
      } catch (e) {}
      return res;
    };
    try {
      new PerformanceObserver(l => { for (const e of l.getEntries()) window.__longtasks.push([Math.round(e.startTime), Math.round(e.duration)]); }).observe({ entryTypes: ['longtask'] });
    } catch (e) {}
  });
  const t0 = Date.now();
  await page.goto(`http://127.0.0.1:${port}/index.html${query}`, { waitUntil: 'domcontentloaded' });
  await page.waitForFunction("document.querySelector('canvas') && document.querySelector('canvas').width >= 200", null, { timeout: 90000 });
  // A user gesture unlocks the Web Audio context (Godot resumes it on input).
  for (let i = 0; i < 3; i++) { await page.mouse.click(Math.floor(vw/2), Math.floor(vh/2)); await page.waitForTimeout(500); }
  try {
    await page.waitForFunction('window.__nw_probe_done === true', null, { timeout: timeoutS * 1000, polling: 1000 });
  } catch (e) { console.log('TIMEOUT waiting for probe'); }
  console.log('NW_PROBE web output_tap_final ' + JSON.stringify(await page.evaluate('window.__det || {}')));
  const ac = await page.evaluate("window.__ctxs.map(c => ({state: c.state, rate: c.sampleRate, baseLatency: c.baseLatency, outputLatency: c.outputLatency, t: c.currentTime}))");
  console.log('NW_PROBE web audiocontext ' + JSON.stringify(ac));
  console.log('NW_PROBE web tap_sources ' + JSON.stringify(await page.evaluate('window.__ctxs.map(c => [(c.__srcs||[]).map(n => n.constructor.name), !!c.__det])')));
  const lt = await page.evaluate('window.__longtasks');
  const over = ms => lt.filter(x => x[1] >= ms).length;
  console.log(`NW_PROBE web longtasks count=${lt.length} >=50ms=${over(50)} >=100ms=${over(100)} >=200ms=${over(200)} max=${lt.reduce((a, b) => Math.max(a, b[1]), 0)}ms total_wall=${((Date.now() - t0) / 1000).toFixed(1)}s`);
  console.log('NW_PROBE web browser=' + browser.version());
  await browser.close();
  server.close();
})();
