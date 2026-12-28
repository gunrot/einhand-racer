// Umrisse der Autos: Rempler, Wände und Bodenkontakt rechnen mit der echten Größe jedes Modells.
import { THREE } from './util.js'; import { at } from './track.js';
const v = new THREE.Vector3(), cache = new Map();
const val = (P, z) => { if (z <= P[0][0]) return P[0][1]; for (let i = 1; i < P.length; i++) if (z <= P[i][0]) { const a = P[i - 1], b = P[i]; return a[1] + (b[1] - a[1]) * (z - a[0]) / (b[0] - a[0]); } return P.at(-1)[1]; };
// l, w: halbe Länge und Breite, h: Höhe, hull: Eckpunkte von Rädern, Schwellern, Schultern und Dach
export function solid(S) {
  if (cache.has(S)) return cache.get(S); const H = [], add = (x, y, z) => H.push([x, y, z], [-x, y, z]);
  for (const [z, w] of S.W) { add(w, val(S.sh, z), z); add(w * .94, val(S.s, z), z); add(w * .5, val(S.c, z), z); }
  for (const [z, y] of S.roof) add(val(S.gr, z), y, z); for (const z of [S.axF, S.axR]) add(S.track + S.tw * .5, 0, z);
  if (S.id === 0) { add(.91, 1.16, -2.26); add(.91, 1.12, -1.95); } // Heckflügel
  if (S.koffer) { const [w, , o, h, v] = S.koffer; add(w, o, h); add(w, o, v); }
  const b = { l: (S.z1 - S.z0) / 2, w: Math.max(...S.W.map(q => q[1])), h: Math.max(...H.map(q => q[1])), hull: H }; cache.set(S, b); return b;
}
// halbe Breite quer zur Straße bei Schrägstellung
export const reach = e => e.box.w * Math.abs(Math.cos(e.psi)) + e.box.l * Math.abs(Math.sin(e.psi));
// Überdecken sich zwei gedrehte Rechtecke? r längs, d quer von a nach b. Liefert kürzesten Weg heraus.
const out = { x: 0, y: 0, depth: 0 };
export function sep(a, b, r, d) {
  const A = a.box, B = b.box, ca = Math.cos(a.psi), sa = Math.sin(a.psi), cb = Math.cos(b.psi), sb = Math.sin(b.psi); let best = 1e9;
  for (const [x, y] of [[ca, sa], [-sa, ca], [cb, sb], [-sb, cb]]) {
    const c = r * x + d * y, o = A.l * Math.abs(ca * x + sa * y) + A.w * Math.abs(ca * y - sa * x) + B.l * Math.abs(cb * x + sb * y) + B.w * Math.abs(cb * y - sb * x) - Math.abs(c);
    if (o <= 0) return null; if (o < best) { best = o; const s = c < 0 ? -1 : 1; out.x = x * s; out.y = y * s; }
  }
  out.depth = best; return out;
}
// Wie tief steckt der tiefste Punkt im Boden? p: Straße an der Stelle, y0: Höhe der Straße dort
export function sink(e, p, y0, hAt) {
  const g = e.g, G = g.position; let m = 0; const near = Math.abs(e.d) < 13 || p.kind === 1;
  for (const [x, y, z] of e.box.hull) {
    v.set(x, y, z).applyEuler(g.rotation).add(G); const a = (v.x - G.x) * p.tx + (v.z - G.z) * p.tz, q = (v.z - G.z) * p.tx - (v.x - G.x) * p.tz;
    const h = near && Math.abs(e.d + q) < 9.4 || p.kind === 1 ? y0 + p.gr * a - p.bank * q : hAt(v.x, v.z); if (h - v.y > m) m = h - v.y;
  }
  return Math.min(m, 2.6);
}
