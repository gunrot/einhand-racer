// Fronten, deren Teile einzeln bekannt sind (F.front, aus tools/fuerth/eckhaus.py): Wand mit echten Öffnungen, Loggien, Rahmen, Geländern
import { THREE } from './util.js';
import { TH } from './themes.js';
import { W } from './light.js';
const dim = c => c.map(v => v * (TH.night ? .45 : 1)); let WEISS, FLIEDER, RAHMEN; const METALL = [.30, .31, .33], DUNKEL = [.05, .055, .06], S = 1.3, HZ = 1.12;
export function fronten(F, { add, geo, plasterMat }) {
  if (!F.front?.length) return; WEISS = dim([.70, .685, .62]); FLIEDER = dim([.315, .29, .385]); RAHMEN = dim([.62, .62, .60]); const mk = () => ({ p: [], n: [], u: [], c: [] }), wand = mk(), glas = mk(), licht = mk();
  for (const L of F.front) {
    const P = (x, y, z) => [L.o[0] + (L.a[0] * x + L.n[0] * z) * S, L.y + y * HZ, L.o[1] + (L.a[1] * x + L.n[1] * z) * S];
    // Viereck aus vier Punkten (x entlang, y hoch, z nach vorn), Normale in denselben Achsen
    const q = (b, pts, n, c) => { const N = [L.a[0] * n[0] + L.n[0] * n[2], n[1], L.a[1] * n[0] + L.n[1] * n[2]], Q = pts.map(p => P(...p)), e = (i, j) => Q[i].map((v, k) => v - Q[j][k]), a = e(1, 0), d = e(2, 0), f = (a[1] * d[2] - a[2] * d[1]) * N[0] + (a[2] * d[0] - a[0] * d[2]) * N[1] + (a[0] * d[1] - a[1] * d[0]) * N[2]; for (const i of f > 0 ? [0, 1, 2, 0, 2, 3] : [0, 2, 1, 0, 3, 2]) { b.p.push(...Q[i]); b.n.push(...N); b.u.push(pts[i][0] + pts[i][2], pts[i][1]); b.c.push(...c); } };
    const vorn = (b, x0, x1, y0, y1, z, c) => q(b, [[x0, y0, z], [x1, y0, z], [x1, y1, z], [x0, y1, z]], [0, 0, 1], c);
    const quer = (x, y0, y1, z0, z1, s, c) => q(wand, [[x, y0, z0], [x, y0, z1], [x, y1, z1], [x, y1, z0]], [s, 0, 0], c), flach = (x0, x1, y, z0, z1, s, c) => q(wand, [[x0, y, z0], [x1, y, z0], [x1, y, z1], [x0, y, z1]], [0, s, 0], c);
    const kasten = (x0, x1, y0, y1, z0, z1, c) => { vorn(wand, x0, x1, y0, y1, z1, c); quer(x0, y0, y1, z0, z1, -1, c); quer(x1, y0, y1, z0, z1, 1, c); flach(x0, x1, y1, z0, z1, 1, c); flach(x0, x1, y0, z0, z1, -1, c); };
    let nr = 0; const scheibe = (x0, x1, y0, y1, z, laden) => { nr++; const h = Math.abs(Math.sin(nr * 12.9898 + L.y) * 43758.5453) % 1, an = TH.night && h < .42; vorn(an ? licht : glas, x0, x1, y0, y1, z, an ? (h < .33 ? [1, .74, .42] : [.75, .85, 1]) : [1, 1, 1]); if (!an && h > .72 && !laden) vorn(wand, x0 + .08, x0 + (x1 - x0) * .38, y0 + .05, y1 - .05, z + .015, [.42, .41, .38]); };
    const rahmen = (x0, x1, y0, y1, z, teil) => { const r = .07; for (const [a, b, c, d] of [[x0, x1, y0, y0 + r], [x0, x1, y1 - r, y1], [x0, x0 + r, y0, y1], [x1 - r, x1, y0, y1], ...(teil ? [[teil - r / 2, teil + r / 2, y0, y1]] : [])]) vorn(wand, a, b, c, d, z, RAHMEN); };
    for (const [w0, w1, z, yb, yt] of L.wand) {
      const T = L.teile.map(t => [t[0], Math.max(t[1], w0), Math.min(t[2], w1), Math.max(t[3], yb), Math.min(t[4], yt), t[5], t[1], t[2]]).filter(t => t[2] - t[1] > .04 && t[4] - t[3] > .04 && (z > -1 || t[3] > 16)), loch = T.filter(t => 'WLOV'.includes(t[0])), farbe = T.filter(t => t[0] === 'P');
      const un = a => [...new Set(a.map(v => Math.round(v * 1000) / 1000))].sort((a, b) => a - b), X = un([w0, w1, ...[...loch, ...farbe].flatMap(t => [t[1], t[2]])]), Y = un([yb, yt, ...[...loch, ...farbe].flatMap(t => [t[3], t[4]])]);
      for (let j = 0; j + 1 < Y.length; j++) { let von = 0, alt = null; const y = (Y[j] + Y[j + 1]) / 2; for (let i = 0; i < X.length; i++) { let c = null; if (i + 1 < X.length) { const x = (X[i] + X[i + 1]) / 2, in_ = t => x > t[1] && x < t[2] && y > t[3] && y < t[4]; if (!loch.some(in_)) c = farbe.some(in_) ? FLIEDER : WEISS; } if (c !== alt) { if (alt) vorn(wand, X[von], X[i], Y[j], Y[j + 1], z, alt); von = i; alt = c; } } }
      if (z > -1) { quer(w0, yb, yt, z - 1.5, z, -1, WEISS); quer(w1, yb, yt, z - 1.5, z, 1, WEISS); } kasten(w0, w1, yt - .02, yt + .07, z - .35, z + .06, METALL);
      for (const [k, x0, x1, y0, y1, m, r0, r1] of T) {
        const li = x0 === r0, re = x1 === r1, leib = (t, c, boden = y0, off) => { if (li) quer(x0, boden, y1, z - t, z, 1, c); if (re && !off) quer(x1, boden, y1, z - t, z, -1, c); flach(x0, x1, y1, z - t, z, -1, c); flach(x0, x1, boden, z - t, z, 1, c); };
        const gel = () => { for (const h of [.12, .30, .48]) kasten(x0, x1, y0 + h, y0 + h + .035, z - .05, z - .01, METALL); };
        if (k === 'W') { leib(.2, WEISS); scheibe(x0, x1, y0, y1, z - .19, y1 - y0 < 1); rahmen(x0, x1, y0, y1, z - .16, x1 - x0 > 1.2 && y1 - y0 > 1 ? x0 + (x1 - x0) * .5 : 0); if (m & 1) gel(); else if (y1 - y0 > .4) kasten(x0 - .05, x1 + .05, y0 - .05, y0, z, z + .07, METALL); }
        else if (k === 'V') { leib(.12, DUNKEL); vorn(wand, x0, x1, y0, y1, z - .11, DUNKEL); for (let y = y0 + .06; y < y1; y += .14) vorn(wand, x0, x1, y, y + .07, z - .04, METALL); }
        else if (k === 'O') { for (const y of [y0, y1]) flach(x0, x1, y, z - .25, z, y === y0 ? 1 : -1, WEISS); quer(x0, y0, y1, z - .25, z, 1, WEISS); quer(x1, y0, y1, z - .25, z, -1, WEISS); gel(); }
        else if (k === 'L') { const b = m & 8 ? y0 - .9 : y0, t = 1.9, zb = z - t, br = x1 - x0; leib(t, WEISS, b, m & 4); vorn(wand, x0, x1, b, y1, zb, WEISS); const g0 = x0 + br * .1, g1 = x1 - br * .1, g = Math.min(b + 2.25, y1 - .12); scheibe(g0, g1, b + .05, g, zb + .02); rahmen(g0, g1, b + .05, g, zb + .04, (g0 + g1) / 2); if (m & 8) q(wand, [[x0, b, z - .15], [x1, b, z - .15], [x1, y0, z - .15], [x0, y0, z - .15]], [0, 0, -1], WEISS); else gel(); if (m & 2) kasten((x0 + x1) / 2 - .05, (x0 + x1) / 2 + .05, b, y1, zb, z - .1, [.46, .45, .47]); }
        else if (k === 'T') { const n = Math.max(2, Math.round((x1 - x0) / .85)), h = (y1 - y0) / 14; for (let i = 0; i < 14; i++) scheibe(x0, x1, y0 + i * h, y0 + (i + 1) * h, z + .13, 1); for (let i = 0; i <= n; i++) { const x = x0 + (x1 - x0) * i / n; kasten(x - .03, x + .03, y0, y1, z, z + .18, METALL); } for (let i = 0; i <= 14; i++) kasten(x0, x1, y0 + i * h - (i % 4 ? .03 : .14), y0 + i * h + (i % 4 ? .03 : .14), z, z + .17, METALL); }
        else if (k === 'D') { scheibe(x0 + .1, x1 - .1, y0, y1 - .1, z + .03, 1); rahmen(x0, x1, y0, y1, z + .05, (x0 + x1) / 2); }
        else if (k === 'C') kasten(x0, x1, y0, y1, z, z + 1.2, METALL);
        else if (k === 'R') kasten(x0, x1, y0, y1, z + .02, z + .12, [.40, .41, .42]);
      }
    }
  }
  add(geo(wand), plasterMat(), 2600);
  add(geo(glas), W(new THREE.MeshStandardMaterial({ color: TH.night ? 0x0c0f13 : 0x2c343b, roughness: .10, metalness: .15 }), null, 'eckglas'), 1200, false);
  if (licht.p.length) add(geo(licht), W(new THREE.MeshStandardMaterial({ color: 0x000000, emissive: 0xffd9a0, emissiveIntensity: .8 }), null, 'ecklicht'), 1500, false);
}
