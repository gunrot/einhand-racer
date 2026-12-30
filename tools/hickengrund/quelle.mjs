// Gemeinsame Leser für die Werkzeuge des Hickengrunds: Luftbild, Infrarotbild und Objekthöhen (Geobasis NRW), Koordinaten und Grundrisse
import fs from 'fs'; import zlib from 'zlib'; import path from 'path';
export const W = 3552, H = 3276, M = 2, X0 = -3500, Z0 = -3220; // Bildpunkt (i, j) liegt bei x = X0 + 2 i, z = Z0 + 2 j
function png(Q, f) {
  const b = fs.readFileSync(path.join(Q, f)); let o = 8, w, h, ct; const id = []; while (o < b.length) { const n = b.readUInt32BE(o), t = b.toString('latin1', o + 4, o + 8), d = b.subarray(o + 8, o + 8 + n); if (t === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); ct = d[9]; if (d[8] !== 8 || d[12]) throw Error(f + ': nur 8 Bit ohne Zeilensprung'); } else if (t === 'IDAT') id.push(d); o += 12 + n; }
  if (w !== W || h !== H) throw Error(f + ': ' + w + ' x ' + h); const c = { 0: 1, 2: 3, 4: 2, 6: 4 }[ct], r = zlib.inflateSync(Buffer.concat(id)), s = w * c, out = new Uint8Array(s * h);
  for (let y = 0; y < h; y++) { const f = r[y * (s + 1)], q = y * (s + 1) + 1, p = y * s; for (let x = 0; x < s; x++) { const A = x >= c ? out[p + x - c] : 0, B = y ? out[p + x - s] : 0, C = x >= c && y ? out[p + x - s - c] : 0; let v = r[q + x]; if (f === 1) v += A; else if (f === 2) v += B; else if (f === 3) v += (A + B) >> 1; else if (f === 4) { const k = A + B - C, a = Math.abs(k - A), e = Math.abs(k - B), g = Math.abs(k - C); v += a <= e && a <= g ? A : e <= g ? B : C; } out[p + x] = v; } }
  return { c, d: out };
}
function tif(Q, f) { // unkomprimiert, 32 Bit Gleitkomma
  const b = fs.readFileSync(path.join(Q, f)), o = b.readUInt32LE(4), T = {}; for (let i = 0; i < b.readUInt16LE(o); i++) { const p = o + 2 + i * 12, t = b.readUInt16LE(p), ty = b.readUInt16LE(p + 2), n = b.readUInt32LE(p + 4), sz = ty === 3 ? 2 : 4, at = n * sz <= 4 ? p + 8 : b.readUInt32LE(p + 8); if (ty === 3 || ty === 4) T[t] = Array.from({ length: n }, (_, k) => ty === 3 ? b.readUInt16LE(at + k * 2) : b.readUInt32LE(at + k * 4)); }
  if (T[259][0] !== 1 || T[258][0] !== 32) throw Error(f + ': Format'); const r = Buffer.concat(T[273].map((s, i) => b.subarray(s, s + T[279][i]))), w = T[256][0], h = T[257][0], d = new Float32Array(w * h); for (let i = 0; i < d.length; i++) d[i] = r.readFloatLE(i * 4); return { w, h, d };
}
// Bilder und Höhen eines Ordners: R, G, B, N (Infrarot) und HO (Höhe über dem Boden) je Bildpunkt
export function luftbild(Q) {
  const rgb = png(Q, 'rgb.png'), nir = png(Q, 'nir.png'), HO = new Float32Array(W * H);
  for (const i of [0, 1]) for (const j of [0, 1]) { const t = tif(Q, `h${i}${j}.tif`); if (t.w !== W / 2 || Math.abs(t.h - H / 2) > 2) throw Error('Höhen: ' + t.w + ' x ' + t.h); for (let y = 0; y < H / 2; y++) { const q = Math.min(t.h - 1, Math.floor((y + .5) * t.h / (H / 2))); HO.set(t.d.subarray(q * t.w, (q + 1) * t.w), ((1 - j) * H / 2 + y) * W + i * W / 2); } }
  const c3 = rgb.c, cn = nir.c, R = o => rgb.d[o * c3], G = o => rgb.d[o * c3 + 1], B = o => rgb.d[o * c3 + 2], N = o => nir.d[o * cn];
  const leer = o => R(o) > 252 && G(o) > 252 && B(o) > 252, gruen = o => (N(o) - R(o)) / (N(o) + R(o) + 1); // außerhalb der Landesgrenze weiß
  return { R, G, B, N, HO, leer, gruen };
}
// höchste Punkte einzelner Kronen außerhalb des Waldes: [Höhe, x, z, Infrarot]
export function kronen({ N, HO, leer, gruen }, flaeche) {
  const kand = []; for (let j = 3; j < H - 3; j++) for (let i = 3; i < W - 3; i++) { const o = j * W + i, h = HO[o]; if (h < 1.6 || h > 40 || gruen(o) < .08 || leer(o)) continue; let ok = 1; const r = h > 9 ? 2 : 1; for (let y = -r; y <= r && ok; y++) for (let x = -r; x <= r; x++) { const v = HO[o + y * W + x]; if (v > h || (v === h && (y < 0 || (y === 0 && x < 0)))) { ok = 0; break; } } if (!ok) continue; const x = X0 + i * M, z = Z0 + j * M, f = flaeche(x, z); if (f === 1 || f === 8) continue; let s = 0, n = 0, dicht = 0; for (let y = -1; y <= 1; y++) for (let q = -1; q <= 1; q++) { const p = o + y * W + q; if (HO[p] > h * .5) { s += N(p); n++; } if (HO[p] > 1.2) dicht++; } if (dicht < (h > 4 ? 4 : 5)) continue; kand.push([h, x, z, s / n]); } return kand;
}
// Spielkoordinaten zu { lat, lon }
const utm = (lat, lon) => { const a = 6378137, f = 1 / 298.257222101, k = .9996, e2 = f * (2 - f), ep = e2 / (1 - e2), r = Math.PI / 180, p = lat * r, l = (lon - 9) * r, N = a / Math.sqrt(1 - e2 * Math.sin(p) ** 2), T = Math.tan(p) ** 2, C = ep * Math.cos(p) ** 2, A = l * Math.cos(p), M = a * ((1 - e2 / 4 - 3 * e2 ** 2 / 64 - 5 * e2 ** 3 / 256) * p - (3 * e2 / 8 + 3 * e2 ** 2 / 32 + 45 * e2 ** 3 / 1024) * Math.sin(2 * p) + (15 * e2 ** 2 / 256 + 45 * e2 ** 3 / 1024) * Math.sin(4 * p) - 35 * e2 ** 3 / 3072 * Math.sin(6 * p)); return [500000 + k * N * (A + (1 - T + C) * A ** 3 / 6 + (5 - 18 * T + T * T + 72 * C - 58 * ep) * A ** 5 / 120), k * (M + N * Math.tan(p) * (A * A / 2 + (5 - T + 9 * C + 4 * C * C) * A ** 4 / 24 + (61 - 58 * T + T * T + 600 * C - 330 * ep) * A ** 6 / 720))]; };
export const g = q => { const [E, N] = utm(q.lat, q.lon); return [E - 437200, 5621060 - N]; };
export const mitte = p => { let A = 0, x = 0, z = 0; p.forEach((a, i) => { const b = p[(i + 1) % p.length], c = a[0] * b[1] - a[1] * b[0]; A += c; x += (a[0] + b[0]) * c; z += (a[1] + b[1]) * c; }); return { A: Math.abs(A / 2), c: [x / 3 / A, z / 3 / A] }; };
export const drin = (p, x, z) => { let c = false; for (let i = 0, j = p.length - 1; i < p.length; j = i++) if ((p[i][1] > z) !== (p[j][1] > z) && x < (p[j][0] - p[i][0]) * (z - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]) c = !c; return c; };
// ---- Grundriss in Rechtecke zerlegen, wie rects() in bau.py
export function rects(p) {
  let sx = 0, sy = 0; p.forEach((a, i) => { const b = p[(i + 1) % p.length], x = b[0] - a[0], z = b[1] - a[1], l = x * x + z * z, w = 4 * Math.atan2(z, x); sx += l * Math.cos(w); sy += l * Math.sin(w); }); const an = Math.atan2(sy, sx) / 4, co = Math.cos(an), si = Math.sin(an), q = p.map(([x, z]) => [x * co + z * si, -x * si + z * co]), A = mitte(p).A;
  const X = q.map(a => a[0]).sort((a, b) => a - b), Z = q.map(a => a[1]).sort((a, b) => a - b), W = X.at(-1) - X[0], D = Z.at(-1) - Z[0]; let out = [];
  if (A > .86 * W * D) { const f = Math.sqrt(A / (W * D)); out = [[(X[0] + X.at(-1)) / 2, (Z[0] + Z.at(-1)) / 2, W * f, D * f]]; } else {
    const ax = v => { const o = [v[0]]; for (const x of v) if (x - o.at(-1) > 1.3) o.push(x); if (v.at(-1) - o.at(-1) < .6 && o.length > 1) o[o.length - 1] = v.at(-1); else if (o.at(-1) !== v.at(-1)) o.push(v.at(-1)); return o; }, x = ax(X), z = ax(Z), voll = z.slice(1).map((_, j) => x.slice(1).map((_, i) => { let s = 0; for (let a = 0; a < 6; a++) for (let b = 0; b < 6; b++) s += drin(q, x[i] + (x[i + 1] - x[i]) * (a + .5) / 6, z[j] + (z[j + 1] - z[j]) * (b + .5) / 6); return s > 19.8; }));
    for (let r = 0; r < 5; r++) { let be = [0]; for (let j0 = 0; j0 < voll.length; j0++) for (let i0 = 0; i0 < voll[0].length; i0++) { let im = voll[0].length; for (let j1 = j0; j1 < voll.length; j1++) { let i = i0; while (i < im && voll[j1][i]) i++; im = i; if (im === i0) break; const a = (x[im] - x[i0]) * (z[j1 + 1] - z[j0]); if (a > be[0]) be = [a, i0, im, j0, j1 + 1]; } } if (be[0] < Math.max(6, .05 * A)) break; const [, i0, im, j0, j1] = be; for (let j = j0; j < j1; j++) for (let i = i0; i < im; i++) voll[j][i] = false; if (Math.min(x[im] - x[i0], z[j1] - z[j0]) > 1.8) out.push([(x[i0] + x[im]) / 2, (z[j0] + z[j1]) / 2, x[im] - x[i0], z[j1] - z[j0]]); } }
  return out.sort((a, b) => b[2] * b[3] - a[2] * a[3]).map(([x, z, w, d]) => { let a = an; if (w < d) { [w, d] = [d, w]; a += Math.PI / 2; } a = ((a + Math.PI) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI) - Math.PI; return { x: x * co - z * si, z: x * si + z * co, w, d, a }; });
}
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
export const lin = v => Math.pow(clamp(v, 0, 255) / 255, 2.2), klar = ([r, g, b]) => [(r - 14) * 1.10, (g - 18) * 1.10, (b - 24) * 1.10]; // Dunst des Luftbilds abziehen
