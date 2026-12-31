// Spielregeln der weiteren Routen im Lianental: Krokodile in der Furt (TH.kroko), Steinkugel (TH.kugel).
// Den Krokodilen passiert nichts: Sie schnappen und tauchen wieder ab.
import { THREE, clamp, lerp, smooth, noise2, merge, M } from './util.js';
import { track as T, LEN, pos, terrain } from './track.js';
import { TH } from './themes.js';
import { W, nurNah } from './light.js';
import { huelle } from './gartentiere.js';
import { nass } from './tiere.js';
import { HASH } from './detroit.js';
const V = (x, y, z) => new THREE.Vector3(x, y, z), rel = (a, b) => { let d = (a - b) % LEN; if (d > LEN / 2) d -= LEN; if (d < -LEN / 2) d += LEN; return d; };
export const RK = 3.4, OBEN = [-22.6, 6.7]; // Radius der Kugel; ihr Platz auf der Rutsche (Querlage, Höhe), gebaut in rutsche() in urwaldbau.js
const TEMPO = { leicht: 60, normal: 66, schwer: 71 }, LAUERT = 15.5, BISS = 3.6; // Kugel in m/s; Querlage der Schnauze beim Lauern und beim Biss
let S = null; // Zustand der laufenden Szene, sonst null
const _a = V(0, 0, 0), _q = new THREE.Quaternion(), _v = V(0, 0, 0), m4 = new THREE.Matrix4(), m5 = new THREE.Matrix4();
// ---------------- Formen ----------------
// Krokodil nach Fotos eines Nilkrokodils, Schnauze nach +z, Nullpunkt im Kiefergelenk, 13 m lang. Zweites Teil = Schädel mit Oberkiefer, dreht sich um das Gelenk
const kurve = (T, z) => { let i = 0; while (i < T.length - 2 && z > T[i + 1][0]) i++; const [a, u] = T[i], [b, v] = T[i + 1]; return lerp(u, v, smooth(a, b, z)); };
// Oberkiefer: halbe Breite, Oberkante, Zahnlinie über der Länge. Nasenhöcker vorn, dahinter die Kerbe für den großen Zahn des Unterkiefers
const OB = [[-.6, .40], [.05, .73], [.45, .68], [1.0, .49], [1.5, .385], [1.9, .40], [2.2, .35], [2.5, .255], [2.8, .32], [3.0, .27], [3.13, .02]], OH = [[-.6, .16], [.05, .49], [.55, .50], [.95, .36], [1.5, .27], [2.1, .23], [2.5, .19], [2.8, .29], [3.0, .20], [3.13, .02]], OT = [[-.6, -.10], [.3, -.10], [.7, -.13], [1.15, -.03], [1.85, -.14], [2.45, .03], [2.85, -.08], [3.13, 0]];
const UB = [[-.6, .70], [0, .72], [.5, .62], [1.0, .46], [1.6, .35], [2.2, .27], [2.6, .28], [2.9, .22], [3.07, .02]], UT = [[-.6, .10], [0, -.12], [.7, -.17], [1.15, -.08], [1.85, -.18], [2.45, -.02], [2.85, -.11], [3.07, -.12]], UU = [[-.6, -.78], [0, -.70], [.6, -.56], [1.2, -.44], [2.0, -.36], [2.6, -.33], [2.9, -.27], [3.07, -.14]];
const ZO = [[3.02, .13], [2.93, .19], [2.80, .27], [2.66, .13], [2.32, .12], [2.18, .16], [2.04, .20], [1.86, .31], [1.68, .18], [1.50, .12], [1.33, .14], [1.15, .16], [.98, .13], [.82, .11]], ZU = [[2.96, .22], [2.83, .12], [2.70, .13], [2.47, .33], [2.30, .13], [2.12, .10], [1.96, .10], [1.62, .17], [1.46, .20], [1.28, .15], [1.10, .12], [.92, .10]]; // Zähne [Lage, Länge]
function krokodil() {
  const ei = (x, y, z, B, H, T, zmax) => { const w = Math.max(.01, kurve(B, z)), o = kurve(H, z), u = kurve(T, z), h = Math.max(.01, (o - u) / 2); return Math.max((Math.pow(Math.pow(Math.abs(x) / w, 2.7) + Math.pow(Math.abs(y - (o + u) / 2) / h, 2.7), 1 / 2.7) - 1) * Math.min(w, h), z - zmax, -.6 - z); }, sm = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h * h * k * .25; };
  const hell = [.50, .47, .33], fleisch = [.52, .37, .20], ruecken = [.185, .180, .125], fleck = [.075, .076, .055], mix = (a, b, k) => a.map((v, i) => lerp(v, b[i], k));
  const farbe = oben => (x, y0, z, n) => { const y = y0 - 2, f = noise2(x * 1.7 + 9, z * 1.1 + y), c = mix(mix(hell, ruecken, smooth(-.55, .25, n.y + (f - .5) * .5)), fleck, smooth(.52, .72, noise2(x * 2.1 + 40, z * 1.5 + 7)) * smooth(-.2, .4, n.y) * .75); if (z < (oben ? -.45 : .05)) return c; const W = kurve(oben ? OB : UB, z) * .86; const innen = oben ? smooth(-.35, -.75, n.y) : smooth(.3, .7, n.y) * smooth(-.6, -.35, y); return mix(c, fleisch, innen * smooth(W, W * .8, Math.abs(x))); };
  // Rückenplatten: sechs Reihen niedriger, gekielter Höcker, auf dem Schwanz zwei hohe Kämme, die hinten zu einem werden
  const platten = (x, y, z) => { if (z > -1.15 || y < .1) return 0; const s = smooth(-6.6, -7.6, z), mitte = .5 * smooth(-6.4, -8.6, z) - .7 * smooth(-8.6, -10.6, z), r = (z + .04 * Math.sin(x * 9)) / .37, k = Math.floor(r), l = r - k, u = Math.abs(x - mitte), c = Math.floor(x / .29), q = Math.abs(x / .29 - c - .5), j = .65 + .7 * noise2(c * 1.7 + 3, k * .9 + 11), hoch = 1 - Math.pow(Math.abs(l - .38) * 1.65, 2); if (hoch < 0) return 0; return Math.max((1 - s) * .115 * j * hoch * Math.max(0, 1 - q * 1.9) * smooth(.95, .7, u), smooth(-5.2, -6.6, z) * lerp(.20, .34, s) * j * hoch * Math.max(0, 1 - Math.abs(u - .22 * (1 - s)) / .10)); };
  const K = []; for (const s of [-1, 1]) { K.push([[s * .27, -.02, -.34], [s * .24, -.02, -1.1], .50, .62], [[s * .24, -.02, -1.1], [s * .24, -.04, -1.9], .62, .72]); // Hals: so breit und hoch wie der Schädel, der darin steckt
    K.push([[s * .22, -.05, -1.5], [s * .42, -.02, -3.0], .70, .80], [[s * .42, -.02, -3.0], [s * .40, -.02, -4.6], .82, .82], [[s * .40, -.02, -4.6], [s * .10, 0, -6.3], .80, .58]);
    for (const [z, d, r] of [[-2.4, .75, .27], [-5.3, -.65, .34]]) { K.push([[s * .95, -.18, z], [s * 1.65, -.42, z - d * .5], r, r * .72, .16], [[s * 1.65, -.42, z - d * .5], [s * 1.85, -.92, z + d * .35], r * .72, r * .5, .12]); for (const f of [-.42, -.12, .18, .46]) K.push([[s * 1.85, -.96, z + d * .35], [s * (1.95 + .32 * Math.cos(f * 2)), -1.02, z + d * .35 + .42 + f * .55 - .2], .10, .05, .08]); } }
  K.push([[0, 0, -6.3], [.5, .05, -8.6], .58, .33], [[.5, .05, -8.6], [-.2, .08, -10.6], .33, .07], [[0, -.45, .55], [0, -.42, -.5], .34, .50]);
  const O = []; for (const s of [-1, 1]) O.push([[s * .33, .47, .98], [s * .46, .48, .50], .06, .10], [[s * .46, .48, .50], [s * .50, .34, .02], .095, .06], [[s * .075, .29, 2.86], [s * .075, .30, 2.74], .06, .07], [[s * .60, .02, .1], [s * .56, .0, -.35], .16, .16]);
  const H = (B, k, S, oben, form, kasten) => huelle(B.map(([a, b, ...q]) => [[a[0], a[1] + 2, a[2]], [b[0], b[1] + 2, b[2]], ...q]), k, S, farbe(oben), null, (d, x, y, z) => form(d, x, y - 2, z), kasten).translate(0, -2, 0); // huelle() schneidet unter y = 0 ab
  const leib = H(K, .30, .075, 0, (d, x, y, z) => { if (z > -1.0) { let e = ei(x, y, z, UB, UT, UU, 3.07); e = Math.max(e, .10 * smooth(.9, .4, Math.abs(x) / kurve(UB, z)) * smooth(-.1, .4, z) - (kurve(UT, z) - y)); /* Mulde der Zunge */ d = sm(Math.max(d, z > .1 ? y - kurve(UT, z) + .06 : -9), e, .16); } return d - platten(x, y, z); }, [[-2.6, .75, -10.9], [2.6, 3.3, 3.3]]), kopf = H(O, .10, .055, 1, (d, x, y, z) => { let e = ei(x, y, z, OB, OH, OT, 3.13); return Math.max(sm(d, e, .10), .07 * smooth(.85, .45, Math.abs(x) / kurve(OB, z)) - (y - kurve(OT, z))); }, [[-1.05, 1.5, -.85], [1.05, 2.85, 3.3]]);
  const L = [{ g: leib }], C = [{ g: kopf }], zahn = (A, x, y, z, l, runter, s) => { const k = l * .84 * (.85 + .3 * noise2(z * 7, s * 3 + 5)), g = new THREE.CylinderGeometry(.006, .055 + k * .13, k + .07, 7, 3), p = g.attributes.position, F = []; for (let i = 0; i < p.count; i++) { const h = p.getY(i) / (k + .07) + .5; p.setX(i, p.getX(i) - s * h * h * k * .16); F.push(...mix([.40, .29, .15], [.66, .59, .41], smooth(.05, .5, h))); } g.setAttribute('color', new THREE.Float32BufferAttribute(F, 3)); g.computeVertexNormals(); A.push({ g, m: M(x, y + (runter ? -1 : 1) * (k / 2 - .02), z, runter ? Math.PI : 0, 0, (runter ? 1 : -1) * s * .14) }); };
  for (const s of [-1, 1]) { for (const [z, l] of ZO) zahn(C, s * kurve(OB, z) * .86, kurve(OT, z) + .03, z, l, 1, s); for (const [z, l] of ZU) zahn(L, s * kurve(UB, z) * .84, kurve(UT, z) - .03, z, l, 0, s);
    const x = kopf.seite(2.44, .66) - .035; C.push({ g: new THREE.SphereGeometry(.085, 14, 10), m: M(s * x, .44, .66), color: [.16, .13, .035] }, { g: new THREE.SphereGeometry(.05, 8, 6), m: M(s * (x + .055), .445, .67, 0, 0, 0, .7, 1.25, .28), color: [.008, .008, .006] }, { g: new THREE.SphereGeometry(.035, 8, 6), m: M(s * .085, .345, 2.84, 0, 0, 0, .8, .5, 1.2), color: [.012, .012, .01] }); }
  return [L, C].map(X => merge(X, ['position', 'normal', 'uv', 'color']));
}
// Steinkugel mit zwei Bändern und eingemeißelten Feldern, damit man sie rollen sieht
function kugel() {
  const g = new THREE.IcosahedronGeometry(RK, 24), p = g.attributes.position, C = [], v = V(0, 0, 0); for (let i = 0; i < p.count; i++) { v.fromBufferAttribute(p, i).divideScalar(RK); const w = Math.atan2(v.z, v.x), rille = Math.max(smooth(.05, .02, Math.abs(Math.abs(v.y) - .34)), Math.abs(v.y) < .34 ? smooth(.10, .03, Math.abs(Math.sin(w * 5))) : 0, Math.abs(v.y) < .2 && Math.abs(Math.sin(w * 5)) > .55 && Math.abs(v.y) > .08 ? .8 : 0), n = noise2(v.x * 3 + 9, v.y * 3 + v.z * 2), k = (.72 + .5 * n) * (1 - .62 * rille); v.multiplyScalar(RK * (1 - .035 * rille - .03 * n)); p.setXYZ(i, v.x, v.y, v.z); C.push(.50 * k, .485 * k, .40 * k); }
  g.setAttribute('color', new THREE.Float32BufferAttribute(C, 3)); g.computeVertexNormals(); return g;
}
// Haut: unregelmäßige Felder mit dunklen Rissen, am Kopf fein und flach, am Rumpf gröbere, gewölbte Schuppen in Querreihen. Rand = Abstand zwischen nächster und zweitnächster Zelle
const KROHAUT = `float kopf = smoothstep(-.7, .1, vO.z), zahn = step(.34, diffuseColor.g) * step(diffuseColor.r, diffuseColor.g * 1.45) * kopf, fl = smoothstep(1.25, 1.42, diffuseColor.r / diffuseColor.g), nah = smoothstep(75., 25., distance(vWP, cameraPosition));
  vec2 g = q * mix(7.2, 10.5, kopf) + (texture2D(tNoise, q * .09).rg - .5) * 1.6, z0 = floor(g); float d1 = 9., d2 = 9., id = 0.; for (int a = -1; a < 2; a++) for (int b = -1; b < 2; b++) { vec2 c = z0 + vec2(float(a), float(b)); float r1 = hi(c + 140.), r2 = hi(c.yx + 71.); float e = length(c + .5 + (vec2(r1, r2) - .5) * mix(.55, .95, kopf) - g); if (e < d1) { d2 = d1; d1 = e; id = r1; } else d2 = min(d2, e); }
  float ri = smoothstep(.0, mix(.34, .16, kopf), d2 - d1), gr = texture2D(tNoise, q * .16).r, fe = texture2D(tNoise, q * 1.3).g, st = mix(1., mix(.46, .70, kopf), nah * (1. - zahn) * (1. - fl)); diffuseColor.rgb *= mix(st, 1., ri) * mix(1., (.80 + .36 * id) * (.62 + .72 * gr) * (.72 + .5 * fe), 1. - zahn); hh = nah * (1. - zahn) * (1. - fl) * (ri * mix(.020, .008, kopf) * (1. - .5 * d1) + fe * .006);`;
export function spiel(scene) {
  S = null; if (!TH.kroko && !TH.kugel) return; const neu = (g, m) => { const o = new THREE.Mesh(g, m); o.castShadow = o.receiveShadow = true; o.frustumCulled = false; scene.add(o); return nurNah(o); }, stoff = (key, glsl, rauh, relief = '') => W(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: rauh }), s => { // Muster hängt am Teil, nicht am Ort: es wandert und rollt mit
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vO, vON;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvO = position; vON = normal;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tNoise; varying vec3 vO, vON; float hh = 0.;\n' + HASH).replace('#include <color_fragment>', '#include <color_fragment>\n{ vec3 an = abs(vON); vec2 q = an.y > .6 ? vO.xz : an.x > an.z ? vO.zy : vO.xy; ' + glsl + ' }').replace('#include <normal_fragment_maps>', '#include <normal_fragment_maps>\n' + relief); }, 'uws' + key); S = { K: [], B: null };
  if (TH.kroko) { const [l, c] = krokodil(), haut = stoff('kro', KROHAUT, .5, 'vec3 e1 = dFdx(-vViewPosition), e2 = dFdy(-vViewPosition), r1 = cross(e2, normal), r2 = cross(normal, e1); float dt = dot(e1, r1); normal = normalize(abs(dt) * normal - sign(dt) * (dFdx(hh) * r1 + dFdy(hh) * r2));'); for (const f of TH.kroko) S.K.push({ s: f * LEN, leib: neu(l, haut), ober: neu(c, haut) }); }
  if (TH.kugel) S.B = { s0: Math.round(TH.kugel[0] * T.N) * T.ds, s1: TH.kugel[1] * LEN, o: neu(kugel(), stoff('kug', 'float pp = texture2D(tNoise, q * .31).g, n = texture2D(tNoise, q * .07).r; diffuseColor.rgb *= (.45 + .75 * pp) * (.6 + .8 * n); diffuseColor.rgb = mix(diffuseColor.rgb, vec3(.07, .10, .03), .7 * smoothstep(.55, .72, n * .7 + pp * .3));', .95)) };
  start();
}
const ruhe = b => Object.assign(b, { ph: 0, t: 0, s: b.s0, d: OBEN[0], h: OBEN[1], v: 0, vd: 0, ruf: 0, dreh: new THREE.Quaternion() });
export function start() { if (!S) return; for (const k of S.K) Object.assign(k, { ph: 0, t: 0, seite: 1, last: 0, biss: 0 }); if (S.B) ruhe(S.B); }
// Gleich schnappt es auf dieser Fahrbahnhälfte zu: für Testfahrer, Gegner und Verkehr
export const imWeg = (s, d, dir = 1, weit = 110) => { if (S) for (const k of S.K) if (k.ph && k.ph < 3 && d * k.seite > 0) { const q = rel(k.s, s) * dir; if (q > -5 && q < weit) return true; } return false; };
// Gegner: hinter der Kugel Abstand halten, vor ihr nicht trödeln
export const tempo = (s, vt) => { const b = S?.B; if (!b || !b.ph || b.ph > 2) return vt; const q = rel(b.s, s); return q > 0 && q < 70 ? Math.min(vt, Math.max(8, b.v - 4 + (q - 45) * .4)) : q <= 0 && q > -60 ? Math.max(vt, b.v + 3) : vt; };
export const rauschen = p => { if (!S) return 0; let k = nass(p.s) && !p.air ? .9 * Math.min(1, p.v / 50) : 0; const b = S.B; if (b && (b.ph === 1 || b.ph === 2)) k = Math.max(k, 1 - Math.abs(rel(b.s, p.s)) / 130); return k; };
export function takt(g, dt) {
  if (!S || g.mode === 'menu') return; const p = g.p, geist = g.ghost > 0, faehrt = p.st === 'drive' && !g.over, by = pos(p.s, p.d, _a) && _a.y, andere = f => { for (const A of [g.rivals, g.cops, g.traffic]) for (const e of A) if (e.active && e.st === 'drive') f(e); };
  // ---- Krokodile: 1 = lauert (Blasen), 2 = schnappt, 3 = zurück ins Wasser, 4 = Ruhe bis zur nächsten Runde
  for (const k of S.K) {
    const r = rel(k.s, p.s); k.t += dt; if (k.ph === 4 && (r < -150 || r > 420)) k.ph = 0;
    if (!k.ph && r > 45 && r < 230 && g.count <= 0 && faehrt && !S.K.some(o => o !== k && (o.ph === 1 || o.ph === 2))) { k.ph = 1; k.t = 0; k.biss = 0; k.seite = (p.d > 0 ? 1 : -1) * (g.R() < .65 ? 1 : -1); g.say(g.diff === 'schwer' ? 'Krokodil!' : k.seite > 0 ? 'Krokodil! Nach links!' : 'Krokodil! Nach rechts!', 1.6, 'red'); g.snd.blip(170, 90, .2); }
    if (k.ph === 1 && r < p.v * .30 + 3) { k.ph = 2; k.t = 0; g.snd.whoosh(); }
    else if (k.ph === 2) {
      if (k.t > .22) { if (!k.zu) { k.zu = 1; g.snd.hit(.4 * clamp(1.3 - Math.abs(r) / 90, 0, 1)); g.sh += .2 * clamp(1 - Math.abs(r) / 70, 0, 1); } const trifft = e => Math.abs(rel(k.s, e.s)) < 1.0 + e.box.l && e.d * k.seite > BISS - 3 - e.box.w; if (faehrt && !geist && trifft(p) && p.y - by < 2.2) { const v = p.v; k.biss = 1; g.crash('Krokodil'); if (p.st !== 'drive') { p.vs = v * .35; p.vd = -9 * k.seite; p.vy = 6; } } andere(e => { if (trifft(e)) g.wreck(e, e.v * e.dir * .35, -9 * k.seite, 6); }); }
      if (k.t > .80) { k.ph = 3; k.t = 0; } }
    else if (k.ph === 3 && k.t > 1.4) { k.ph = 4; k.zu = 0; }
    if (k.last > 0 && r <= 0 && k.last < 40 && k.ph && k.ph < 4 && faehrt && !k.biss) p.air && p.y - by > 2.2 && p.d * k.seite > 0 ? g.gain(.3, 800, 'Über das Krokodil!', 'big') : g.gain(.25, 600, 'Daneben geschnappt!', 'big'); k.last = r;
  }
  // ---- Steinkugel: 1 = kommt von der Rutsche, 2 = rollt hinterher, 3 = rollt von der Straße
  const b = S.B; if (!b) return; const q = rel(b.s, p.s); // unter 0: sie ist hinter dem Auto
  b.t += dt; if (!b.ph) { const r = rel(b.s0, p.s); if (r > 0 && r < Math.max(20, p.v * 1.1) && g.count <= 0 && faehrt) { b.ph = 1; b.t = 0; b.dreh.identity(); g.say('Steinkugel! Gib Gas!', 1.6, 'red'); g.snd.hit(.5, .4); } return; }
  const rolle = (ds, dd) => { const a = pos(b.s, 0, _a), l = Math.hypot(ds, dd); if (l > 1e-5) b.dreh.premultiply(_q.setFromAxisAngle(_v.set(a.tz * ds + a.tx * dd, 0, -a.tx * ds + a.tz * dd).normalize(), l / RK)); };
  if (b.ph === 1) { const d0 = b.d, u = clamp(b.t / 1.9, 0, 1); b.d = lerp(OBEN[0], -4.5, u * u); b.h = b.d < -11.5 ? .5 + (-11.5 - b.d) / 1.7 * .95 : .5 * clamp((-b.d - 4.5) / 7, 0, 1) + 1.6 * Math.sin(clamp((b.d + 11.5) / 7, 0, 1) * Math.PI); if (b.d > -11.5) b.v = 24; b.s += b.v * dt; rolle(b.v * dt, b.d - d0); if (u >= 1) { b.ph = 2; b.t = 0; b.h = 0; g.snd.hit(.8 * clamp(1.3 + q / 120, 0, 1), .5); g.sh += .4 * clamp(1 + q / 110, 0, 1); } }
  else if (b.ph === 2) {
    b.v = Math.min(TEMPO[g.diff] || 66, b.v + 22 * dt); const dd = clamp((clamp(p.d, -5.6, 5.6) - b.d) * .8, -4, 4) * dt; b.s += b.v * dt; b.d += dd; rolle(b.v * dt, dd); b.h = Math.abs(Math.sin(b.s * .11)) * .25;
    const nah = clamp(1 + q / 70, 0, 1); if (q < 0 && faehrt) { g.sh = Math.max(g.sh, .16 * nah * nah); if (q > -45 && b.t > b.ruf && g.comboT < 5) { b.ruf = b.t + 2.5; g.say('Die Kugel kommt!', 1, 'red'); } }
    const trifft = e => Math.abs(rel(b.s, e.s)) < RK * .85 + e.box.l && Math.abs(e.d - b.d) < RK * .8 + e.box.w; if (faehrt && !geist && trifft(p) && p.y - by < RK * 1.6) { g.crash('Steinkugel'); if (p.st !== 'drive') { p.vs = b.v * .9; p.vd = (p.d > b.d ? 1 : -1) * 8; p.vy = 6; } } andere(e => { if (trifft(e)) g.wreck(e, b.v * .8, (e.d > b.d ? 1 : -1) * 9, 6); });
    if (b.q < 0 && q >= 0 && faehrt) g.gain(.2, 500, 'Kugel vorbeigelassen!', 'big');
    if (rel(b.s, b.s1) > 0) { if (q < 0 && faehrt) g.gain(.5, 1200, 'Kugel abgehängt!', 'big'); b.ph = 3; b.t = 0; b.vd = 0; } }
  else if (b.ph === 3) { b.v = Math.max(0, b.v - 9 * dt); b.vd = Math.min(14, b.vd + 12 * dt); b.s += b.v * dt; b.d += b.vd * dt; rolle(b.v * dt, b.vd * dt); if (b.t > 5) b.ph = 4; } else { const r = rel(b.s0, p.s); if (r < -1200 || r > 420) ruhe(b); }
  b.q = q; b.s = (b.s % LEN + LEN) % LEN;
}
// ---------------- Bild ----------------
const setz = (o, m) => { o.matrix.copy(m); o.matrixWorldNeedsUpdate = true; };
export function bild(g, dt) {
  if (!S) return; const p = g.p, w = TH.night ? [.10, .11, .12] : TH.ice ? [.78, .82, .88] : [.60, .58, .50], rnd = k => (Math.random() - .5) * k, fx = (x, y, z, ...r) => g.fx.add(x, y, z, ...r);
  for (const k of S.K) { const r = rel(k.s, p.s); k.leib.visible = k.ober.visible = Math.abs(r) < 600; if (!k.leib.visible) continue; const e = k.seite, raus = k.ph === 2 ? smooth(0, .22, k.t) : k.ph === 3 ? 1 - smooth(.1, 1.2, k.t) : 0, auf = k.ph === 1 ? smooth(.1, 1.0, k.t) : k.ph === 2 ? 1 : k.ph === 3 ? 1 - smooth(.8, 1.4, k.t) : 0, a = pos(k.s, e * lerp(LAUERT, BISS, raus), _a), x = _a.x, z = _a.z, maul = k.ph === 1 ? .10 + .05 * Math.sin(g.t * 3) : k.ph === 2 ? lerp(.95, .06, smooth(.16, .24, k.t)) : .08;
    // Schnauze zeigt zur Fahrbahnmitte, y = 0 ist der Wasserspiegel
    m4.makeRotationY(Math.atan2(e * a.tz, -e * a.tx)).multiply(M(0, 0, -2.9, -.10 * raus * (1 - raus) * 4)); m4.setPosition(x + e * a.tz * -2.9, lerp(-1.9, -.32, auf) + raus * 1.05, z - e * a.tx * -2.9); setz(k.leib, m4); setz(k.ober, m5.copy(m4).multiply(M(0, 0, 0, -maul)));
    if (Math.abs(r) < 260) { if (k.ph === 1) for (let i = 0; i < 5; i++) if (Math.random() < dt * 30) { const u = pos(k.s + rnd(9), e * (10.5 + Math.random() * 6), _a) && _a; fx(u.x, .05, u.z, rnd(1.2), 2 + Math.random() * 3.2, rnd(1.2), .9, .35, 1.3, ...w, .85, 7); } if (k.ph === 2 && k.t < .3) for (let i = 0; i < 6; i++) { const u = pos(k.s + rnd(5), e * (9 + Math.random() * 7), _a) && _a; fx(u.x, .2, u.z, rnd(8) + e * u.tz * 5, 4 + Math.random() * 7, rnd(8) - e * u.tx * 5, .9, .25, 1.5, ...w, .6, 13); } } }
  if (S.K.length && p.st === 'drive' && nass(p.s) && !p.air) { const k = p.v / 70; for (const s of [-1, 1]) for (let i = 0; i < 2; i++) if (Math.random() < dt * 75) { const a = pos(p.s + 1 - Math.random() * 3, p.d + s * .95, _a); fx(_a.x, _a.y + .2, _a.z, a.tx * p.v * .5 - a.tz * s * (3 + Math.random() * 8) * k, 2.5 + Math.random() * 6.5 * k, a.tz * p.v * .5 + a.tx * s * (3 + Math.random() * 8) * k, .75, .18, 1.5, ...w, .5, 13); } }
  const b = S.B; if (!b) return; b.o.visible = b.ph !== 4 && Math.abs(rel(b.s, p.s)) < 900; if (!b.o.visible) return; pos(b.s, b.d, _a); const y = b.ph === 3 && Math.abs(b.d) > 10 ? terrain(_a.x, _a.z).h : _a.y + b.h; m4.makeRotationFromQuaternion(b.dreh).setPosition(_a.x, y + RK - .1, _a.z); setz(b.o, m4);
  if ((b.ph === 2 || b.ph === 3) && Math.abs(rel(b.s, p.s)) < 160 && Math.random() < dt * 40) { const a = pos(b.s - 2, b.d + rnd(4), _a); fx(_a.x, _a.y + .3, _a.z, a.tx * b.v * .3 + rnd(3), 1 + Math.random() * 2, a.tz * b.v * .3 + rnd(3), 1.3, .7, 3.2, ...(TH.night ? [.05, .045, .04] : [.46, .36, .26]), .28, -.1); }
}
