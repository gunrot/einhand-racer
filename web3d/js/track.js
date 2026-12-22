// Strecke: geschlossene Küstenstraße um eine Insel. Rechts liegt immer das Meer, links der Berg.
import { clamp, lerp, smooth, fbm, ridged, noise2 } from './util.js';
export const HALF = 8, WALL = 9.35, DS = 4;
const F = [1, 1.02, .97, .87, .82, .90, 1.03, 1.05, .96, .85, .88, 1.01, 1.09, 1.03, .90, .83, .90, 1.03, 1.08, .98, .86, .86, .97, 1.02];
const Y = [9, 9, 13, 23, 36, 43, 40, 30, 20, 16, 22, 38, 56, 70, 74, 64, 50, 36, 24, 15, 10, 8, 8, 8.5];
export const track = (() => {
  const n = F.length, P = F.map((f, i) => { const a = -i / n * Math.PI * 2; return [Math.cos(a) * 1130 * f, Y[i], Math.sin(a) * 830 * f]; });
  const c = (a, b, c, d, t) => .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t);
  let pts = []; for (let i = 0; i < n; i++) for (let k = 0; k < 64; k++) { const q = j => P[(i + j + n) % n]; pts.push([0, 1, 2].map(m => c(q(-1)[m], q(0)[m], q(1)[m], q(2)[m], k / 64))); }
  // auf gleichmäßigen Abstand bringen und glätten
  const L = [0]; for (let i = 0; i < pts.length; i++) { const a = pts[i], b = pts[(i + 1) % pts.length]; L.push(L[i] + Math.hypot(b[0] - a[0], b[2] - a[2])); }
  const len0 = L[pts.length], N = Math.round(len0 / DS); let R = [], j = 0;
  for (let i = 0; i < N; i++) { const s = i / N * len0; while (L[j + 1] < s) j++; const t = (s - L[j]) / (L[j + 1] - L[j]), a = pts[j], b = pts[(j + 1) % pts.length]; R.push([0, 1, 2].map(m => lerp(a[m], b[m], t))); }
  for (let it = 0; it < 60; it++) R = R.map((p, i) => { const a = R[(i + N - 1) % N], b = R[(i + 1) % N]; return [0, 1, 2].map(m => .5 * p[m] + .25 * (a[m] + b[m])); });
  // kurze Wellen und Kuppen für Leben in der Fahrt
  R.forEach((p, i) => { const w = i / N * Math.PI * 2; p[1] += 1.5 * Math.sin(w * 11) + .9 * Math.sin(w * 25 + 2); for (const c of [.135, .465, .715]) { const u = (i - c * N) * DS / 15; p[1] += 1.0 * Math.exp(-u * u); } });
  const T = { N, x: new Float32Array(N), y: new Float32Array(N), z: new Float32Array(N), tx: new Float32Array(N), tz: new Float32Array(N), k: new Float32Array(N), bank: new Float32Array(N), gr: new Float32Array(N), kind: new Uint8Array(N) };
  let len = 0; for (let i = 0; i < N; i++) { const b = R[(i + 1) % N]; len += Math.hypot(b[0] - R[i][0], b[2] - R[i][2]); } T.len = len; T.ds = len / N;
  for (let i = 0; i < N; i++) { const a = R[(i + N - 1) % N], b = R[(i + 1) % N], h = Math.hypot(b[0] - a[0], b[2] - a[2]); T.x[i] = R[i][0]; T.y[i] = R[i][1]; T.z[i] = R[i][2]; T.tx[i] = (b[0] - a[0]) / h; T.tz[i] = (b[2] - a[2]) / h; T.gr[i] = (b[1] - a[1]) / h; }
  for (let i = 0; i < N; i++) { const a = (i + N - 3) % N, b = (i + 3) % N; T.k[i] = (T.tx[a] * T.tz[b] - T.tz[a] * T.tx[b]) / (6 * T.ds); } // + = Rechtskurve
  for (let i = 0; i < N; i++) { let s = 0; for (let m = -9; m <= 9; m++) s += T.k[(i + m + N) % N]; T.bank[i] = clamp(s / 19 * 14, -.085, .085); }
  // Abschnitte: 1 = Tunnel, 2 = Brücke, 3 = Dorf, 4 = Galerie
  const mark = (a, b, v) => { for (let i = Math.round(a * N); i < Math.round(b * N); i++) T.kind[(i + N) % N] = v; };
  mark(.265, .305, 1); mark(.395, .425, 2); mark(.60, .636, 4); mark(-.075, .055, 3); mark(.80, .822, 2);
  T.near = new Int32Array(1440); // Winkel -> Streckenindex (die Strecke ist sternförmig)
  for (let i = 0; i < N; i++) { const a = Math.atan2(T.z[i], T.x[i]); T.near[Math.floor((a / (Math.PI * 2) + 1) % 1 * 1440)] = i; } for (let r = 0; r < 3; r++) for (let i = 0; i < 1440; i++) if (!T.near[i]) T.near[i] = T.near[(i + 1) % 1440];
  return T;
})();
export const LEN = track.len;
export const wrap = s => ((s % LEN) + LEN) % LEN;
const T = track;
export function at(s, o = {}) {
  const f = wrap(s) / T.ds, i = Math.floor(f) % T.N, j = (i + 1) % T.N, t = f - Math.floor(f);
  for (const k of ['x', 'y', 'z', 'tx', 'tz', 'k', 'bank', 'gr']) o[k] = T[k][i] + (T[k][j] - T[k][i]) * t; o.kind = T.kind[i]; return o;
}
const tmp = {};
export function pos(s, d, out) { const a = at(s, tmp); out.x = a.x - a.tz * d; out.z = a.z + a.tx * d; out.y = a.y - a.bank * d; return a; }
export function nearest(x, z) {
  let i = T.near[Math.floor((Math.atan2(z, x) / (Math.PI * 2) + 1) % 1 * 1440)]; const D = q => { const a = x - T.x[q], b = z - T.z[q]; return a * a + b * b; };
  let best = i, bd = D(i); for (let st = 64; st >= 1; st >>= 1) for (let g = 0; g < 6; g++) { let m = 0; for (const e of [st, -st]) { const q = (best + e + T.N) % T.N, d = D(q); if (d < bd) { bd = d; m = q; best = q; } } if (!m) break; }
  const dx = x - T.x[best], dz = z - T.z[best]; return { i: best, d: Math.sqrt(bd), side: -dx * T.tz[best] + dz * T.tx[best] };
}
export function terrain(x, z) {
  const n = nearest(x, z), q = n.side > 0 ? n.d : -n.d, yr = lerp(T.y[n.i], 36, smooth(90, 420, -q)), kind = T.kind[n.i], w1 = fbm(x * .006 + 7, z * .006, 4), w2 = noise2(x * .03, z * .03);
  let h; const f = n.i / T.N;
  const shore = 24 + 78 * w1 * w1 * 1.6 + (yr < 14 ? 12 : 0);
  if (q > 0) { const t = smooth(9, shore + yr * .35, q); h = lerp(yr + 1.2 * (w2 - .5) * smooth(10, 20, q), -14, t) + 7 * (ridged(x * .02, z * .02, 4) - .35) * Math.sin(t * Math.PI) * clamp(yr / 22, .25, 1.6); }
  else { const e = -q, m = ridged(x * .0021 + 3, z * .0021 + 9, 6), hills = fbm(x * .008, z * .008, 4) - .35; h = yr + smooth(10, 90, e) * 26 * hills + Math.pow(smooth(20, 620, e), 1.15) * (70 + 210 * m) + smooth(10, 45, e) * (yr > 26 ? 20 : 5) * (w1 + .2) + (ridged(x * .018, z * .018, 4) - .4) * 14 * smooth(14, 70, e); }
  // Landzunge über dem Tunnel
  const tu = Math.max(0, 1 - Math.pow(Math.abs(f - .285) / .030, 2)); if (tu > 0) h = Math.max(h, lerp(h, yr + 52 * Math.pow(tu, .6) + 14 * (w1 - .5) + 8 * (w2 - .5), (1 - smooth(60, 190, q)) * smooth(.0, .22, tu)));
  // Meeresarme unter den Brücken
  for (const [c, w] of [[.41, .0105], [.811, .0072]]) { const g = Math.abs(f - c) / w; if (g < 1.9 && q > -230) h = lerp(h, -9 - 3 * w2, (1 - smooth(.72, 1.35, g + .5 * (w1 - .5))) * smooth(-230, -110, q)); }
  const nat = h;
  if (kind !== 1 && kind !== 2) { const t = smooth(10.5, 15 + Math.min(26, Math.abs(h - yr) * .8), n.d); h = lerp(yr - .35 - T.bank[n.i] * clamp(q, -11, 11), h, t); }
  else if (kind === 1 && n.d < 60) { const e = Math.min(f - .265, .305 - f) * T.len; h = lerp(Math.max(yr + 9.5, Math.min(h, yr + 9.5 + 3 * w2)), Math.max(h, yr + 10), Math.max(smooth(2, 45, e), smooth(16, 34, n.d))); }
  if (kind === 2 && n.d < 16) h = Math.min(h, yr - 2.5);
  return { h, nat, n, q, f, kind };
}
