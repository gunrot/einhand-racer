// Kleine Helfer: Zufall, Kurven, Netze zusammenfügen.
import * as THREE from '../vendor/three.min.js';
export { THREE };
// Bodenbild der Karten: einmal laden und behalten, erst danach wird die Strecke gebaut
export const BODEN = {};
export async function ladeBoden(n) {
  if (BODEN[n]?.ok) return; let t, ok = true; try { t = await new THREE.TextureLoader().loadAsync('tex/' + n + '.jpg'); } catch { ok = false; t = new THREE.DataTexture(new Uint8Array([96, 104, 72, 255]), 1, 1); }
  t.ok = ok; t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; t.flipY = false; t.needsUpdate = true; BODEN[n] = t;
}
export const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
export const damp = (a, b, k, dt) => lerp(a, b, 1 - Math.exp(-k * dt));
export function rng(seed) { let s = seed >>> 0; return () => { s = (s + 0x6D2B79F5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

const hash = (x, y) => { let h = Math.imul(x, 374761393) + Math.imul(y, 668265263) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
export function noise2(x, y) {
  const ix = Math.floor(x), iy = Math.floor(y), fx = x - ix, fy = y - iy;
  const u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy);
  return lerp(lerp(hash(ix, iy), hash(ix + 1, iy), u), lerp(hash(ix, iy + 1), hash(ix + 1, iy + 1), u), v);
}
export function fbm(x, y, o = 5) { let a = .5, s = 0, n = 0; for (let i = 0; i < o; i++) { s += a * noise2(x, y); n += a; a *= .5; const t = x * 1.6 - y * 1.2; y = x * 1.2 + y * 1.6; x = t; } return s / n; }
export function ridged(x, y, o = 5) { let a = .5, s = 0, n = 0, w = 1; for (let i = 0; i < o; i++) { let v = 1 - Math.abs(noise2(x, y) * 2 - 1); v *= v * w; w = clamp(v * 2, 0, 1); s += a * v; n += a; a *= .5; const t = x * 1.6 - y * 1.2; y = x * 1.2 + y * 1.6; x = t; } return s / n; }

// Glatte Kurve durch Stützpunkte [[x,y],...] (monoton-kubisch, schwingt nicht über)
export function curve(pts) {
  const n = pts.length, X = pts.map(p => p[0]), Y = pts.map(p => p[1]), d = [], m = [];
  for (let i = 0; i < n - 1; i++) d.push((Y[i + 1] - Y[i]) / (X[i + 1] - X[i]));
  m.push(d[0]); for (let i = 1; i < n - 1; i++) m.push(d[i - 1] * d[i] <= 0 ? 0 : 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])); m.push(d[n - 2]);
  return x => {
    if (x <= X[0]) return Y[0]; if (x >= X[n - 1]) return Y[n - 1];
    let i = 0; while (x > X[i + 1]) i++;
    const h = X[i + 1] - X[i], t = (x - X[i]) / h, t2 = t * t, t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * Y[i] + (t3 - 2 * t2 + t) * h * m[i] + (-2 * t3 + 3 * t2) * Y[i + 1] + (t3 - t2) * h * m[i + 1];
  };
}
// Geometrien (mit optionaler Matrix) zu einer verschmelzen; attrs nennt die Attribute
export function merge(list, attrs = ['position', 'normal', 'uv']) {
  let nv = 0, ni = 0; const L = [];
  for (const e of list) { const g = e.g || e; const m = e.m; const p = g.attributes.position; const idx = g.index ? g.index.array : null; L.push([g, m, idx, e]); nv += p.count; ni += idx ? idx.length : p.count; }
  const out = {}, sizes = {}; for (const a of attrs) { sizes[a] = a === 'uv' ? 2 : (a === 'part' ? 1 : 3); out[a] = new Float32Array(nv * sizes[a]); }
  const I = new Uint32Array(ni); let vo = 0, io = 0; const v = new THREE.Vector3(), nm = new THREE.Matrix3();
  for (const [g, m, idx, e] of L) {
    const c = g.attributes.position.count; if (m) nm.getNormalMatrix(m); const flip = m && m.determinant() < 0;
    for (const a of attrs) {
      const s = sizes[a], src = g.attributes[a]; if (src?.array.length === c * s && !(m && (a === 'position' || a === 'normal'))) { out[a].set(src.array, vo * s); continue; } // nichts zu drehen: am Stück kopieren
      for (let i = 0; i < c; i++) {
        if (a === 'part') { out[a][vo + i] = src ? src.array[i] : (e.part || 0); continue; }
        if (a === 'color' && !src) { const k = e.color || [1, 1, 1]; out[a].set(k, (vo + i) * 3); continue; }
        if (!src) continue;
        if (s === 2) { out[a][(vo + i) * 2] = src.array[i * 2]; out[a][(vo + i) * 2 + 1] = src.array[i * 2 + 1]; continue; }
        v.fromArray(src.array, i * 3); if (m && a === 'position') v.applyMatrix4(m); else if (m && a === 'normal') v.applyMatrix3(nm).normalize();
        const o = out[a], j = (vo + i) * 3; o[j] = v.x; o[j + 1] = v.y; o[j + 2] = v.z;
      }
    }
    const k = idx ? idx.length : c;
    for (let i = 0; i < k; i += 3) { const a = idx ? idx[i] : i, b = idx ? idx[i + 1] : i + 1, d = idx ? idx[i + 2] : i + 2; I[io + i] = a + vo; I[io + i + 1] = (flip ? d : b) + vo; I[io + i + 2] = (flip ? b : d) + vo; }
    vo += c; io += k;
  }
  const r = new THREE.BufferGeometry(); for (const a of attrs) r.setAttribute(a, new THREE.BufferAttribute(out[a], sizes[a])); r.setIndex(new THREE.BufferAttribute(I, 1)); return r;
}
export const M = (x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0, sx = 1, sy = sx, sz = sx) => new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(rx, ry, rz)), new THREE.Vector3(sx, sy, sz));
// Art eines Wandteils im Rotwert, gelesen in plasterMat() in world.js
export const art = (nr, c) => [c[0] + 2 * nr, c[1], c[2]];
