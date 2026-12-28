// Autos: Karosserien als glatte Flächen aus Profilkurven, Details (Fugen, Lichter, Scheiben) im Shader.
// Lokale Achsen: +z vorn, +y oben, x quer. Ursprung am Boden in der Mitte zwischen den Achsen.
import { THREE, curve, merge, M, clamp, lerp } from './util.js';
import { W as lit, nurNah } from './light.js';

// ---- Formen: Profilkurven über die Länge z -------------------------------------------------------------
const SPORT = {
  id: 0, z0: -2.26, z1: 2.24, axF: 1.32, axR: -1.33, rF: .335, rR: .355, track: .835, tw: .28,
  W: [[-2.26, .90], [-1.95, .965], [-1.33, 1.0], [-.65, .955], [.25, .925], [1.3, .98], [1.75, .955], [2.05, .885], [2.24, .80]],
  sh: [[-2.26, .80], [-1.9, .865], [-1.33, .885], [-.7, .80], [.2, .735], [.75, .765], [1.3, .815], [1.7, .735], [2.02, .585], [2.24, .49]],
  c: [[-2.26, .82], [-1.8, .86], [-1.0, .84], [.3, .76], [.9, .69], [1.3, .625], [1.75, .535], [2.05, .455], [2.24, .41]],
  s: [[-2.26, .30], [-1.95, .20], [-1.5, .15], [1.7, .13], [2.24, .13]],
  roof: [[-1.75, .85], [-1.35, .945], [-.95, 1.055], [-.5, 1.145], [-.15, 1.17], [.12, 1.14], [.55, .955], [1.02, .69]],
  gw: [[-1.75, .50], [-1.3, .68], [-.8, .80], [.1, .825], [.6, .79], [1.02, .62]], gr: [[-1.75, .40], [-.8, .54], [0, .57], [.6, .60], [1.02, .55]], g0: -1.75, g1: 1.02,
  roofZ: [-.62, .08], pB: [-.62, -.5], sideR: [-1.02, .62],
};
const SEDAN = {
  id: 1, z0: -2.35, z1: 2.3, axF: 1.38, axR: -1.38, rF: .335, rR: .335, track: .78, tw: .22,
  W: [[-2.35, .80], [-2.0, .89], [-1.38, .925], [0, .92], [1.38, .925], [1.9, .885], [2.3, .74]],
  sh: [[-2.35, .90], [-1.9, .97], [-1.38, .975], [0, .945], [1.0, .91], [1.38, .90], [1.9, .81], [2.3, .68]],
  c: [[-2.35, .97], [-1.9, 1.01], [-1.2, 1.0], [.6, .98], [1.1, .95], [1.6, .89], [2.05, .79], [2.3, .68]],
  s: [[-2.35, .34], [-1.9, .24], [1.9, .20], [2.3, .24]],
  roof: [[-1.95, 1.0], [-1.45, 1.17], [-.95, 1.36], [-.5, 1.435], [0, 1.45], [.35, 1.40], [.8, 1.18], [1.22, .95]],
  gw: [[-1.95, .62], [-1.4, .74], [0, .80], [.7, .78], [1.22, .66]], gr: [[-1.95, .5], [-.9, .56], [0, .58], [.7, .60], [1.22, .60]], g0: -1.95, g1: 1.22,
  roofZ: [-.95, .28], pB: [-.22, -.12], sideR: [-1.38, .86],
};
const HATCH = {
  ...SEDAN, id: 2, z0: -1.95, z1: 2.0, axF: 1.27, axR: -1.27, rF: .32, rR: .32, track: .75,
  W: [[-1.95, .80], [-1.7, .87], [-1.27, .89], [0, .885], [1.27, .89], [1.7, .84], [2.0, .70]],
  sh: [[-1.95, .93], [-1.27, .99], [0, .96], [1.27, .91], [1.7, .82], [2.0, .68]],
  c: [[-1.95, 1.0], [-1.27, 1.03], [.6, 1.0], [1.1, .96], [1.6, .86], [2.0, .70]],
  s: [[-1.95, .33], [-1.6, .24], [1.6, .20], [2.0, .24]],
  roof: [[-1.88, 1.02], [-1.72, 1.24], [-1.45, 1.41], [-1.0, 1.475], [-.2, 1.50], [.3, 1.44], [.8, 1.2], [1.2, .95]],
  gw: [[-1.88, .66], [-1.4, .76], [0, .79], [.7, .76], [1.2, .64]], gr: [[-1.88, .54], [-.9, .6], [0, .6], [.7, .6], [1.2, .58]], g0: -1.88, g1: 1.2, roofZ: [-1.42, .2], pB: [-.3, -.2], sideR: [-1.5, .84],
};
const SUV = {
  ...SEDAN, id: 3, z0: -2.25, z1: 2.25, axF: 1.38, axR: -1.38, rF: .385, rR: .385, track: .82, tw: .25,
  W: [[-2.25, .86], [-1.95, .95], [-1.38, .985], [0, .97], [1.38, .98], [1.9, .93], [2.25, .80]],
  sh: [[-2.25, 1.10], [-1.38, 1.15], [0, 1.12], [1.38, 1.08], [1.9, 1.0], [2.25, .86]],
  c: [[-2.25, 1.15], [-1.38, 1.2], [.7, 1.18], [1.38, 1.13], [1.9, 1.05], [2.25, .88]],
  s: [[-2.25, .42], [-1.8, .32], [1.8, .28], [2.25, .34]],
  roof: [[-2.16, 1.18], [-1.98, 1.44], [-1.7, 1.66], [-1.2, 1.73], [-.2, 1.76], [.35, 1.69], [.85, 1.42], [1.25, 1.12]],
  gw: [[-2.16, .74], [-1.7, .83], [0, .86], [.8, .84], [1.25, .72]], gr: [[-2.16, .62], [-1, .67], [0, .67], [.8, .67], [1.25, .66]], g0: -2.16, g1: 1.25, roofZ: [-1.68, .26], pB: [-.3, -.2], sideR: [-1.8, .9],
};
const VAN = {
  ...SEDAN, id: 4, z0: -2.55, z1: 2.5, axF: 1.62, axR: -1.58, rF: .36, rR: .36, track: .83, tw: .24,
  W: [[-2.55, .92], [-2.3, .985], [0, 1.0], [1.62, .99], [2.15, .94], [2.5, .80]],
  sh: [[-2.55, 1.18], [1.0, 1.18], [1.62, 1.12], [2.1, 1.0], [2.5, .82]],
  c: [[-2.55, 1.25], [1.2, 1.25], [1.75, 1.17], [2.1, 1.05], [2.5, .84]],
  s: [[-2.55, .36], [-2.1, .30], [2.1, .28], [2.5, .32]],
  roof: [[-2.5, 1.95], [-2.42, 2.12], [-2.1, 2.2], [0, 2.24], [.75, 2.18], [1.15, 1.92], [1.8, 1.18]],
  gw: [[-2.5, .945], [0, .985], [.8, .975], [1.3, .94], [1.8, .80]], gr: [[-2.5, .84], [0, .84], [.8, .82], [1.8, .76]], g0: -2.5, g1: 1.8, roofZ: [-2.4, .8], pB: [-2.3, .22], sideR: [-2.45, 1.4],
};
export const SPECS = { SPORT, SEDAN, HATCH, SUV, VAN };

const cr = (a, b, c, d, t) => .5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t * t * t);
// Halber Querschnitt (Stützpunkte) -> n+1 Punkte, gespiegelt zum geschlossenen Ring
function ring(P, n) {
  const k = P.length - 1, half = [];
  for (let i = 0; i <= n; i++) {
    const f = i / n * k, j = Math.min(Math.floor(f), k - 1), t = f - j;
    const g = q => q < 0 ? [-P[-q][0], P[-q][1]] : q > k ? [-P[2 * k - q][0], P[2 * k - q][1]] : P[q];
    const a = g(j - 1), b = g(j), c = g(j + 1), d = g(j + 2);
    half.push([Math.max(0, cr(a[0], b[0], c[0], d[0], t)), cr(a[1], b[1], c[1], d[1], t), i / n]);
  }
  half[0][0] = 0; half[n][0] = 0; return half;
}
function loft(rings, closedBottom, part) { // rings: [{z(x,y), h:[[x,y,u]..]}]
  const n = rings[0].length, m = rings.length, full = closedBottom ? 2 * n - 2 : 2 * n - 1, pos = [], uv = [], idx = [];
  for (const h of rings) for (let i = 0; i < full; i++) { const mir = i >= n, q = h[mir ? 2 * n - 2 - i : i]; pos.push(mir ? -q[0] : q[0], q[1], q[3]); uv.push(q[2], mir ? -1 : 1); }
  const seg = closedBottom ? full : full - 1;
  for (let r = 0; r < m - 1; r++) for (let i = 0; i < seg; i++) { const a = r * full + i, b = r * full + (i + 1) % full, c = a + full, d = b + full; idx.push(a, b, c, b, d, c); }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.setIndex(idx); g.computeVertexNormals();
  g.setAttribute('part', new THREE.Float32BufferAttribute(new Float32Array(pos.length / 3).fill(part), 1)); return g;
}
function shell(S, q) {
  const W = curve(S.W), sh = curve(S.sh), c = curve(S.c), s = curve(S.s), NZ = Math.round(110 * q), NU = Math.round(44 * q), CAP = Math.round(14 * q) + 3, rings = [];
  const sec = z => { const w = W(z), a = s(z), b = sh(z), t = c(z), y = f => lerp(a, b, f); return ring([[0, a], [.45 * w, a], [.80 * w, a + .005], [.945 * w, a + .045], [.985 * w, y(.30)], [.972 * w, y(.58)], [w, y(.83)], [.968 * w, y(.955)], [.86 * w, lerp(b, t, .08) + .008], [.62 * w, lerp(b, t, .62) + .006], [.32 * w, t + .004], [0, t]], NU); };
  const add = (z, k, zo, bow) => { const h = sec(z), cy = lerp(s(z), c(z), .5), w = W(z); rings.push(h.map(p => { const x = p[0] * k, y = cy + (p[1] - cy) * k; return [x, y, p[2], zo - bow * Math.pow(Math.abs(x) / w, 2.4)]; })); };
  const f = .16, bowR = -.16, bowF = .26; // Endkappen: gerundet, in der Draufsicht gewölbt
  for (let i = 0; i < CAP; i++) { const a = i / CAP * Math.PI / 2; add(S.z0, .001 + .999 * Math.pow(Math.sin(a), .42), S.z0 - f * .45 * Math.cos(a), bowR); }
  for (let i = 0; i <= NZ; i++) { const z = lerp(S.z0, S.z1, i / NZ), e0 = Math.max(0, 1 - (z - S.z0) / .9), e1 = Math.max(0, 1 - (S.z1 - z) / 1.0); add(z, 1, z, bowR * e0 * e0 + bowF * e1 * e1); }
  for (let i = CAP - 1; i >= 0; i--) { const a = i / CAP * Math.PI / 2; add(S.z1, .001 + .999 * Math.pow(Math.sin(a), .42), S.z1 + f * .45 * Math.cos(a), bowF); }
  return loft(rings, true, 0);
}
function canopy(S, q) {
  const R = curve(S.roof), gw = curve(S.gw), gr = curve(S.gr), sh = curve(S.sh), c = curve(S.c), N = Math.round(64 * q), U = Math.round(30 * q), rings = [];
  for (let i = 0; i <= N; i++) {
    const z = lerp(S.g0, S.g1, i / N), b = Math.min(sh(z), c(z)) - .10, t = R(z), h = t - b, w = gw(z), r = Math.min(gr(z), w), e0 = Math.max(0, 1 - (z - S.z0) / .9);
    const P = [[w + .015, b], [w - .01, b + h * .28], [lerp(w, r, .42), b + h * .58], [lerp(w, r, .85), b + h * .84], [r * .84, b + h * .955], [r * .45, b + h * .995], [0, b + h]];
    const k = P.length - 1, H = [];
    for (let j = 0; j <= U; j++) { const f = j / U * k, a = Math.min(Math.floor(f), k - 1), v = f - a, g = q => q < 0 ? [2 * P[0][0] - P[1][0], 2 * P[0][1] - P[1][1]] : q > k ? [-P[2 * k - q][0], P[2 * k - q][1]] : P[q]; const A = g(a - 1), B = g(a), C = g(a + 1), D = g(a + 2); H.push([Math.max(0, cr(A[0], B[0], C[0], D[0], v)), cr(A[1], B[1], C[1], D[1], v), j / U, z]); }
    for (const p of H) p[3] += .16 * e0 * e0 * Math.pow(p[0] / curve(S.W)(z), 2.4); // Heck gewölbt wie die Karosserie
    H[U][0] = 0; rings.push(H);
  }
  const e = rings[0], cy = e[0][1]; for (const k of [.995, .97, .5, .01]) rings.unshift(e.map(p => [p[0] * k, cy + (p[1] - cy) * k, p[2], p[3] - (1 - k) * .03]));
  return loft(rings, false, 1);
}
const box = (w, h, d) => new THREE.BoxGeometry(w, h, d);
function extras(S, kind) { // Anbauteile: Teil 2 = schwarz matt, 3 = Lack ohne Muster, 4 = Metall, 5 = Blau, 6 = Rot
  const L = [], a = (g, m, part) => L.push({ g, m, part }), sh = curve(S.sh), W = curve(S.W), s = curve(S.s);
  for (const [z, r] of [[S.axF, S.rF], [S.axR, S.rR]]) for (const x of [-1, 1]) { // Radkästen
    const g = new THREE.CylinderGeometry(r + .06, r + .06, .26, 28, 1, true, 0, Math.PI); g.rotateZ(Math.PI / 2); a(g, M(x * (W(z) - .22), r, z), 2);
    const u = Math.asin((r - s(z)) / (r + .07)); a(new THREE.CircleGeometry(r + .07, 28, -u, Math.PI + 2 * u), M(x * (W(z) - .345), r, z, 0, x * Math.PI / 2, 0), 2);
  }
  const ell = new THREE.SphereGeometry(1, 18, 12), mz = S.sideR[1] - .02, my = sh(mz) + (kind === 'SPORT' ? .13 : .15), mx = W(mz);
  for (const x of [-1, 1]) { a(ell, M(x * (mx + .05), my, mz, 0, x * .12, 0, .115, .062, .075), 3); { const A = new THREE.Vector3(x * (mx - .17), sh(mz) - .05, mz + .05), E = new THREE.Vector3(x * (mx + .04), my - .02, mz), D = E.clone().sub(A), L = D.length(); a(new THREE.CylinderGeometry(.020, .034, L, 12), new THREE.Matrix4().compose(A.add(E).multiplyScalar(.5), new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), D.normalize()), new THREE.Vector3(1, 1, 1.7)), 2); } /* Arm reicht von der Schulter bis in den Spiegel */ }
  if (kind === 'SPORT') {
    a(box(1.36, .018, .30), M(0, .128, 1.98, .04), 2);                       // Frontlippe
    for (const x of [-.52, -.26, 0, .26, .52]) a(box(.018, .13, .34), M(x, .275, -2.16, .35), 2); // Diffusor
    for (const x of [-1, 1]) { a(box(.10, .035, 1.72), M(x * .90, .165, 0), 2); a(new THREE.TorusGeometry(.062, .012, 8, 24), M(x * .17, .43, -2.37), 4); a(new THREE.CylinderGeometry(.06, .06, .12, 20, 1, true), M(x * .17, .43, -2.32, Math.PI / 2), 4); a(new THREE.CircleGeometry(.06, 20), M(x * .17, .43, -2.33, 0, Math.PI), 2); }
    // Heckflügel: Profil über die Breite leicht gewölbt
    const wing = box(1.78, .028, .30, 1, 1, 1); a(wing, M(0, 1.095, -2.08, .13), 2); for (const x of [-1, 1]) { a(box(.022, .17, .36), M(x * .895, 1.07, -2.08, .05), 3); a(box(.03, .27, .16), M(x * .48, .96, -2.02, .25), 2); }
  }
  if (kind === 'POLICE') { a(box(1.12, .035, .26), M(0, 1.475, -.3), 2); a(box(.46, .095, .2), M(.29, 1.53, -.3), 5); a(box(.46, .095, .2), M(-.29, 1.53, -.3), 6); a(box(.9, .3, .06), M(0, .52, 2.43), 2); }
  if (kind === 'TAXI') a(box(.52, .15, .2), M(0, 1.53, -.2), 7);
  return L.map(e => { const n = e.g.attributes.position.count; return { ...e, g: e.g }; });
}

export const KENN = 'vec4 kenn(vec2 p, vec2 h){ vec2 k = vec2(p.x * -sign(vL.z), p.y) / h; vec4 t = texture2D(tKenn, vec2(k.x * -.5 + .5, 1. - (uKenn + .5 - clamp(k.y, -1., 1.) * .5) / 8.)); return vec4(t.rgb, cov(max((abs(k.x) - 1.) * h.x, (abs(k.y) - 1.) * h.y))); }';
let kennTex = null; // Kennzeichen, acht untereinander. Das oberste gehört dem Spieler
export function kennzeichen() {
  if (kennTex) return kennTex; const w = 512, h = 112, n = 8, cv = document.createElement('canvas'); cv.width = w; cv.height = h * n; const x = cv.getContext('2d'); x.textAlign = 'center'; x.textBaseline = 'middle';
  ['EH  R 1', 'EH  KL 84', 'EH  TU 310', 'EH  B 772', 'EH  MO 59', 'EH  XA 406', 'EH  P 93', 'EH  WE 28'].forEach((t, i) => { const y = i * h; x.fillStyle = '#e9e9e4'; x.fillRect(0, y, w, h); x.strokeStyle = '#15161a'; x.lineWidth = 7; x.strokeRect(5, y + 5, w - 10, h - 10); x.fillStyle = '#23428f'; x.fillRect(9, y + 9, 38, h - 18); x.fillStyle = '#101114'; x.font = 'bold 84px "Barlow Condensed", sans-serif'; x.fillText(t, w / 2 + 20, y + h / 2 + 5); });
  kennTex = new THREE.CanvasTexture(cv); kennTex.colorSpace = THREE.SRGBColorSpace; kennTex.anisotropy = 8; return kennTex;
}
// ---- Lackmaterial: ein Shader für alle Karosserien ------------------------------------------------------
const BODY_GLSL = /* glsl */`
float sdBox2(vec2 p, vec2 c, vec2 b, float r){ vec2 q = abs(p - c) - b + r; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r; }
float cov(float d){ float w = fwidth(d) + 1e-5; return clamp(.5 - d / w, 0., 1.); }
float wabe(vec2 p, float s){ p /= s; const vec2 r = vec2(1., 1.732); vec2 a = mod(p, r) - r * .5, b = mod(p - r * .5, r) - r * .5, g = dot(a, a) < dot(b, b) ? a : b; g = abs(g); float d = .5 - max(g.x, dot(g, vec2(.5, .866))); return (1. - smoothstep(.07, .07 + fwidth(p.x) * 1.5, d)) * clamp(1.6 - fwidth(p.x) * 2.6, 0., 1.); } // Wabengitter
float line(float d, float t){ return cov(abs(d) - t); }
float sdSeg(vec2 p, vec2 a, vec2 b){ vec2 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0., 1.)); }
float lerp1(float a, float b, float t){ return mix(a, b, clamp(t, 0., 1.)); }
float sdTri(vec2 p, vec2 a, vec2 b, vec2 c){ vec2 e0=b-a,e1=c-b,e2=a-c,v0=p-a,v1=p-b,v2=p-c; vec2 q0=v0-e0*clamp(dot(v0,e0)/dot(e0,e0),0.,1.),q1=v1-e1*clamp(dot(v1,e1)/dot(e1,e1),0.,1.),q2=v2-e2*clamp(dot(v2,e2)/dot(e2,e2),0.,1.); float s=sign(e0.x*e2.y-e0.y*e2.x); vec2 d=min(min(vec2(dot(q0,q0),s*(v0.x*e0.y-v0.y*e0.x)),vec2(dot(q1,q1),s*(v1.x*e1.y-v1.y*e1.x))),vec2(dot(q2,q2),s*(v2.x*e2.y-v2.y*e2.x))); return -sqrt(d.x)*sign(d.y); }
`;
export function paintMaterial(kind, color, opt = {}) {
  const S = SPECS[kind === 'POLICE' || kind === 'TAXI' ? 'SEDAN' : kind];
  const m = new THREE.MeshPhysicalMaterial({ color, metalness: opt.metal ?? .55, roughness: opt.rough ?? .31, clearcoat: 1, clearcoatRoughness: .035, envMapIntensity: 1.0, side: THREE.DoubleSide });
  const u = m.userData.u = { uBrake: { value: 0 }, uHead: { value: 1 }, uAx: { value: new THREE.Vector4(S.axF, S.rF + .062, S.axR, S.rR + .062) }, uSide: { value: new THREE.Vector4(S.sideR[0], S.sideR[1], S.pB[0], S.pB[1]) }, uRoof: { value: new THREE.Vector4(S.roofZ[0], S.roofZ[1], S.z0, S.z1) }, uCol2: { value: new THREE.Color(opt.color2 ?? color) }, uDamage: { value: 0 }, uSiren: { value: 0 }, uMask: { value: opt.own ? 0 : 1 }, uCock: { value: 0 }, tKenn: { value: kennzeichen() }, uKenn: { value: opt.own ? 0 : 1 + Math.floor(Math.random() * 7) } };
  m.defines = { KIND: { SPORT: 0, SEDAN: 1, HATCH: 2, SUV: 3, VAN: 4, POLICE: 5, TAXI: 6 }[kind] };
  m.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, u);
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute float part; varying vec3 vL; varying vec2 vU; varying float vPart; varying vec3 vNL; uniform float uDamage;').replace('#include <begin_vertex>', '#include <begin_vertex>\n{ float k = uDamage * uDamage * (.012 + .055 * smoothstep(.9, 2.2, abs(position.z))); vec3 q = position * vec3(4.1, 5.3, 3.7); transformed += k * vec3(sin(q.z + q.y * 1.3), sin(q.x * 1.2 + q.z * 1.7) - .5, sin(q.x + q.y * 1.9) - .6 * sign(position.z)); }\nvL = position; vU = uv; vPart = part; vNL = normal;');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vL; varying vec2 vU; varying float vPart; varying vec3 vNL; uniform sampler2D tNoise; uniform float uBrake,uHead,uDamage,uSiren,uMask,uCock; uniform vec4 uAx,uSide,uRoof; uniform vec3 uCol2; uniform sampler2D tKenn; uniform float uKenn;\nfloat gTief; vec3 gEmit; float gRough, gMetal, gClear;\n' + BODY_GLSL + KENN)
      .replace('#include <color_fragment>', /* glsl */`#include <color_fragment>
      if (uCock > .5 && vL.z < 1.0 && (abs(vL.x) < .80 || (vPart > .5 && vPart < 1.5))) discard; // Cockpit: nur Haube, Flanken und Spiegel bleiben
      gEmit = vec3(0.); gTief = 0.; gRough = roughness; gMetal = metalness; gClear = 1.;
      { vec3 p = vL; float ax = abs(p.x); vec3 col = diffuseColor.rgb; float black = 0., gloss = 0., lamp = 0., gitter = 0.; int part = int(vPart + .5);
      float zr = uRoof.z, zf = uRoof.w;
      if (part == 0) {
        // Radausschnitte
        float a1 = length(p.zy - vec2(uAx.x, uAx.y - .062)) - uAx.y, a2 = length(p.zy - vec2(uAx.z, uAx.w - .062)) - uAx.w, arch = min(a1, a2);
        if (arch < 0. && ax > (KIND == 0 ? .69 : .5)) discard; float lipA = cov(abs(arch - .012) - .010); col *= 1. - .25 * lipA;
        float side = smoothstep(.45, .7, abs(vNL.x));
        #if KIND == 0
          black = max(black, cov(p.y - .235 - .05 * smoothstep(1.4, 2.2, p.z)));                                       // Schweller
          // Lufteinlass hinter der Tür
          float it = sdTri(p.zy, vec2(-.38, .36), vec2(-.92, .70), vec2(-.86, .34)); black = max(black, cov(it) * side);
          // Fugen
          float dl = min(sdSeg(p.zy, vec2(.78, .27), vec2(.84, .60)), min(sdSeg(p.zy, vec2(.84, .60), vec2(.62, .74)), min(sdSeg(p.zy, vec2(-.32, .27), vec2(-.42, .50)), sdSeg(p.zy, vec2(-.42, .50), vec2(-.36, .80)))));
          float oben = smoothstep(.45, .7, vNL.y);
          dl = min(dl, min(sdSeg(p.zy, vec2(-1.72, .56), vec2(-2.02, .585)), sdSeg(p.zy, vec2(1.70, .43), vec2(1.98, .40))));            // Stoßfänger
          if (p.x > 0.) dl = min(dl, abs(length(p.zy - vec2(-1.02, .795)) - .062));                                                   // Tankdeckel
          float gf = sdBox2(p.zy, vec2(-.22, .665), vec2(.075, .013), .012); black = max(black, cov(gf) * side);                       // Griffmulde
          float dk = max(abs(ax - lerp1(.60, .66, (p.z + 2.2) / 1.0)), max(p.z + 1.20, -2.16 - p.z)); dk = min(dk, max(abs(p.z + 2.14), ax - .60)); // Motorhaube
          gTief = max(smoothstep(.013, .0, dl), smoothstep(.016, -.004, gf)) * side;
          col *= 1. - .85 * max(cov(dl - .0035) * side, cov(dk - .0035) * oben);
          float hl = abs(ax - mix(.50, .66, smoothstep(2., .9, p.z))); if (p.z > .95 && p.z < 1.98 && vNL.y > .4) { col *= 1. - .8 * cov(hl - .0035); gTief = max(gTief, smoothstep(.013, .0, hl)); }
          // Hauben-Auslässe
          float hv = sdBox2(vec2(ax - (p.z - 1.45) * -.25, p.z), vec2(.30, 1.45), vec2(.085, .16), .03); if (vNL.y > .4) black = max(black, cov(hv));
          float fr = smoothstep(1.55, 1.8, p.z), rr = smoothstep(-1.75, -1.95, p.z);
          // Front: Einlässe und schmale Scheinwerfer
          float gr = sdBox2(vec2(ax, p.y), vec2(0., .245), vec2(.40, .055), .03), gs = sdTri(vec2(ax, p.y), vec2(.50, .18), vec2(.80, .20), vec2(.80, .37)) - .012;
          black = max(black, fr * cov(min(gr, gs))); gitter = max(gitter, fr * cov(min(gr, gs) + .012) * wabe(vec2(p.x, p.y), .034));
          float hp = p.y - (.475 + (ax - .5) * .30 ); float hb = max(abs(hp) - .034, max(.46 - ax, ax - .90)); black = max(black, fr * cov(hb - .012) * .98); gloss = max(gloss, fr * cov(hb - .012));
          float drl = max(abs(hp + .016) - .0075, max(.48 - ax, ax - .885)); lamp = fr * cov(drl); gEmit += vec3(1., .97, .92) * lamp * 7. * uHead;
          float lens = length(vec2(fract((ax - .52) / .095) - .5, (hp - .012) / .095)) - .15; if (ax > .52 && ax < .80) gEmit += vec3(1., .96, .9) * fr * cov(lens) * 5. * uHead;
          // Heck: durchgehendes Leuchtband, schwarze Blende, Lamellen
          float bp = sdBox2(vec2(ax, p.y), vec2(0., .595), vec2(.80, .125), .05); black = max(black, rr * cov(bp)); gTief = max(gTief, rr * smoothstep(.012, .0, abs(bp))); gitter = max(gitter, rr * cov(sdBox2(vec2(ax, p.y), vec2(0., .545), vec2(.77, .062), .03)) * wabe(vec2(p.x, p.y), .036));
          float lb = max(abs(p.y - .675 - .02 * smoothstep(.5, .85, ax)) - .013, ax - .83), lb2 = max(abs(ax - .70) - .13, abs(p.y - .625) - .011);
          float hk = step(p.z, -1.9), tl = hk * max(cov(lb), cov(lb2)), glas = hk * cov(min(lb, lb2) - .020); black = max(black, glas); gloss = max(gloss, glas); gitter *= 1. - glas;
          float kern = exp(-pow((p.y - .675 - .02 * smoothstep(.5, .85, ax)) / .0085, 2.)), led = .72 + .28 * smoothstep(.12, .3, abs(fract(ax / .034) - .5)) * clamp(1.5 - fwidth(ax) / .010, 0., 1.);
          gEmit += vec3(1., .022, .010) * (cov(lb) * hk * (.42 + 1.5 * kern * led + 8.5 * uBrake) + cov(lb2) * hk * (.75 * led + 8. * uBrake) + glas * (.03 + .35 * uBrake));
          { float rs = sdBox2(vec2(ax, p.y), vec2(.70, .455), vec2(.085, .013), .006); float rm = hk * cov(rs); col = mix(col, vec3(.42, .015, .01), rm); black *= 1. - rm; gloss = max(gloss, rm); } // Rückstrahler
          vec4 kz = kenn(vec2(p.x, p.y - .553), vec2(.205, .044)); float km = hk * kz.a; black = max(black, hk * cov(sdBox2(vec2(ax, p.y), vec2(0., .553), vec2(.216, .054), .008))); black = max(black, rr * cov(p.y - .40));
          float sl = step(.5, fract(p.z * 13.)); if (p.z < -1.2 && p.z > -1.75 && vNL.y > .5 && ax < .42) { black = 1.; } if (km > 0.) { col = mix(col, kz.rgb * .85, km); black *= 1. - km; gitter *= 1. - km; gEmit += kz.rgb * km * .05 * uHead; }
          // Zierstreifen
          float st = min(abs(ax - .16) - .075, 1.); if (vNL.y > .25 || rr + fr > .5) col = mix(col, uCol2, cov(st) * step(.38, p.y) * step(-1.2, p.z));
        #else
          float sy = KIND == 4 ? .1 : 0.; float lo = (KIND == 3) ? .46 : .30;
          black = max(black, cov(p.y - lo - .11 * smoothstep(.55, .25, min(p.z - zr, zf - p.z)))); // Schürze vorn und hinten höher
          if (KIND == 3) black = max(black, cov(arch - .055) * side);
          float d1 = abs(p.z - (uSide.y + .03)), d2 = abs(p.z - (uSide.z + uSide.w) * .5), d3 = abs(p.z - (uAx.z + uAx.w + .12)); if (KIND == 4) { d2 = abs(p.z - .28); d3 = abs(p.z + 1.05); }
          float dd = min(d1, min(d2, d3)); { float hz = smoothstep(zr + .45, zr + .2, p.z), kl = KIND == 4 ? ax : max(abs(ax - .47), .47 - p.y), sf = abs(p.y - .47 - sy - (KIND == 3 ? .1 : 0.)); float hq = min(kl, sf); gTief = max(gTief, hz * smoothstep(.013, .0, hq)); col *= 1. - .75 * hz * cov(hq - .0035); } gTief += smoothstep(.013, .0, dd) * side * step(lo + .03, p.y); if (p.y > lo + .03) col *= 1. - .8 * cov(dd - .004) * side;
          float hd = min(sdBox2(p.zy, vec2(d1 < 9. ? uSide.y - .72 : 0., .86 + (KIND == 3 ? .16 : 0.) + (KIND == 4 ? .12 : 0.)), vec2(.09, .012), .01), sdBox2(p.zy, vec2(uSide.z - .62, .87 + (KIND == 3 ? .16 : 0.)), vec2(.09, .012), .01)); black = max(black, cov(hd) * side);
          float fr = smoothstep(zf - .55, zf - .3, p.z), rr = smoothstep(zr + .4, zr + .2, p.z); float ly = (KIND == 3) ? .84 : (KIND == 4 ? .80 : (KIND == 2 ? .68 : .665));
          float hl = sdBox2(vec2(ax, p.y - (ax - .6) * .16), vec2(.66, ly), vec2(.17, .055), .035); black = max(black, fr * cov(hl)); gloss = max(gloss, fr * cov(hl));
          gEmit += vec3(1., .95, .85) * fr * (cov(sdBox2(vec2(ax, p.y - (ax - .6) * .16), vec2(.66, ly - .036), vec2(.15, .008), .006)) * 5. + cov(length(vec2(ax - .60, p.y - ly - .004)) - .030) * 6.) * uHead;
          float gr = sdBox2(vec2(ax, p.y), vec2(0., ly - .02), vec2(.42, .06), .03), g2 = sdBox2(vec2(ax, p.y), vec2(0., .40 + (KIND == 3 ? .1 : 0.)), vec2(.62, .075), .04); black = max(black, fr * cov(min(gr, g2))); gitter = max(gitter, fr * cov(min(gr, g2) + .01) * step(.35, fract(p.y * 32.)) * clamp(1.5 - fwidth(p.y) * 60., 0., 1.));
          float ty = (KIND == 3) ? .98 : (KIND == 4 ? 1.02 : (KIND == 2 ? .84 : .80));
          float tb = KIND == 4 ? sdBox2(vec2(ax, p.y), vec2(.86, ty), vec2(.05, .17), .02) : sdBox2(vec2(ax, p.y), vec2(.68, ty), vec2(.20, .055), .03); float tl = rr * cov(tb); gloss = max(gloss, tl); black = max(black, rr * cov(tb - .012)); col = mix(col, vec3(.25, .01, .01), tl); black *= 1. - tl;
          { float rg = cov(abs(tb + .020) - .0065), qf = KIND == 4 ? p.y : ax, mu = .75 + .25 * smoothstep(.1, .3, abs(fract(qf / .03) - .5)) * clamp(1.5 - fwidth(qf) / .009, 0., 1.), rf = step(KIND == 4 ? abs(p.y - ty + .06) : abs(ax - .56), .035) * cov(tb + .032); // LED-Ring, Prismen, Rückfahrlicht
          col = mix(col, vec3(.55), tl * rf); gEmit += vec3(1., .03, .015) * tl * (1. - rf) * (.16 * mu + 1.5 * rg + 4.6 * uBrake * mu); }
          float pl = max(sdBox2(vec2(ax, p.y), vec2(0., .56 + (KIND == 3 ? .2 : 0.) + sy), vec2(.26, .058), .01), 0.); float plm = rr * cov(pl); vec4 kz = kenn(vec2(p.x, p.y - .56 - (KIND == 3 ? .2 : 0.) - sy), vec2(.26, .058)); col = mix(col, kz.rgb * .85, plm); if (plm > .5) { black = 0.; }
          #if KIND == 5
            float wd = step(uSide.x + .25, p.z) * step(p.z, uSide.y + .03) * step(.42, p.y) * step(p.y, .93) * side; col = mix(col, vec3(.8), wd);
          #endif
          #if KIND == 6
            vec2 ck = floor(vec2(p.z * 14., (p.y - .60) * 14.)); float cb = step(.60, p.y) * step(p.y, .742) * side; col = mix(col, vec3(mod(ck.x + ck.y, 2.) * .85 + .02), cb * step(-1.0, p.z) * step(p.z, .95));
          #endif
        #endif
      } else if (part == 1) {
        float u = vU.x, z = p.z; // u: 0 Gürtellinie .. 1 Dachmitte
        float railLo = .545, railHi = .665;
        float glassSide = max(max(u - railLo, uSide.x + (u * .55) - z), z - uSide.y + u * .62), top = railHi - u;
        #if KIND == 0
          glassSide = max(u - railLo, max(uSide.x + u * .25 - z, z - uSide.y - .5));
        #endif
        glassSide = max(glassSide, -(max(uSide.z - z, z - uSide.w)));
        float ws = max(top, uRoof.y - z + .0), rw = max(top, z - uRoof.x);
        #if KIND == 0
          rw = max(rw, -1.08 - z); float lou = max(top, max(z + 1.12, -1.68 - z)); if (cov(lou) > .5) { black = 1.; gloss = step(.42, fract(z * 11.)); }
          if (z > uRoof.x && z < uRoof.y && u > railHi) { col = mix(col, uCol2, cov(abs(ax - .16) - .075)); }
        #endif
        #if KIND == 4
          rw = max(top, .2 - z) + 9.; glassSide = max(max(u - railLo, .36 - z), z - uSide.y + u * .62);
          if (vNL.z < -.6 && z < -1.8) { glassSide = sdBox2(vec2(ax, p.y), vec2(.41, 1.70), vec2(.31, .24), .05); col *= 1. - .75 * cov(ax - .0035); } // Hecktüren mit Fenstern
        #endif
        float gl = max(cov(glassSide), max(cov(ws), cov(rw))); black = max(black, gl); gloss = max(gloss, gl);
        #if KIND == 5
          col = mix(col, vec3(.8), step(uRoof.x, z) * step(z, uRoof.y) * step(railLo, u));
        #endif
      } else if (part == 2) { black = 1.; }
      else if (part == 4) { col = vec3(.62); gRough = .22; gMetal = 1.; gClear = 0.; }
      else if (part == 5) { col = vec3(.02, .06, .35); gEmit += vec3(.05, .25, 1.) * 14. * step(0., uSiren) * uSiren; }
      else if (part == 6) { col = vec3(.35, .02, .02); gEmit += vec3(1., .04, .02) * 12. * max(-uSiren, 0.); }
      else if (part == 7) { col = vec3(.9, .75, .3); gEmit += vec3(1., .7, .25) * 1.6; }
      col = mix(col, mix(vec3(.012), vec3(.006, .008, .010), gloss), black); gRough = mix(gRough, mix(.62, .05, gloss), black); gMetal = mix(gMetal, 0., black); gClear *= mix(1., gloss, black); col += gitter * .055; gRough = mix(gRough, .38, gitter); gTief = max(gTief, gitter * -.6);
      // Schmutz und Kratzer
      float n = texture2D(tNoise, p.xz * .13 + p.y * .11).r * .55 + texture2D(tNoise, vec2(p.x + p.y, p.z) * .9).g * .45; float dm = uDamage * smoothstep(.62 - uDamage * .2, .70, n + uDamage * .06); col = mix(col, vec3(.05, .048, .045), dm * .8); gRough = mix(gRough, .8, dm); gClear *= 1. - dm;
      col = mix(col, vec3(.09, .075, .06), .28 * smoothstep(.45, .12, p.y)); gClear *= 1. - .5 * smoothstep(.45, .12, p.y);
      diffuseColor.rgb = col; }`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = gRough;').replace('#include <metalnessmap_fragment>', 'float metalnessFactor = gMetal;')
      .replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance += gEmit;')
      .replace('#include <clearcoat_normal_fragment_maps>', `#include <clearcoat_normal_fragment_maps>
      { vec3 px = dFdx(-vViewPosition), py = dFdy(-vViewPosition), r1 = cross(py, normal), r2 = cross(normal, px); float de = dot(px, r1), h = -.0035 * gTief * clamp(1.5 - length(px) * 330., 0., 1.); vec3 g = sign(de) * (dFdx(h) * r1 + dFdy(h) * r2); normal = normalize(abs(de) * normal - g); clearcoatNormal = normalize(abs(de) * clearcoatNormal - g); } // Fugen und Gitter als Relief
      diffuseColor.rgb *= mix(1., .62, gMetal * pow(1. - abs(dot(normal, normalize(vViewPosition))), 2.5));`)
      .replace('#include <lights_physical_fragment>', '#include <lights_physical_fragment>\nmaterial.clearcoat *= gClear;')
      .replace('#include <dithering_fragment>', '#include <dithering_fragment>\ngl_FragColor.a = uMask;');
  };
  m.customProgramCacheKey = () => 'paint' + kind; return lit(m);
}

// ---- Räder ----------------------------------------------------------------------------------------------
let wheelCache = {};
const mats = {};
export function wheelMats() {
  if (mats.tire) return mats;
  mats.tire = lit(new THREE.MeshStandardMaterial({ color: 0x141415, roughness: .88 }), s => { s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vRe;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvRe = position;'); s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vRe;').replace('#include <color_fragment>', `#include <color_fragment>
    { float r = length(vRe.yz), a = atan(vRe.y, vRe.z), lauf = smoothstep(.312, .320, r), x = abs(vRe.x), fa = clamp(1.6 - fwidth(vRe.x) * 90., 0., 1.); float ri = max(smoothstep(.007, .004, abs(x - .030)), smoothstep(.007, .004, abs(x - .082))), qu = smoothstep(.10, .07, abs(fract(a * 11.14 + x * 7.) - .5)) * step(.045, x); // Längsrillen, Querprofil
      float fl = (.5 + .5 * sin(r * 520.)) * smoothstep(.255, .262, r) * smoothstep(.312, .305, r); diffuseColor.rgb *= mix(.9 + .5 * fl * fa, 1.25 - .95 * max(ri, qu * .8) * fa, lauf); }`); }, 'reifen');
  mats.rim = new THREE.MeshStandardMaterial({ color: 0x7b7e86, roughness: .24, metalness: .95 });
  mats.rimS = new THREE.MeshStandardMaterial({ color: 0xb4b7bc, roughness: .28, metalness: .95 });
  mats.disc = new THREE.MeshStandardMaterial({ color: 0x6b6b6e, roughness: .35, metalness: .9 });
  mats.cal = new THREE.MeshStandardMaterial({ color: 0xc8a016, roughness: .4 });
  for (const k in mats) if (k !== 'tire') lit(mats[k], null, 'w' + k); mats.all = lit(new THREE.MeshStandardMaterial({ color: 0xffffff, vertexColors: true, roughness: .5, metalness: .3 }), null, 'wall');
  // Räder des Spielerautos: von der Bewegungsunschärfe ausgenommen
  mats.own = {}; for (const k of ['tire', 'rim', 'disc', 'cal']) mats.own[k] = lit(Object.assign(mats[k].clone(), { onBeforeCompile: mats[k].onBeforeCompile, customProgramCacheKey: mats[k].customProgramCacheKey }), s => { s.fragmentShader = s.fragmentShader.replace('#include <dithering_fragment>', 'gl_FragColor.a = 0.;'); }, 'own' + k);
  return mats;
}
function wheelGeo(r, w, sport) {
  const k = [r, w, sport].join(); if (wheelCache[k]) return wheelCache[k];
  const R = r * (sport ? .74 : .66), hw = w / 2, V = (x, y) => new THREE.Vector2(x, y);
  const tire = new THREE.LatheGeometry([V(R, -hw * .8), V(R + (r - R) * .45, -hw), V(r * .97, -hw * .86), V(r, -hw * .6), V(r, hw * .6), V(r * .97, hw * .86), V(R + (r - R) * .45, hw), V(R, hw * .8)], 40); tire.rotateZ(-Math.PI / 2);
  const parts = [], lip = new THREE.LatheGeometry([V(R * .90, -hw * .7), V(R * .93, hw * .55), V(R * .97, hw * .82), V(R * 1.01, hw * .82), V(R * 1.01, hw * .7)], 40); lip.rotateZ(-Math.PI / 2); parts.push({ g: lip });
  const n = sport ? 5 : 6, sp = new THREE.Shape(); sp.moveTo(-.034, .04); sp.lineTo(-.021, R * .95); sp.lineTo(.021, R * .95); sp.lineTo(.034, .04);
  const eg = new THREE.ExtrudeGeometry(sp, { depth: .028, bevelEnabled: true, bevelSize: .006, bevelThickness: .007, bevelSegments: 2 }); eg.rotateY(Math.PI / 2);
  for (let i = 0; i < n; i++) for (const o of sport ? [-.17, .17] : [0]) { const a = (i / n) * Math.PI * 2 + o; parts.push({ g: eg, m: new THREE.Matrix4().makeRotationX(a).multiply(M(hw * .42, 0, 0, 0, 0, .10)) }); }
  const hub = new THREE.CylinderGeometry(.06, .075, .06, 20); hub.rotateZ(-Math.PI / 2); parts.push({ g: hub, m: M(hw * .5) });
  const disc = new THREE.CylinderGeometry(R * .74, R * .74, .03, 32); disc.rotateZ(Math.PI / 2);
  const cal = merge([{ g: box(.09, R * .62, .11), m: M(0, 0, -R * .62) }]);
  return wheelCache[k] = { tire, rim: merge(parts), disc, cal };
}
export function makeWheel(r, w, sport, own, simple) {
  const G = wheelGeo(r, w, sport), m = own ? wheelMats().own : wheelMats();
  if (simple) { G.one ||= merge([{ g: G.tire, color: [.045, .045, .048] }, { g: G.rim, color: sport ? [.12, .125, .14] : [.5, .51, .53] }, { g: G.disc, color: [.2, .2, .21] }], ['position', 'normal', 'uv', 'color']); const o = new THREE.Group(), sp = new THREE.Mesh(G.one, m.all); sp.castShadow = true; o.add(nurNah(sp)); o.userData.spin = sp; return o; }
  const o = new THREE.Group(), spin = new THREE.Group();
  const t = new THREE.Mesh(G.tire, m.tire), rm = new THREE.Mesh(G.rim, sport ? m.rim : m.rimS || m.rim), d = new THREE.Mesh(G.disc, m.disc), c = new THREE.Mesh(G.cal, m.cal);
  t.castShadow = true; spin.add(nurNah(t), rm, d); o.add(spin); if (sport) o.add(c); o.userData.spin = spin; return o;
}
const geoCache = {};
export function bodyGeo(kind, q) {
  const k = kind + q; if (geoCache[k]) return geoCache[k]; const base = kind === 'POLICE' || kind === 'TAXI' ? 'SEDAN' : kind, S = SPECS[base];
  return geoCache[k] = merge([{ g: shell(S, q) }, { g: canopy(S, q) }, ...extras(S, kind)], ['position', 'normal', 'uv', 'part']);
}
export function makeCar(kind, color, opt = {}) {
  const base = kind === 'POLICE' || kind === 'TAXI' ? 'SEDAN' : kind, S = SPECS[base], q = opt.q ?? .6, sport = base === 'SPORT';
  const car = new THREE.Group(), body = new THREE.Group(), mat = paintMaterial(kind, color, opt), mesh = new THREE.Mesh(bodyGeo(kind, q), mat);
  mesh.castShadow = mesh.receiveShadow = true; body.add(nurNah(mesh)); car.add(body); const wheels = [];
  for (const [z, r, f] of [[S.axF, S.rF, 1], [S.axR, S.rR, 0]]) for (const x of [1, -1]) { const w = makeWheel(r, S.tw * (f || !sport ? 1 : 1.15), sport, opt.own, opt.simple); w.position.set(x * S.track, r, z); if (x < 0) w.scale.x = -1; w.userData.front = f; w.userData.r = r; car.add(w); wheels.push(w); }
  car.userData = { body, mesh, mat, u: mat.userData.u, wheels, S, kind }; return car;
}
