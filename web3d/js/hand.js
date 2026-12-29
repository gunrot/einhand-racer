// Rechte Hand am Lenkradkranz: weiche Hülle um die Knochen (Abstandsfunktion, daraus ein Netz), dazu Nägel.
// Achsen wie im Lenkrad: +x zur Nabe, +y oben, +z vom Fahrer weg. Nullpunkt = Mitte des Kranzes bei „3 Uhr“, Maße in Metern.
import { THREE } from './util.js';

const V = (x, y, z) => new THREE.Vector3(x, y, z);
export const WRIST = V(-.043, -.047, -.082);
// Gelenke vom Grundgelenk bis zur Kuppe und die Dicke dort
const FINGER = [
  { J: [[-.031, .035, .004], [-.007, .034, .0305], [.0205, .031, .0145], [.0215, .0285, -.0075]], r: [.0104, .0094, .0084, .0073] },
  { J: [[-.034, .0145, .009], [-.006, .0135, .0325], [.0205, .0115, .0150], [.0215, .0100, -.0095]], r: [.0106, .0097, .0087, .0076] },
  { J: [[-.033, -.0060, .006], [-.006, -.0065, .0315], [.0200, -.0080, .0145], [.0212, -.0085, -.0085]], r: [.0102, .0092, .0082, .0072] },
  { J: [[-.030, -.0250, .000], [-.007, -.0250, .0270], [.0180, -.0260, .0130], [.0200, -.0260, -.0050]], r: [.0092, .0081, .0072, .0063] },
];
const DAUMEN = { J: [[-.031, -.027, -.058], [-.0205, .006, -.0425], [-.0045, .0335, -.0312], [.0030, .0555, -.0268]], r: [.0152, .0122, .0107, .0093] };
const HAND = [ // Mittelhand, Ballen, Haut zwischen Daumen und Zeigefinger, Handgelenk
  [[-.038, -.026, -.062], [-.031, .035, .004], .0125, .0104], [[-.041, -.034, -.064], [-.034, .0145, .009], .0125, .0106], [[-.041, -.043, -.064], [-.033, -.006, .006], .0125, .0102], [[-.039, -.050, -.062], [-.030, -.025, 0], .0125, .0095],
  [[-.034, -.050, -.056], [-.028, -.026, -.010], .0135, .0105], [[-.030, -.018, -.044], [-.028, .012, -.006], .012, .010], [[-.022, .010, -.032], [-.030, .028, -.008], .0075, .0080],
  [[-.040, -.030, -.066], [-.043, -.040, -.092], .0175, .0180], [[-.041, -.046, -.060], [-.044, -.054, -.086], .0165, .0175],
];
const R = .168, KRANZ = .0155;
export const kap = (a, b, ra, rb, t = 0) => { const x = b[0] - a[0], y = b[1] - a[1], z = b[2] - a[2]; return [...a, x, y, z, 1 / (x * x + y * y + z * z), ra, rb - ra, t]; }; // t: Taille in der Mitte
const kette = f => [0, 1, 2].map(i => kap(f.J[i], f.J[i + 1], f.r[i], f.r[i + 1], f !== DAUMEN ? .0030 : i ? .0048 : .002));
const SF = FINGER.map(f => { const s = kette(f), m = [0, 1, 2].map(k => (Math.min(...f.J.map(j => j[k])) + Math.max(...f.J.map(j => j[k]))) / 2); s.m = m; s.u = Math.max(...f.J.map((j, i) => Math.hypot(j[0] - m[0], j[1] - m[1], j[2] - m[2]) + f.r[i])); return s; }), SD = kette(DAUMEN), SH = HAND.map(a => kap(...a));
export const sd = (s, x, y, z) => { x -= s[0]; y -= s[1]; z -= s[2]; const t = Math.min(1, Math.max(0, (x * s[3] + y * s[4] + z * s[5]) * s[6])), a = x - s[3] * t, b = y - s[4] * t, c = z - s[5] * t; return Math.sqrt(a * a + b * b + c * c) - s[7] - s[8] * t + s[9] * t * (1 - t); };
export const smin = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h * h * k * .25; };
const reihe = (L, k, x, y, z) => { let d = sd(L[0], x, y, z); for (let i = 1; i < L.length; i++) d = smin(d, sd(L[i], x, y, z), k); return d; };
const kranz = (x, y, z) => { const a = Math.sqrt((x - R) * (x - R) + y * y) - R; return Math.sqrt(a * a + z * z) - KRANZ; };
function dist(x, y, z) {
  const h = smin(reihe(SH, .011, x, y, z), reihe(SD, .004, x, y, z), .012); let f = 1; for (const s of SF) { const a = x - s.m[0], b = y - s.m[1], c = z - s.m[2], u = Math.sqrt(a * a + b * b + c * c) - s.u; if (u > h + .008 || u > f + .004) continue; /* zu weit weg */ f = smin(f, reihe(s, .003, x, y, z), .0016); }
  return -smin(-smin(h, f, .006), kranz(x, y, z), .002); // der Kranz drückt sich ins Fleisch
}
// Sehnen und Adern: Linien, die außen auf die Haut gelegt werden. [Punkte, Blickrichtung nach innen, Höhe, Breite, Ader?]
const LINIEN = [
  [[[-.036, -.034, -.080], [-.028, -.014, -.066], [-.019, .008, -.050], [-.010, .024, -.040]], [.25, -.1, 1], .0011, .0026, 0], // Daumenstrecker
  [[[-.046, -.030, -.082], [-.044, -.012, -.060], [-.040, .010, -.036], [-.036, .024, -.014]], [1, -.5, .5], .0009, .0024, 0], // Zeigefingerstrecker
  [[[-.040, -.030, -.088], [-.040, -.018, -.066], [-.032, .002, -.044], [-.034, .018, -.026]], [.6, -.6, .8], .0008, .0017, 1],
  [[[-.040, -.018, -.066], [-.046, -.010, -.050], [-.045, .006, -.030]], [1, -.4, .4], .0008, .0016, 1],
].map(([P, n, h, b, ader]) => { n = V(...n).normalize(); const Q = []; for (let i = 0; i < P.length - 1; i++) for (let k = 0; k < 5; k++) { const p = V(...P[i]).lerp(V(...P[i + 1]), k / 5).addScaledVector(n, -.03); for (let j = 0; j < 30; j++) p.addScaledVector(n, dist(p.x, p.y, p.z) * .8); Q.push(p.toArray()); } const n1 = Q.length - 1; for (let g = 0; g < 3; g++) for (let i = 1; i < n1; i++) Q[i] = Q[i].map((v, k) => (Q[i - 1][k] + 2 * v + Q[i + 1][k]) / 4); return { S: Q.slice(1).map((q, i) => { const s = kap(Q[i], q, 0, 0); s.a = i / n1; s.e = 1 / n1; return s; }), h, b, ader }; });
const linie = (L, x, y, z) => { let d = 1, u = 0; for (const s of L.S) { const e = sd(s, x, y, z); if (e < d) { d = e; u = s.a + s.e * Math.min(1, Math.max(0, ((x - s[0]) * s[3] + (y - s[1]) * s[4] + (z - s[2]) * s[5]) * s[6])); } } d /= L.b; return Math.exp(-d * d) * Math.min(1, 6 * u * (1 - u)); }; // läuft an beiden Enden aus
const nahL = p => LINIEN.filter(L => linie(L, p.x, p.y, p.z) > .002);
const fein = (L, x, y, z) => { let d = dist(x, y, z); for (const l of L) d -= l.h * linie(l, x, y, z); return d; };
const grad = (p, L = [], e = .0005) => V(fein(L, p.x + e, p.y, p.z) - fein(L, p.x - e, p.y, p.z), fein(L, p.x, p.y + e, p.z) - fein(L, p.x, p.y - e, p.z), fein(L, p.x, p.y, p.z + e) - fein(L, p.x, p.y, p.z - e)).normalize();

// Netz um dist = 0: Raster ab O mit Zellen S und N Punkten je Achse. Folgt von ein paar Startzellen aus der Haut, der Rest des Rasters wird nie gerechnet
// shortcut: Startzellen nur in jeder vierten Reihe, ein loses Teil unter 4 Zellen Höhe und Tiefe kann fehlen, dann jede Reihe absuchen
export function netz(dist, S, O, [A, B, C]) {
  const F = A * B, D = new Float32Array(F * C).fill(NaN), id = new Int32Array(F * C).fill(-1), ecke = [0, 1, A, A + 1, F, F + 1, F + A, F + A + 1], Z = [];
  const wert = (i, j, k) => { const c = i + A * j + F * k; if (D[c] !== D[c]) D[c] = dist(O[0] + i * S, O[1] + j * S, O[2] + k * S); return D[c]; };
  const maske = (i, j, k) => { let m = 0; for (let q = 0; q < 8; q++) if (wert(i + (q & 1), j + (q >> 1 & 1), k + (q >> 2)) < 0) m |= 1 << q; return m; }; // Ecken unter der Haut
  const pruef = (i, j, k) => { if (i < 0 || j < 0 || k < 0 || i > A - 2 || j > B - 2 || k > C - 2) return; const c = i + A * j + F * k; if (id[c] !== -1) return; const m = maske(i, j, k); id[c] = -2; if (m && m !== 255) Z.push(c); };
  for (let k = 0; k < C; k += 4) for (let j = 0; j < B; j += 4) for (let i = 0, alt = 0, v = wert(0, j, k); i < A;) { const d = wert(i, j, k); if (d < 0 !== v < 0) for (let q = alt; q < i; q++) pruef(q, j, k); v = d; alt = i; i += Math.max(1, Math.floor(Math.abs(d) / S * .7) | 0); } // weit weg von der Haut in großen Schritten
  for (let h = 0; h < Z.length; h++) { const c = Z[h], i = c % A, j = Math.floor(c / A) % B, k = Math.floor(c / F), m = maske(i, j, k), quer = f => (m & f) !== 0 && (m & f) !== f; if (quer(0x55)) pruef(i - 1, j, k); if (quer(0xaa)) pruef(i + 1, j, k); if (quer(0x33)) pruef(i, j - 1, k); if (quer(0xcc)) pruef(i, j + 1, k); if (quer(0x0f)) pruef(i, j, k - 1); if (quer(0xf0)) pruef(i, j, k + 1); }
  Z.sort((a, b) => a - b); const P = [], I = [], E = [[0, 1], [0, 2], [0, 4], [1, 3], [1, 5], [2, 3], [2, 6], [3, 7], [4, 5], [4, 6], [5, 7], [6, 7]];
  for (const c of Z) {
    const i = c % A, j = Math.floor(c / A) % B, k = Math.floor(c / F); let n = 0, x = 0, y = 0, z = 0;
    for (const [a, b] of E) { const u = D[c + ecke[a]], v = D[c + ecke[b]]; if (u < 0 === v < 0) continue; const t = u / (u - v); x += (a & 1) + t * ((b & 1) - (a & 1)); y += (a >> 1 & 1) + t * ((b >> 1 & 1) - (a >> 1 & 1)); z += (a >> 2) + t * ((b >> 2) - (a >> 2)); n++; }
    id[c] = P.length; P.push(V(O[0] + (i + x / n) * S, O[1] + (j + y / n) * S, O[2] + (k + z / n) * S));
  }
  for (const c of Z) { // je Kante durch die Haut ein Viereck aus den vier Zellen daran
    const a = D[c] < 0, q = (b, w, x, y, z) => { if (D[b] < 0 === a) return; a ? I.push(id[w], id[x], id[y], id[w], id[y], id[z]) : I.push(id[w], id[y], id[x], id[w], id[z], id[y]); };
    if (c % A && Math.floor(c / A) % B && c >= F) { q(c + 1, c - A - F, c - F, c, c - A); q(c + A, c - 1 - F, c - 1, c, c - F); q(c + F, c - 1 - A, c - A, c, c - 1); }
  }
  return { P, I };
}
export function handNetz() {
  const { P, I } = netz(dist, .0027, [-.076, -.086, -.118], [43, 60, 64]);
  const pos = [], nor = [], col = [], falt = [], glied = [...FINGER, DAUMEN];
  for (const p of P) {
    const L = nahL(p); p.addScaledVector(grad(p, L), -fein(L, p.x, p.y, p.z)); const n = grad(p, L); let ad = 0; for (const l of L) if (l.ader) ad = Math.max(ad, linie(l, p.x, p.y, p.z)); pos.push(p.x, p.y, p.z); nor.push(n.x, n.y, n.z);
    let ao = 1; for (const e of [.004, .009, .018]) { const q = p.clone().addScaledVector(n, e); ao *= .45 + .55 * Math.min(1, Math.max(0, Math.min(dist(q.x, q.y, q.z), kranz(q.x, q.y, q.z)) / e)); }
    let s = 1, m = 0, rot = 0; glied.forEach((g, i) => { for (const k of [1, 2, 3]) { const j = V(...g.J[k]), l = p.distanceTo(j); rot = Math.max(rot, Math.exp(-l * l / 1.5e-4) * (k === 3 ? 1 : .7)); if (k === 3 || l > .016 || i === 4 && k === 1) continue; const a = V(...g.J[k + 1]).sub(V(...g.J[k - 1])).normalize(), t = p.clone().sub(j).dot(a); if (Math.abs(t) < Math.abs(s)) { s = t; m = i === 4 ? 1 : .55; } } });
    col.push(ao, rot, ad); falt.push(s * 1000, m);
  }
  const g = new THREE.BufferGeometry(), A = (k, a, n) => g.setAttribute(k, new THREE.Float32BufferAttribute(a, n)); A('position', pos, 3); A('normal', nor, 3); A('haut', col, 3); A('falte', falt, 2); g.setIndex(I); return g;
}
// Nägel: gewölbte Plättchen, von außen auf die Haut gelegt
export function nagelNetz() {
  const pos = [], col = [], I = [], NU = 18, NV = 14;
  [...FINGER, DAUMEN].forEach((f, i) => {
    const t = V(...f.J[3]), a = t.clone().sub(V(...f.J[2])).normalize(), rho = Math.hypot(t.x - R, t.y), n = t.clone().sub(V(R + (t.x - R) * R / rho, t.y * R / rho, 0)); n.addScaledVector(a, -n.dot(a)).normalize(); const q = V(0, 0, 0).crossVectors(a, n), w = f.r[3] * .74, l = f.r[3] * (i === 4 ? 1.0 : .84), o = pos.length / 3;
    for (let u = 0; u <= NU; u++) for (let v = 0; v <= NV; v++) {
      const U = u / NU * 2 - 1, Q = v / NV * 2 - 1, b = Math.pow(1 - Math.pow(Math.abs(U), 3.2), 1 / 2.6) * .94 + .06 * (1 - U * U), p = t.clone().addScaledVector(a, U * l - f.r[3] * .16).addScaledVector(q, Q * b * w).addScaledVector(n, .02);
      for (let k = 0; k < 24; k++) p.addScaledVector(n, -dist(p.x, p.y, p.z) * .8); const rand = Math.max(Math.abs(Q), Math.abs(U)); p.addScaledVector(n, .0007 - .0005 * Math.pow(rand, 8)); pos.push(p.x, p.y, p.z);
      const vorn = Math.min(1, Math.max(0, (U - .66) / .12)), mond = Math.min(1, Math.max(0, (-.42 - U - .5 * Q * Q) / .16)), bett = U < .7 ? Math.pow(rand, 9) : Math.pow(Math.abs(Q), 9), h = (1 + .20 * vorn + .13 * mond) * (1 - .42 * bett); col.push(h, h * (1 + .08 * vorn + .05 * mond - .12 * bett), h * (1 + .08 * vorn + .06 * mond - .14 * bett)); // freier Rand, Möndchen, dunkles Nagelbett
      if (u < NU && v < NV) { const c = o + u * (NV + 1) + v; I.push(c, c + 1, c + NV + 1, c + 1, c + NV + 2, c + NV + 1); }
    }
  });
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); g.setIndex(I); g.computeVertexNormals(); return g;
}
