// Grashalme am Straßenrand: ein Vorrat an Reihen wandert mit der Kamera mit. Jeder Halm steht genau auf dem feinen Geländestreifen und hat die Farbe des Bodens darunter.
import { THREE, rng } from './util.js';
import { track as T, MAP, nearest } from './track.js';
import { TH } from './themes.js';
import { W } from './light.js';
const REIHEN = 24, HINTEN = 4, ZAHL = 300, HALME = 12, WEIT = 74; // Reihen zu je 4 m, Büschel je Reihe, Halme je Büschel, Sichtweite in m
// row, off: Stützpunkte des Geländestreifens aus buildTerrain(). darf(i, d, x, z, h, ny, r): wächst hier Gras? farbe: GLSL, das aus p die Bodenfarbe gr rechnet
export function wiese(scene, { row, off, tex, darf, farbe }) {
  const GR = TH.garten, R = rng(909), K = off.length, hoch = GR ? 10 : TH.savanne ? 1.7 : TH.dschungel ? 1.25 : 1, P = [], A = [], I = [];
  // Garten: Halme hoch wie Bäume, mit mehr Stufen und Mittelrippe
  if (GR) for (let b = 0; b < 6; b++) { const a = R() * 6.28, r = Math.sqrt(R()) * .5, h = .15 + .25 * R(), n = P.length / 3, S = [[.55, 0], [.85, .22], [1, .46], [.86, .68], [.52, .87], [0, 1]]; S.forEach(([w, y], k) => { for (const s of w ? [-w, w] : [0]) { P.push(Math.cos(a * 7) * r, y * h, Math.sin(a * 7) * r); A.push(s, y, a, .05 + .15 * R()); } if (k && w) { const p = n + k * 2 - 2; I.push(p, p + 1, p + 2, p + 1, p + 3, p + 2); } }); I.push(n + 8, n + 9, n + 10); const b0 = A[n * 4 + 3]; for (let k = 0; k < 11; k++) A[(n + k) * 4 + 3] = b0; }
  else for (let b = 0; b < HALME; b++) { const a = R() * 6.28, r = Math.sqrt(R()) * .42, h = .16 + .24 * R(), n = P.length / 3; for (const [s, y] of [[-1, 0], [1, 0], [-.7, .55], [.7, .55], [0, 1]]) { P.push(Math.cos(a * 7) * r, y * h, Math.sin(a * 7) * r); A.push(s, y, a, .10 + .16 * R()); } I.push(n, n + 1, n + 2, n + 1, n + 3, n + 2, n + 2, n + 3, n + 4); }
  const g = new THREE.InstancedBufferGeometry(), N = REIHEN * ZAHL, ort = new THREE.InstancedBufferAttribute(new Float32Array(N * 4), 4).setUsage(THREE.DynamicDrawUsage), art = new THREE.InstancedBufferAttribute(new Float32Array(N * 4), 4).setUsage(THREE.DynamicDrawUsage);
  g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(P, 3)); /* nur damit three.js Normalen durchreicht */ g.setAttribute('halm', new THREE.Float32BufferAttribute(A, 4)); g.setAttribute('ort', ort); g.setAttribute('art', art); g.setIndex(I); g.instanceCount = N;
  const m = W(new THREE.MeshStandardMaterial({ roughness: .9, side: THREE.DoubleSide }), s => {
    s.uniforms.tGrass = { value: tex.grass }; farbe.stoff?.(s);
    s.vertexShader = s.vertexShader.replace('#include <common>', `#include <common>\nattribute vec4 halm, ort, art; varying vec3 vG; varying vec2 vH; uniform sampler2D tGrass, tNoise${farbe.namen || ''}; uniform float uTime;`)
      .replace('#include <beginnormal_vertex>', 'vec3 objectNormal = normalize(vec3(art.x, sqrt(max(1. - art.x * art.x - art.y * art.y, .05)), art.y));')
      .replace('#include <begin_vertex>', /* glsl */`vec3 transformed; { vec3 p = ort.xyz; float dist = length(p - cameraPosition), klein = ort.w * (1. - smoothstep(${(WEIT * .55).toFixed(1)}, ${WEIT.toFixed(1)}, dist)), c = cos(art.z), si = sin(art.z);
        vec3 no = texture2D(tNoise, p.xz * .0035).rgb, nf = texture2D(tNoise, p.xz * .031).rgb; float big = no.r, fine = nf.g; ${farbe.glsl}
        vH = halm.xy; vG = ${GR ? 'mix(gr, vec3(dot(gr, vec3(.5))) * vec3(.9, 1.15, .30), .35 * art.w) * mix(.22, 1.75, smoothstep(0., .9, halm.y)) * (.75 + .5 * fract(halm.z * 3.7 + art.w * 5.))' : 'gr * mix(.55, 1.55, halm.y) * (.8 + .4 * art.w)'};
        vec3 q = position * klein; float w = halm.z + art.z, y2 = halm.y * halm.y; q.xz = mat2(c, si, -si, c) * q.xz; q.xz += vec2(cos(w), sin(w)) * y2 * halm.w * klein; // gebogen
        q.xz += vec2(sin(uTime * 1.9 + p.x * .35 + p.z * .2), cos(uTime * 1.5 + p.z * .3)) * .035 * y2 * klein; // Wind
        vec3 z = p + q, v = normalize(cross(vec3(0., 1., 0.), z - cameraPosition)); transformed = z + v * halm.x * (${GR ? '.085 + .05 * art.w + dist * .0011' : '.008 + dist * .00055'}) * step(.001, klein); } // zur Kamera gedreht, in der Ferne breiter, sonst flimmert es`);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vG; varying vec2 vH;').replace('#include <color_fragment>', GR ? '{ float e = 1. - clamp(fwidth(vH.x) * 2.5 - .3, 0., 1.); diffuseColor.rgb = vG * mix(1., (.80 + .26 * step(0., vH.x)) * (1. + .16 * sin(vH.x * 26.)) * (1. - .30 * (1. - smoothstep(.0, .09, abs(vH.x)))), e); }' : 'diffuseColor.rgb = vG;').replace('#include <normal_fragment_begin>', 'vec3 normal = normalize(vNormal); vec3 nonPerturbedNormal = normal; float faceDirection = 1.;').replace('#include <aomap_fragment>', (GR ? '{ float th = pow(max(dot(normalize(vWP - cameraPosition), uSun), 0.), 3.); reflectedLight.directDiffuse += diffuseColor.rgb * uSunCol * vec3(1.05, 1.1, .6) * (th * 1.6 + ' + (TH.night ? '.1' : '.32') + ') * smoothstep(.1, .8, vH.y); }\n' : '') + '#include <aomap_fragment>\nreflectedLight.directSpecular *= .2;');
  }, 'wiese' + TH.key);
  const o = new THREE.Mesh(g, m); o.frustumCulled = false; o.receiveShadow = true; scene.add(o);
  const reihe = (u, i) => { // u = Platz im Vorrat, i = Stützpunkt der Strecke
    const Z = rng(i * 7 + 3), a = row[i], n = (i + 1) % T.N, b = row[n], feld = T.schmal && i > MAP.F.feld[0] + 1 && i < MAP.F.feld[1] - 2;
    for (let k = 0; k < ZAHL; k++) {
      if (feld && k % 3 === 0) { const q = (u * ZAHL + k) * 4, v = Z(), d = (Z() + Z() - 1) * .42, g = (S, D) => T[S][i] + (T[S][n] - T[S][i]) * v + D; ort.array.set([g('x', -T.tz[i] * d), g('y', -.02), g('z', T.tx[i] * d), .25 + .35 * Z()], q); art.array.set([0, 0, Z() * 6.28, Z()], q); continue; } // Grasnarbe mitten im Feldweg
      const d = (Z() < .5 ? -1 : 1) * (GR ? 11.2 + Math.pow(Z(), 1.4) * 36 : 10.6 + Math.pow(Z(), 1.5) * 15), v = Z(), z1 = Z(), z2 = Z(), z3 = Z(), q = (u * ZAHL + k) * 4; let c = 0; while (c < K - 2 && off[c + 1] < d) c++;
      const f = (d - off[c]) / (off[c + 1] - off[c]), e = f + v < 1, L = (S, j) => { const p = c * 3 + j; return e ? a[S][p] + f * (a[S][p + 3] - a[S][p]) + v * (b[S][p] - a[S][p]) : b[S][p + 3] + (1 - f) * (b[S][p] - b[S][p + 3]) + (1 - v) * (a[S][p + 3] - b[S][p + 3]); }; // auf demselben Dreieck wie das Gelände
      const x = L(0, 0), y = L(0, 1), z = L(0, 2), ny = L(1, 1), ja = darf(i, d, x, z, y, ny, z3);
      ort.array.set([x, y - .02, z, ja ? hoch * (.7 + .7 * z1) * (GR ? .45 + .55 * Math.min(1, (Math.abs(d) - 11) / 14) : 1) : 0], q); art.array.set([L(1, 0), L(1, 2), z2 * 6.28, z1], q);
    }
    for (const t of [ort, art]) { t.addUpdateRange(u * ZAHL * 4, ZAHL * 4); t.needsUpdate = true; } };
  let i0 = -1, u0 = 0; const da = new Array(REIHEN).fill(-1);
  return { update(cam, an) { if (!(o.visible = an)) return; const i = nearest(cam.position.x, cam.position.z).i; if (i === i0) return; if (i0 >= 0) { let e = i - i0; if (e > T.N / 2) e -= T.N; else if (e < -T.N / 2) e += T.N; u0 += e; } i0 = i;
    for (let k = -HINTEN; k < REIHEN - HINTEN; k++) { const u = ((u0 + k) % REIHEN + REIHEN) % REIHEN, j = (i + k + T.N) % T.N; if (da[u] !== j) { da[u] = j; reihe(u, j); } } } };
}
