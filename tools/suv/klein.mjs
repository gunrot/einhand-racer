// Fasst die Teile je Oberfläche zusammen und vereinfacht sie
import fs from 'node:fs'; import { MeshoptSimplifier as S } from 'meshoptimizer'; await S.ready
const { head } = JSON.parse(fs.readFileSync('raw.json')), bin = fs.readFileSync('raw.bin')
// Oberfläche im Spiel: 10 Lack, 11 Klavierlack, 12 Kunststoff, 13 Chrom, 14 Alu, 15 Scheiben, 16 Scheinwerferlicht, 17 Projektor, 18 Rücklicht, 19 klare Abdeckung, 20 Rückfahrlicht; Räder 30 Felge dunkel, 31 Felge glanzgedreht, 32 Reifen, 33 Bremsscheibe, 34 Sattel
const P = { PlainPaint: 10, RoofPaint: 21, Gloss: 11, Black: 12, Cladding: 12, Chrome: 13, Mirror: 13, Alloy: 14, TintedGlass: 15, ClearGlass: 15, LampBeam: 16, Projector: 17, RedLight: 18, RedLens: 18, RubyGlass: 18, LampCover: 19, ReverseLamp: 20, Signal: 20, Writing: 13 }
const R = { PlainRim: 30, RimFace: 31, Black: 30, Rubber: 32, Steel: 33, DarkMetal: 33 }
const tol = { 10: .0007, 21: .0007, 11: .0012, 12: .003, 13: .0026, 14: .0018, 15: .0008, 16: .006, 17: .002, 18: .0035, 19: .0012, 20: .002, 30: .0011, 31: .0008, 32: .0010, 33: .0015, 34: .003 }
const out = [], sum = {}
for (const h of head) {
  const wheel = /^(Rim|Tyre|Disc|Caliper)/.test(h.a); if (wheel && !h.a.endsWith('FL')) continue; const part = h.a.startsWith('Caliper') ? 34 : wheel ? R[h.m] : P[h.m]; if (!part) throw h.m
  const v = new Float32Array(bin.buffer.slice(bin.byteOffset + h.off, bin.byteOffset + h.off + h.v * 24)), ix = new Uint32Array(bin.buffer.slice(bin.byteOffset + h.off + h.v * 24, bin.byteOffset + h.off + h.v * 24 + h.i * 4))
  const grob = [13, 16, 17, 18, 20].includes(part), m = new Map(), re = new Uint32Array(h.v), pos = [], nor = []; for (let i = 0; i < h.v; i++) { const k = [v[i * 6], v[i * 6 + 1], v[i * 6 + 2]].map(x => Math.round(x * (grob ? 1200 : 2e4))).join() + '|' + [v[i * 6 + 3], v[i * 6 + 4], v[i * 6 + 5]].map(x => Math.round(x * (grob ? 2 : 12))).join(); let j = m.get(k); if (j === undefined) { j = m.size; m.set(k, j); pos.push(v[i * 6], v[i * 6 + 1], v[i * 6 + 2]); nor.push(v[i * 6 + 3], v[i * 6 + 4], v[i * 6 + 5]) } re[i] = j }
  const I = []; for (let i = 0; i < h.i; i += 3) { const a = re[ix[i]], b = re[ix[i + 1]], c = re[ix[i + 2]]; if (a !== b && b !== c && a !== c) I.push(a, b, c) }
  const p = new Float32Array(pos), n = new Float32Array(nor); let [r] = S.simplifyWithAttributes(new Uint32Array(I), p, 3, n, 3, part === 10 || part === 21 || part === 15 ? [.010, .010, .010] : [.006, .006, .006], null, 0, tol[part], part >= 30 || part === 10 ? ['ErrorAbsolute'] : ['ErrorAbsolute', 'Prune'])
  const lim = { 16: 1400, 13: 1500, 18: 2600, 17: 100, 12: 4200, 14: 900 }[part]; if (!wheel && lim && r.length / 3 > lim) { const f = part === 12 ? S.simplify(r, p, 3, lim * 3, .02, ['ErrorAbsolute', 'Prune']) : S.simplifySloppy(r, p, 3, null, lim * 3, .05); console.log(h.a, h.m, r.length / 3, '->', f[0].length / 3, f[1]); r = f[0] }
  out.push({ part, wheel, p: Buffer.from(p.buffer), n: Buffer.from(n.buffer), i: Buffer.from(new Uint32Array(r).buffer), nv: p.length / 3, ni: r.length }); const s = sum[part] ||= [0, 0]; s[0] += h.i / 3; s[1] += r.length / 3 }
console.log(sum, Object.values(sum).reduce((a, b) => a + b[1], 0)); fs.writeFileSync('k.json', JSON.stringify(out.map(({ part, wheel, nv, ni }) => ({ part, wheel, nv, ni })))); fs.writeFileSync('k.bin', Buffer.concat(out.flatMap(o => [o.p, o.n, o.i])))
