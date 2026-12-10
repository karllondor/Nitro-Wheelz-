// "No auto-drift." · Nitro Wheelz · Neon Tubes film, 9:16, 26 s, silent. render(t) depends on t only.
// An AUTO-DRIFT sign strikes and dies; a neon car spins out on a corner sign; GAS / STEER / LIFT -> GRIP strike and the
// car holds the same corner; the street switches off and only NITRO WHEELZ stays on.
// Rendering pipeline (layers, tube profiles, glass shading in gl.js) adapted from the Lemo-Opuscar Neon Tubes demo
// (MIT, (c) 2026 Lemomo / LemoLab). World, cast, timeline and camera are written for this film.
import { clamp, lerp, seg, eio, hsh, track, at, cumlen, tubeFromStrokes, latin, latinWidth } from './lib.js';
import { makeGL } from './gl.js';

const W = innerWidth, H = innerHeight, S = W / 1080;
const DUR = 26.0; window.DUR = DUR;
const G = await (await fetch('glyphs.json')).json();
const F = 2500 * S;                     // focal length, px
const BEAT = 0.5;                       // 120 BPM

// ================================================================== gases (linear emission), as the demo
const GAS = {
  neon: [1.0, 0.11, 0.035], argon: [0.24, 0.46, 1.0],
  green: [0.22, 1.0, 0.36], white: [0.92, 0.9, 1.0], pink: [1.0, 0.24, 0.62], purple: [0.66, 0.28, 1.0],
  turq: [0.12, 0.95, 0.85], yellow: [1.0, 0.72, 0.16],
};
const CLEAR = { neon: true, argon: true };
const tag = (tubes, gas, circ) => { for (const t of tubes) { t.col = GAS[gas]; t.coat = !CLEAR[gas]; t.circ = circ; t.gas = gas; } return tubes; };
const T1 = (strokes, gas, circ, opt = {}) => tubeFromStrokes(strokes, { col: GAS[gas], coat: !CLEAR[gas], circ, gas, z: 0.05, ...opt });

// ================================================================== timeline (seconds; 120 BPM grid)
const T = {
  adOn: 0.12, adFlick: 1.4, crack: 2.5, drain0: 2.65,
  cut: 3.2, arrowOn: 3.3, carOn: 3.5, spin: 6.5, mistake: 7.5,
  gas: 8.5, carOn2: 9.0, steer: 13.0, lift: 16.5, grip: 18.0, exit: 18.5,
  pull: 19.6, nw: 20.0, offs: { grip: 21.5, steer: 22.0, gas: 22.5, arrow: 23.0, car: 23.5, shop: 23.75 }, close: 24.0,
};

// ================================================================== the street (metres: x along the facade, y up, z toward camera)
// building A (x -0.6..4.6, tiled): the corner sign with the three control signs, the NITRO WHEELZ board, a closed garage shutter
// building B (x 4.6..9.8, plaster): the AUTO-DRIFT board over a lit shop window
const BUILDINGS = [
  [[-15, -0.6, 0, 2], [0.24, 0.14, 0.12]], [[-0.6, 4.6, 1, 6], [0.30, 0.36, 0.40]], [[4.6, 9.8, 2, 4], [0.42, 0.38, 0.33]], [[9.8, 40, 0, 8], [0.22, 0.15, 0.13]],
];
const FRONTS = [   // [x0, y0, x1, y1, kind, light colour]
  [-6.5, 0.0, -1.2, 2.4, 'shutter', null], [0.0, 0.0, 3.9, 2.4, 'shutter', null],
  [5.1, 0.35, 8.1, 2.4, 'win', [0.32, 0.2, 0.12]], [8.35, 0.0, 9.4, 2.4, 'door', [0.3, 0.18, 0.1]],
  [10.4, 0.0, 15.5, 2.4, 'shutter', null],
];
const UPPER = [];
for (const [a, b] of [[-5.6, -4.4], [-3.2, -2.0], [5.4, 6.4], [8.0, 9.0], [10.6, 11.6], [12.6, 13.6]])
  for (const [y0, y1] of [[5.3, 6.2], [6.85, 7.95]]) UPPER.push([a, y0, b, y1, hsh(a * 3 + y0) > 0.6 ? [0.3, 0.2, 0.1] : null]);
const AC = [[-3.9, 4.6], [9.3, 5.6], [12.1, 4.7]];

const BOARDS = [];      // painted sign boards on the wall
const SIGNS = [];       // tubes
const TXT = {};         // readable text boxes in world metres [x0, y0, x1, y1]
function word(str, gas, circ, cx, top, h, o = {}) {
  const w = latinWidth(G, str, h), x0 = o.left ?? cx - w / 2;
  const tb = tag(latin(G, str, x0, top, h, { D: o.D ?? 0.013, z: 0.05 }).tubes, gas, circ);
  SIGNS.push(...tb); TXT[circ] = { text: str, bb: [x0, top - h, x0 + w, top] };
  return { x0, x1: x0 + w };
}
// 1. AUTO-DRIFT (building B): pink phosphor letters, each letter its own unit, so it can die letter by letter
const AD = { cx: 7.2, top: 4.72, h: 0.5, letters: [] };
{
  BOARDS.push({ x0: 5.05, y0: 4.02, x1: 9.35, y1: 4.92, col: '#1c0c1a', trim: '#4a2a44' });
  const str = 'AUTO-DRIFT', w = latinWidth(G, str, AD.h); let x = AD.cx - w / 2;
  for (const ch of str) {
    const r = latin(G, ch, x, AD.top, AD.h, { D: 0.014, z: 0.05 }), i = AD.letters.length;
    tag(r.tubes, 'pink', 'ad.' + i); SIGNS.push(...r.tubes);
    AD.letters.push({ ch, x0: x, x1: x + r.w }); x += r.w + 2.6 * AD.h / 10;
  }
  TXT['ad'] = { text: str, bb: [AD.cx - w / 2, AD.top - AD.h, AD.cx + w / 2, AD.top] };
}
// crack in the hyphen; the letters die outward from it, one per 8th
const CRACK = [(AD.letters[4].x0 + AD.letters[4].x1) / 2, AD.top - 0.56 * AD.h];
const DRAIN = AD.letters.map(l => { const d = Math.abs((l.x0 + l.x1) / 2 - CRACK[0]); return d; });
const DRAIN_ORDER = DRAIN.map((d, i) => [d, i]).sort((a, b) => a[0] - b[0]).map(([, i], k) => [i, T.drain0 + Math.floor(k / 2) * 0.1]);
const DRAIN_T = Object.fromEntries(DRAIN_ORDER);

// 2. The corner sign (building A): a chaser arrow up the right side, round a left-hand corner, out to the left
const CB = { x0: 0.15, y0: 3.12, x1: 3.85, y1: 5.96 };
BOARDS.push({ ...CB, col: '#0a1424', trim: '#2c3c58' });
const PATH = (() => {
  const P = [[3.15, 3.32], [3.15, 4.5]], cx = 2.05, cy = 4.5, r = 1.1;
  for (let a = 4; a <= 90; a += 4) P.push([cx + r * Math.cos(a * Math.PI / 180), cy + r * Math.sin(a * Math.PI / 180)]);
  P.push([0.42, cy + r]);
  return P;
})();
const PCUM = cumlen(PATH), PLEN = PCUM[PCUM.length - 1];
const ARC0 = 1.18, ARC1 = ARC0 + Math.PI / 2 * 1.1;        // arc lengths where the corner starts / ends
const DASH = [];
for (let s = 0.06, k = 0; s < PLEN - 0.3; s += 0.24, k++) {
  const P = [at(PATH, PCUM, s).slice(0, 2)];
  for (let i = 1; i < PATH.length - 1; i++) if (PCUM[i] > s && PCUM[i] < s + 0.15) P.push(PATH[i]);
  P.push(at(PATH, PCUM, s + 0.15).slice(0, 2));
  const tb = T1([P], 'yellow', 'arrow.' + (k % 3), { D: 0.013, fil: 0.004, ties: false }); tb.k = k; tb.s = s;
  DASH.push(tb); SIGNS.push(tb);
}
SIGNS.push(T1([[[0.72, 5.86], [0.42, 5.6], [0.72, 5.34]]], 'yellow', 'arrow.head', { D: 0.015, fil: 0.02, ties: false }));
// 3. The control signs in the corner's open quarter
const LX = 0.42;
word('GAS', 'neon', 'gas', 0, 4.9, 0.36, { left: LX, D: 0.016 });
word('STEER', 'argon', 'steer', 0, 4.34, 0.32, { left: LX, D: 0.015 });
const lf = word('LIFT', 'yellow', 'lift', 0, 3.76, 0.28, { left: LX, D: 0.014 });
SIGNS.push(T1([[[lf.x1 + 0.1, 3.62], [lf.x1 + 0.36, 3.62]], [[lf.x1 + 0.27, 3.7], [lf.x1 + 0.36, 3.62], [lf.x1 + 0.27, 3.54]]], 'white', 'liftar', { D: 0.011, fil: 0.01, ties: false }));
word('GRIP', 'green', 'grip', 0, 3.76, 0.28, { left: lf.x1 + 0.46, D: 0.014 });
// 4. NITRO WHEELZ (building A, above the cornice), purple phosphor, two lines
BOARDS.push({ x0: 0.3, y0: 6.56, x1: 3.7, y1: 7.86, col: '#170a26', trim: '#3c2a58' });
word('NITRO', 'purple', 'nw.1', 2.0, 7.74, 0.44, { D: 0.016 });
word('WHEELZ', 'purple', 'nw.2', 2.0, 7.14, 0.44, { D: 0.016 });
// 5. The account handle, stencilled in paint on the wall between the two boards (not a tube)
const HANDLE = { text: '@nitro.drift.wheelz', x: 2.0, y: 6.09, size: 0.2, font: '800 100px Inter, "DejaVu Sans", sans-serif' };

// ================================================================== power
function strike(t, t0, sd = 0) {          // neon strike: two flashes, then a ramp to full
  const d = t - t0; if (d < 0) return 0;
  const j = hsh(sd) * 0.03;
  if (d < 0.05 + j) return 1.0; if (d < 0.12 + j) return 0.0; if (d < 0.17 + j) return 0.7; if (d < 0.23 + j) return 0.08;
  return Math.min(1, 0.6 + (d - 0.23 - j) * 5);
}
const offAt = (t, t1) => { const d = t - t1; return d < 0 ? 1 : d < 0.04 ? 0.25 : d < 0.07 ? 0.7 : 0; };
const hum = (t, sd) => 1 - 0.03 * hsh(Math.floor(t * 30) * 1.7 + sd);
const mixc = (a, b, w) => [lerp(a[0], b[0], w), lerp(a[1], b[1], w), lerp(a[2], b[2], w)];
const fl = (t, sd, a = 0.28) => hsh(Math.floor(t * 24) * 3.7 + sd) > a ? 1 : 0.15;
const ON = {     // circuit -> [on, argon warm-up?, off]
  'arrow.0': [T.arrowOn, 0, T.offs.arrow], 'arrow.1': [T.arrowOn + 0.04, 0, T.offs.arrow], 'arrow.2': [T.arrowOn + 0.08, 0, T.offs.arrow], 'arrow.head': [T.arrowOn + 0.12, 0, T.offs.arrow],
  'gas': [T.gas, 0, T.offs.gas], 'steer': [T.steer, 1, T.offs.steer], 'lift': [T.lift, 0, T.offs.grip], 'liftar': [T.grip - 0.25, 0, T.offs.grip], 'grip': [T.grip, 0, T.offs.grip],
  'nw.1': [T.nw, 0, 99], 'nw.2': [T.nw + 0.125, 0, 99],
};
for (let i = 0; i < AD.letters.length; i++) ON['ad.' + i] = [T.adOn + i * 0.03, 0, DRAIN_T[i] + 0.2];

function circuit(name, t) {
  const o = ON[name]; if (!o) return { p: 0, fill: 1 };
  let p = strike(t, o[0], name.length * 3.1 + o[0]), col = null, fill = 1;
  if (o[1]) { const w = seg(t, o[0], o[0] + 1.1); p *= 0.35 + 0.65 * w; col = mixc([0.55, 0.3, 0.85], GAS.argon, w); }
  if (name.startsWith('ad.')) {
    const i = +name.slice(3), d0 = DRAIN_T[i];
    if (t >= T.adFlick && t < T.adFlick + 0.3) p *= fl(t, i * 5, 0.4);
    if (t >= T.crack) { p *= fl(t, i * 7, 0.18); if (t >= d0) { const k = Math.floor((t - d0) / 0.07); fill = [0.66, 0.33][k] ?? 0; } }
    if (fill <= 0) p = 0;
  }
  if (name.startsWith('arrow.') && name !== 'arrow.head' && t > T.arrowOn + 0.3) {      // three-phase chase toward the arrow head, in 16ths
    const k = +name.slice(-1), ph = Math.floor((t - T.arrowOn) / (BEAT / 4)) % 3;
    p *= ph === (k + 2) % 3 ? 0.12 : 1;
  }
  if (name.startsWith('arrow') && t >= T.mistake && t < T.gas) p *= 0.1;              // the breath: the arrow nearly dark after the spin
  if (name === 'arrow.head' && t >= T.exit + 1.0 && t < T.exit + 1.25) p *= (t - T.exit - 1.0) < 0.06 ? 0.1 : 1.4;
  p *= offAt(t, o[2]);
  return { p: clamp(p * hum(t, name.length * 7.3)), fill, col };
}

// ================================================================== the car: a top-down coupe outline, one bent tube per pose, switched on the beat grid
const CAR = (() => {
  const L = 0.27, Wd = 0.125;
  const body = [[-L, -Wd + 0.005], [-L, Wd], [L * 0.62, Wd], [L, Wd * 0.62], [L, -Wd * 0.62], [L * 0.62, -Wd], [-L, -Wd]];
  const shield = [[0.06, -0.095], [0.115, 0], [0.06, 0.095]];
  const rear = [[-0.15, -0.085], [-0.15, 0.085]];
  const roof = [[0.06, 0.095], [-0.15, 0.085]];
  return [body, shield, rear, roof];
})();
const CK = [];
const K_ = (t, s, slip, lat = 0, o = {}) => CK.push({ t, s, slip, lat, off: !!o.off });
{
  K_(0, 0.08, 0, 0, { off: 1 });
  K_(T.carOn, 0.08, 0);
  for (let i = 0; i < 16; i++) K_(4.0 + i * 0.125, lerp(0.16, ARC0 + 0.05, i / 15), 0);             // runs up the chaser in 8ths
  K_(6.0, ARC0 + 0.2, 10); K_(6.125, ARC0 + 0.32, 18); K_(6.25, ARC0 + 0.42, 30); K_(6.375, ARC0 + 0.5, 46, 0.04);
  K_(T.spin, ARC0 + 0.58, 72, 0.12); K_(6.75, ARC0 + 0.66, 118, 0.24); K_(7.0, ARC0 + 0.7, 172, 0.34); K_(7.25, ARC0 + 0.72, 205, 0.38);
  K_(8.25, ARC0 + 0.72, 205, 0.38, { off: 1 });
  // GAS: re-strikes at the corner entry, already sideways; two slide poses swap on every beat = the angle held
  for (let i = 0; i * BEAT < T.steer - T.carOn2; i++) K_(T.carOn2 + i * BEAT, lerp(ARC0 + 0.05, ARC0 + 0.45, i / 7), i % 2 ? 36 : 28);
  // STEER: it follows the corner, pose per beat
  for (let i = 0; i * BEAT < T.lift - T.steer; i++) K_(T.steer + i * BEAT, lerp(ARC0 + 0.5, ARC1 - 0.05, i / 6), i % 2 ? 34 : 29);
  // LIFT: the angle comes down; GRIP: straight, and out along the arrow in 8ths
  K_(T.lift, ARC1, 22); K_(17.0, ARC1 + 0.1, 14); K_(17.5, ARC1 + 0.18, 7); K_(T.grip, ARC1 + 0.24, 0);
  for (let i = 0; i < 9; i++) K_(T.exit + i * 0.125, lerp(ARC1 + 0.32, PLEN - 0.34, i / 8), 0);
  K_(T.offs.car, PLEN - 0.34, 0, 0, { off: 1 });
}
CK.sort((a, b) => a.t - b.t);
const keyAt = t => { let i = 0; while (i + 1 < CK.length && CK[i + 1].t <= t) i++; return i; };
const carCache = new Map();
function carTube(i) {
  if (carCache.has(i)) return carCache.get(i);
  const k = CK[i], [x, y, tx, ty] = at(PATH, PCUM, k.s), h = Math.atan2(ty, tx) + k.slip * Math.PI / 180;
  const cx = x + ty * k.lat, cy = y - tx * k.lat, co = Math.cos(h), si = Math.sin(h);
  const strokes = CAR.map(st => st.map(([u, v]) => [cx + u * co - v * si, cy + u * si + v * co]));
  const tb = T1(strokes, 'turq', 'car', { D: 0.016, fil: 0.03 });
  carCache.set(i, tb); return tb;
}
function carPower(t) {
  const k = CK[keyAt(t)]; if (k.off) return 0;
  let p = t < T.carOn2 ? strike(t, T.carOn, 4) : strike(t, T.carOn2, 8);
  if (t >= T.mistake && t < 8.25) p *= 0.55 * fl(t, 3, 0.2);
  return p * offAt(t, T.offs.car) * hum(t, 5.1);
}

// ================================================================== camera: [t, look-at x, look-at y, log K (px per metre at the wall), eye height]
const L = Math.log;
const SHOTS = [
  { t0: 0, t1: T.cut, keys: [[0, 7.2, 4.45, L(218), 1.6], [T.cut, 7.2, 4.47, L(230), 1.6]] },
  { t0: T.cut, t1: T.gas - 0.1, keys: [[T.cut, 2.1, 4.62, L(272), 1.6], [T.gas - 0.1, 1.98, 4.6, L(276), 1.6]] },
  { t0: T.gas - 0.1, t1: T.steer - 0.2, keys: [[T.gas - 0.1, 2.0, 4.6, L(276), 1.6], [10.0, 2.0, 4.56, L(296), 1.6], [T.steer - 0.2, 2.0, 4.55, L(298), 1.6]] },
  { t0: T.steer - 0.2, t1: T.lift - 0.1, keys: [[T.steer - 0.2, 2.0, 4.25, L(298), 1.6], [13.4, 2.0, 4.55, L(298), 1.6], [T.lift - 0.1, 2.0, 4.58, L(300), 1.6]] },
  { t0: T.lift - 0.1, t1: T.pull, keys: [[T.lift - 0.1, 2.0, 4.56, L(300), 1.6], [T.pull, 2.0, 4.56, L(300), 1.6]] },
  { t0: T.pull, t1: DUR + 1, keys: [[T.pull, 2.0, 4.56, L(300), 1.6], [21.2, 2.05, 5.35, L(208), 1.6], [T.close, 2.05, 5.4, L(212), 1.6], [25.2, 2.0, 6.55, L(318), 1.6], [DUR, 2.0, 6.6, L(322), 1.6]] },
].map(s => ({ ...s, f: track(s.keys) }));
function cam(t) {
  const si = SHOTS.findIndex(s => t >= s.t0 && t < s.t1), s = SHOTS[si < 0 ? SHOTS.length - 1 : si];
  let [lx, ly, lk, E] = s.f(t);
  if (si >= 1 && si <= 4) { lx += 0.008 * Math.sin(t * 1.3); ly += 0.006 * Math.sin(t * 1.7 + 1); }     // a hand-held breath
  const K = Math.exp(lk) * S;
  return { mode: 0, shot: si, lx, ly, K, E, D: F / K };
}

// ================================================================== layers (as the demo)
const mkc = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };
const TOP = 2 * H, CHT = H + TOP;
const EW = W >> 1, EH = CHT >> 1;
const C = { prof: mkc(W, CHT), tcol: mkc(W, CHT), ovl: mkc(W, CHT), add: mkc(W, CHT), emit: mkc(EW, EH), rain: mkc(W, H) };
const X = Object.fromEntries(Object.entries(C).map(([k, c]) => [k, c.getContext('2d')]));
const rgb = (c, m = 1) => `rgb(${Math.round(clamp(c[0] * m) * 255)},${Math.round(clamp(c[1] * m) * 255)},${Math.round(clamp(c[2] * m) * 255)})`;
function tfStreet(c, z) {
  const d = c.D - z; if (d < 0.15) return null;
  const Kz = F / d;
  return { m: [Kz, 0, 0, -Kz, W / 2 - c.lx * Kz, TOP + H / 2 + c.K * (c.ly - c.E) + Kz * c.E], K: Kz };
}
const setT = (ctx, tf) => { const m = tf.m; ctx.setTransform(m[0], m[1], m[2], m[3], m[4], m[5]); };
const setE = tf => { const m = tf.m; X.emit.setTransform(m[0] / 2, m[1] / 2, m[2] / 2, m[3] / 2, m[4] / 2, m[5] / 2); };
const proj = (tf, x, y) => { const m = tf.m; return [m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5] - TOP]; };
function wtext(ctx, str, x, y, size, font) { ctx.save(); ctx.translate(x, y); ctx.scale(size / 100, -size / 100); ctx.font = font; ctx.textAlign = 'center'; ctx.fillText(str, 0, 0); ctx.restore(); }
const rect = (ctx, x0, y0, x1, y1) => ctx.fillRect(x0, y0, x1 - x0, y1 - y0);

const MAT = { clear: 0, coat: 85, paint: 170, metal: 255 };
function bands(ctx, path, D, K, mat) {
  const N = clamp(Math.round(D * K / 2.2), 2, 28);
  for (let i = 0; i < N; i++) {
    const f = 1 - i / N, r = 1 - (i + 0.5) / N, h = Math.sqrt(Math.max(0, 1 - r * r));
    ctx.strokeStyle = `rgb(${Math.round((0.1 + 0.9 * h) * 255)},${mat},0)`;
    ctx.lineWidth = Math.max(D * f, (i ? 0.6 : 1.3) / K); ctx.stroke(path);
  }
}
function dome(ctx, x, y, R, K, mat) {
  const N = clamp(Math.round(R * 2 * K / 2.2), 2, 24);
  for (let i = 0; i < N; i++) {
    const f = 1 - i / N, r = 1 - (i + 0.5) / N, h = Math.sqrt(Math.max(0, 1 - r * r));
    ctx.fillStyle = `rgb(${Math.round((0.1 + 0.9 * h) * 255)},${mat},0)`;
    ctx.beginPath(); ctx.arc(x, y, Math.max(R * f, 0.7 / K), 0, 6.2832); ctx.fill();
  }
}
function drawTube(Tb, tf, st, pass, opt = {}) {
  const K = tf.K, D = Tb.D, P = X.prof, Cc = X.tcol, E = X.emit;
  const p = st.p, col = st.col || Tb.col, lit0 = 0, lit1 = Tb.len * st.fill;
  setT(P, tf); setT(Cc, tf); setE(tf);
  P.lineCap = Cc.lineCap = E.lineCap = 'round'; P.lineJoin = Cc.lineJoin = E.lineJoin = 'round';
  for (const g of Tb.paths) {
    if (g.paint !== (pass === 0)) continue;
    const mat = g.paint ? MAT.paint : Tb.coat ? MAT.coat : MAT.clear;
    bands(P, g.path, D, K, mat);
    Cc.setLineDash([]); Cc.strokeStyle = '#000'; Cc.lineWidth = D + 1 / K; Cc.stroke(g.path);
    if (g.paint) continue;
    const a = Math.max(g.a, lit0), b = Math.min(g.b, lit1);
    if (b <= a || p < 0.003) continue;
    const dash = (a > g.a || b < g.b) ? [0, a - g.a, b - a, 1e4] : [];
    Cc.setLineDash(dash); Cc.strokeStyle = rgb(col, p); Cc.lineWidth = D + 0.5 / K; Cc.stroke(g.path);
    E.setLineDash(dash); E.globalAlpha = p;
    E.strokeStyle = rgb(col, 0.55); E.lineWidth = Math.max(D * 1.9, 2.4 / K); E.stroke(g.path);
    E.strokeStyle = rgb(col); E.lineWidth = Math.max(D * 0.8, 1.2 / K); E.stroke(g.path);
    E.globalAlpha = 1;
  }
  Cc.setLineDash([]); E.setLineDash([]);
  if (pass === 1) {
    if (Tb.ties && !opt.noTies) {
      P.strokeStyle = 'rgb(150,255,0)'; P.lineWidth = Math.max(D * 0.11, 0.7 / K); P.lineCap = 'butt';
      P.beginPath();
      for (const [x, y, tx, ty] of Tb.tiesAt) { P.moveTo(x - ty * D * 0.62, y + tx * D * 0.62); P.lineTo(x + ty * D * 0.62, y - tx * D * 0.62); }
      P.stroke(); P.lineCap = 'round';
    }
    if (Tb.ends) [Tb.pts[0], Tb.pts[Tb.pts.length - 1]].forEach((q, i) => {
      if (!Tb.caps[i]) return;
      const cr = D * (D < 0.013 ? 0.62 : 0.78); dome(P, q[0], q[1], cr, K, MAT.paint);
      Cc.fillStyle = '#000'; Cc.beginPath(); Cc.arc(q[0], q[1], cr * 1.02, 0, 6.2832); Cc.fill();
    });
  }
}

// ---------------------------------------------------------------- the wall: shopfronts, windows, boards, the stencilled handle
function drawFacade(c, t) {
  const tf = tfStreet(c, 0); if (!tf) return;
  const O = X.ovl, Ad = X.add; setT(O, tf); setT(Ad, tf); setE(tf);
  const vx0 = c.lx - W / 2 / tf.K - 1, vx1 = c.lx + W / 2 / tf.K + 1, vis = (a, b) => b > vx0 && a < vx1;
  const shopOn = 0.55 * (1 - seg(t, T.offs.shop, T.offs.shop + 0.07));
  for (const [x0, y0, x1, y1, kind, lc] of FRONTS) {
    if (!vis(x0, x1)) continue;
    O.fillStyle = '#26262a'; rect(O, x0 - 0.06, y0 - 0.02, x1 + 0.06, y1 + 0.06);
    if (kind === 'shutter') {
      O.fillStyle = '#5a5a5c'; rect(O, x0, 0, x1, y1);
      for (let y = 0.04; y < y1; y += 0.075) { O.fillStyle = 'rgba(20,20,22,0.55)'; rect(O, x0, y, x1, y + 0.012); O.fillStyle = 'rgba(160,160,165,0.25)'; rect(O, x0, y + 0.014, x1, y + 0.022); }
      O.fillStyle = '#3c3c3e'; rect(O, x0, 0, x1, 0.06);
      O.fillStyle = 'rgba(40,30,25,0.35)'; for (let k = 0; k < 6; k++) { const xx = x0 + (x1 - x0) * hsh(k + x0); rect(O, xx, 0, xx + 0.03, 0.4 + hsh(k * 3 + x0) * 1.2); }
      continue;
    }
    O.fillStyle = '#3a3a3e'; rect(O, x0 - 0.1, 2.42, x1 + 0.1, 2.68);
    O.fillStyle = '#050608'; rect(O, x0, y0, x1, y1);
    O.fillStyle = '#2c2c30';
    if (kind === 'win') { const n = Math.max(1, Math.round((x1 - x0) / 1.3)); for (let k = 1; k < n; k++) { const xx = x0 + (x1 - x0) * k / n; rect(O, xx - 0.03, y0, xx + 0.03, y1); } rect(O, x0, y0 + (y1 - y0) * 0.78, x1, y0 + (y1 - y0) * 0.78 + 0.04); }
    else rect(O, x0 + 0.04, 1.0, x1 - 0.04, 1.06);
    if (lc && shopOn > 0) {
      const on = shopOn;
      const gr = Ad.createLinearGradient(0, y1, 0, y0); gr.addColorStop(0, rgb(lc, 0.42 * on)); gr.addColorStop(0.25, rgb(lc, 0.2 * on)); gr.addColorStop(0.7, rgb(lc, 0.1 * on)); gr.addColorStop(1, rgb(lc, 0.05 * on));
      Ad.fillStyle = gr; rect(Ad, x0 + 0.02, y0 + 0.02, x1 - 0.02, y1 - 0.02);
      for (let xx = x0 + 0.35; xx < x1 - 0.2; xx += 0.9) { const lg = Ad.createRadialGradient(xx, y1 - 0.12, 0, xx, y1 - 0.12, 0.5); lg.addColorStop(0, rgb(lc, 1.6 * on)); lg.addColorStop(0.15, rgb(lc, 0.5 * on)); lg.addColorStop(1, rgb(lc, 0)); Ad.fillStyle = lg; rect(Ad, xx - 0.5, y1 - 0.62, xx + 0.5, y1 - 0.02); }
      Ad.fillStyle = '#000'; if (kind === 'win') rect(Ad, x0, 0.35, x1, 0.95);
      X.emit.globalCompositeOperation = 'lighter'; X.emit.fillStyle = rgb(lc, 0.25 * on); rect(X.emit, x0, y0, x1, y1);
    }
    O.fillStyle = 'rgba(120,130,150,0.06)'; O.beginPath(); O.moveTo(x0 + 0.2, y0); O.lineTo(x0 + 0.6, y0); O.lineTo(x0 + 1.1, y1); O.lineTo(x0 + 0.7, y1); O.fill();
  }
  for (const [x0, y0, x1, y1, lit] of UPPER) {
    if (!vis(x0, x1)) continue;
    O.fillStyle = '#323034'; rect(O, x0 - 0.08, y0 - 0.1, x1 + 0.08, y1 + 0.06);
    O.fillStyle = '#07080b'; rect(O, x0, y0, x1, y1);
    O.fillStyle = '#2a2a2e'; rect(O, (x0 + x1) / 2 - 0.025, y0, (x0 + x1) / 2 + 0.025, y1); rect(O, x0, y0 + 0.62, x1, y0 + 0.66);
    if (lit && t < T.offs.shop) {
      const gr = Ad.createLinearGradient(0, y0, 0, y1); gr.addColorStop(0, rgb(lit, 0.18)); gr.addColorStop(1, rgb(lit, 0.32));
      Ad.fillStyle = gr; rect(Ad, x0 + 0.03, y0 + 0.03, x1 - 0.03, y1 - 0.03);
      Ad.fillStyle = '#000'; rect(Ad, x0 + 0.03, y0 + 0.03, x0 + 0.03 + (x1 - x0) * 0.28, y1 - 0.03);
      X.emit.fillStyle = rgb(lit, 0.18); rect(X.emit, x0, y0, x1, y1);
    }
  }
  for (const [x, y] of AC) {
    if (!vis(x - 1, x + 1)) continue;
    O.fillStyle = '#8a8a86'; rect(O, x - 0.4, y - 0.28, x + 0.4, y + 0.28);
    O.fillStyle = '#5a5a58'; O.beginPath(); O.arc(x + 0.12, y, 0.2, 0, 6.3); O.fill();
    O.strokeStyle = '#3a3a38'; O.lineWidth = 0.012; for (let k = -3; k <= 3; k++) { O.beginPath(); O.moveTo(x + 0.12 + k * 0.05, y - 0.2); O.lineTo(x + 0.12 + k * 0.05, y + 0.2); O.stroke(); }
  }
  O.fillStyle = '#3a3836';
  for (const x of [-0.58, 4.6, 9.8]) if (vis(x, x)) { rect(O, x - 0.05, 0, x + 0.05, 8.2); O.fillStyle = '#2a2826'; for (let y = 0.6; y < 8; y += 1.2) rect(O, x - 0.07, y, x + 0.07, y + 0.05); O.fillStyle = '#3a3836'; }
  for (const b of BOARDS) {
    if (!vis(b.x0, b.x1)) continue;
    O.fillStyle = b.trim; rect(O, b.x0 - 0.035, b.y0 - 0.035, b.x1 + 0.035, b.y1 + 0.035);
    O.fillStyle = b.col; rect(O, b.x0, b.y0, b.x1, b.y1);
    O.fillStyle = 'rgba(0,0,0,0.25)'; for (let k = 0; k < 5; k++) { const xx = b.x0 + (b.x1 - b.x0) * hsh(k * 2.1 + b.x0); rect(O, xx, b.y0, xx + 0.012, b.y0 + (b.y1 - b.y0) * (0.3 + 0.5 * hsh(k + b.y0))); }
    O.fillStyle = 'rgba(200,200,200,0.35)'; for (const [rx, ry] of [[b.x0 + 0.05, b.y0 + 0.05], [b.x1 - 0.05, b.y0 + 0.05], [b.x0 + 0.05, b.y1 - 0.05], [b.x1 - 0.05, b.y1 - 0.05]]) { O.beginPath(); O.arc(rx, ry, 0.012, 0, 6.3); O.fill(); }
  }
  // transformer boxes on the wall beside the boards
  for (const [x, y] of [[3.98, 3.4], [9.5, 4.2]]) if (vis(x - 0.3, x + 0.3)) { O.fillStyle = '#4c4e50'; rect(O, x - 0.12, y - 0.2, x + 0.12, y + 0.2); O.fillStyle = '#2c2e30'; rect(O, x - 0.12, y + 0.16, x + 0.12, y + 0.2); }
  // the handle, stencilled in cream paint
  O.fillStyle = 'rgba(236,232,222,0.92)'; O.textBaseline = 'alphabetic';
  wtext(O, HANDLE.text, HANDLE.x, HANDLE.y, HANDLE.size, HANDLE.font);
}
function drawOccluder(c, z, fn) { const tf = tfStreet(c, z); if (!tf) return null; setT(X.prof, tf); setT(X.tcol, tf); setE(tf); fn(tf); return tf; }
function cables(c) {
  for (const [z, ys] of [[4.6, [8.55, 8.85]], [7.5, [9.6]]]) {
    drawOccluder(c, z, tf => {
      const x0 = c.lx - W / 2 / tf.K - 1, x1 = c.lx + W / 2 / tf.K + 1;
      for (const y of ys) {
        X.prof.strokeStyle = `rgb(${Math.round(0.55 * 255)},${MAT.paint},0)`; X.prof.lineWidth = Math.max(0.014, 1.2 / tf.K);
        X.prof.beginPath();
        for (let x = Math.floor(x0); x <= x1; x += 0.25) { const u = ((x % 9) + 9) % 9 / 9; const yy = y - 0.35 * 4 * u * (1 - u); x === Math.floor(x0) ? X.prof.moveTo(x, yy) : X.prof.lineTo(x, yy); }
        X.prof.stroke();
      }
    });
  }
}
function spark(c, [ex, ey], age, life, R = 0.02, n = 14) {
  const tf = tfStreet(c, 0.05); if (!tf || age < 0 || age > life) return;
  const a = 1 - age / life;
  setT(X.add, tf); X.add.globalCompositeOperation = 'lighter';
  const g = X.add.createRadialGradient(ex, ey, 0, ex, ey, R); g.addColorStop(0, `rgba(235,245,255,${a})`); g.addColorStop(0.4, `rgba(170,190,255,${0.5 * a})`); g.addColorStop(1, 'rgba(100,120,255,0)');
  X.add.fillStyle = g; X.add.beginPath(); X.add.arc(ex, ey, R, 0, 6.3); X.add.fill();
  X.add.strokeStyle = `rgba(255,240,210,${a})`; X.add.lineWidth = Math.max(0.0012, 1 / tf.K); X.add.lineCap = 'round';
  for (let i = 0; i < n; i++) { const an = hsh(i * 3.1 + ex) * 6.28, v = (0.3 + hsh(i * 7.7) * 0.5) * R / 0.02, dt = age + 0.02, x = ex + Math.cos(an) * v * dt, y = ey + Math.sin(an) * v * dt - 4.9 * dt * dt; X.add.beginPath(); X.add.moveTo(x, y); X.add.lineTo(x - Math.cos(an) * 0.4 * R, y - Math.sin(an) * 0.4 * R); X.add.stroke(); }
  setE(tf); X.emit.fillStyle = `rgba(200,220,255,${a})`; X.emit.beginPath(); X.emit.arc(ex, ey, R * 0.6, 0, 6.3); X.emit.fill();
  X.add.globalCompositeOperation = 'source-over';
}
// ---------------------------------------------------------------- rain (as the demo, lighter)
const NR = 2400;
const RAIN = Array.from({ length: NR }, (_, i) => [lerp(-6, 16, hsh(i * 1.13)), lerp(0.05, 14, Math.pow(hsh(i * 2.71 + 5), 0.9)), hsh(i * 3.97 + 1) * 6, 6.5 + hsh(i * 5.3) * 2.0]);
const rainAmt = t => 0.55 - 0.35 * seg(t, T.close, DUR);
function drawRain(c, t) {
  const R = X.rain; R.setTransform(1, 0, 0, 1, 0, 0); R.clearRect(0, 0, W, H);
  const amt = rainAmt(t); if (amt <= 0) return;
  const c0 = H / 2 + c.K * (c.ly - c.E);
  R.lineCap = 'round';
  const buckets = [[], [], []], n = Math.floor(NR * amt);
  for (let i = 0; i < n; i++) {
    const [x, z, y0, v] = RAIN[i];
    const dist = c.D - z; if (dist < 0.15) continue;
    const y = 9.8 - ((y0 + v * t) % 10);
    if (y < -0.05) continue;
    const kd = F / dist;
    const sx = W / 2 + (x - c.lx) * kd; if (sx < -20 || sx > W + 20) continue;
    const sy = c0 - (y - c.E) * kd, len = v * 0.018 * kd;
    if (sy < -len || sy - len > H) continue;
    const wpx = 0.0025 * kd, b = wpx < 1.6 ? 0 : wpx < 5 ? 1 : 2;
    buckets[b].push(sx, sy - len, sx, sy);
  }
  const al = [0.42, 0.22, 0.1];
  buckets.forEach((B, bi) => {
    if (!B.length) return;
    R.strokeStyle = `rgba(255,255,255,${al[bi]})`; R.lineWidth = bi === 0 ? Math.max(S, 0.6) : bi === 1 ? 3 * S + 1 : 7 * S + 2;
    R.beginPath(); for (let i = 0; i < B.length; i += 4) { R.moveTo(B[i], B[i + 1]); R.lineTo(B[i + 2], B[i + 3]); } R.stroke();
  });
}

// ================================================================== frame
const cvs = document.getElementById('c'); cvs.width = W; cvs.height = H;
const gl = makeGL(cvs, W, H, TOP);
const bldU = new Float32Array(32), bldC = new Float32Array(24);
BUILDINGS.forEach(([b, c], i) => { bldU.set(b, i * 4); bldC.set(c, i * 3); });
for (let i = BUILDINGS.length; i < 8; i++) bldU.set([1e4, 1e4 + 1, 0, 0], i * 4);
function clearLayers() {
  for (const k of ['prof', 'tcol', 'add']) { const x = X[k]; x.setTransform(1, 0, 0, 1, 0, 0); x.globalCompositeOperation = 'source-over'; x.globalAlpha = 1; x.fillStyle = '#000'; x.fillRect(0, 0, W, CHT); }
  X.ovl.setTransform(1, 0, 0, 1, 0, 0); X.ovl.clearRect(0, 0, W, CHT);
  X.emit.setTransform(1, 0, 0, 1, 0, 0); X.emit.globalCompositeOperation = 'source-over'; X.emit.fillStyle = '#000'; X.emit.fillRect(0, 0, EW, EH); X.emit.globalCompositeOperation = 'lighter';
}
function drawStreet(c, t) {
  drawFacade(c, t);
  X.emit.globalCompositeOperation = 'lighter';
  const tf = tfStreet(c, 0.05); if (!tf) return;
  const pw = new Map(); for (const tb of SIGNS) if (!pw.has(tb.circ)) pw.set(tb.circ, circuit(tb.circ, t));
  const vx0 = c.lx - W / 2 / tf.K - 0.5, vx1 = c.lx + W / 2 / tf.K + 0.5;
  for (const pass of [0, 1]) for (const tb of SIGNS) { if (tb.bb[2] < vx0 || tb.bb[0] > vx1) continue; drawTube(tb, tf, pw.get(tb.circ), pass); }
  const ct = carTube(keyAt(t)), cp = carPower(t);
  for (const pass of [0, 1]) drawTube(ct, tf, { p: cp, fill: 1 }, pass);
  // electrode sparks: the first letter of AUTO-DRIFT, the car's first strike, the crack in the hyphen
  spark(c, [AD.letters[0].x0 + 0.02, AD.top - AD.h], t - T.adOn, 0.2, 0.03);
  spark(c, at(PATH, PCUM, 0.08).slice(0, 2), t - T.carOn, 0.2, 0.025);
  spark(c, CRACK, t - T.crack, 0.32, 0.07, 18);
  if (t >= T.crack && t < T.crack + 0.9) {
    for (let i = 0; i < 4; i++) {
      const a = t - T.crack, an0 = hsh(i * 3.1) * 6.28, vx = (hsh(i * 5.7) - 0.5) * 1.6, vy = 0.4 + hsh(i * 2.3) * 0.8, len = 0.025 + hsh(i * 9.1) * 0.03, an = an0 + (hsh(i * 4.4) - 0.5) * 18 * a;
      const x = CRACK[0] + vx * a * 0.4, y = CRACK[1] + vy * a * 0.4 - 4.9 * a * a;
      const sh = tubeFromStrokes([[[x - Math.cos(an) * len, y - Math.sin(an) * len], [x + Math.cos(an) * len, y + Math.sin(an) * len]]], { D: 0.012, z: 0.05, ties: false, ends: false, col: GAS.pink, coat: true });
      for (const pass of [0, 1]) drawTube(sh, tf, { p: 0, fill: 1 }, pass);
    }
  }
  cables(c);
}
function uniformsFor(c, t) {
  const u = { mode: 0, K: c.K, t, F, gain: 2.5, envC: [0.1, 0.11, 0.14], bld: bldU, bldC, exposure: 1, lift: [0, 0, 0], vig: 0.55, bloomGain: 1, lightGain: 1.35, tubeD: 0.015,
    drop: [0, 0, -9, 0], floorAmb: [0.008, 0.01, 0.016], pud1: [2.0, 1.3, 1.7, 0.7], pud2: [6.8, 1.0, 0.9, 0.35], wet: 0.85, rain: rainAmt(t), calm: 0 };
  u.A = [1 / c.K, 0, 0, -1 / c.K]; u.B = [c.lx - W / 2 / c.K, c.ly + (TOP + H / 2) / c.K]; u.lx = c.lx; u.ly = c.ly; u.E = c.E;
  u.amb = [0.016, 0.018, 0.032];
  if (t >= T.close) { const f = seg(t, T.close, 25.2); u.lightGain = 1.35 + 0.9 * f; u.bloomGain = 1 + 0.35 * f; u.amb = [0.02 + 0.03 * f, 0.02 + 0.02 * f, 0.035 + 0.03 * f]; }
  if (t >= T.crack && t < T.crack + 0.12) { u.exposure = 1.18; u.bloomGain = 1.6; }
  if (t < 0.25) u.exposure = 0.85;
  return u;
}
function motion(c, cp) {
  if (c.shot !== cp.shot) return { mT: [0, 0], mS: 0, mR: 0 };
  return { mT: [(c.lx - cp.lx) * cp.K, -(c.ly - cp.ly) * cp.K], mS: 1 - cp.K / c.K, mR: 0 };
}
function render(t) {
  t = clamp(t, 0, DUR);
  const c = cam(t), cp = cam(Math.max(0, t - 0.5 / 30));
  clearLayers();
  drawStreet(c, t);
  drawRain(c, t);
  const u = uniformsFor(c, t);
  Object.assign(u, motion(c, cp));
  gl.frame(C, u);
}
window.render = render;

// ================================================================== readable text (readcheck)
function boxStreet(c, bb, z = 0.05) {
  const tf = tfStreet(c, z); if (!tf) return null;
  const a = proj(tf, bb[0], bb[3]), b = proj(tf, bb[2], bb[1]);
  return { x0: a[0], y0: a[1], x1: b[0], y1: b[1] };
}
const READ = [['ad', 0.4, T.crack + 0.15], ['gas', T.gas + 0.3, T.offs.gas], ['steer', T.steer + 0.4, T.offs.steer], ['lift', T.lift + 0.3, T.offs.grip], ['grip', T.grip + 0.3, T.offs.grip], ['nw.1', T.nw + 0.3, DUR + 1], ['nw.2', T.nw + 0.4, DUR + 1]];
window.TEXTS = t => {
  const c = cam(t), out = [];
  for (const [id, a, b] of READ) if (t >= a && t < b) { const bx = boxStreet(c, TXT[id].bb); if (bx) out.push({ id, text: TXT[id].text, ...bx }); }
  if (t >= 21.2) {
    const tf = tfStreet(c, 0), ctx = X.ovl; ctx.save(); ctx.font = HANDLE.font; const w = ctx.measureText(HANDLE.text).width * HANDLE.size / 100; ctx.restore();
    const a = proj(tf, HANDLE.x - w / 2, HANDLE.y + HANDLE.size * 0.78), b = proj(tf, HANDLE.x + w / 2, HANDLE.y - HANDLE.size * 0.22);
    out.push({ id: 'handle', text: HANDLE.text, x0: a[0], y0: a[1], x1: b[0], y1: b[1] });
  }
  return out;
};
window.EV = [];
window.T = T;
await document.fonts.load(HANDLE.font.replace('100px', '40px'), HANDLE.text);
render(0);
window.READY = true;
