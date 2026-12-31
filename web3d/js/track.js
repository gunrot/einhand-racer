// Streckenverlauf (geschlossene Kurve) und Geländehöhe, beides aus der gewählten Strecke in themes.js.
// Querlage d: + = rechts (Außenseite), - = links (Innenseite).
import { clamp, lerp, smooth, fbm, ridged, noise2 } from './util.js';
import { TH } from './themes.js';
export const HALF = 8, WALL = 9.35, DS = 4, RAND = 9.4, ENG = 2.2;
export const track = {}; export let LEN = 1; const T = track; export const GATES = [], CROSS = []; export let RAMPS = [], PFEILER = [];
export const MAP = { F: null }; // Kartendaten der Szene (js/fuerth.js), lädt main.js bei Bedarf
const BS = (t, o) => { const q = 1 - t; o[0] = q * q * q / 6; o[1] = (3 * t * t * t - 6 * t * t + 4) / 6; o[2] = (-3 * t * t * t + 3 * t * t + 3 * t + 1) / 6; o[3] = t * t * t / 6; }, BA = [0, 0, 0, 0], BB = [0, 0, 0, 0];
const hill = (g, x, z) => { const u = clamp((x - g.x0) / g.c, 1, g.nx - 3.001), v = clamp((z - g.z0) / g.c, 1, g.nz - 3.001), i = Math.floor(u), j = Math.floor(v); BS(u - i, BA); BS(v - j, BB); let s = 0; for (let b = 0; b < 4; b++) { const o = (j + b - 1) * g.nx + i - 1; s += BB[b] * (BA[0] * g.v[o] + BA[1] * g.v[o + 1] + BA[2] * g.v[o + 2] + BA[3] * g.v[o + 3]); } return s; }; // weiche Hügel (kubischer B-Spline)
export const bytes = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
export function klass(x, z) { const k = MAP.F.kl, i = clamp(Math.floor((x - MAP.F.ext[0]) / k.c), 0, k.nx - 1), j = clamp(Math.floor((z - MAP.F.ext[1]) / k.c), 0, k.nz - 1), o = j * k.nx + i; k.v ||= bytes(k.b); return o & 1 ? k.v[o >> 1] & 15 : k.v[o >> 1] >> 4; } // Flächenart: 0 Wiese, 1 Wald, 2 Wohnen, 3 Acker, 4 Gewerbe, 5 Gebüsch, 6 Wasser, 7 Kahlfläche, 8 Nadelwald (1 ist dann Laubwald)
const mapH = (x, z) => { const g = MAP.F.hg; if (g.b) return hill(g, x, z); const u = clamp((x - g.x0) / g.c, 0, g.nx - 1.001), v = clamp((z - g.z0) / g.c, 0, g.nz - 1.001), i = Math.floor(u), j = Math.floor(v), o = j * g.nx + i, a = u - i, b = v - j; return (g.v[o] * (1 - a) + g.v[o + 1] * a) * (1 - b) + (g.v[o + g.nx] * (1 - a) + g.v[o + g.nx + 1] * a) * b; };
export const railAt = x => { const r = MAP.F.rail, u = clamp((x - r.x[0]) / 20, 0, r.x.length - 1.001), i = Math.floor(u), t = u - i; return [lerp(r.lo[i], r.lo[i + 1], t), lerp(r.hi[i], r.hi[i + 1], t)]; }; // Bahndamm: Nord- und Südkante
export const RAIL = 5.3; // Höhe des Bahndamms über Gelände
export { mapH };
// Freibad und Tennisplätze liegen auf ebenem Boden: Hang angeschnitten und aufgefüllt, ringsum eine Böschung 1 : 3
let EBEN = null, EBENF = null; const ebenen = () => { const Z = MAP.F.zier || {}; if (EBENF !== MAP.F) { EBENF = MAP.F; EBEN = [Z.bad?.boden, ...(Z.tennis || [])].filter(Boolean).map((p, k) => { const X = p.map(a => a[0]), Y = p.map(a => a[1]), cx = X.reduce((a, b) => a + b) / p.length, cz = Y.reduce((a, b) => a + b) / p.length; let s = 0; for (const [x, z] of p) s += mapH(x, z) + mapH((x + cx) / 2, (z + cz) / 2); return { p, rand: k ? 17 : 9 /* Platz mit Auslauf, dazu das grobe Geländenetz */, y: s / p.length / 2, cx, cz, r: Math.max(...p.map(a => Math.hypot(a[0] - cx, a[1] - cz))) + 45 }; }); } return EBEN; };
const plan = (x, z, h) => { for (const e of ebenen()) { if (Math.hypot(x - e.cx, z - e.cz) > e.r) continue; let d = 1e9, inn = false; for (let i = 0, j = e.p.length - 1; i < e.p.length; j = i++) { const [ax, az] = e.p[i], [bx, bz] = e.p[j], vx = bx - ax, vz = bz - az, t = clamp(((x - ax) * vx + (z - az) * vz) / (vx * vx + vz * vz), 0, 1); d = Math.min(d, Math.hypot(x - ax - vx * t, z - az - vz * t)); if ((az > z) !== (bz > z) && x < vx * (z - az) / vz + ax) inn = !inn; } const w = inn ? 0 : Math.max(0, d - e.rand) * .34; h = clamp(h, e.y - w, e.y + w); } return h; };
// Freier Verlauf (weg): Ecken [x, z, Radius], dazwischen Geraden. Passt ein Bogen nicht zwischen seine Nachbarn, wird er enger. Die erste Ecke ist der Start
function linie(W) {
  const n = W.length, E = W.map((p, i) => { const q = W[(i + 1) % n], l = Math.hypot(q[0] - p[0], q[1] - p[1]); return [(q[0] - p[0]) / l, (q[1] - p[1]) / l, l]; }), v = i => E[(i + n - 1) % n];
  const B = W.map((p, i) => { const a = v(i), b = E[i], w = Math.atan2(a[0] * b[1] - a[1] * b[0], a[0] * b[0] + a[1] * b[1]); return { w, t: (p[2] || 150) * Math.tan(Math.abs(w) / 2) }; }), P = [];
  W.forEach((p, i) => { const { w, t } = B[i], f = Math.min(1, E[i][2] / (t + B[(i + 1) % n].t || 1), v(i)[2] / (t + B[(i + n - 1) % n].t || 1)), r = (p[2] || 150) * f, a = v(i), s = Math.sign(w) * r, x = p[0] - a[0] * t * f, z = p[1] - a[1] * t * f, k = Math.ceil(Math.abs(w) * r / 3);
    for (let j = 0; j <= k; j++) { const u = k ? w * j / k : 0, c = Math.cos(u), q = Math.sin(u), dx = a[1] * s, dz = -a[0] * s; P.push([x - dx + dx * c - dz * q, 0, z - dz + dx * q + dz * c]); } });
  return P;
}
// Höhen (hoehe): [Anteil der Runde, Höhe], dazwischen weich
const hoch = (H, f) => { let i = H.length - 1; while (H[i][0] > f) i--; const [a, y] = H[i], [b, z] = H[i + 1] || [1, H[0][1]]; return lerp(y, z, smooth(a, b, f)); };
// Verlauf einer erfundenen Strecke t: Punkte [x, y, z] im Abstand DS
export function verlauf(t) {
  let pts = t.weg && linie(t.weg); if (!pts) {
  const n = t.n || 24, fn = v => typeof v === 'function' ? Array.from({ length: n }, (_, i) => v(i / n * Math.PI * 2)) : v, F = fn(t.F), Y = fn(t.Y), P = F.map((f, i) => { const a = -i / n * Math.PI * 2; return [Math.cos(a) * t.ax * f, Y[i], Math.sin(a) * t.az * f]; });
  const c = (a, b, c, d, t) => .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t);
  pts = []; for (let i = 0; i < n; i++) for (let k = 0; k < 64; k++) { const q = j => P[(i + j + n) % n]; pts.push([0, 1, 2].map(m => c(q(-1)[m], q(0)[m], q(1)[m], q(2)[m], k / 64))); } }
  // auf gleichmäßigen Abstand bringen und glätten
  const L = [0]; for (let i = 0; i < pts.length; i++) { const a = pts[i], b = pts[(i + 1) % pts.length]; L.push(L[i] + Math.hypot(b[0] - a[0], b[2] - a[2])); }
  const len0 = L[pts.length], N = Math.round(len0 / DS); let j = 0, R = [];
  for (let i = 0; i < N; i++) { const s = i / N * len0; while (L[j + 1] < s) j++; const t = (s - L[j]) / (L[j + 1] - L[j]), a = pts[j], b = pts[(j + 1) % pts.length]; R.push([0, 1, 2].map(m => lerp(a[m], b[m], t))); }
  for (let it = 0; it < (t.weich || (t.weg ? 14 : 60)); it++) R = R.map((p, i) => { const a = R[(i + N - 1) % N], b = R[(i + 1) % N]; return [0, 1, 2].map(m => .5 * p[m] + .25 * (a[m] + b[m])); });
  if (t.hoehe) R.forEach((p, i) => p[1] = hoch(t.hoehe, i / N));
  return R;
}
export function buildTrack() {
  let R = [], N = 0; const F = TH.map && MAP.F;
  if (F?.hg.b && !F.hg.v) F.hg.v = Float32Array.from(new Int16Array(bytes(F.hg.b).buffer), v => v / 10);
  if (F) { N = F.x.length; R = F.x.map((x, i) => [x, F.y[i], F.z[i]]); }
  else {
  R = verlauf(TH); N = R.length;
  // kurze Wellen und Kuppen für Leben in der Fahrt
  R.forEach((p, i) => { const w = i / N * Math.PI * 2; p[1] += (1.5 * Math.sin(w * 11) + .9 * Math.sin(w * 25 + 2)) * (TH.welle || 1); for (const c of TH.kuppen || [.135, .465, .715]) { const u = (i - c * N) * DS / 15; p[1] += Math.exp(-u * u); } });
    // TH.eben: Stücke auf fester Höhe [von, bis, Höhe, Übergang], etwa die Fahrt über den Salzsee und durch die Furt
    for (const [a, b, y, w] of TH.eben || []) R.forEach((p, i) => { const f = i / N, t = Math.min(smooth(a - w, a, f), 1 - smooth(b, b + w, f)); p[1] = lerp(p[1], y, t); });
  }
  Object.assign(T, { N, x: new Float32Array(N), y: new Float32Array(N), z: new Float32Array(N), tx: new Float32Array(N), tz: new Float32Array(N), k: new Float32Array(N), bank: new Float32Array(N), eng: new Float32Array(N), gr: new Float32Array(N), watt: new Float32Array(N), kind: new Uint8Array(N) });
  let len = 0; for (let i = 0; i < N; i++) { const b = R[(i + 1) % N]; len += Math.hypot(b[0] - R[i][0], b[2] - R[i][2]); } T.len = LEN = len; T.ds = len / N;
  for (let i = 0; i < N; i++) { const a = R[(i + N - 1) % N], b = R[(i + 1) % N], h = Math.hypot(b[0] - a[0], b[2] - a[2]); T.x[i] = R[i][0]; T.y[i] = R[i][1]; T.z[i] = R[i][2]; T.tx[i] = (b[0] - a[0]) / h; T.tz[i] = (b[2] - a[2]) / h; T.gr[i] = (b[1] - a[1]) / h; }
  for (let i = 0; i < N; i++) { const a = (i + N - 3) % N, b = (i + 3) % N; T.k[i] = (T.tx[a] * T.tz[b] - T.tz[a] * T.tx[b]) / (6 * T.ds); } // + = Rechtskurve
  for (let i = 0; i < N; i++) { let s = 0; for (let m = -9; m <= 9; m++) s += T.k[(i + m + N) % N]; T.bank[i] = clamp(s / 19 * 14, -.085, .085); if (TH.steil) { const [a, b] = TH.steil, u = i / N; T.bank[i] = lerp(T.bank[i], Math.sign(s) * .34, Math.min(smooth(a, a + .022, u), 1 - smooth(b - .022, b, u))); } if (TH.furt) { const u = i / N, [a, b] = TH.furt; T.bank[i] *= 1 - Math.min(smooth(a - .010, a, u), 1 - smooth(b, b + .010, u)); } /* in der Furt liegt die Straße waagerecht */ }
  // Stadtkurs: Ecken (Kreuzungsflächen) und Einmündungen, dort stehen Absperrungen statt Geländer. T.sp[0] = rechts, T.sp[1] = links
  T.corner = new Uint8Array(N); T.sp = [new Uint8Array(N), new Uint8Array(N)]; if (F) { for (let i = 0; i < N; i++) T.bank[i] *= F.land ? .7 : .3; const eck = new Uint8Array(N).fill(F.land ? 0 : 1); if (F.land) for (const [w, q] of F.ways) if (w === 9) for (let k = 0; k < q.length; k += 2) { let b = 0, d = 1e9; for (let i = 0; i < N; i++) { const e = (T.x[i] - q[k]) ** 2 + (T.z[i] - q[k + 1]) ** 2; if (e < d) { d = e; b = i; } } for (let m = -3; m <= 3; m++) eck[(b + m + N) % N] = 1; } /* auf dem Land nur Abzweigungen, nicht jede Kurve */ for (let i = 0; i < N; i++) if (eck[i] && Math.abs(T.k[i]) > .0065) for (let m = -5; m <= 5; m++) T.corner[(i + m + N) % N] = 1; }
  // Engstellen: T.eng = um so viele Meter rückt der Fahrbahnrand je Seite nach innen, an den Enden weich über 56 m
  for (const [a, b] of TH.eng || []) for (let i = Math.round(a * N), e = Math.round(b * N), k = i; k <= e; k++) T.eng[k % N] = ENG * smooth(0, 14, Math.min(k - i, e - k));
  T.schmal = !!F?.eng; if (T.schmal) T.eng.set(F.eng); // schmale Runde: jede Station hat ihre echte Straßenbreite (tools/hickengrund/dorfrunde.mjs), je Richtung eine Spur
  // Watt: T.watt = 1, wo die rechte Hälfte unten auf dem Schlick liegt, an den Enden eine Rampe von 40 m
  for (const [a, b] of TH.watt || []) for (let i = Math.round(a * N), e = Math.round(b * N), k = i; k <= e; k++) T.watt[k] = smooth(0, 10, Math.min(k - i, e - k));
  // Höhe des Umlands, wo die Straße nicht auf dem Gelände liegt: Hochautobahn auf Stelzen, Kanal unter Straßenniveau
  T.boden = T.y.slice(); if (TH.autobahn) for (let i = 0; i < N; i++) { const [a, b] = TH.autobahn, u = i / N; T.boden[i] = lerp(T.y[i], TH.base, Math.min(smooth(a, a + .004, u), 1 - smooth(b - .004, b, u))); } if (TH.kanal) for (let i = Math.round(TH.kanal[0] * N); i < TH.kanal[1] * N; i++) T.boden[i] = Math.max(T.y[i], TH.base + .4);
  // Abschnitte: 1 = Tunnel, 2 = Brücke, 3 = Dorf, 4 = Galerie, 6 = Bahnunterführung
  const mark = (r, v) => { if (r) for (let i = Math.round(r[0] * N); i < Math.round(r[1] * N); i++) T.kind[(i + N) % N] = v; };
  TH.tunnels.forEach(r => mark(r, 1)); TH.bridges.forEach(r => mark(r, 2)); mark(TH.autobahn, 2); const dach = [...TH.gallery, TH.halle, TH.hoch, ...TH.drunter || []].filter(Boolean); dach.forEach(r => mark(r, 4)); T.dach = [...dach, ...F?.uf || []].flatMap(([a, b]) => a < 0 ? [[a, b], [a + 1, b + 1]] : [[a, b]]); /* überdacht, ohne Tunnel */ T.frei = [...TH.tunnels.map(r => [...r, 45]), ...T.dach.map(r => [...r, 12])]; /* trocken und schneefrei: von, bis, Übergang in m */ /* unter Fabrikhalle, Hochstraße, Tempel und Felsdach gilt dasselbe wie in der Galerie */ if (F) F.uf.forEach(r => mark(r, 6)); T.ort = new Uint8Array(N); if (F?.land) { for (const [a, b] of F.br) for (let i = a; i < b; i++) T.kind[(i + N) % N] = 2; for (const [a, b] of F.ort) for (let i = a; i < b; i++) T.ort[i % N] = 1; TH.lamps = F.ort.map(([a, b]) => [a / N, b / N]); } mark(TH.village, 3); mark(TH.village2, 3);
  T.near = new Int32Array(1440).fill(-1); // Winkel -> Streckenindex (sternförmige Strecken)
  for (let i = 0; i < N; i++) { const a = Math.atan2(T.z[i], T.x[i]); T.near[Math.floor((a / (Math.PI * 2) + 1) % 1 * 1440) % 1440] = i; } for (let r = 0; r < 6; r++) for (let i = 0; i < 1440; i++) if (T.near[i] < 0) T.near[i] = T.near[(i + 1) % 1440];
  T.grid = null; if (F || TH.weg) { const E = F?.ext || [-1700, -1300, 3400, 2600], c = T.schmal ? 18 : F?.land ? 36 : 20, x0 = E[0], z0 = E[1], nx = Math.ceil(E[2] / c), nz = Math.ceil(E[3] / c), st = F?.land && !T.schmal ? 5 : 2, g = new Int16Array(nx * nz); for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const x = x0 + (i + .5) * c, z = z0 + (j + .5) * c; let b = 0, d = 1e18; for (let k = 0; k < N; k += st) { const q = (x - T.x[k]) ** 2 + (z - T.z[k]) ** 2; if (q < d) { d = q; b = k; } } g[j * nx + i] = b; } T.grid = { c, nx, nz, g, x0, z0 }; if (TH.weg) nachbarn(); } // nicht sternförmig: Raster statt Winkel
  if (F) { T.sp.forEach(a => a.set(T.corner)); for (const [w, q] of F.ways) if (w > 5 || !F.land) for (let i = 0; i + 3 < q.length; i += 2) { const L = Math.hypot(q[i + 2] - q[i], q[i + 3] - q[i + 1]), n = Math.ceil(L / 2); for (let k = 0; k <= n; k++) { const x = q[i] + (q[i + 2] - q[i]) * k / n, z = q[i + 1] + (q[i + 3] - q[i + 1]) * k / n, h = nearest(x, z); if (h.d < 8 || h.d > 13) continue; const c = Math.abs(((q[i + 2] - q[i]) * T.tx[h.i] + (q[i + 3] - q[i + 1]) * T.tz[h.i]) / (L || 1)); if (c > .8) continue; const r = Math.ceil((w / 2 + .8) / Math.sqrt(1 - c * c) / DS); for (let m = -r; m <= r; m++) T.sp[h.side > 0 ? 0 : 1][(h.i + m + N) % N] = 1; } } }
  T.graben = [...TH.bridges, ...TH.becken || []]; zonenbau(); flussbau(); { const st = q => { const i = Math.round(q[0] * N) % N; return { x: T.x[i] - T.tz[i] * q[1], z: T.z[i] + T.tx[i] * q[1], r: q[2], h: q[3] }; }; T.vulk = TH.vulkan ? st(TH.vulkan) : null; T.krater = TH.krater ? st(TH.krater) : null; T.see = TH.see ? st(TH.see) : null; T.hafen = TH.hafen ? st(TH.hafen) : null; T.hub = [...TH.warften || [], ...TH.bank ? [TH.bank] : []].map(st); }
  // T.ueb: 1 = Bauwerk über der Fahrbahn (keine Rampe davor, Übersicht sinkt ab), 2 = Straßenrand zugebaut. T.loch: rechte Fahrbahn fehlt, weil die Klappe hochsteht
  T.ueb = new Uint8Array(N); T.loch = new Uint8Array(N); for (const u of TH.ueber || []) { const [a, b] = u.length ? u : [u, u]; for (let i = Math.round(a * N) - 3; i <= Math.round(b * N) + 3; i++) T.ueb[(i + N) % N] |= 1; } for (const r of [TH.werk, TH.bahnhof, TH.schrott]) if (r) for (let i = Math.round(r[0] * N); i < r[1] * N; i++) T.ueb[i] |= 2;
  // Ampelkreuzungen: möglichst gerade Stelle in der Nähe der Wunschlage, 24 m ringsum gleiche Art (offen oder Dorf)
  CROSS.length = 0; for (const f of (F ? F.cross : TH.cross) || []) { if (F) { const i = Math.round(f * N) % N; CROSS.push({ i, s: i * T.ds, y: T.y[i] }); continue; } let best = -1, bc = 1e9; for (let o = -45; o <= 45; o++) { const i = (Math.round(f * N) + o + N) % N; let bad = 0, kk = 0; for (let m = -7; m <= 7; m++) { const q = (i + m + N) % N; if (T.kind[q] !== T.kind[i]) bad = 1; kk = Math.max(kk, Math.abs(T.k[q])); } if (bad || ![0, 3].includes(T.kind[i])) continue; const c = kk * 4000 + Math.abs(o) * .06 + Math.abs(T.gr[i]) * 30; if (c < bc) { bc = c; best = i; } } if (best >= 0) CROSS.push({ i: best, s: best * T.ds, y: T.y[best] }); }
  // Zeittore etwa jeden Kilometer (nicht in Tunnel oder Galerie), das letzte ist die Ziellinie
  GATES.length = 0; const ng = Math.round(len / (T.schmal ? 640 : 1040)); for (let g = 1; g < ng; g++) { let i = Math.round(g / ng * N); while ([1, 4, 6].includes(T.kind[i]) || [1, 4, 6].includes(T.kind[(i + 6) % N]) || CROSS.some(c => Math.abs(c.i - i) < 20)) i++; GATES.push(i * T.ds); } GATES.push(LEN + 8);
  const frei = F?.land ? [F.rb, F.bue, ...F.br.flat()] : TH.holz ? [TH.tor, ...TH.bridges[0], ...TH.furt || []].filter(Boolean).map(f => f * N) : TH.savanne ? [TH.baobab, ...TH.herde ? [TH.herde - .009, TH.herde, TH.herde + .009] : [], ...TH.furt || [], ...TH.bue ? [TH.bue, TH.bue + .008] : [], ...(TH.lava || []).flatMap(([a, b]) => [a, (a + b) / 2, b])].filter(Boolean).map(f => f * N) : []; // Bahn, Tempel-Tor, Portale der Seilbrücke: keine Rampe davor
  // Rampen: nur auf ruhigen Stücken mit freiem Himmel, Abstand zu Toren
  // Jede vierte ist groß, unter einem Blätterdach (TH.kronen) aber erst die nächste danach
  RAMPS = []; let last = -999, side = 0, seit = 1; for (let s = 330; s < len - 330; s += 12) { const big = seit >= 3 && !TH.kronen?.some(([a, b]) => s + 110 > a * len && s < b * len), need = big ? 300 : 190; if (s - last < 330 || TH.klappe && Math.abs(s - TH.klappe * len) < 340 || TH.fels && Math.abs(s - TH.fels * len) < 340) continue; let ok = !frei.some(f => { const o = f * T.ds - s; return o > -40 && o < need + (F ? 20 : 5); }); for (let u = -20; u < need; u += 8) { const q = Math.round((s + u) / T.ds + N) % N; if ([1, 4, 6].includes(T.kind[q]) || F && T.kind[q] || T.ueb[q] & 1 || (TH.rost || T.schmal) && T.eng[q] || T.watt[q]) ok = false; if (F && u < 150 && Math.abs(T.k[q]) > .006) ok = false; if (u < 70 && Math.abs(T.k[q]) > .0042 || Math.abs(T.bank[q]) > .1) ok = false; } if (CROSS.some(c => c.s - s > -45 && c.s - s < need + 20)) ok = false; if (GATES.some(g => g - s > -14 && g - s < need)) ok = false; if (!ok) continue; const d = side++ % 2 && !big ? -5.5 : 5.5; RAMPS.push({ s, d, big, L: big ? 15 : 10, H: big ? 3.0 : 1.7, w: big ? 2.35 : 2.1 }); last = s; seit = big ? 0 : seit + 1; }
  // Klappbrücke: Die rechte Hälfte steht hoch und wirft das Auto über das Loch dahinter (loch = Länge in m), links bleibt die Fahrbahn frei
  if (TH.klappe) { const i = Math.round(TH.klappe * N), n = 6, l = 6; RAMPS.push({ s: i * T.ds, d: 6.18, big: true, klappe: true, L: n * T.ds, H: 4.2, w: 3.23, loch: l * T.ds }); for (let k = 0; k < n + l; k++) T.loch[(i + k) % N] = 1; }
  // Felsplatte (Savanne): breiter Absprung auf der rechten Hälfte
  if (TH.fels) RAMPS.push({ s: Math.round(TH.fels * N) * T.ds, d: 5.75, big: true, fels: true, L: 24, H: 3.3, w: 3.05 });
  PFEILER = []; if (TH.hoch) for (let i = Math.round(TH.hoch[0] * N) + 4; i < TH.hoch[1] * N - 2; i += 6) PFEILER.push(i * T.ds); // Stützen in der Fahrbahnmitte
  gleisbau();
}
// Bahnlinie (TH.gleis: Station und Querlage): P = Punkte alle 4 m, y = Schienenoberkante, u0 = Weg bis zum Bahnübergang, s = dessen Station auf der Strecke
export let GLEIS = null;
function gleisbau() {
  GLEIS = null; if (!TH.gleis) return; const N = T.N, Q = TH.gleis.map(q => { const i = Math.round(q[0] * N) % N; return [T.x[i] - T.tz[i] * q[1], T.z[i] + T.tx[i] * q[1]]; }), c = (a, b, c, d, t) => .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t), F = [];
  for (let i = 0; i < Q.length - 1; i++) { const q = k => Q[clamp(i + k, 0, Q.length - 1)]; for (let k = 0; k < 60; k++) F.push([0, 1].map(m => c(q(-1)[m], q(0)[m], q(1)[m], q(2)[m], k / 60))); } F.push(Q.at(-1));
  const P = [F[0]]; let rest = 4; for (let i = 1; i < F.length; i++) { let [ax, az] = F[i - 1]; const [bx, bz] = F[i]; let l = Math.hypot(bx - ax, bz - az); while (l >= rest) { const t = rest / l; ax += (bx - ax) * t; az += (bz - az) * t; P.push([ax, az]); l -= rest; rest = 4; } rest -= l; }
  const drin = ([x, z]) => Math.abs(x) < 1640 && Math.abs(z) < 1256; while (P.length > 2 && !drin(P[0])) P.shift(); while (P.length > 2 && !drin(P.at(-1))) P.pop(); // außerhalb des Geländes hinge der Damm in der Luft
  let y = P.map(([x, z]) => Math.max(terrain(x, z).nat, .6) + .7); for (let r = 0; r < 60; r++) y = y.map((v, i) => i && i < y.length - 1 ? (y[i - 1] + v * 2 + y[i + 1]) / 4 : v);
  let u0 = 0, b = 1e9, s = 0; P.forEach(([x, z], i) => { const n = nearest(x, z); if (n.d < b) { b = n.d; u0 = i * 4; s = n.i * T.ds; } });
  P.forEach((p, i) => { const n = nearest(p[0], p[1]), q = n.side > 0 ? n.d : -n.d, t = 1 - smooth(11, 30, n.d); y[i] = lerp(y[i], T.y[n.i] - T.bank[n.i] * clamp(q, -9, 9) + .03, t); }); GLEIS = { P, y, u0, s, len: (P.length - 1) * 4 };
}
export function aufGleis(u, o) { const f = clamp(u / 4, 0, GLEIS.P.length - 1.001), i = Math.floor(f), t = f - i, a = GLEIS.P[i], b = GLEIS.P[i + 1]; o.x = lerp(a[0], b[0], t); o.z = lerp(a[1], b[1], t); o.y = lerp(GLEIS.y[i], GLEIS.y[i + 1], t); const l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1; o.tx = (b[0] - a[0]) / l; o.tz = (b[1] - a[1]) / l; return o; }
// Fluss durch die Runde (TH.fluss: Station und Querlage, null = Mitte der Karte): glatte Linie, dazu ein Raster mit den nahen Stücken
export let FLUSS = null; const FC = 40, FR = 100;
function flussbau() {
  FLUSS = null; if (!TH.fluss) return; const Q = TH.fluss.map(q => { if (!q) return [0, 0]; const i = Math.round(q[0] * T.N) % T.N; return [T.x[i] - T.tz[i] * q[1], T.z[i] + T.tx[i] * q[1]]; }), P = [], c = (a, b, c, d, t) => .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t);
  for (let i = 0; i < Q.length - 1; i++) { const q = k => Q[clamp(i + k, 0, Q.length - 1)], n = Math.ceil(Math.hypot(q(1)[0] - q(0)[0], q(1)[1] - q(0)[1]) / 18); for (let k = 0; k < n; k++) P.push([0, 1].map(m => c(q(-1)[m], q(0)[m], q(1)[m], q(2)[m], k / n))); } P.push(Q.at(-1));
  const g = new Map(); P.forEach(([x, z], i) => { if (!i) return; const r = Math.ceil(FR / FC), a = Math.round((x + P[i - 1][0]) / 2 / FC), b = Math.round((z + P[i - 1][1]) / 2 / FC); for (let u = -r; u <= r; u++) for (let v = -r; v <= r; v++) { const k = (a + u) * 4096 + b + v; g.has(k) ? g.get(k).push(i) : g.set(k, [i]); } }); FLUSS = { P, g };
}
export function flussD(x, z) { // Abstand zur Flussmitte, weit weg 1e3
  const L = FLUSS && FLUSS.g.get(Math.round(x / FC) * 4096 + Math.round(z / FC)); if (!L) return 1e3; let d = 1e6; for (const i of L) { const [ax, az] = FLUSS.P[i - 1], [bx, bz] = FLUSS.P[i], u = bx - ax, v = bz - az, t = clamp(((x - ax) * u + (z - az) * v) / (u * u + v * v), 0, 1), e = (ax + u * t - x) ** 2 + (az + v * t - z) ** 2; if (e < d) d = e; } return Math.sqrt(d);
}
// Zonen im Garten (TH.zonen): Abstand zum Rand in m, innen positiv
let ZONEN = [];
const zonenbau = () => { ZONEN = T.zonen = (TH.zonen || []).map(([art, s, d, a, b]) => { const i = Math.round(s * T.N) % T.N; return { art, x: T.x[i] - T.tz[i] * d, z: T.z[i] + T.tx[i] * d, tx: T.tx[i], tz: T.tz[i], a, b, y: T.y[i] }; }); };
export const rand = (q, x, z) => { const dx = x - q.x, dz = z - q.z, v = dx * q.tx + dz * q.tz, u = dz * q.tx - dx * q.tz; return q.art === 'teich' ? (1 - Math.hypot(u / q.a, v / q.b)) * Math.min(q.a, q.b) : Math.min(q.a - Math.abs(u), q.b - Math.abs(v)); };
export const zone = (x, z) => { for (const q of ZONEN) if (rand(q, x, z) > 0) return q.art; return ''; };
// Geteilte Fahrbahn im Watt: rechts neben dem Damm fällt eine Böschung ab. tiefe = um so viel liegt die Querlage d an Station j unter dem Damm
export const SENK = 2.4; const stufe = d => SENK * smooth(.5, 2.9, d);
export const tiefe = (j, d) => T.watt[j] && d > .5 ? T.watt[j] * stufe(d) : 0;
export const wrap = s => ((s % LEN) + LEN) % LEN;
export const griff = s => T.frei.reduce((g, [a, b, w]) => lerp(g, 1, smooth(a * LEN, a * LEN + w, s) * (1 - smooth(b * LEN - w, b * LEN, s))), TH.grip || 1); // Haftung der Straße, wie `frei` in buildRoad(): unter jedem Dach die volle
export function at(s, o = {}) {
  const f = wrap(s) / T.ds, i = Math.floor(f) % T.N, j = (i + 1) % T.N, t = f - Math.floor(f);
  for (const k of ['x', 'y', 'z', 'tx', 'tz', 'k', 'bank', 'eng', 'gr', 'watt']) o[k] = T[k][i] + (T[k][j] - T[k][i]) * t; o.kind = T.kind[i]; return o;
}
const tmp = {};
export function pos(s, d, out) { const a = at(s, tmp); out.x = a.x - a.tz * d; out.z = a.z + a.tx * d; a.y -= a.bank * d; if (a.watt && d > .5) { a.y -= a.watt * stufe(d); if (d < 2.9) a.bank += a.watt * .5 * Math.sin((d - .5) / 2.4 * Math.PI); /* auf der Böschung hängt der Wagen schräg */ } out.y = a.y; return a; } // Rückgabe wie at(), y aber an der Stelle d, die Straße liegt in Kurven schräg
export function nearest(x, z) {
  let i = T.grid ? T.grid.g[clamp(Math.floor((z - T.grid.z0) / T.grid.c), 0, T.grid.nz - 1) * T.grid.nx + clamp(Math.floor((x - T.grid.x0) / T.grid.c), 0, T.grid.nx - 1)] : T.near[Math.floor((Math.atan2(z, x) / (Math.PI * 2) + 1) % 1 * 1440) % 1440]; const X = T.x, Z = T.z, N = T.N;
  let best = i, bd = (x - X[i]) * (x - X[i]) + (z - Z[i]) * (z - Z[i]); for (let st = 64; st >= 1; st >>= 1) for (let g = 0; g < 6; g++) { let m = 0; for (let e = st, k = 0; k < 2; k++, e = -st) { const q = (best + e + N) % N, a = x - X[q], b = z - Z[q], d = a * a + b * b; if (d < bd) { bd = d; m = 1; best = q; } } if (!m) break; } // läuft beim Laden hunderttausendfach, darum ohne Hilfsfunktion
  const dx = x - T.x[best], dz = z - T.z[best]; bd = Math.sqrt(bd); return { i: best, r: bd, d: T.schmal ? breit(best, bd) : bd, side: -dx * T.tz[best] + dz * T.tx[best] };
}
// Auf der schmalen Runde zählt d so, als wäre die Straße überall 18,8 m breit (Umkehrung von quer), r ist der echte Abstand. So gelten alle Abstände zum Fahrbahnrand auch dort
const breit = (j, r) => { const w = T.eng[j], h = RAND - w; return r > h ? r + w : r * RAND / h; };
// Querlage an Station j in einer Engstelle: Die Fahrbahn wird gestaucht, alles daneben rückt nach
export const quer = (j, d) => { const w = T.eng[j]; return !w ? d : Math.abs(d) <= RAND ? d * (1 - w / RAND) : d - Math.sign(d) * w; };
// Häuser und Zäune rücken an Engstellen mit, das Eineinhalbfache des Rands. Ab 70 m Abstand bleibt alles an seinem Platz
export function rueck(x, z) {
  const n = nearest(x, z), i = n.i; if (n.d > 70) return [x, z]; const u = clamp(((x - T.x[i]) * T.tx[i] + (z - T.z[i]) * T.tz[i]) / T.ds, -1, 1), w = lerp(T.eng[i], T.eng[(i + Math.sign(u) + T.N) % T.N], Math.abs(u)); if (!w) return [x, z];
  const s = Math.sign(n.side) * 1.5 * w * (1 - smooth(20, 70, n.d)); return [x + T.tz[i] * s, z - T.tx[i] * s];
}
export const crossY = (c, d, along) => c.y - T.bank[c.i] * clamp(d, -9, 9) + T.gr[c.i] * along * (1 - smooth(12, 45, Math.abs(d))); // Höhe der Querstraße
const imSee = (L, f) => smooth(L[0] - .04, L[0] + .04, f) * (1 - smooth(L[1] - .04, L[1] + .04, f));
function flank(S, e, x, z, yr, w1, f, see) { // eine Straßenseite: sanfte Wellen, Anstieg, Felsen, See
  let h = smooth(10, 90, e) * S.roll * (fbm(x * .008, z * .008, 4) - .35) + Math.pow(smooth(S.r0, S.r1, e), 1.15) * (S.h + S.rh * ridged(x * .0021 + 3, z * .0021 + 9, 6)) + smooth(10, 45, e) * (S.costa ? (yr > 26 ? 20 : 5) : S.bank) * (w1 + .2) + (S.crag ? (ridged(x * .018, z * .018, 4) - .4) * S.crag * smooth(14, 70, e) : 0);
  if (S.mesa && h > 0) { const k = h / S.mesa + .35 * (fbm(x * .004 + 30, z * .004, 3) - .5), fl = Math.floor(k), t = k - fl; h = Math.max(0, S.mesa * (fl + .22 * t + .78 * smooth(.50, .74, t))) * smooth(24, 60, e) + h * (1 - smooth(24, 60, e)); }
  h += yr; if (S.lake) { const L = S.lakeAt, m = see ?? imSee(L, f); if (m > 0) h = lerp(h, -12, m * smooth(20, S.lake * (.7 + .6 * w1) + yr * .7, e)); }
  return h;
}
// Freier Verlauf: Zwischen zwei nahen Stücken der Strecke mischt `y` ihre Höhen, sonst stünde in der Mitte eine Stufe. `l` ebenso den See (nur eine Seite darf einen haben). `a` = Anteil des nächsten Stücks, in der Mitte .5
function nachbarn() {
  const G = T.grid, N = T.N, st = 3; G.y = new Float32Array(G.g.length); G.a = new Float32Array(G.g.length); G.l = new Float32Array(G.g.length); const S = TH.inner.lake ? TH.inner : TH.outer, nass = TH.watt ? T.watt : Float32Array.from({ length: N }, (_, k) => S?.lake ? imSee(S.lakeAt, k / N) : 0);
  for (let j = 0, o = 0; j < G.nz; j++) for (let i = 0; i < G.nx; i++, o++) { const x = G.x0 + (i + .5) * G.c, z = G.z0 + (j + .5) * G.c, b = G.g[o], nah = (Math.hypot(x - T.x[b], z - T.z[b]) * 2 + 40) / DS; let s = 0, h = 0, e = 0, l = 0; for (let k = 0; k < N; k += st) { const d = (x - T.x[k]) ** 2 + (z - T.z[k]) ** 2 + 25, w = 1e9 / (d * d * d), m = Math.abs(k - b); s += w; h += w * T.boden[k]; l += w * nass[k]; if (Math.min(m, N - m) < nah) e += w; } G.y[o] = h / s; G.a[o] = e / s; G.l[o] = l / s; }
}
const feld = (A, x, z) => { const G = T.grid, u = clamp((x - G.x0) / G.c - .5, 0, G.nx - 1.001), v = clamp((z - G.z0) / G.c - .5, 0, G.nz - 1.001), i = Math.floor(u), j = Math.floor(v), o = j * G.nx + i; return lerp(lerp(A[o], A[o + 1], u - i), lerp(A[o + G.nx], A[o + G.nx + 1], u - i), v - j); };
export const fremd = (x, z, d) => (TH.weg || T.schmal) && nearest(x, z).d < d; // im freien Verlauf kann neben der Straße schon das nächste Stück Straße liegen
export function terrain(x, z) {
  const n = nearest(x, z), q = n.side > 0 ? n.d : -n.d, allein = TH.weg ? smooth(.5, .9, feld(T.grid.a, x, z)) : 1, yr = lerp(TH.weg ? lerp(T.boden[n.i], feld(T.grid.y, x, z), smooth(12, 35, n.d)) : T.y[n.i], TH.base, smooth(90, 420, TH.sea ? -q : n.d)), kind = T.kind[n.i], w1 = fbm(x * .006 + 7, z * .006, 4), w2 = noise2(x * .03, z * .03);
  let h, cov = 0; const f = n.i / T.N;
  if (TH.map) { h = mapH(x, z); if (MAP.F.land) h = plan(x, z, h); /* Bahn liegt auf eigenem Damm */ else { const r = railAt(x); if (z > r[0] && z < r[1]) cov = RAIL; } } else
  if (q > 0 && TH.sea) { const shore = 24 + 78 * w1 * w1 * 1.6 + (yr < 14 ? 12 : 0), t = smooth(9, shore + yr * .35, q); h = lerp(yr + 1.2 * (w2 - .5) * smooth(10, 20, q), -14, t) + 7 * (ridged(x * .02, z * .02, 4) - .35) * Math.sin(t * Math.PI) * clamp(yr / 22, .25, 1.6); }
  else h = flank(q > 0 ? TH.outer : TH.inner, n.d, x, z, yr, w1, f, TH.weg ? feld(T.grid.l, x, z) : null);
  const o = TH.sea ? q : n.d;
  for (const [a, b] of TH.tunnels) { const tu = Math.max(0, 1 - Math.pow(Math.abs(f - (a + b) / 2) / ((b - a) * .75), 2)); if (tu > 0) h = Math.max(h, lerp(h, yr + 52 * Math.pow(tu, .6) + 14 * (w1 - .5) + 8 * (w2 - .5), allein * (1 - smooth(60, 190, o)) * smooth(0, .22, tu))); }
  if (TH.watt) { // Marsch mit Deich, dahinter Watt mit Prielen und offenes Meer. Warften und Sandbank ragen heraus
    const w = smooth(0, .8, lerp(T.watt[n.i], feld(T.grid.l, x, z), smooth(12, 40, n.d))), kl = TH.kliff && q > 0 ? smooth(0, .02, Math.min(f - TH.kliff[0], TH.kliff[1] - f)) : 0 /* Steilkante zum Meer */, kn = Math.exp(-(((f - TH.turm[0]) / .05) ** 2)), k = lerp(62 + 80 * w1 + 100 * kn, 36 + 22 * w1 + 9 * w2 + 48 * kn ** 6, kl), hf = 1 - smooth(T.hafen.r * .6, T.hafen.r, Math.hypot(x - T.hafen.x, z - T.hafen.z) + 14 * (w1 - .5));
    h += (1 - w) * (1 - smooth(9, 13, yr)) * 3.6 * Math.exp(-(((q - 46) / 8) ** 2)) + smooth(14, 22, yr) * smooth(14, 40, n.d) * 9 * (fbm(x * .021 + 4, z * .021, 3) - .42) * (1 - kl) - 7 * kl * smooth(11, 40, n.d); // Deich, Dünen, zur Steilkante hin fällt es ab: freie Sicht aufs Meer
    h = lerp(h, 1.05 + .5 * (w2 - .5) - 3.3 * smooth(.60, .80, ridged(x * .0046 + 5, z * .0046 + 2, 3)) * smooth(12, 34, n.d) - 4 * smooth(330, 620, n.d), Math.max(w, smooth(k, lerp(k * 1.6, k + 11 + 8 * w2, kl), n.d))); h = lerp(h, -4.5, hf);
    for (const b of T.hub) { const d = Math.hypot(x - b.x, z - b.z) + 7 * (w1 - .5); if (d < b.r) h = Math.max(h, lerp(h, b.h, smooth(b.r, b.r * .5, d) * smooth(12, 24, n.d))); } }
  if (TH.savanne) { // Vulkan mit Krater, dazu der flache Salzsee zu beiden Seiten der Fahrbahn
    const k = T.vulk, dv = k ? Math.hypot(x - k.x, z - k.z) : 0; if (k && dv < k.r) { const u = dv / k.r, rin = ridged(Math.atan2(z - k.z, x - k.x) * 2.2 + 9, u * 1.6 + 4, 4) - .4; h += (k.h * Math.pow(1 - u, 1.75) * (1 + .20 * rin * smooth(.10, .35, u)) - 62 * (1 - smooth(.035, .125, u + .02 * rin))) * smooth(10, 95, n.d); }
    if (T.krater) { // Krater, auf dessen Rand die Straße läuft: innen steil hinab zum Lavasee (Höhe h), außen flacher bis in die Ebene
      const c = T.krater, u = Math.hypot(x - c.x, z - c.z) / c.r, rin = ridged(Math.atan2(z - c.z, x - c.x) * 3.1 + 9, u * 1.8 + 4, 4) - .4, kamm = lerp(84 + 12 * (w1 - .5), yr, 1 - smooth(50, 240, n.d)); if (u < 1) h = lerp(kamm, c.h, 1 - Math.pow(1 - clamp((.972 - u) / .46 * (1 + .5 * rin), 0, 1), 2.6)) /* oben am steilsten, sonst sieht man von der Straße den See nicht */; else if (u < 1.9) h = lerp(h, kamm, Math.pow(1 - smooth(1.03, 1.9, u), 1.5) * (1 + .12 * rin * smooth(1.05, 1.3, u))); }
    const s = T.see, ds = s && Math.hypot(x - s.x, z - s.z), m = !s ? 0 : Math.max(1 - smooth(s.r * .78, s.r, ds + 60 * (w1 - .5)), Math.min(smooth(TH.salz[0] - .008, TH.salz[0] + .008, f), 1 - smooth(TH.salz[1] - .008, TH.salz[1] + .008, f)) * (1 - smooth(90, 150, n.d))); if (m > 0) h = lerp(h, lerp(.62 + .3 * w2, -.42 - .5 * w1, smooth(22 + 26 * w1, 42 + 46 * w1, n.d)), m); }
  for (const q of ZONEN) { const r = rand(q, x, z); if (r < -20) continue; // Terrasse eben, Furchen im Beet, Sandhügel, Teichmulde
    if (q.art === 'platte') h = lerp(h, q.y - .35, smooth(-14, 0, r)); else if (q.art === 'beet') h += smooth(0, 25, r) * smooth(13, 34, n.d) * (1.5 * Math.sin(((x - q.x) * q.tz - (z - q.z) * q.tx) * .21) + 2.2 * (w2 - .3)); else if (q.art === 'sand') h += smooth(2, 26, r) * smooth(12, 40, n.d) * 13 * (w1 - .28); else h = lerp(h, -7 - 2 * w2, smooth(0, 34, r + 16 * (w1 - .5))); }
  if (FLUSS) { const r = flussD(x, z) * (.85 + .35 * w2), w = 21; if (r < FR) h = lerp(-5.5, h, smooth(w, w + 15 + clamp(h, 0, 60) * .45, r)); }
  if (TH.dschungel) { // Berg hinter dem Wasserfall an der Furt, Felswand links der Grotte
    if (TH.furt && q > 0) h += 34 * smooth(70, 150, n.d) * Math.exp(-(((f - TH.fluss[0][0]) * T.len / 130) ** 2));
    if (TH.grotte && q < 0) { const [a, b] = TH.grotte; h = lerp(h, Math.max(h, yr + 26 + 14 * (w1 - .5)), smooth(a - .008, a + .004, f) * (1 - smooth(b - .004, b + .008, f)) * (1 - smooth(90, 200, n.d))); } }
  for (const [a, b, s] of T.graben) { if (s && q < 0) continue; const g = Math.abs(f - (a + b) / 2) / ((b - a) * .34), p = TH.sea ? -q : n.d; if (g < 1.9 && (p < 230 || TH.watt)) h = lerp(h, -9 - 3 * w2, allein * (1 - smooth(.72, 1.35, g + .5 * (w1 - .5))) * (1 - (s ? smooth(45, 80, p + 14 * (w1 - .5)) /* Becken nur rechts */ : TH.dschungel && q > 0 && a < TH.fluss[0][0] && b > TH.fluss[0][0] ? smooth(120, 133, p + 9 * (w2 - .5)) /* Felskante des Wasserfalls */ : TH.watt ? 0 /* Fahrwasser bis ins offene Meer */ : smooth(110, 230, p)))); }
  if (TH.rost && kind === 4) cov = !TH.hoch || f < TH.hoch[0] || f > TH.hoch[1] ? 5.6 * (1 - smooth(11, 17, n.d)) : 5.3 * (1 - smooth(9, 15, n.d)); // Halle und Hochstraße halten Regen ab und dämpfen das Licht
  const nat = h, unten = T.y[n.i] - T.boden[n.i], frei = kind === 2 || TH.schiff && f > TH.schiff[0] && f < TH.schiff[1]; // frei = die Straße liegt nicht auf dem Boden
  if (kind !== 1 && !frei) { const t = smooth(10.5, 15 + Math.min(T.krater && Math.hypot(x - T.krater.x, z - T.krater.z) < T.krater.r ? 5 : 26, Math.abs(h - yr - unten) * .8), n.d); h = lerp(yr + unten - .35 - T.bank[n.i] * clamp(Math.sign(q) * n.r, -11, 11) - tiefe(n.i, q), h, t); }
  else if (kind === 1 && n.d < 60) { const r = TH.tunnels.find(r => f >= r[0] - .002 && f <= r[1] + .002) || TH.tunnels[0], e = Math.min(f - r[0], r[1] - f) * T.len; h = lerp(Math.max(yr + 9.5, Math.min(h, yr + 9.5 + 3 * w2)), Math.max(h, yr + 10), Math.max(smooth(2, 45, e), smooth(16, 34, n.d))); }
  if (frei && n.d < 16) h = Math.min(h, yr + unten - 2.5);
  for (const c of CROSS) { let o = n.i - c.i; if (o > T.N / 2) o -= T.N; else if (o < -T.N / 2) o += T.N; o *= T.ds; const t = (1 - smooth(13, 25, Math.abs(o))) * (1 - smooth(86, 116, n.d)); if (t > 0) h = lerp(h, crossY(c, q, o) - .45, t); } // Querstraße: Gelände eben
  return { h, nat, n, q, f, kind, cov };
}
