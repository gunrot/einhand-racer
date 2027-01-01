// Cockpit: Innenraum des Spielerautos mit Lenkrad, Instrumenten und echtem Rückspiegel.
// Lokale Achsen wie beim Auto: +z vorn, +y oben, +x links. Der Fahrer sitzt links.
import { THREE, merge, M, clamp, damp, lerp } from './util.js';
import { W } from './light.js';
import { handNetz, nagelNetz, WRIST } from './hand.js'; import { TH } from './themes.js'; import { tr, L } from './i18n.js'; import { at as stelle } from './track.js';

const EX = .36, V = (x, y, z) => new THREE.Vector3(x, y, z);
// Innen fällt kein direktes Sonnenlicht ein, nur ein Rest als Aufhellung; dafür mehr Umgebungslicht
const own = (m, k, f) => W(m, s => { f?.(s); s.fragmentShader = s.fragmentShader.replace('#include <aomap_fragment>', '#include <aomap_fragment>\nreflectedLight.directDiffuse *= .10; reflectedLight.directSpecular *= .10; reflectedLight.indirectDiffuse *= 2.1;').replace('#include <dithering_fragment>', '#include <dithering_fragment>\ngl_FragColor.a = 0.;'); }, 'cock' + k); // keine Bewegungsunschärfe
const std = (color, roughness, metalness, k, o = {}) => own(new THREE.MeshStandardMaterial({ color, roughness, metalness, side: THREE.DoubleSide, ...o }), k);
// Ledernarbung: Zellen mit Furchen, kachelbar. Rot und Grün = Neigung, Blau = Höhe
let NARBE; function narbe() {
  if (NARBE) return NARBE; const N = 256, Z = 24, P = [], H = new Float32Array(N * N), D = new Uint8Array(N * N * 4); let k = 7; const zu = () => (k = k * 16807 % 2147483647) / 2147483647; for (let i = 0; i < Z * Z; i++) P.push([zu() * .9, zu() * .9, .8 + .2 * zu()]);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const X = x / N * Z, Y = y / N * Z, i = Math.floor(X), j = Math.floor(Y); let a = 9, b = 9, h = 1; for (let v = -1; v < 2; v++) for (let u = -1; u < 2; u++) { const p = P[(i + u + Z) % Z + Z * ((j + v + Z) % Z)], d = Math.hypot(i + u + p[0] - X, j + v + p[1] - Y); if (d < a) { b = a; a = d; h = p[2]; } else if (d < b) b = d; } const e = Math.min(1, (b - a) / .34); H[x + N * y] = e * (2 - e) * h; }
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const o = (x + N * y) * 4, h = (a, b) => H[(x + a + N) % N + N * ((y + b + N) % N)]; D[o] = 128 + 127 * clamp((h(1, 0) - h(-1, 0)) * 1.4, -1, 1); D[o + 1] = 128 + 127 * clamp((h(0, 1) - h(0, -1)) * 1.4, -1, 1); D[o + 2] = 255 * h(0, 0); D[o + 3] = 255; }
  NARBE = new THREE.DataTexture(D, N, N); NARBE.wrapS = NARBE.wrapT = THREE.RepeatWrapping; NARBE.magFilter = THREE.LinearFilter; NARBE.minFilter = THREE.LinearMipmapLinearFilter; NARBE.generateMipmaps = true; NARBE.anisotropy = 8; NARBE.needsUpdate = true; return NARBE;
}
// Leder: Narbung von drei Seiten aufgelegt, tief = Stärke
const leder = (color, roughness, k, tief = 1) => own(new THREE.MeshStandardMaterial({ color, roughness, side: THREE.DoubleSide }), k, s => {
  s.uniforms.tNarbe = { value: narbe() }; s.uniforms.uTief = { value: tief };
  s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vP, vO;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvP = position; vO = normal;');
  s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vP, vO; uniform sampler2D tNarbe, tNoise; uniform float uTief; uniform mat3 normalMatrix; vec3 gN;').replace('#include <color_fragment>', `#include <color_fragment>
    { vec3 b = pow(abs(normalize(vO)), vec3(4.)); b /= b.x + b.y + b.z; vec3 q = vP * 15., x = texture2D(tNarbe, q.zy).xyz, y = texture2D(tNarbe, q.xz).xyz, z = texture2D(tNarbe, q.xy).xyz; x.xy -= .502; y.xy -= .502; z.xy -= .502;
      gN = (vec3(0., x.y, x.x) * b.x + vec3(y.x, 0., y.y) * b.y + vec3(z.xy, 0.) * b.z) * uTief; float h = x.z * b.x + y.z * b.y + z.z * b.z, f = texture2D(tNoise, vP.xz * 1.7 + vP.y).r;
      diffuseColor.rgb *= mix(1., .72 + .34 * h, min(uTief, 1.)) * (.88 + .24 * f); }`)
    .replace('#include <normal_fragment_maps>', '#include <normal_fragment_maps>\nnormal = normalize(normal - normalMatrix * gN * .55);').replace('#include <roughnessmap_fragment>', '#include <roughnessmap_fragment>\nroughnessFactor *= .86 + .3 * texture2D(tNoise, vP.xy * 2.3 + vP.z).g;');
});
// Naht: einzelne Stiche entlang einer Linie fn(t), schräg gestellt mit dreh
const naht = (fn, n, dreh = 0) => Array.from({ length: n }, (_, i) => { const a = fn((i + .5) / n), b = fn((i + .6) / n), c = fn((i + .5) / n, 1).sub(a).normalize(), t = b.sub(a).normalize().applyAxisAngle(c, dreh), q = V(0, 0, 0).crossVectors(c, t); return { g: box, m: new THREE.Matrix4().makeBasis(q, c, t).scale(V(.0013, .0011, .0052)).setPosition(a) }; });
// Rohr zwischen zwei Punkten, flach gedrückt mit sx/sz
function bar(a, b, r, sx = 1, sz = 1) { const d = b.clone().sub(a), g = new THREE.CapsuleGeometry(r, d.length(), 6, 14), q = new THREE.Quaternion().setFromUnitVectors(V(0, 1, 0), d.normalize()); return { g, m: new THREE.Matrix4().compose(a.clone().add(b).multiplyScalar(.5), q, V(sx, 1, sz)) }; }
// Fläche aus Querschnitten: fn(u, v) -> [x, y, z]
function loft(nu, nv, fn) { const P = [], UV = [], I = []; for (let i = 0; i <= nu; i++) for (let j = 0; j <= nv; j++) { P.push(...fn(i / nu, j / nv)); UV.push(i / nu, j / nv); if (i < nu && j < nv) { const a = i * (nv + 1) + j; I.push(a, a + 1, a + nv + 1, a + 1, a + nv + 2, a + nv + 1); } } const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(UV, 2)); g.setIndex(I); g.computeVertexNormals(); return { g }; }
const box = new THREE.BoxGeometry(1, 1, 1);
// Umriss des Spiegelglases im SUV-Modell, x nach außen
const GLAS = [[-.09, -.077], [.02, -.066], [.058, -.056], [.076, -.046], [.088, -.022], [.09, .001], [.08, .029], [.058, .045], [.036, .056], [-.076, .077], [-.088, .073]];
// ebene Fläche nach hinten gerichtet, fn(x, y) liefert die Bildkoordinaten
function flach(sh, fn) { const g = new THREE.ShapeGeometry(sh, 8).rotateY(Math.PI), p = g.attributes.position; for (let i = 0; i < p.count; i++) g.attributes.uv.setXY(i, ...fn(p.getX(i), p.getY(i))); return g; }
const rund = (a, b, r) => { const s = new THREE.Shape(); s.moveTo(-a + r, -b); s.lineTo(a - r, -b); s.quadraticCurveTo(a, -b, a, -b + r); s.lineTo(a, b - r); s.quadraticCurveTo(a, b, a - r, b); s.lineTo(-a + r, b); s.quadraticCurveTo(-a, b, -a, b - r); s.lineTo(-a, -b + r); s.quadraticCurveTo(-a, -b, -a + r, -b); return s; };

export class Cockpit {
  constructor(ren, paint) {
    this.ren = ren; const g = this.g = new THREE.Group(); g.visible = false; this.t = 0; this.n = 0; this.on = false;
    this.dy = this.dz = 0; this.side = []; const soft = leder(0x2b2b2f, .62, 'a'), trim = this.trim = leder(0x5a4032, .58, 'a'), faden = std(0x9a8c78, .8, 0, 'n0'), alu = std(0xa7a9ac, .32, .9, 'c'), red = this.red = std(paint, .35, .3, 'd'), roof = leder(0x3a393b, .95, 'a', .35);
    const add = (list, m, p = g) => { const o = new THREE.Mesh(merge(list), m); o.frustumCulled = false; p.add(o); return o; };
    // Armaturenbrett: gerundetes Profil, über die Breite leicht gewölbt, mit Hutze über den Instrumenten
    const prof = new THREE.CatmullRomCurve3([[1.10, .58], [1.04, .685], [.88, .722], [.70, .735], [.625, .722], [.60, .69], [.625, .645]].map(a => V(0, a[1], a[0])));
    const low = new THREE.CatmullRomCurve3([[.625, .645], [.60, .62], [.585, .56], [.60, .48], [.66, .36], [.72, .2]].map(a => V(0, a[1], a[0]))), q = V(0, 0, 0);
    const sheet = c => loft(48, 26, (u, v) => { c.getPoint(v, q); const x = lerp(-.80, .80, u); return [x, q.y - .05 * x * x, q.z - .10 * x * x]; });
    add([sheet(prof)], soft); add([sheet(low)], trim);
    const auf = (c, v, h) => t => { const a = c.getPoint(v), x = lerp(-.79, .79, t); return V(x, a.y - .05 * x * x, a.z - h - .10 * x * x); }, linie = (c, v) => (t, o) => auf(c, v, o ? .01 : .0004)(t); add([...naht(linie(low, .10), 190), ...naht(linie(low, .13), 190)], faden);
    const arc = u => { const a = lerp(-.2, Math.PI + .2, u), c = Math.cos(a), s = Math.sin(a), e = Math.pow(Math.abs(c) ** 3.4 + Math.abs(s) ** 3.4, -1 / 3.4); return [c * e, Math.max(-.3, s * e)]; };
    // Hutze: halbrunder Bogen, läuft nach vorn flach aus
    add([loft(30, 12, (u, v) => { const [c, s] = arc(u), w = .182 - .02 * v, h = lerp(.105, .03, v * v); return [EX + c * w, .705 + s * h, lerp(.525, .86, v)]; }), loft(30, 3, (u, v) => { const [c, s] = arc(u), k = 1 - .06 * v; return [EX + c * .182 * k, .705 + s * .105 * k, .525 + .055 * v]; })], soft);
    // SUV: Ablage bis unter die Frontscheibe, sonst sieht man unter die Haube
    this.ablage = add([loft(32, 8, (u, v) => { const x = lerp(-.80, .80, u); return [x, lerp(.727, .748, v) - .05 * x * x, lerp(.74, 1.13, v) - .10 * x * x]; })], soft);
    // Zierleiste in Wagenfarbe, runde Düsen
    add([loft(40, 6, (u, v) => { const x = lerp(-.76, .15, u), a = (v - .5) * 2.6, e = Math.sqrt(1 - Math.pow(Math.abs(u * 2 - 1), 40)); return [x, .605 - .05 * x * x + Math.sin(a) * .017 * e, .592 - .10 * x * x - Math.cos(a) * .008 * e + .006 * (1 - e)]; })], red);
    const ring = [], hole = []; for (const x of [-.62, -.09, .02]) { const z = .585 - .1 * x * x, y = .662 - .05 * x * x; ring.push({ g: new THREE.TorusGeometry(.036, .005, 10, 32), m: M(x, y, z) }); hole.push({ g: new THREE.CylinderGeometry(.034, .034, .03, 24), m: M(x, y, z + .018, Math.PI / 2) }); for (let i = -1; i < 2; i++) ring.push({ g: box, m: M(x, y + i * .016, z + .001, 0, 0, 0, .062 - Math.abs(i) * .012, .0028, .004) }); }
    add(ring, alu); add(hole, soft);
    // Dachsäulen, Dachkante, Holme, Türen, Boden
    const F = []; for (const s of [1, -1]) F.push(bar(V(s * .735, .748, .94), V(s * .60, 1.125, .16), .023, 1.25, .8), bar(V(s * .60, 1.125, .16), V(s * .56, 1.12, -.7), .026)); add(F, trim);
    add([loft(20, 6, (u, v) => { const x = lerp(-.62, .62, u); return [x, 1.172 - .06 * x * x + (v < .2 ? -.018 * (1 - v * 5) : 0), lerp(.16, -.8, v) - .08 * x * x]; })], roof);
    const D = []; for (const s of [1, -1]) D.push(loft(12, 10, (u, v) => { const a = v * 2.2; return [s * (.86 - .10 * Math.sin(Math.min(a, 1.57))), .725 - (a > 1.2 ? (a - 1.2) * .5 : .03 * (1 - Math.cos(a))), lerp(1.02, -.8, u)]; })); add(D, soft); add([1, -1].flatMap(s => naht((t, o) => V(s * .805, .7206 + (o ? .01 : 0), lerp(.80, -.3, t)), 130)), faden);
    // Sonnenblenden, hochgeklappt
    add([.33, -.33].map(x => ({ g: new THREE.ExtrudeGeometry(rund(.15, .058, .022), { depth: .008, bevelSize: .004, bevelThickness: .004, bevelSegments: 3 }), m: M(x, 1.140, .075, Math.PI / 2 - .12) })), roof); add([{ g: box, m: M(0, .2, .1, 0, 0, 0, 1.7, .02, 2) }], soft);
    // Lenkrad: Kranz, drei Speichen, Nabe, rote Marke oben
    const col = new THREE.Group(); col.position.set(EX, .672, .30); col.rotation.x = .36; g.add(col); const w = this.wheel = new THREE.Group(); col.add(w); const R = .168;
    add([{ g: new THREE.TorusGeometry(R, .0155, 16, 72) }, { g: new THREE.SphereGeometry(.05, 28, 16), m: M(0, 0, .03, 0, 0, 0, 1, 1, .5) }], leder(0x1f1f22, .55, 'a', .8), w); add(naht((t, o) => { const a = t * 2 * Math.PI, r = R - .0117 - (o ? .007 : 0); return V(Math.cos(a) * r, Math.sin(a) * r, -.0106 - (o ? .007 : 0)); }, 150, .6), faden, w);
    const sp = []; for (const a of [0, Math.PI, -Math.PI / 2]) for (const o of [-.012, .012]) sp.push(bar(V(Math.cos(a) * .04 - Math.sin(a) * o, Math.sin(a) * .04 + Math.cos(a) * o, .026), V(Math.cos(a) * (R - .008) - Math.sin(a) * o * 1.5, Math.sin(a) * (R - .008) + Math.cos(a) * o * 1.5, .003), .0062, 1, .6)); sp.push({ g: new THREE.TorusGeometry(.028, .003, 8, 32), m: M(0, 0, .006) }); add(sp, alu, w);
    add([{ g: new THREE.TorusGeometry(R, .0162, 14, 8, .14), m: M(0, 0, 0, 0, 0, Math.PI / 2 - .07) }], red, w); add([{ g: new THREE.CylinderGeometry(.03, .036, .3, 16), m: M(0, -.01, .19, Math.PI / 2) }], soft, col);
    // Eine Hand am Lenkrad, wie es sich gehört
    const h = new THREE.Group(); h.position.set(-R, 0, 0); w.add(h); const haut = new THREE.MeshStandardMaterial({ color: 0x926d5b, roughness: .52 });
    own(haut, 'haut', s => { // in Falten und an den Knöcheln rötlicher, dazu feine Poren
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nattribute vec3 haut; attribute vec2 falte; varying vec3 vHaut; varying vec2 vFalte; varying vec3 vP;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvHaut = haut; vFalte = falte; vP = position;');
      s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>
        varying vec3 vHaut; varying vec2 vFalte; varying vec3 vP; uniform mat3 normalMatrix; float hz(vec3 p){ p = fract(p * .1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
        float hn(vec3 p){ vec3 i = floor(p), f = fract(p); f *= f * (3. - 2. * f); return mix(mix(mix(hz(i), hz(i + vec3(1,0,0)), f.x), mix(hz(i + vec3(0,1,0)), hz(i + vec3(1,1,0)), f.x), f.y), mix(mix(hz(i + vec3(0,0,1)), hz(i + vec3(1,0,1)), f.x), mix(hz(i + vec3(0,1,1)), hz(i + vec3(1,1,1)), f.x), f.y), f.z); }
        float rille(float g){ float l = 0.; for (int i = -1; i < 2; i++) { float d = vFalte.x + float(i) * 1.9 + (g - .5) * 1.2; l += exp(-d * d * 7.) * (i == 0 ? 1. : .6); } return l * vFalte.y; }
        float relief(vec3 p){ vec3 q = p * 620. + 1.5 * hn(p * 240.); return abs(hn(q * vec3(1., .45, 1.)) - .5) * 1.1 + abs(hn(q.zxy * vec3(.5, 1.2, 1.)) - .5) * .9; } // Hautfelderung in Metern^-1`)
        .replace('#include <color_fragment>', `#include <color_fragment>
        { vec3 p = vP + 1.; float g = hn(p * 160.), k = hn(p * 900.), l = rille(g); float fl = hn(p * 70.);
        diffuseColor.rgb *= mix(vec3(1.), vec3(1.07, .84, .80), vHaut.y * .75) * (.93 + .14 * g) * (.95 + .10 * k); diffuseColor.rgb *= 1. - .26 * l; diffuseColor.rgb *= mix(vec3(.97, 1.02, 1.03), vec3(1.05, .97, .95), fl); diffuseColor.rgb *= mix(vec3(1.), vec3(.84, .93, .99), vHaut.z * .55); diffuseColor.rgb *= pow(vec3(clamp(vHaut.x, .06, 1.)), vec3(.62, .92, 1.)); }`)
        .replace('#include <normal_fragment_maps>', `#include <normal_fragment_maps>
        { vec3 p = vP + 1.; float nah = clamp(1.6 - length(fwidth(vP)) * 2600., 0., 1.), e = .00025; if (nah > 0.) { float a = relief(p); vec3 gr = vec3(relief(p + vec3(e, 0, 0)), relief(p + vec3(0, e, 0)), relief(p + vec3(0, 0, e))) - a; normal = normalize(normal - normalMatrix * gr * .55 * nah); } }`)
        .replace('#include <roughnessmap_fragment>', '#include <roughnessmap_fragment>\nroughnessFactor += .10 * (hn(vP * 300. + 9.) - .5) - .07 * vHaut.y;')
        .replace('#include <lights_fragment_end>', '#include <lights_fragment_end>\n{ float rd = pow(1. - clamp(dot(normal, normalize(vViewPosition)), 0., 1.), 2.5); reflectedLight.indirectDiffuse *= 1. + vec3(.30, .10, .06) * rd * vHaut.x; } // Licht dringt am Rand durch die Haut');
    });
    for (const [n, m] of [[handNetz(), haut], [nagelNetz(), std(0xa67d6e, .34, 0, 'n', { vertexColors: true })]]) { const o = new THREE.Mesh(n, m); o.frustumCulled = false; h.add(o); }
    // Ärmel mit Bündchen und Falten, folgt dem Handgelenk
    this.wrist = new THREE.Object3D(); this.wrist.position.copy(WRIST); h.add(this.wrist); this.arm = new THREE.Group(); g.add(this.arm); const stoff = own(new THREE.MeshStandardMaterial({ color: 0x2a323e, roughness: .95, side: THREE.DoubleSide }), 'stoff', s => { // Köper, am Bündchen Rippen und eine Naht
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 vS;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvS = vec2(uv.x * 6.2832, position.z);');
      s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 vS;').replace('#include <color_fragment>', `#include <color_fragment>
        { float w = fwidth(vS.y) * 900., f = clamp(1.4 - w * .5, 0., 1.), k = .5 + .5 * sin(vS.x * 204. + vS.y * 5600.), rp = .5 + .5 * sin(vS.x * 84.), b = 1. - smoothstep(.027, .029, vS.y); diffuseColor.rgb *= mix(1., mix(.80 + .34 * k, .66 + .5 * rp, b), f); diffuseColor.rgb *= 1. - .45 * exp(-pow((vS.y - .0292) / .0011, 2.)); }`);
    });
    add([loft(40, 90, (u, v) => { const a = u * 2 * Math.PI, z = lerp(.004, .42, v * v), k = clamp((z - .03) / .02, 0, 1), f = k * (.0022 * Math.sin(z * 150 + 2.2 * Math.sin(a + z * 9)) * Math.exp(-z * 5) + .0016 * Math.sin(3 * a + z * 40)), r = (z < .03 ? .0300 - .003 * Math.exp(-(((z - .004) / .003) ** 2)) : .0315 + .0035 * k) + .045 * Math.max(0, z - .03) + f - .0018 * Math.exp(-(((z - .029) / .0022) ** 2)); return [Math.cos(a) * r * .88, Math.sin(a) * r * 1.06, z]; })], stoff, this.arm);
    // Instrumente: eine Leinwand hinter dem Lenkrad
    const c = document.createElement('canvas'); c.width = 768; c.height = 384; this.x = c.getContext('2d'); this.tex = new THREE.CanvasTexture(c); this.tex.colorSpace = THREE.SRGBColorSpace; this.tex.anisotropy = 4;
    this.scr = new THREE.Mesh(flach(rund(.155, .0775, .045), (x, y) => [.5 - x / .31, .5 + y / .155]), own(new THREE.MeshBasicMaterial({ map: this.tex, fog: false }), 's')); this.scr.position.set(EX, .713, .578); this.scr.rotation.x = .16; g.add(this.scr);
    // Rückspiegel mit eigenem Bild nach hinten
    this.rt = new THREE.WebGLRenderTarget(448, 128, { type: THREE.HalfFloatType, samples: 2 }); this.rc = new THREE.PerspectiveCamera(17, 3.5, .5, 1400); const mir = this.mir = new THREE.Group(); mir.position.set(-.02, 1.062, .36); mir.rotation.y = -.32; mir.rotation.x = .1; g.add(mir);
    const a = .108, b = .034, sh = rund(a, b, .02);
    add([{ g: new THREE.ExtrudeGeometry(sh, { depth: .012, bevelSize: .004, bevelThickness: .005, bevelSegments: 3 }), m: M(0, 0, .006) }, bar(V(0, .02, .02), V(0, .052, .030), .006), { g: new THREE.SphereGeometry(1, 20, 10), m: M(0, .056, .034, .9, 0, 0, .022, .007, .016) }], std(0x1b1b1e, .7, 0, 'n0'), mir);
    const face = new THREE.PlaneGeometry(2 * a - .008, 2 * b - .008).rotateY(Math.PI), uv = face.attributes.uv; for (let i = 0; i < uv.count; i++) uv.setX(i, 1 - uv.getX(i)); this.glass = new THREE.Mesh(face, own(new THREE.MeshBasicMaterial({ map: this.rt.texture, color: new THREE.Color(.8, .83, .86), fog: false }), 'm')); this.glass.position.z = -.0005; mir.add(this.glass);
    // Außenspiegel: jeder mit eigenem Bild von seiner Seite nach hinten, die Flanke des Autos ist mit im Bild
    this.sc = new THREE.PerspectiveCamera(20, 1.9, .05, 700);
    for (const s of [1, -1]) { const d = [flach(new THREE.Shape().absarc(0, 0, 1, 0, 2 * Math.PI), (x, y) => [.5 + x / 2, .5 + y / 2]), flach(new THREE.Shape(GLAS.map(p => new THREE.Vector2(-s * p[0], p[1]))), (x, y) => [.5 - s * .05 + x / .293, .5 + y / .154])], rt = new THREE.WebGLRenderTarget(256, 136, { type: THREE.HalfFloatType, samples: 2 }), o = new THREE.Mesh(d[0], own(new THREE.MeshBasicMaterial({ map: rt.texture, fog: false }), 'm')); o.userData = { s, rt, d }; this.side.push(o); o.frustumCulled = false; g.add(o); } this.fit('sport', [0, 0, 1]);
  }
  // Sitz [höher, weiter vorn, Maßstab], Farben und Außenspiegel an das Auto anpassen
  fit(id, [dy, dz, mass]) {
    const suv = id === 'suv', klein = id === 'klein'; this.auto = id; this.ablage.visible = id !== 'sport'; Object.assign(this, { dy, dz }); this.g.scale.setScalar(mass); this.red.color.set({ suv: 0x7e1220, klein: 0x0f8a86, acht: 0xd9730a, strom: 0xd6dce2, pick: 0x3f7f9f }[id] ?? 0xa30d0d); this.trim.color.set({ klein: 0xa8977c, acht: 0x2a2826, strom: 0x444b52, pick: 0x6b5236 }[id] ?? 0x5a4032);
    for (const o of this.side) { const { s, d } = o.userData; o.geometry = d[+suv]; o.rotation.y = s * (suv ? .385 : .12); if (suv) { o.position.set(s * .947, .794, .449); o.scale.set(1, 1, 1); } else if (klein) { o.position.set(s * 1.029, .735, .727); o.scale.set(.115, .0593, 1); } else if (id === 'pick') { o.position.set(s * .987, .862, .785); o.scale.set(.099, .051, 1); } else if (id === 'acht' || id === 'strom') { o.position.set(s * .958, .862, .571); o.scale.set(.099, .051, 1); } else { o.position.set(s * .986, .884, .573); o.scale.set(.099, .051, 1); } }
  }
  update(p, game, dt, tall) {
    this.t += dt; this.wheel.rotation.z = (p.stS || 0) * .95 + (p.drift ? -p.psi * .6 : 0); const k = p.v / 77, j = this.t * 47; this.g.position.set(Math.sin(j * 1.3) * .0006 * k, this.dy + (Math.sin(j) + Math.sin(j * 1.7)) * .0008 * k + (p.scrape || 0) * Math.sin(j * 3) * .002, this.dz);
    this.mir.position.x = tall ? .20 : -.02; this.mir.rotation.y = tall ? -.14 : -.32;
    this.g.updateMatrixWorld(true); const a = this.arm; this.wrist.getWorldPosition(a.position); this.g.worldToLocal(a.position); q1.set(EX - .30, .44, -.28); a.quaternion.setFromUnitVectors(Z, q1.sub(a.position).normalize());
    const g = this.gear(p); this.rpm = damp(this.rpm || 0, g[1], 14, dt); if ((this.n = (this.n + 1) % 3) === 0) this.draw(p, game, g[0]);
  }
  gear(p) { const lim = [0, 14, 25, 38, 52, 66, 112], v = p.v; let i = 1; while (i < 6 && v > lim[i]) i++; const lo = i === 1 ? 0 : lim[i - 1] * .62; return [i, clamp(.12 + .82 * (v - lo) / (lim[i] - lo), .1, 1)]; }
  draw(p, game, gear) {
    const x = this.x, F = (s, t = 700) => `italic ${t} ${s}px "Barlow Condensed","Arial Narrow",sans-serif`, k = p.v / 77, kmh = Math.round(p.v * 3.6), hell = this.auto === 'klein' || this.auto === 'pick' /* helle Zifferblätter */, lit = TH.night ? (hell ? .55 : 1) : .92;
    x.fillStyle = '#090a0c'; x.fillRect(0, 0, 768, 384); x.textAlign = 'center'; x.textBaseline = 'middle';
    // Rundes Zeigerinstrument: Mitte, Maßstab, Ende der Skala, Strich und Zahl alle so viel, Wert, Blatt, Schrift. mitte() beschriftet es
    const Y = 196, uhr = (C, k, ende, fein, je, wert, blatt, tinte, mitte) => { const at = v => Math.PI * (.75 + 1.5 * v / ende), kreis = (r, f) => { x.fillStyle = f; x.beginPath(); x.arc(C, Y, r * k, 0, 7); x.fill(); }, strich = (a, r, q, w, f) => { x.strokeStyle = f; x.lineWidth = w * k; x.lineCap = 'round'; x.beginPath(); x.moveTo(C + Math.cos(a) * r * k, Y + Math.sin(a) * r * k); x.lineTo(C + Math.cos(a) * q * k, Y + Math.sin(a) * q * k); x.stroke(); }; kreis(184, '#a9adb0'); kreis(174, blatt);
      for (let v = 0; v <= ende; v += fein) { const a = at(v), g = v % je === 0; strich(a, 166, g ? 144 : 154, g ? 6 : 4, tinte); if (g) { x.fillStyle = tinte; x.font = F(38, 600); x.fillText(v, C + Math.cos(a) * 115 * k, Y + Math.sin(a) * 115 * k); } } mitte(C); strich(at(Math.min(wert, ende * 1.033)), -22, 136, 9, hell ? '#d8402c' : '#ff6a1f'); kreis(17, hell ? tinte : '#a9adb0'); };
    if (this.auto === 'klein') uhr(384, 1, 360, 20, 60, kmh, '#e9e1cc', '#1c1a17', C => { x.fillStyle = '#1c1a17'; x.font = F(68); x.fillText(kmh, C - 3, Y + 100); x.fillStyle = '#6d675b'; x.font = F(25, 600); x.fillText('km/h', C, Y + 146); x.fillStyle = '#0f8a86'; x.font = F(46); x.fillText(gear, C, Y - 56); });
    else if (this.auto === 'acht') { // links Drehzahl, rechts Tempo
      uhr(262, .64, 8, .5, 1, this.rpm * 8, '#15161a', '#f4efe4', C => { x.fillStyle = '#ff8a3c'; x.font = F(50); x.fillText(gear, C, Y + 85); });
      uhr(506, .64, 360, 20, 120, kmh, '#15161a', '#f4efe4', C => { x.fillStyle = '#fbf6ea'; x.font = F(50); x.fillText(kmh, C - 2, Y + 85); });
    } else if (this.auto === 'pick') { // Tempo als Zeiger, daneben der Neigungsmesser: er zeigt beim Sprung, wie das Auto in der Luft liegt
      uhr(262, .64, 360, 20, 120, kmh, '#e9e2cf', '#1c1a17', C => { x.fillStyle = '#1c1a17'; x.font = F(50); x.fillText(kmh, C - 2, Y + 85); });
      const C = 506, a = p.air ? p.flip + p.pit : Math.atan(stelle(p.s).gr) + p.pit; x.save(); x.beginPath(); x.arc(C, Y, 118, 0, 7); x.fillStyle = '#a9adb0'; x.fill(); x.beginPath(); x.arc(C, Y, 111, 0, 7); x.clip(); x.translate(C, Y); x.fillStyle = '#4f93b8'; x.fillRect(-120, -120, 240, 240); x.fillStyle = '#6b4a2c'; x.fillRect(-120, 34, 240, 90);
      x.save(); x.rotate(-a); x.fillStyle = '#f4efe4'; x.beginPath(); for (const [X, y] of [[-74, 14], [-74, -10], [-22, -10], [-16, -36], [20, -36], [38, -12], [70, -8], [74, 14]]) x.lineTo(X, y); x.fill(); x.fillStyle = '#15161a'; for (const X of [-46, 46]) { x.beginPath(); x.arc(X, 16, 16, 0, 7); x.fill(); } x.restore();
      x.fillStyle = p.air ? '#ffd27a' : '#e9e2cf'; x.font = F(38); x.fillText(p.air ? p.at.toFixed(1).replace('.', L.sep) + ' s' : Math.round(a * 57.3) + '°', 0, 76); x.restore();
    } else if (this.auto === 'strom') { // Tempo groß, darunter die Leistung: links lädt das Bremsen, rechts zieht der Motor
      x.fillStyle = '#eef6fa'; x.font = F(128); x.fillText(kmh, 380, 172); x.fillStyle = '#8fa3ad'; x.font = F(26, 500); x.fillText('km/h', 384, 243);
      const ziel = p.lade ? -1 : p.boosting ? 1 : p.brake || p.air ? 0 : .2 + .4 * k; this.kw = damp(this.kw || 0, ziel, 12, .05); const X = 300, w = this.kw < 0 ? 130 * this.kw : 300 * this.kw;
      x.fillStyle = '#24262a'; x.fillRect(170, 276, 430, 20); x.fillStyle = this.kw < 0 ? '#2fe6a8' : p.boosting ? '#eefaff' : '#19c8e0'; x.fillRect(Math.min(X, X + w), 276, Math.abs(w), 20); x.fillStyle = '#eef6fa'; x.fillRect(X - 2, 268, 4, 36);
      x.font = F(28, 600); x.fillStyle = p.lade ? '#2fe6a8' : '#8fa3ad'; x.fillText(tr('LADEN'), 235, 332); x.fillStyle = '#8fa3ad'; x.fillText('kW', 450, 332);
    } else {
    // Drehzahl als großer Bogen, Tempo in der Mitte
    const cx = 384, cy = 214, A0 = Math.PI * .80, A1 = Math.PI * 2.20, at = t => lerp(A0, A1, t); x.lineCap = 'butt';
    x.lineWidth = 9; x.strokeStyle = '#2b2d31'; x.beginPath(); x.arc(cx, cy, 158, A0, A1); x.stroke(); x.strokeStyle = '#d8402c'; x.beginPath(); x.arc(cx, cy, 158, at(.86), A1); x.stroke();
    for (let i = 0; i <= 8; i++) { const a = at(i / 8), c = Math.cos(a), s = Math.sin(a); x.strokeStyle = i > 6 ? '#ff7a62' : '#f4efe4'; x.lineWidth = 5; x.beginPath(); x.moveTo(cx + c * 163, cy + s * 163); x.lineTo(cx + c * 143, cy + s * 143); x.stroke(); x.fillStyle = x.strokeStyle; x.font = F(29, 600); x.fillText(i, cx + c * 121, cy + s * 121); }
    const a = at(this.rpm), c = Math.cos(a), s = Math.sin(a); x.strokeStyle = '#ff5a36'; x.lineWidth = 9; x.lineCap = 'round'; x.beginPath(); x.moveTo(cx + c * 92, cy + s * 92); x.lineTo(cx + c * 154, cy + s * 154); x.stroke();
    x.fillStyle = '#fbf6ea'; x.font = F(108); x.fillText(kmh, cx - 4, cy + 2); x.fillStyle = '#a9a69d'; x.font = F(28, 500); x.fillText('km/h', cx, cy + 66); x.fillStyle = '#e9b872'; x.font = F(48); x.fillText(gear, cx, cy + 118);
    }
    // links Turbo, rechts Zustand: senkrechte Balken
    const col = (X, v, name, on, fill) => { for (let i = 0; i < 12; i++) { x.fillStyle = i / 12 < v - .01 ? fill : '#24262a'; const w = 78 - i * 1.5; x.fillRect(X - w / 2, 300 - i * 18, w, 12); } x.fillStyle = on; x.font = F(29, 600); x.fillText(tr(name), X, 338, 150); };
    col(92, p.boost, 'TURBO', p.boosting ? '#fff1cf' : '#a9a69d', p.boosting ? '#fff1cf' : '#e9b872'); const z = 1 - p.dmg; col(676, z, 'ZUSTAND', z < .4 ? '#ff7a62' : '#a9a69d', z < .4 ? '#ff5a36' : '#cfd3d8');
    this.tex.needsUpdate = true; this.scr.material.color.setScalar(lit);
  }
  // Rückspiegel jedes zweite Bild, jedes vierte Bild reihum ein Außenspiegel, der im Blickfeld ist. Schatten vom Hauptbild wiederverwendet
  mirror(scene, car, low, cam) {
    for (const o of [this.glass, ...this.side]) o.material.color.setRGB(.8, .83, .86).multiplyScalar(this.noMirror ? .04 : 1); if (this.noMirror || !this.g.visible) return; const t = this.m = (this.m || 0) + 1, aus = t % 4 === (low ? 2 : 1); if (!aus && t % (low ? 4 : 2)) return;
    const c = aus ? this.sc : this.rc, r = this.ren, au = r.shadowMap.autoUpdate, u = car.userData.u.uCock; let rt = this.rt;
    if (aus) { const L = this.side.filter(o => { const p = o.getWorldPosition(q1).applyMatrix4(cam.matrixWorldInverse); return p.z < 0 && Math.abs(p.x) - .1 < -p.z * Math.tan(cam.fov * Math.PI / 360) * cam.aspect; }), o = L[(t >> 2) % L.length]; if (!o) return; const { s } = o.userData; rt = o.userData.rt; o.getWorldPosition(c.position); q1.set(s * 2.4, .55, -14).applyMatrix4(car.matrixWorld); }
    else { c.position.set(0, 1.28, -2.5).applyMatrix4(car.matrixWorld); q1.set(0, 1.0, -14).applyMatrix4(car.matrixWorld); }
    c.lookAt(q1); c.updateMatrixWorld(); r.shadowMap.autoUpdate = false; r.setRenderTarget(rt); r.clear(); if (rt === this.rt) car.visible = false; else { this.g.visible = false; u.value = 0; } r.render(scene, c); car.visible = this.g.visible = true; u.value = 1; r.shadowMap.autoUpdate = au; r.setRenderTarget(null);
  }
}
const q1 = V(0, 0, 0), Z = V(0, 0, 1);
