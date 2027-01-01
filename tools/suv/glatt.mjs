// Läuft nach pack.py: Beim Vereinfachen verlieren glatte Flächen ihre inneren Punkte, die Dreiecke reichen dann bis an die Rundung am Rand
// und spiegeln im Zickzack. Hier bekommt jede Ecke, deren Richtung nicht zu ihrer Fläche passt, das Mittel der Nachbarflächen.
import assert from 'node:assert/strict'; import { readFileSync, writeFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url';
const DATEI = fileURLToPath(new URL('../../web3d/models/suv.bin', import.meta.url)), TEILE = [10, 11] /* Lack, Klavierlack */, KNICK = Math.cos(40 / 57.3), PASST = Math.cos(20 / 57.3);
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], norm = a => { const l = Math.hypot(...a) || 1; return a.map(v => v / l); };
// p, n, t, a: Lage, Richtung, Teil, Verdeckung je Ecke, x: Dreiecke. Liefert dasselbe mit neuen Richtungen
export function glatt({ p, n, t, a, x }) {
  const P = i => [p[i * 3], p[i * 3 + 1], p[i * 3 + 2]], N = i => norm([n[i * 3], n[i * 3 + 1], n[i * 3 + 2]]), F = [], an = new Map(), ort = i => t[i] + '|' + P(i);
  for (let k = 0; k < x.length; k += 3) { if (!TEILE.includes(t[x[k]])) continue; const I = [x[k], x[k + 1], x[k + 2]], [A, B, C] = I.map(P), u = B.map((v, i) => v - A[i]), w = C.map((v, i) => v - A[i]); let c = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]; if (I.reduce((s, i) => s + dot(c, N(i)), 0) < 0) c = c.map(v => -v); /* einzelne Dreiecke sind andersherum gewickelt */ F[k] = c; for (const i of I) { const o = ort(i); an.has(o) ? an.get(o).push(c) : an.set(o, [c]); } }
  const neu = { p: [], n: [], t: [], a: [], x: [] }, schon = new Map();
  x.forEach((i, k) => { let r = [n[i * 3], n[i * 3 + 1], n[i * 3 + 2]]; const c = F[k - k % 3]; if (c && dot(c, c)) { const f = norm(c), m = norm(an.get(ort(i)).filter(d => dot(norm(d), f) > KNICK).reduce((s, d) => s.map((v, q) => v + d[q]), [0, 0, 0])); if (dot(m, N(i)) < PASST) r = m.map(v => Math.round(v * 127)); }
    const s = [P(i), r, t[i], a[i]].join(); let j = schon.get(s); if (j === undefined) { schon.set(s, j = schon.size); neu.p.push(...P(i)); neu.n.push(...r); neu.t.push(t[i]); neu.a.push(a[i]); } neu.x.push(j); });
  return neu;
}
{ // Selbsttest: flaches Quadrat mit schrägen Richtungen wird eben, die Wand im rechten Winkel daneben bleibt, wie sie ist
  const e = glatt({ p: [0, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 0, -1, 0, 1, -1, 0, 0, 0, 0, 1, 0, 0], n: [0, 90, -90, 0, 90, -90, 0, 127, 0, 0, 127, 0, 0, 0, -127, 0, 0, -127, 0, 0, -127, 0, 0, -127], t: Array(8).fill(11), a: Array(8).fill(255), x: [0, 2, 1, 0, 3, 2, 6, 7, 5, 6, 5, 4] });
  for (const [k, i] of e.x.entries()) assert.deepEqual(e.n.slice(i * 3, i * 3 + 3).map(v => v + 0), k < 6 ? [0, 127, 0] : [0, 0, -127]);
}
const f = readFileSync(DATEI), b = f.buffer.slice(f.byteOffset, f.byteOffset + f.length), l = new DataView(b).getUint32(0, true), head = JSON.parse(new TextDecoder().decode(new Uint8Array(b, 4, l)).trim()), teile = []; let o = 4 + l;
const lies = (T, n) => { const r = new T(b, o, n); o += r.byteLength + 3 & ~3; return r; }, voll = q => Buffer.concat([Buffer.from(q.buffer), Buffer.alloc(-q.byteLength & 3)]);
for (const h of head) { const d = { p: lies(Int16Array, h.v * 3), n: lies(Int8Array, h.v * 3), t: lies(Uint8Array, h.v), a: lies(Uint8Array, h.v), x: lies(Uint16Array, h.i) }, g = h.n === 'body' ? glatt(d) : d, v = g.t.length; assert.ok(v < 65536); console.log(h.n, 'Ecken', h.v, '->', v); h.v = v; teile.push(voll(Int16Array.from(g.p)), voll(Int8Array.from(g.n)), voll(Uint8Array.from(g.t)), voll(Uint8Array.from(g.a)), voll(Uint16Array.from(g.x))); }
let k = JSON.stringify(head); k = k.padEnd(k.length + (-k.length & 3)); const z = Buffer.alloc(4); z.writeUInt32LE(k.length); writeFileSync(DATEI, Buffer.concat([z, Buffer.from(k), ...teile]));
