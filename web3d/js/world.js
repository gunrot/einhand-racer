// Insel: Gelände, Straße, Meer, Bewuchs, Bauwerke.
import { THREE, clamp, lerp, smooth, rng, fbm, noise2, merge, M } from './util.js';
import { track as T, LEN, HALF, at, pos, terrain, nearest } from './track.js';
import { U, W, H, HN, hAt, GRID as G, FOG_GLSL, SUN } from './light.js';
const V = (x, y, z) => new THREE.Vector3(x, y, z);
const SEC = 48, NS = Math.ceil(T.N / SEC);
export const tex = {};
export async function loadTextures(ren) {
  const L = new THREE.TextureLoader(), an = Math.min(8, ren.capabilities.getMaxAnisotropy());
  const f = { rock: 'alp_rock_color.jpg', rockN: 'alp_rock_normal.jpg', asph: 'asphalt.jpg', asphN: 'asphalt_n.jpg', grass: 'grass.jpg', grassN: 'grass_n.jpg', stone: 'stone.jpg', stoneN: 'stone_n.jpg', plaster: 'plaster.jpg', plasterN: 'plaster_n.jpg', roof: 'roof.jpg', roofN: 'roof_n.jpg', bush: 'bush.png', leaf: 'leaf_green.png' };
  await Promise.all(Object.entries(f).map(async ([k, v]) => { const t = await L.loadAsync('tex/' + v); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.anisotropy = an; t.colorSpace = v.endsWith('png') || k === 'rock' ? THREE.SRGBColorSpace : THREE.NoColorSpace; tex[k] = t; }));
}
// ---------------- Gelände ----------------
function terrainMat() {
  const m = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .95 });
  return W(m, s => {
    s.uniforms.tRock = { value: tex.rock }; s.uniforms.tRockN = { value: tex.rockN }; s.uniforms.tGrass = { value: tex.grass }; s.uniforms.tGrassN = { value: tex.grassN };
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vNW; attribute float road; varying float vRoad;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvNW = normal; vRoad = road;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vNW; varying float vRoad; uniform sampler2D tRock, tRockN, tGrass, tGrassN, tNoise; vec3 gN; float gR;')
      .replace('#include <color_fragment>', /* glsl */`
      { vec3 n = normalize(vNW), p = vWP; float dist = length(p - cameraPosition);
        vec3 no = texture2D(tNoise, p.xz * .0035).rgb, nf = texture2D(tNoise, p.xz * .031).rgb; float big = no.r, fine = nf.g;
        // Fels dreifach projiziert, zwei Maßstäbe
        vec3 w = pow(abs(n), vec3(4.)); w /= w.x + w.y + w.z; float sc = .085;
        vec3 r1 = texture2D(tRock, p.zy * sc).rgb * w.x + texture2D(tRock, p.xz * sc).rgb * w.y + texture2D(tRock, p.xy * sc).rgb * w.z;
        vec3 r2 = texture2D(tRock, p.zy * sc * .17).rgb * w.x + texture2D(tRock, p.xz * sc * .17).rgb * w.y + texture2D(tRock, p.xy * sc * .17).rgb * w.z;
        float rl = dot(r1, vec3(.4)) * 3.2, rl2 = dot(r2, vec3(.4)) * 3.2; float strat = texture2D(tNoise, vec2((p.y + big * 26.) * .021, big * .4)).r;
        vec3 rock = mix(vec3(.30, .245, .195), vec3(.52, .45, .37), strat) * (.35 + .55 * rl) * (.55 + .5 * rl2);
        vec3 nx = texture2D(tRockN, p.zy * sc).xyz * 2. - 1., ny = texture2D(tRockN, p.xz * sc).xyz * 2. - 1., nz = texture2D(tRockN, p.xy * sc).xyz * 2. - 1.;
        vec3 rn = normalize(n * 1. + (vec3(0., nx.y, nx.x) * w.x + vec3(ny.x, 0., ny.y) * w.y + vec3(nz.x, nz.y, 0.) * w.z) * 1.3);
        // trockenes Gras, Macchia, Erde
        float gt = texture2D(tGrass, p.xz * .23).r, gt2 = texture2D(tGrass, p.xz * .049).r; vec3 gn = texture2D(tGrassN, p.xz * .23).xyz * 2. - 1.;
        vec3 dry = vec3(.36, .29, .145), grn = vec3(.135, .155, .055), soil = vec3(.31, .22, .145);
        vec3 gr = mix(dry, grn, smoothstep(.36, .62, big * .7 + fine * .3)) * (.5 + .75 * gt) * (.6 + .55 * gt2); gr = mix(gr, soil * (.55 + .6 * gt), smoothstep(.55, .70, nf.r) * .8);
        float st = n.y + (rl - .8) * .10 + (fine - .5) * .16; float kr = smoothstep(.83, .70, st);
        // Strand und nasser Saum
        float beach = smoothstep(3.6, 1.6, p.y + (fine - .5) * 2.) * (1. - kr); gr = mix(gr, vec3(.50, .41, .29) * (.8 + .3 * gt), beach);
        // Kies am Straßenrand
        float gv = vRoad * smoothstep(.28, .6, vRoad + (fine - .5) * .9); gr = mix(gr, vec3(.30, .26, .21) * (.6 + .55 * gt), gv * (1. - kr));
        diffuseColor.rgb = mix(gr, rock, kr); gR = mix(.96, .82, kr); float wet = smoothstep(1.6, .2, p.y); diffuseColor.rgb *= 1. - .55 * wet; gR = mix(gR, .35, wet);
        gN = mix(normalize(n + vec3(gn.x, 0., gn.y) * .55 * (1. - smoothstep(20., 120., dist))), rn, kr); gN = normalize(mix(gN, n, smoothstep(200., 900., dist) * .6)); }`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = gR;')
      .replace('#include <normal_fragment_maps>', 'normal = normalize((viewMatrix * vec4(gN, 0.)).xyz);');
  }, 'terr');
}
function buildTerrain(scene) {
  const mat = terrainMat(), add = (P, N, R, I) => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setAttribute('road', new THREE.Float32BufferAttribute(R, 1)); g.setIndex(I); const m = new THREE.Mesh(g, mat); m.receiveShadow = true; scene.add(m); return m; };
  // Fernraster in Kacheln
  const CH = 32, nrm = (i, j) => { const a = H[j * G.nx + Math.max(i - 1, 0)], b = H[j * G.nx + Math.min(i + 1, G.nx - 1)], c = H[Math.max(j - 1, 0) * G.nx + i], d = H[Math.min(j + 1, G.nz - 1) * G.nx + i]; const v = V(a - b, 2 * G.c, c - d).normalize(); return [v.x, v.y, v.z]; };
  for (let cj = 0; cj < G.nz / CH; cj++) for (let ci = 0; ci < G.nx / CH; ci++) {
    const P = [], N = [], R = [], I = [], S = CH + 1; let any = false;
    for (let j = 0; j < S; j++) for (let i = 0; i < S; i++) { const a = Math.min(ci * CH + i, G.nx - 1), b = Math.min(cj * CH + j, G.nz - 1), o = b * G.nx + a, d = Math.abs(HN[o]); P.push(G.x0 + (a + .5) * G.c, H[o] - 3 * (1 - smooth(52, 63, d)), G.z0 + (b + .5) * G.c); N.push(...nrm(a, b)); R.push(0); }
    for (let j = 0; j < CH; j++) for (let i = 0; i < CH; i++) { const q = [0, 1, S, S + 1].map(k => j * S + i + k), O = q.map((v, k) => Math.min(cj * CH + j + (k >> 1), G.nz - 1) * G.nx + Math.min(ci * CH + i + (k & 1), G.nx - 1)); if (O.every(o => H[o] < -13) || O.every(o => Math.abs(HN[o]) < 47)) continue; any = true; I.push(q[0], q[2], q[1], q[1], q[2], q[3]); }
    if (any) add(P, N, R, I);
  }
  // feiner Streifen entlang der Straße
  const O = [8.6, 9.6, 10.8, 12.3, 14, 16, 18.5, 21.5, 25, 29, 34, 39.5, 45.5, 52, 58, 64], off = [...O.slice().reverse().map(v => -v), ...O], K = off.length;
  const row = [], e = .9; const hgt = (x, z) => terrain(x, z).h;
  for (let i = 0; i < T.N; i++) { const P = [], N = []; for (const d of off) { const x = T.x[i] - T.tz[i] * d, z = T.z[i] + T.tx[i] * d, h = hgt(x, z), q = Math.abs(d) > 30 ? 3 : e; const n = V(hgt(x - q, z) - hgt(x + q, z), 2 * q, hgt(x, z - q) - hgt(x, z + q)).normalize(); P.push(x, h - (Math.abs(d) === 64 ? 2.2 : 0), z); N.push(n.x, n.y, n.z); } row.push([P, N]); }
  for (let s = 0; s < NS; s++) {
    const a = s * SEC, b = Math.min(a + SEC, T.N), P = [], N = [], R = [], I = [];
    for (let i = a; i <= b; i++) { const r = row[i % T.N]; P.push(...r[0]); N.push(...r[1]); for (const d of off) R.push(1 - smooth(9, 13.5, Math.abs(d))); }
    for (let i = 0; i < b - a; i++) { const k0 = T.kind[(a + i) % T.N], k1 = T.kind[(a + i + 1) % T.N]; for (let k = 0; k < K - 1; k++) { const mid = k === K / 2 - 1, inner = Math.abs(off[k] + off[k + 1]) / 2 < 12; if (mid && !(k0 === 1 && k1 === 1)) continue; if (inner && (k0 === 1) !== (k1 === 1)) continue; const p = i * K + k; I.push(p, p + 1, p + K, p + 1, p + K + 1, p + K); } }
    add(P, N, R, I);
  }
}
// Streifen entlang der Strecke: prof = [[d, y, nx(quer), ny], ...] relativ zur Fahrbahn
function ribbon(i0, i1, prof, { vs = 1, step = 1, uOff = 0 } = {}) {
  const P = [], N = [], UV = [], I = [], K = prof.length; let u = uOff, c = 0; const len = [0]; for (let k = 1; k < K; k++) len.push(len[k - 1] + Math.hypot(prof[k][0] - prof[k - 1][0], prof[k][1] - prof[k - 1][1]));
  for (let i = i0; i <= i1; i += step) { const j = (i + T.N) % T.N; for (let k = 0; k < K; k++) { const [d, y, nx, ny] = prof[k]; P.push(T.x[j] - T.tz[j] * d, T.y[j] + y - T.bank[j] * clamp(d, -9, 9), T.z[j] + T.tx[j] * d); N.push(-T.tz[j] * nx, ny, T.tx[j] * nx); UV.push(i * T.ds * vs, len[k] * vs); } if (c++) for (let k = 0; k < K - 1; k++) { const p = (c - 2) * K + k; I.push(p, p + 1, p + K, p + 1, p + K + 1, p + K); } }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(UV, 2)); g.setIndex(I); return g;
}
// ---------------- Straße ----------------
export let roadMat;
function buildRoad(scene) {
  roadMat = W(new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .8 }), s => {
    s.uniforms.tAs = { value: tex.asph }; s.uniforms.tAsN = { value: tex.asphN };
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 vR; varying vec3 vT;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvR = uv;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 vR; uniform sampler2D tAs, tAsN, tNoise; float gR; vec3 gN;\nfloat ln(float d, float w){ float a = fwidth(d); return clamp((w - abs(d)) / a + .5, 0., 1.) * min(1., 2. * w / a + .15); }')
      .replace('#include <color_fragment>', /* glsl */`
      { float d = vR.x, l = vR.y; vec2 q = vWP.xz; vec3 no = texture2D(tNoise, q * .013).rgb; vec3 n2 = texture2D(tNoise, vec2(l * .011, d * .16)).rgb;
        float g1 = texture2D(tAs, q * .37).r, g2 = texture2D(tAs, q * .083 + .37).r, g = g1 * .7 + g2 * .3;
        vec3 c = mix(vec3(.125, .120, .120), vec3(.185, .172, .160), no.r) * (.42 + .8 * g);
        // Fahrspuren: glatt und dunkel poliert
        float lane = abs(fract((d + 7.4) / 3.7) - .5) * 3.7; float tr = smoothstep(.55, .0, abs(lane - .82)); c *= 1. - .20 * tr; gR = mix(.80, .60, tr * .8) + (g1 - .75) * .35 - .10 * smoothstep(.45, .65, n2.r);
        float pa = smoothstep(.61, .625, texture2D(tNoise, vec2(floor(l / 9.) * .137, floor((d + 7.4) / 3.7) * .31)).g) * step(abs(d), 7.3); c *= 1. - .22 * pa;
        // Markierung, abgefahren
        float wear = smoothstep(.18, .62, g1 * .55 + no.g * .5 + .06); float dash = step(fract(l / 12.), .42); float m = max(ln(abs(d) - 7.35, .075), ln(abs(d) - 3.7, .06) * dash); m = max(m, ln(abs(d) - .13, .055));
        vec3 mc = abs(d) < 1. ? vec3(.62, .40, .10) : vec3(.62, .60, .55); c = mix(c, mc * (.7 + .4 * g), m * wear * .92); gR = mix(gR, .55, m * wear);
        float ed = smoothstep(7.7, 8.5, abs(d) + (no.g - .5) * 1.4); c = mix(c, vec3(.27, .235, .19) * (.5 + .6 * g), ed * .75); gR = mix(gR, .95, ed);
        diffuseColor.rgb = c; vec3 an = texture2D(tAsN, q * .37).xyz * 2. - 1.; float ds = length(vWP - cameraPosition); gN = vec3(an.x, 0., an.y) * .5 * (1. - smoothstep(8., 60., ds)); gR = clamp(gR, .3, 1.); }`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = gR;').replace('#include <normal_fragment_maps>', 'normal = normalize(normal + (viewMatrix * vec4(gN, 0.)).xyz);');
  }, 'road');
  const off = [-9.4, -7, -4.5, -2, 0, 2, 4.5, 7, 9.4], K = off.length;
  for (let s = 0; s < NS; s++) { const a = s * SEC, b = Math.min(a + SEC, T.N), P = [], N = [], UV = [], I = []; for (let i = a; i <= b; i++) { const j = i % T.N; for (const d of off) { P.push(T.x[j] - T.tz[j] * d, T.y[j] - T.bank[j] * d - (Math.abs(d) > 9 ? .12 : 0), T.z[j] + T.tx[j] * d); const n = V(-T.tz[j] * T.bank[j], 1, T.tx[j] * T.bank[j]).normalize(); N.push(n.x - T.tx[j] * T.gr[j], n.y, n.z - T.tz[j] * T.gr[j]); UV.push(d, i * T.ds); } if (i > a) for (let k = 0; k < K - 1; k++) { const p = (i - a - 1) * K + k; I.push(p, p + 1, p + K, p + 1, p + K + 1, p + K); } }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(UV, 2)); g.setIndex(I); const m = new THREE.Mesh(g, roadMat); m.receiveShadow = true; scene.add(m); }
}
// ---------------- Meer ----------------
export let water;
function buildWater(scene) {
  const g = new THREE.PlaneGeometry(1, 1, 1, 1).rotateX(-Math.PI / 2);
  water = new THREE.Mesh(g, new THREE.ShaderMaterial({ uniforms: U, vertexShader: 'varying vec3 w; void main(){ vec4 p = modelMatrix * vec4(position, 1.); w = p.xyz; gl_Position = projectionMatrix * viewMatrix * p; }',
    fragmentShader: 'varying vec3 w; uniform sampler2D tNoise, tHeight, tBake; uniform samplerCube tSky; uniform vec4 uGrid; uniform float uTime;' + FOG_GLSL + /* glsl */`
    void main(){ vec3 v = w - cameraPosition; float l = length(v); vec3 d = v / l; float t = uTime;
      vec2 a = texture2D(tNoise, w.xz * .055 + vec2(.021, .013) * t).ba - .5, b = texture2D(tNoise, w.xz * .021 - vec2(.007, .011) * t).ba - .5, c = texture2D(tNoise, w.zx * .0052 + vec2(.0021, -.0016) * t).ba - .5;
      float far = 1. - smoothstep(300., 2600., l); vec2 s = (a * .30 + b * .34) * mix(.35, 1., far) + c * .26; vec3 n = normalize(vec3(s.x, 1., s.y)); 
      vec2 g = (w.xz - uGrid.xy) * uGrid.zw; float in_ = step(0., g.x) * step(g.x, 1.) * step(0., g.y) * step(g.y, 1.); float h = mix(-14., texture2D(tHeight, g).r, in_); float sh = mix(1., texture2D(tBake, g).r, in_);
      vec3 r = reflect(d, n); r.y = abs(r.y); float f = .02 + .98 * pow(1. - max(dot(-d, n), 0.), 5.); f = min(f, .75);
      float dep = clamp(-h / 13., 0., 1.); vec3 deep = vec3(.010, .052, .078), sha = vec3(.045, .22, .215); vec3 body = mix(sha, deep, smoothstep(.0, .75, dep)) * (.55 + .6 * sh); body += vec3(.01, .05, .045) * clamp((s.x + s.y) * 1.6 + .3, 0., 1.);
      vec3 col = mix(body, textureCube(tSky, vec3(-r.x, r.y, r.z)).rgb, f);
      float sp = max(dot(r, uSun), 0.); col += uSunCol * (pow(sp, 420.) * 26. + pow(sp, 60.) * .55) * sh;
      float nz = texture2D(tNoise, w.xz * .07 + t * .012).g, nz2 = texture2D(tNoise, w.xz * .019 - t * .006).r; float wv = sin((h * 1.35 + nz2 * 5.) + t * .9); float foam = smoothstep(-2.6, -.2, h + (nz - .5) * 1.8) + smoothstep(-6.5, -2., h) * smoothstep(.72, .98, wv) * smoothstep(.42, .60, nz); float cap = smoothstep(.665, .75, nz2 * .55 + nz * .5) * .35 * far; foam = clamp(foam * smoothstep(.30, .56, nz + .12) + cap, 0., 1.);
      col = mix(col, vec3(.72, .69, .66) * (.42 + .6 * sh), foam * .85);
      gl_FragColor = vec4(applyFog(col, w), 1.); }` }));
  water.scale.set(24000, 1, 24000); water.frustumCulled = false; water.renderOrder = 1; scene.add(water);
}
// ---------------- Bewuchs ----------------
const card = (w, h) => new THREE.PlaneGeometry(w, h);
function crown(R, shapes, n, size, flat = 0) { // Blattkarten auf einer Hülle; Normalen kugelig nach außen
  const L = [], C = V(0, 0, 0); for (let i = 0; i < n; i++) { const S = shapes[Math.floor(R() * shapes.length)], u = R() * 2 - 1, a = R() * 6.283, r = Math.pow(R(), .35), q = Math.sqrt(1 - u * u), p = V(Math.cos(a) * q * r * S[3] + S[0], u * r * S[4] + S[1], Math.sin(a) * q * r * S[3] + S[2]); const s = size * (.7 + .6 * R()), g = card(s, s); const m = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler((R() - .5) * 1.7 + (flat ? -1.1 : 0), R() * 6.28, (R() - .5) * 1.4)); m.setPosition(p); g.applyMatrix4(m); const N = g.attributes.normal, Q = g.attributes.position; for (let k = 0; k < 4; k++) { const v = V(Q.getX(k) - S[0], (Q.getY(k) - S[1]) * (S[3] / S[4]) + S[3] * .35, Q.getZ(k) - S[2]).normalize(); N.setXYZ(k, v.x, v.y, v.z); } const d = clamp(.62 + .45 * r + u * .22, .45, 1.2); L.push({ g, color: [d, d, d] }); } return merge(L, ['position', 'normal', 'uv', 'color']); }
function leafMat(map, color, key, cut = .42) {
  return W(new THREE.MeshStandardMaterial({ map, color, roughness: .85, alphaTest: cut, side: THREE.DoubleSide, vertexColors: true, alphaToCoverage: false }), s => {
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nuniform float uTime;').replace('#include <begin_vertex>', '#include <begin_vertex>\n#ifdef USE_INSTANCING\n{ vec3 o = instanceMatrix[3].xyz; float k = uTime * 1.7 + o.x * .3 + o.z * .2; transformed.xz += vec2(sin(k + position.y), cos(k * .8 + position.x)) * .018 * max(position.y, 0.); }\n#endif');
    // Normale nicht umdrehen (kugelige Schattierung) + Licht, das durch die Blätter scheint
    s.fragmentShader = s.fragmentShader.replace('#include <normal_fragment_begin>', 'vec3 normal = normalize(vNormal); vec3 nonPerturbedNormal = normal; float faceDirection = 1.;').replace('#include <aomap_fragment>', '{ vec3 ls = normalize((viewMatrix * vec4(uSun, 0.)).xyz); float th = pow(max(dot(-normalize(vViewPosition), -ls) * -1. , 0.), 3.); reflectedLight.directDiffuse += diffuseColor.rgb * uSunCol * (th * 1.3 + .30); }\n#include <aomap_fragment>');
  }, 'leaf' + key);
}
const barkMat = () => W(new THREE.MeshStandardMaterial({ color: 0x6a5e50, roughness: .95 }), null, 'bark');
function trunk(h, r0, r1, lean = 0) { const g = new THREE.CylinderGeometry(r1, r0, h, 7, 4); g.translate(0, h / 2, 0); const p = g.attributes.position; for (let i = 0; i < p.count; i++) { const y = p.getY(i) / h; p.setX(i, p.getX(i) + lean * y * y); } g.computeVertexNormals(); return g; }
function tuftTex() { // trockenes Grasbüschel, selbst gezeichnet
  const w = 512, h = 256, c = document.createElement('canvas'); c.width = w; c.height = h; const x = c.getContext('2d', { willReadFrequently: true }), R = rng(8);
  for (let i = 0; i < 210; i++) { const b = w / 2 + (R() + R() - 1) * 150, lean = (b - w / 2) * .55 + (R() - .5) * 90, H = (h - 14) * (.35 + .65 * R()) * (1 - Math.abs(b - w / 2) / 330), t = 2.2 + R() * 3.2, k = .55 + R() * .6; const g = x.createLinearGradient(0, h, 0, h - H); g.addColorStop(0, `rgb(${92 * k},${78 * k},${40 * k})`); g.addColorStop(1, `rgb(${232 * k},${196 * k},${122 * k})`); x.fillStyle = g; x.beginPath(); x.moveTo(b - t, h); x.quadraticCurveTo(b - t + lean * .2, h - H * .6, b + lean, h - H); x.quadraticCurveTo(b + t + lean * .2, h - H * .6, b + t, h); x.fill(); }
  const d = x.getImageData(0, 0, w, h), a = d.data, o = new Uint8Array(w * h * 4); for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const p = (j * w + i) * 4, q = ((h - 1 - j) * w + i) * 4; if (a[p + 3] > 8) { o[q] = a[p]; o[q + 1] = a[p + 1]; o[q + 2] = a[p + 2]; } else { o[q] = 150; o[q + 1] = 126; o[q + 2] = 76; } o[q + 3] = a[p + 3]; }
  const t = new THREE.DataTexture(o, w, h); t.colorSpace = THREE.SRGBColorSpace; t.generateMipmaps = true; t.minFilter = THREE.LinearMipmapLinearFilter; t.magFilter = THREE.LinearFilter; t.anisotropy = 4; t.needsUpdate = true; return t;
}
function buildPlants(scene, q) {
  const R = rng(77), bark = barkMat(), types = {};
  const def = (n, crownG, mat, tr, dist, sh = true) => types[n] = { parts: [[crownG, mat], ...(tr ? [[tr, bark]] : [])], dist, sh, inst: Array.from({ length: NS }, () => []) };
  const pineM = leafMat(tex.bush, 0xb4b88a, 'pine'), cypM = leafMat(tex.bush, 0x7f955a, 'cyp'), oliM = leafMat(tex.leaf, 0xc2cba4, 'oli'), busM = leafMat(tex.bush, 0xb9b872, 'bus'), graM = leafMat(tuftTex(), 0xd8d6c4, 'gra', .32);
  def('pine', crown(R, [[.7, 8.3, 0, 3.0, 1.0], [-1.6, 7.7, 1.3, 2.3, .85], [1.1, 7.6, -1.9, 2.1, .8], [2.6, 7.9, 1.1, 1.8, .7]], Math.round(74 * q), 2.5), pineM, merge([trunk(7.4, .26, .15, .6), { g: trunk(2.2, .12, .06, .2), m: M(.35, 5.6, 0, 0, 0, .9) }, { g: trunk(2.0, .11, .05, .2), m: M(.3, 5.8, 0, .9, 0, -.7) }]), 620);
  def('cyp', crown(R, [[0, 1.7, 0, .95, 1.5], [0, 3.9, 0, .95, 1.9], [0, 6.1, 0, .72, 1.7], [0, 8.0, 0, .38, 1.4]], Math.round(120 * q), 1.15), cypM, trunk(1.4, .16, .12), 620);
  def('oli', crown(R, [[0, 3.0, 0, 1.7, 1.15], [1.1, 2.7, .7, 1.2, .9], [-1.0, 2.8, -.6, 1.3, .95]], Math.round(52 * q), 1.6), oliM, merge([trunk(2.2, .24, .13, .35), { g: trunk(1.5, .13, .07, -.3), m: M(.05, 1.0, 0, .2, 1, .6) }]), 420);
  def('bush', crown(R, [[0, .55, 0, .95, .6], [.8, .42, .3, .7, .48], [-.6, .45, -.5, .7, .5]], Math.round(24 * q), 1.25), busM, null, 330);
  { const L = []; for (let i = 0; i < 5; i++) { const g = card(1.25, .62); g.translate(0, .29, 0); L.push({ g, m: M((R() - .5) * .9, 0, (R() - .5) * .9, 0, i * 1.26 + R() * .5), color: [1, 1, 1] }); } const g = merge(L, ['position', 'normal', 'uv', 'color']), n = g.attributes.normal, c = g.attributes.color, p = g.attributes.position; for (let i = 0; i < n.count; i++) { n.setXYZ(i, 0, 1, 0); const v = .75 + clamp(p.getY(i) * .6, 0, .35); c.setXYZ(i, v, v, v); } def('gra', g, graM, null, 105, false); }
  const rg = new THREE.IcosahedronGeometry(1, 2); { const p = rg.attributes.position; for (let i = 0; i < p.count; i++) { const v = V().fromBufferAttribute(p, i), k = .72 + .55 * noise2(v.x * 1.7 + 9, v.y * 1.7 + v.z * 1.3) ; v.multiplyScalar(k); v.y *= .75; p.setXYZ(i, v.x, v.y, v.z); } rg.computeVertexNormals(); }
  types.rock = { parts: [[rg, W(new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .9 }), s => { s.uniforms.tRock = { value: tex.rock }; s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tRock;').replace('#include <color_fragment>', 'vec3 rr = texture2D(tRock, vWP.xy * .22).rgb * .5 + texture2D(tRock, vWP.zy * .22).rgb * .5; diffuseColor.rgb = vec3(.40, .335, .27) * (.3 + dot(rr, vec3(1.7))) * (1. - .5 * smoothstep(1.4, .1, vWP.y));'); }, 'rock')]], dist: 420, sh: true, inst: Array.from({ length: NS }, () => []) };
  const put = (n, i, d, s, dy = 0, tilt = 0) => { const j = (i + T.N) % T.N, jx = (R() - .5) * 4, x = T.x[j] - T.tz[j] * d + T.tx[j] * jx, z = T.z[j] + T.tx[j] * d + T.tz[j] * jx, h = d * d > 64 * 64 ? hAt(x, z) : terrain(x, z).h; if (h < (n === 'rock' ? -2.5 : 1.8)) return; if (houseHit(x, z)) return; types[n].inst[Math.floor(j / SEC)].push(M(x, h + dy * s, z, (R() - .5) * tilt, R() * 6.28, (R() - .5) * tilt, s, s * (.88 + R() * .28), s)); };
  for (let i = 0; i < T.N; i++) {
    const k = T.kind[i], v = k === 3, f = i / T.N, dens = fbm(i * .021, 3.3, 3), grove = fbm(i * .012 + 40, 8, 3);
    if (k !== 1 && k !== 2) { for (let c = 0; c < 9 * q; c++) { const sd = R() < .5 ? -1 : 1; if (v && sd < 0) continue; put('gra', i, sd * (11 + Math.pow(R(), 1.6) * 22), .7 + R() * .8, -.03); } }
    if (R() < .75) put('bush', i, -(11.5 + R() * R() * 95), .7 + R() * 1.5, -.1); if (R() < .5) put('bush', i, 11.5 + R() * 34, .6 + R() * 1.1, -.1);
    if (R() < .42 * q) put('rock', i, -(12 + R() * R() * 70), .35 + R() * R() * 2.6, -.15, 1); if (R() < .9) put('rock', i, 24 + R() * 95, .6 + R() * R() * 4.5, -.2, 1);
    if (k === 2) continue;
    if (dens > .50 && R() < .42) put('pine', i, (R() < .72 ? -1 : 1) * (14 + R() * R() * 75), .75 + R() * .7);
    if (grove > .52 && !v && R() < .5) put('oli', i, -(15 + R() * 85), .8 + R() * .6);
    if (R() < (v ? .10 : .035)) for (let c = 0; c < 3; c++) put('cyp', i + c * 2, -(15 + R() * (v ? 90 : 30)), .8 + R() * .7);
  }
  // Reihe aus Pinien auf der Meerseite an schönen Stellen
  for (const [a, b] of [[.07, .125], [.515, .56], [.70, .74], [.90, .925]]) for (let i = Math.round(a * T.N); i < b * T.N; i += 4) put('pine', i, 13.2 + R() * 1.5, .85 + R() * .35);
  const objs = [], D = new THREE.Matrix4();
  for (const n in types) { const t = types[n]; t.inst.forEach((L, s) => { if (!L.length) return; for (const [g, m] of t.parts) { const im = new THREE.InstancedMesh(g, m, L.length); L.forEach((a, i) => { im.setMatrixAt(i, a); const c = .78 + R() * .4; im.setColorAt(i, new THREE.Color(c * (1 + (R() - .5) * .12), c, c * (1 + (R() - .5) * .1))); }); im.castShadow = t.sh; im.receiveShadow = n !== 'cyp'; im.computeBoundingSphere(); scene.add(im); objs.push([im, t.dist + 95]); } }); }
  // Fernbewuchs auf den Hängen: einfache Büsche als dunkle Tupfen
  { const L = [], g = crown(rng(4), [[0, 1.6, 0, 2.6, 1.7]], 7, 4.2), m = leafMat(tex.bush, 0x93a062, 'far'); let tries = 0; while (L.length < 4200 * q && tries++ < 60000) { const o = Math.floor(R() * H.length); if (HN[o] > -75 || H[o] < 4) continue; const i = o % G.nx, j = (o / G.nx) | 0; if (i < 2 || j < 2 || i > G.nx - 3 || j > G.nz - 3) continue; const sl = Math.hypot(H[o + 1] - H[o - 1], H[o + G.nx] - H[o - G.nx]) / 16; if (sl > .85) continue; const x = G.x0 + (i + R()) * 8, z = G.z0 + (j + R()) * 8; if (fbm(x * .006, z * .006, 3) < .44) continue; if (houseHit(x, z)) continue; L.push(M(x, hAt(x, z) - .4, z, 0, R() * 6, 0, .7 + R() * 1.1)); }
    const by = {}; for (const a of L) { const k = Math.floor((a.elements[12] + 2000) / 420) + '_' + Math.floor((a.elements[14] + 2000) / 420); (by[k] ||= []).push(a); } for (const k in by) { const im = new THREE.InstancedMesh(g, m, by[k].length); by[k].forEach((a, i) => im.setMatrixAt(i, a)); im.computeBoundingSphere(); scene.add(im); objs.push([im, 1900]); } }
  return objs;
}
// ---------------- Häuser ----------------
const houses = []; const houseHit = (x, z) => houses.some(h => (x - h[0]) ** 2 + (z - h[1]) ** 2 < h[2]);
const plasterMat = () => W(new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .92, vertexColors: true }), s => { s.uniforms.tP = { value: tex.plaster }; s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tP, tNoise;').replace('#include <color_fragment>', '#include <color_fragment>\nfloat pp = texture2D(tP, vec2(vWP.x + vWP.z, vWP.y) * .24).r; float st = texture2D(tNoise, vec2((vWP.x + vWP.z) * .05, vWP.y * .012)).r; diffuseColor.rgb *= (.35 + .85 * pp) * (.78 + .4 * st);'); }, 'plas');
const surfMat = (map, nmap, sc, o = {}) => W(new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .85, vertexColors: true, ...o }), s => { s.uniforms.tP = { value: map }; s.uniforms.uSc = { value: sc }; s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tP; uniform float uSc; varying vec2 vQ;').replace('#include <color_fragment>', '#include <color_fragment>\nfloat pp = texture2D(tP, vQ * uSc).r; diffuseColor.rgb *= .12 + 1.12 * pp * pp * 1.25;'); s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 vQ;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvQ = uv;'); }, 'surf' + sc);
function prism(w, h, d, ov) { // Satteldach: First entlang x
  const a = w / 2 + ov, b = d / 2 + ov, e = -ov * h / (d / 2), t = .16, P = [], N = [], UV = [], I = []; const quad = (p, uv) => { const o = P.length / 3; const n = V().subVectors(p[1], p[0]).cross(V().subVectors(p[2], p[0])).normalize(); p.forEach((v, i) => { P.push(v.x, v.y, v.z); N.push(n.x, n.y, n.z); UV.push(...uv[i]); }); I.push(o, o + 1, o + 2, o, o + 2, o + 3); }; const L = Math.hypot(b, h - e);
  for (const s of [1, -1]) { quad([V(-a * s, e, b * s), V(a * s, e, b * s), V(a * s, h, 0), V(-a * s, h, 0)], [[0, 0], [2 * a, 0], [2 * a, L], [0, L]]); quad([V(-a * s, e - t, b * s), V(a * s, e - t, b * s), V(a * s, e, b * s), V(-a * s, e, b * s)], [[0, 0], [2 * a, 0], [2 * a, t], [0, t]]); quad([V(a * s, e - t, b * s), V(a * s, e - t, -b * s), V(a * s, h - t, 0), V(a * s, h - t, 0)], [[0, 0], [1, 0], [1, 1], [0, 1]]); quad([V(a * s, e - t, -b * s), V(-a * s, e - t, -b * s), V(-a * s, h - t, 0), V(a * s, h - t, 0)], [[0, 0], [1, 0], [1, 1], [0, 1]]); for (const u of [1, -1]) quad(u * s > 0 ? [V(a * s, e - t, b * u), V(a * s, h - t, 0), V(a * s, h, 0), V(a * s, e, b * u)].reverse() : [V(a * s, e - t, b * u), V(a * s, h - t, 0), V(a * s, h, 0), V(a * s, e, b * u)], [[0, 0], [1, 0], [1, .1], [0, .1]]); }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(UV, 2)); g.setIndex(I); return g;
}
const BOX = new THREE.BoxGeometry(1, 1, 1);
function house(R, B, x, y, z, ry, o) { // Ursprung: Mitte vorn am Boden, +z zeigt zur Straße
  const base = M(x, y, z, 0, ry), { w, d, fl, col } = o, h = fl * 3.05 + .3, on = (L, g, m, color) => L.push({ g, m: base.clone().multiply(m), color }), trim = [.78, .74, .66], shut = o.shut;
  on(B.wall, BOX, M(0, h / 2 - 3, 0, 0, 0, 0, w, h + 6, d), col); on(B.wall, BOX, M(0, .35, 0, 0, 0, 0, w + .12, .9, d + .12), [.40, .36, .31]);
  if (o.flat) { on(B.wall, BOX, M(0, h + .35, d / 2 - .12, 0, 0, 0, w + .1, .9, .25), col); on(B.wall, BOX, M(0, h + .35, -d / 2 + .12, 0, 0, 0, w + .1, .9, .25), col); for (const s of [1, -1]) on(B.wall, BOX, M(s * (w / 2 - .12), h + .35, 0, 0, 0, 0, .25, .9, d), col); }
  else { const rh = d * .24; on(B.roof, prism(w, rh, d, .55), M(0, h, 0), o.roof); for (const s of [1, -1]) { const t = new THREE.BufferGeometry(); const a = s * w / 2; t.setAttribute('position', new THREE.Float32BufferAttribute([a, h, d / 2, a, h, -d / 2, a, h + rh, 0], 3)); t.setAttribute('normal', new THREE.Float32BufferAttribute([s, 0, 0, s, 0, 0, s, 0, 0], 3)); t.setIndex(s > 0 ? [0, 1, 2] : [0, 2, 1]); on(B.wall, t, M(), col); } on(B.wall, BOX, M(w * .28, h + rh * .8, d * .12, 0, 0, 0, .7, 1.7, .7), col); on(B.roof, BOX, M(w * .28, h + rh * .8 + .92, d * .12, 0, 0, 0, .9, .14, .9), o.roof); }
  const win = (px, py, pz, r, ww, wh, door, lit) => { const m = M(px, py, pz, 0, r), q = (L, g, k, c) => on(L, g, m.clone().multiply(k), c); q(B.wall, BOX, M(0, 0, .02, 0, 0, 0, ww + .32, wh + .32, .12), trim); q(lit ? B.lit : B.glass, BOX, M(0, 0, .06, 0, 0, 0, ww, wh, .1), lit ? [1, 1, 1] : [1, 1, 1]); q(B.wall, BOX, M(0, 0, .10, 0, 0, 0, .07, wh, .07), trim); if (!door) { q(B.wall, BOX, M(0, wh * .16, .10, 0, 0, 0, ww, .06, .07), trim); q(B.wall, BOX, M(0, -wh / 2 - .13, .12, 0, 0, 0, ww + .5, .1, .3), trim); if (shut) for (const s of [1, -1]) q(B.wall, BOX, M(s * (ww * .5 + ww * .27 + .1), 0, .12, 0, s * -.12, 0, ww * .5, wh + .05, .06), shut); } };
  const nw = Math.max(2, Math.round(w / 2.9)), nd = Math.max(1, Math.round(d / 3.6));
  for (let f = 0; f < fl; f++) { const y0 = f * 3.05 + 1.85; for (let i = 0; i < nw; i++) { const px = (i + .5) / nw * w - w / 2; if (f === 0 && i === (o.di ?? 0)) { on(B.wall, BOX, M(px, 1.15, d / 2 + .06, 0, 0, 0, 1.15, 2.3, .1), shut || [.25, .15, .1]); on(B.wall, BOX, M(px, 2.42, d / 2 + .06, 0, 0, 0, 1.5, .22, .22), trim); on(B.wall, BOX, M(px, .08, d / 2 + .4, 0, 0, 0, 1.6, .3, .8), [.45, .42, .37]); } else { const balc = f > 0 && o.balc && i % 2 === 0; win(px, balc ? y0 - .25 : y0, d / 2, 0, .95, balc ? 2.0 : 1.35, balc, R() < .22); if (balc) { on(B.wall, BOX, M(px, y0 - 1.42, d / 2 + .55, 0, 0, 0, 2.1, .14, 1.1), trim); for (let k = 0; k <= 9; k++) on(B.metal, BOX, M(px - 1 + k * .222, y0 - .92, d / 2 + 1.05, 0, 0, 0, .03, .9, .03), [.05, .05, .055]); on(B.metal, BOX, M(px, y0 - .46, d / 2 + 1.05, 0, 0, 0, 2.08, .05, .05), [.05, .05, .055]); for (const s of [1, -1]) on(B.metal, BOX, M(px + s * 1.02, y0 - .46, d / 2 + .55, 0, 0, 0, .05, .05, 1.0), [.05, .05, .055]); } } } for (const s of [1, -1]) for (let i = 0; i < nd; i++) win(s * w / 2, y0, (i + .5) / nd * d - d / 2, s * Math.PI / 2, .9, 1.3, false, R() < .18); }
  if (o.awn) { const g = new THREE.BoxGeometry(w * .55, .05, 1.7); on(B.wall, g, M(w * .1, 2.75, d / 2 + .8, .28), o.awn); }
  houses.push([x, z, (Math.max(w, d) * .5 + 2.6) ** 2]);
}
const WALLS = [[.78, .66, .47], [.72, .46, .32], [.80, .74, .63], [.70, .52, .40], [.76, .60, .36], [.62, .40, .30], [.80, .70, .55], [.70, .62, .52]], SHUT = [[.10, .22, .18], [.14, .24, .32], [.24, .13, .08], [.20, .26, .16], null], ROOF = [[.62, .30, .19], [.56, .27, .18], [.66, .36, .23], [.52, .29, .21]];
function buildVillage(scene) {
  const R = rng(2024), mk = () => ({ wall: [], roof: [], glass: [], lit: [], metal: [], stone: [] }), sectors = {}, B = i => sectors[Math.floor(((i + T.N) % T.N) / 24)] ||= mk(), pick = a => a[Math.floor(R() * a.length)];
  const place = (i, d, o, seat = 0) => { i = Math.round(i); const j = ((i % T.N) + T.N) % T.N, x = T.x[j] - T.tz[j] * d, z = T.z[j] + T.tx[j] * d; if (houses.some(h => (x - h[0]) ** 2 + (z - h[1]) ** 2 < (Math.sqrt(h[2]) + o.w * .5 - 1.2) ** 2)) return; const ry = Math.atan2(-T.tz[j] * -Math.sign(d), T.tx[j] * -Math.sign(d)) + (R() - .5) * (seat ? .5 : .06); const y = seat ? hAt(x + Math.sin(ry) * o.d * .5, z + Math.cos(ry) * o.d * .5) + .2 : T.y[j] - T.bank[j] * clamp(d, -9, 9) + .05; if (y < 2.4) return; house(R, B(i), x, y, z, ry, o); };
  const opt = (fl, k = 1) => ({ w: (6.5 + R() * 5) * k, d: 7 + R() * 2.5, fl, col: pick(WALLS), shut: pick(SHUT), roof: pick(ROOF), flat: R() < .13, balc: R() < .45, di: Math.floor(R() * 2), awn: null });
  const a = Math.round(-.072 * T.N), b = Math.round(.052 * T.N); let i = a;
  while (i < b) { const o = opt(2 + Math.floor(R() * 2.4)); if (R() < .35) o.awn = pick([[.55, .16, .12], [.75, .72, .62], [.16, .3, .28]]); place(i + o.w / 8, -(13.6 + o.d / 2 + R() * .8), o); i += (o.w + (R() < .2 ? 4.5 : .25)) / T.ds; }
  for (let r = 0; r < 6; r++) for (let k = a + 4; k < b; k += 2.6 + R() * 2.3) place(Math.round(k), -(30 + r * 17 + R() * 8), opt(1 + Math.floor(R() * 2.4)), 1);
  for (let k = a + 30; k < b - 60; k += 9 + R() * 9) if (k < -14 || k > 22) place(Math.round(k), 14.2 + 4 + R() * 2, { ...opt(1 + Math.floor(R() * 1.6)) });
  for (let k = 90; k < T.N - 130; k += 16 + R() * 34) { const kd = T.kind[Math.round(k) % T.N]; if (kd === 1 || kd === 2) continue; const n = 1 + Math.floor(R() * 2.5); for (let q = 0; q < n; q++) place(Math.round(k + q * 4), -(26 + R() * 75), opt(1 + Math.floor(R() * 2)), 1); }
  // Kirche mit Turm über dem Dorf
  { const j = 30, d = -44, x = T.x[j] - T.tz[j] * d, z = T.z[j] + T.tx[j] * d; houses.length && 0; const y = hAt(x, z), b0 = B(j), ry = Math.atan2(T.tz[j], -T.tx[j]), m = M(x, y, z, 0, ry), on = (L, g, k, c) => L.push({ g, m: m.clone().multiply(k), color: c }), c = [.80, .72, .58], t = [.6, .52, .42]; on(b0.wall, BOX, M(0, 11, 0, 0, 0, 0, 4.6, 34, 4.6), c); for (const h of [9, 18, 24]) on(b0.wall, BOX, M(0, h, 0, 0, 0, 0, 5.1, .4, 5.1), t); for (let s = 0; s < 4; s++) on(b0.glass, BOX, m && new THREE.Matrix4().makeRotationY(s * Math.PI / 2).multiply(M(0, 21, 2.3, 0, 0, 0, 1.4, 3.2, .1)), [1, 1, 1]); const cone = new THREE.ConeGeometry(3.5, 4.2, 4).rotateY(Math.PI / 4); on(b0.roof, cone, M(0, 30.1, 0), ROOF[0]); on(b0.wall, BOX, M(-10, 3, 0, 0, 0, 0, 16, 16, 9), c); on(b0.roof, prism(16, 3.2, 9, .5), M(-10, 11, 0), ROOF[1]); houses.push([x, z, 200]); }
  const mats = { wall: plasterMat(), roof: surfMat(tex.roof, 0, .42), metal: W(new THREE.MeshStandardMaterial({ color: 0xffffff, vertexColors: true, roughness: .5, metalness: .4 }), null, 'met'), glass: W(new THREE.MeshStandardMaterial({ color: 0x0b0e12, roughness: .06, metalness: .3, envMapIntensity: 1.3 }), null, 'gla'), lit: W(new THREE.MeshStandardMaterial({ color: 0x20140a, emissive: 0xffa552, emissiveIntensity: 1.15, roughness: .3 }), null, 'lit') };
  const out = []; for (const k in sectors) for (const n in mats) { const L = sectors[k][n]; if (!L.length) continue; const m = new THREE.Mesh(merge(L, ['position', 'normal', 'uv', 'color']), mats[n]); m.castShadow = n === 'wall' || n === 'roof'; m.receiveShadow = true; m.geometry.computeBoundingSphere(); scene.add(m); out.push([m, n === 'metal' ? 260 : 2600]); } return out;
}
// ---------------- Bauwerke an der Strecke ----------------
export const SIGNS = ['Dein Navi hat\ngekündigt', 'Omas Rollator\nwar schneller', 'Blinker?\nNie gehört', 'Lenkrad ist\nkein Deko', 'Bremsen ist\nfür Anfänger', 'Der Leitplanke\ngeht es schlecht', 'Fahrschule\n200 m zurück', 'Schön hier.\nSieht man bei\nTempo 30', 'Deine Versicherung\nweint', 'Links ist da,\nwo der Daumen\nrechts ist'];
function textTex(txt, { w = 1024, h = 512, bg = '#1d3b5c', fg = '#f3efe4', font = 'bold 118px Barlow Condensed, Arial Narrow, sans-serif', border = true } = {}) { const c = document.createElement('canvas'); c.width = w; c.height = h; const x = c.getContext('2d'); x.fillStyle = bg; x.fillRect(0, 0, w, h); if (border) { x.strokeStyle = fg; x.lineWidth = 12; x.strokeRect(24, 24, w - 48, h - 48); } x.fillStyle = fg; x.font = font; x.textAlign = 'center'; x.textBaseline = 'middle'; const L = txt.split('\n'), lh = h / (L.length + .9); L.forEach((l, i) => x.fillText(l, w / 2, h / 2 + (i - (L.length - 1) / 2) * Math.min(lh, 138), w - 100)); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t; }
function buildStructures(scene) {
  const out = [], stone = surfMat(tex.stone, 0, .34, { side: THREE.DoubleSide }), conc = plasterMat(), metal = W(new THREE.MeshStandardMaterial({ color: 0x9c9a94, roughness: .45, metalness: .75, side: THREE.DoubleSide }), null, 'rail'), glow = W(new THREE.MeshStandardMaterial({ color: 0, emissive: 0xffb060, emissiveIntensity: 5 }), null, 'glow');
  conc.side = THREE.DoubleSide; const add = (g, m, dist = 1200, cast = true) => { const o = new THREE.Mesh(g, m); o.castShadow = cast; o.receiveShadow = true; g.computeBoundingSphere(); scene.add(o); out.push([o, dist]); return o; };
  const col = (g, c) => { const n = g.attributes.position.count, a = new Float32Array(n * 3); for (let i = 0; i < n; i++) a.set(c, i * 3); g.setAttribute('color', new THREE.BufferAttribute(a, 3)); return g; };
  const frame = (i, d, y, extra) => { const j = ((i % T.N) + T.N) % T.N, m = new THREE.Matrix4().makeBasis(V(-T.tz[j], 0, T.tx[j]), V(0, 1, 0), V(-T.tx[j], 0, -T.tz[j])); m.setPosition(T.x[j] - T.tz[j] * d, T.y[j] + y - T.bank[j] * clamp(d, -9, 9), T.z[j] + T.tx[j] * d); return extra ? m.multiply(extra) : m; }; // x = rechts, z = gegen die Fahrtrichtung
  const runs = f => { const r = []; let s = -1; for (let i = 0; i <= T.N; i++) { const v = i < T.N && f(i); if (v && s < 0) s = i; if ((!v || (s >= 0 && i - s >= SEC)) && s >= 0) { r.push([s, i]); s = v ? i : -1; } } return r; };
  const wallP = (d, h, t, s) => [[d, -.6, -s, 0], [d, h, -s, 0], [d, h, 0, 1], [d + s * t, h, 0, 1], [d + s * t, h, s, 0], [d + s * t, -3.5, s, 0]];
  const sz = i => { const f = i / T.N; return fbm(i * .008 + 5, 1.7, 2) > .5; };
  // Meerseite: Leitplanke oder Natursteinmauer
  for (const [a, b] of runs(i => T.kind[i] !== 1 && T.kind[i] !== 2 && (T.kind[i] === 3 || T.kind[i] === 4 || sz(i)))) add(col(ribbon(a, b, wallP(9.75, .82, .45, 1)), [.82, .72, .58]), stone, 900);
  const posts = [];
  for (const [a, b] of runs(i => T.kind[i] === 0 && !sz(i))) { add(ribbon(a, b, [[9.72, .42, -1, -.3], [9.62, .50, -1, .5], [9.70, .59, -1, 0], [9.62, .68, -1, -.5], [9.72, .76, -1, .4]]), metal, 700); for (let i = a; i < b; i++) posts.push(frame(i, 9.86, .3, M(0, 0, 0, 0, 0, 0, .1, 1.1, .14))); }
  // Bergseite: niedrige Mauer im Dorf (Gehweg), sonst Steinmauer abschnittsweise
  for (const [a, b] of runs(i => T.kind[i] === 3)) add(col(ribbon(a, b, [[-9.5, -.3, 1, 0], [-9.5, .16, 1, 0], [-9.5, .16, 0, 1], [-13.4, .2, 0, 1]].reverse()), [.80, .74, .64]), stone, 700);
  for (const [a, b] of runs(i => T.kind[i] === 0 && fbm(i * .013 + 60, 4, 2) > .47)) add(col(ribbon(a, b, wallP(-9.9, 1.0, .5, -1)), [.74, .64, .50]), stone, 900);
  for (const [a, b] of runs(i => T.kind[i] === 0 && fbm(i * .013 + 60, 4, 2) <= .47)) { add(ribbon(a, b, [[-9.72, .42, 1, -.3], [-9.62, .50, 1, .5], [-9.70, .59, 1, 0], [-9.62, .68, 1, -.5], [-9.72, .76, 1, .4]]), metal, 700); for (let i = a; i < b; i++) posts.push(frame(i, -9.86, .3, M(0, 0, 0, 0, 0, 0, .1, 1.1, .14))); }
  const inst = (g, m, L, dist, cast = true, chunk = 70) => { for (let i = 0; i < L.length; i += chunk) { const S = L.slice(i, i + chunk), im = new THREE.InstancedMesh(g, m, S.length); S.forEach((a, k) => im.setMatrixAt(k, a)); im.castShadow = cast; im.receiveShadow = true; im.computeBoundingSphere(); scene.add(im); out.push([im, dist]); } };
  inst(BOX, metal, posts, 260, false);
  // Brücken: Steinbögen
  for (const [a, b] of [[.395, .425], [.80, .822]].map(v => v.map(f => Math.round(f * T.N)))) {
    const c = [.80, .70, .55]; for (const s of [1, -1]) add(col(ribbon(a - 2, b + 2, wallP(s * 9.7, .95, .5, s)), c), stone, 1600);
    add(col(ribbon(a - 1, b + 1, [[-10.2, -.25, 0, -1], [10.2, -.25, 0, -1]].reverse()), [.5, .45, .4]), stone, 1500, false);
    const span = 6, L = []; for (let i = a - 3; i < b + 3; i += span) for (const s of [1, -1]) { const w = span * T.ds, y0 = T.y[(i + 3) % T.N], dep = 60, sh = new THREE.Shape(); sh.moveTo(0, .1); sh.lineTo(w, .1); sh.lineTo(w, -dep); sh.lineTo(w - 1.7, -dep); sh.lineTo(w - 1.5, -w * .5); sh.absarc(w / 2, -w * .5, w / 2 - 1.5, 0, Math.PI, false); sh.lineTo(1.7, -dep); sh.lineTo(0, -dep); const g = new THREE.ShapeGeometry(sh, 16); const j0 = i % T.N, j1 = (i + span) % T.N, p0 = V(T.x[j0] - T.tz[j0] * s * 10.15, T.y[j0] - .1, T.z[j0] + T.tx[j0] * s * 10.15), p1 = V(T.x[j1] - T.tz[j1] * s * 10.15, T.y[j1] - .1, T.z[j1] + T.tx[j1] * s * 10.15), dir = p1.clone().sub(p0), hl = Math.hypot(dir.x, dir.z), P = g.attributes.position, N = g.attributes.normal; for (let k = 0; k < P.count; k++) { const u = P.getX(k) / w, y = P.getY(k); P.setXYZ(k, p0.x + dir.x * u, p0.y + dir.y * u + y, p0.z + dir.z * u); N.setXYZ(k, -dir.z / hl * s, 0, dir.x / hl * s); } L.push({ g, color: c }); }
    for (let i = a - 3; i <= b + 3; i += span) L.push({ g: BOX, m: frame(i, 0, -31, M(0, 0, 0, 0, 0, 0, 20.2, 60, 3.3)), color: c });
    { const n = 14, w = span * T.ds, r = w / 2 - 1.5; for (let i = a - 3; i < b + 3; i += span) for (let k = 0; k < n; k++) { const t0 = (k + .5) / n * Math.PI; L.push({ g: BOX, m: frame(i + span / 2, 0, -w * .5 - .1 + Math.sin(t0) * r, M(0, 0, -Math.cos(t0) * r, 0, 0, 0, 1, 1, 1).multiply(M(0, .1, 0, Math.PI / 2 - t0 + Math.PI / 2, 0, 0, 20.2, .3, r * Math.PI / n * 1.08).clone())), color: [.6, .52, .42] }); } }
    add(merge(L, ['position', 'normal', 'uv', 'color']), W(new THREE.MeshStandardMaterial({ color: 0xffffff, vertexColors: true, roughness: .9, side: THREE.DoubleSide }), s => { s.uniforms.tP = { value: tex.stone }; s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tP;').replace('#include <color_fragment>', '#include <color_fragment>\nfloat pp = texture2D(tP, vec2(vWP.x * .7 + vWP.z * .7, vWP.y) * .22).r; diffuseColor.rgb *= .15 + 1.1 * pp * pp * 1.2;'); }, 'arch'), 2600);
  }
  // Tunnel
  { const a = Math.round(.265 * T.N), b = Math.round(.305 * T.N) - 1, prof = []; for (let k = 0; k <= 22; k++) { const t = k / 22 * Math.PI, x = Math.cos(t) * 9.9, y = Math.pow(Math.sin(t), .62) * 7.6; prof.push([x, y - .15, -Math.cos(t), -Math.sin(t)]); }
    add(col(ribbon(a - 1, b + 1, prof, { vs: 1 }), [.62, .54, .45]), stone, 900, false); for (const s of [1, -1]) add(col(ribbon(a - 1, b + 1, [[s * 9.0, .0, -s, 0], [s * 9.0, .32, 0, 1], [s * 9.95, .32, 0, 1]].slice().sort(() => 0)), [.72, .66, .58]), stone, 700, false);
    const lamps = []; for (let i = a + 1; i < b; i += 3) for (const s of [1, -1]) lamps.push(frame(i, s * 6.6, 5.6, M(0, 0, 0, 0, 0, s * -.75, .55, .12, 1.7))); inst(BOX, glow, lamps, 900, false);
    for (const [i, s] of [[a, 1], [b, -1]]) { const sh = new THREE.Shape(); sh.moveTo(-17, -4); sh.lineTo(-17, 12.2); sh.lineTo(17, 12.2); sh.lineTo(17, -4); sh.lineTo(-17, -4); const ho = new THREE.Path(); ho.moveTo(9.9, -.3); for (let k = 0; k <= 22; k++) { const t = k / 22 * Math.PI; ho.lineTo(Math.cos(t) * 9.9, Math.pow(Math.sin(t), .62) * 7.6 - .15); } ho.lineTo(-9.9, -.3); sh.holes.push(ho); const g = new THREE.ExtrudeGeometry(sh, { depth: 3, bevelEnabled: false }); add(col(g.applyMatrix4(frame(i, 0, 0, M(0, 0, s > 0 ? 0 : -3))), [.80, .70, .56]), stone, 2000);
      const L = []; for (let k = 0; k < 15; k++) { const t = (k + .5) / 15 * Math.PI, x = Math.cos(t) * 10.5, y = Math.pow(Math.sin(t), .62) * 8.1; L.push({ g: BOX, m: frame(i, 0, 0, M(x, y, s > 0 ? 3.1 : -3.1, 0, 0, t - Math.PI / 2, 1.9, 1.15, .5)), color: [.62, .53, .42] }); } L.push({ g: BOX, m: frame(i, 0, 0, M(0, 12.5, s > 0 ? 1.6 : -1.6, 0, 0, 0, 35, .7, 4)), color: [.62, .53, .42] }); add(merge(L, ['position', 'normal', 'uv', 'color']), conc, 1800); } }
  // Galerie: Dach auf Säulen, Sonnenstreifen auf der Fahrbahn
  { const a = Math.round(.601 * T.N), b = Math.round(.635 * T.N), c = [.62, .58, .52], L = []; for (const [i, j] of [[a, a + 27], [a + 27, b]]) { add(col(ribbon(i, j, [[-10.4, 6.6, 0, -1], [10.9, 6.2, 0, -1]].reverse()), c), conc, 1200); add(col(ribbon(i, j, [[-14, 8.2, 0, 1], [10.9, 7.0, 0, 1], [10.9, 7.0, 1, 0], [10.9, 6.2, 1, 0]]), c), conc, 1500); add(col(ribbon(i, j, [[-10.4, 6.7, 1, 0], [-10.4, -.5, 1, 0]]), [.66, .56, .44]), stone, 1200); } for (let i = a; i <= b; i += 2) { L.push({ g: BOX, m: frame(i, 10.35, 3, M(0, 0, 0, 0, 0, 0, .7, 6.8, .95)), color: c }); L.push({ g: BOX, m: frame(i, 0, 6.15, M(0, 0, 0, 0, 0, -.012, 21, .55, .6)), color: c }); } add(merge(L, ['position', 'normal', 'uv', 'color']), conc, 1300); }
  // Laternen im Dorf und an der Promenade
  { const pole = merge([{ g: new THREE.CylinderGeometry(.05, .08, 5.6, 8), m: M(0, 2.8, 0) }, { g: new THREE.CylinderGeometry(.14, .17, .7, 8), m: M(0, .35, 0) }, { g: BOX, m: M(.45, 5.55, 0, 0, 0, 0, 1.0, .06, .06) }]), head = merge([{ g: new THREE.CylinderGeometry(.10, .22, .34, 8), m: M(.92, 5.38, 0) }]), P = [], q = []; for (let i = Math.round(-.072 * T.N); i < .052 * T.N; i += 7) for (const s of [1, -1]) { const m = frame(i + (s > 0 ? 3 : 0), s > 0 ? 10.6 : -10.1, .1, M(0, 0, 0, 0, s > 0 ? Math.PI : 0)); P.push(m); } inst(pole, W(new THREE.MeshStandardMaterial({ color: 0x15181a, roughness: .5, metalness: .6 }), null, 'pole'), P, 420, true, 24); inst(head, glow, P, 900, false, 24); }
  // Kurvenpfeile
  { const c = document.createElement('canvas'); c.width = 128; c.height = 128; const x = c.getContext('2d'); x.fillStyle = '#b3261e'; x.fillRect(0, 0, 128, 128); x.strokeStyle = '#f1ede2'; x.lineWidth = 24; x.beginPath(); x.moveTo(40, 18); x.lineTo(86, 64); x.lineTo(40, 110); x.stroke(); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; const m = W(new THREE.MeshStandardMaterial({ map: t, roughness: .45 }), null, 'chev'), A = [], g = new THREE.PlaneGeometry(1.15, 1.15), Q = []; for (let i = 0; i < T.N; i += 4) { const k = T.k[i]; if (Math.abs(k) < .0033 || T.kind[i]) continue; const s = -Math.sign(k); const f = frame(i, s * 10.5, 1.35, M(0, 0, 0, 0, -s * .35, s > 0 ? Math.PI : 0)); A.push(f); Q.push(frame(i, s * 10.55, .4, M(0, 0, -.06, 0, 0, 0, .07, 1.9, .07))); } inst(g, m, A, 600, false); inst(BOX, metal, Q, 300, false); }
  // Sprücheschilder
  SIGNS.forEach((t, k) => { let i = Math.round((.09 + k * .089) * T.N); while (T.kind[i % T.N]) i += 6; const s = k % 3 === 2 ? 1 : -1, g = new THREE.PlaneGeometry(6.4, 3.2), m = frame(i, s * 13.4, 4.3, M(0, 0, 0, 0, s * -.3)); add(g.applyMatrix4(m), W(new THREE.MeshStandardMaterial({ map: textTex(t, { bg: ['#1d3b5c', '#5c2a1d', '#24432f'][k % 3] }), roughness: .5 }), null, 'sign'), 700, false); const L = [{ g: BOX, m: m.clone().multiply(M(0, 0, -.09, 0, 0, 0, 6.6, 3.4, .12)) }]; for (const x of [-2.4, 2.4]) L.push({ g: BOX, m: m.clone().multiply(M(x, -2.6, -.2, 0, 0, 0, .16, 6.6, .16)) }); add(merge(L), metal, 700); });
  // Start und Ziel
  { const L = []; for (const s of [1, -1]) { L.push({ g: BOX, m: frame(2, s * 10.1, 3.6, M(0, 0, 0, 0, 0, 0, .5, 7.6, .5)) }); } L.push({ g: BOX, m: frame(2, 0, 7.1, M(0, 0, 0, 0, 0, 0, 20.6, 1.7, .4)) }); add(merge(L), W(new THREE.MeshStandardMaterial({ color: 0x1a1c20, roughness: .5, metalness: .5 }), null, 'gan'), 1500); const g = new THREE.PlaneGeometry(20, 1.5).applyMatrix4(frame(2, 0, 7.1, M(0, 0, .22))); add(g, W(new THREE.MeshStandardMaterial({ map: textTex('START  ·  COSTA ROSSA  ·  ZIEL', { w: 2048, h: 154, bg: '#a82018', font: 'bold 104px Barlow Condensed, Arial Narrow, sans-serif', border: false }), roughness: .5, emissive: 0xffffff, emissiveIntensity: .0 }), null, 'gb'), 1500, false);
    const c = document.createElement('canvas'); c.width = 512; c.height = 64; const x = c.getContext('2d'); for (let i = 0; i < 32; i++) for (let j = 0; j < 4; j++) { x.fillStyle = (i + j) & 1 ? '#d8d4c8' : '#17181a'; x.fillRect(i * 16, j * 16, 16, 16); } const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; const q = new THREE.PlaneGeometry(14.7, 1.9).rotateX(-Math.PI / 2).applyMatrix4(frame(2, 0, .02)); add(q, W(new THREE.MeshStandardMaterial({ map: t, roughness: .7, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }), null, 'chk'), 400, false); }
  // Leuchtturm auf der Tunnel-Landzunge
  { const j = Math.round(.285 * T.N), x = T.x[j] - T.tz[j] * 78, z = T.z[j] + T.tx[j] * 78, y = hAt(x, z), L = [{ g: new THREE.CylinderGeometry(2.3, 3.6, 22, 24), m: M(x, y + 9, z), color: [.80, .76, .68] }, { g: new THREE.CylinderGeometry(3.2, 3.0, .5, 24), m: M(x, y + 20.2, z), color: [.45, .13, .1] }, { g: new THREE.ConeGeometry(2.0, 2.2, 24), m: M(x, y + 24.4, z), color: [.45, .13, .1] }, { g: BOX, m: M(x - 7, y + 1.5, z, 0, .4, 0, 8, 7, 6), color: [.8, .74, .62] }]; add(merge(L, ['position', 'normal', 'uv', 'color']), conc, 4000); add(new THREE.CylinderGeometry(1.4, 1.4, 2.8, 16).applyMatrix4(M(x, y + 21.9, z)), glow, 4000, false); }
  return out;
}
export function buildWorld(scene, q = 1) {
  buildTerrain(scene); buildRoad(scene); buildWater(scene); const L = [...buildVillage(scene), ...buildStructures(scene), ...buildPlants(scene, q)];
  scene.traverse(o => { if (o.isMesh) { o.matrixAutoUpdate = false; o.updateMatrix(); } }); water.matrixAutoUpdate = true;
  const S = new THREE.Vector3(), objs = L.map(([o, d]) => { const b = o.boundingSphere || o.geometry.boundingSphere; return { o, d, c: b.center, r: b.radius }; });
  return { update(cam, k = 1) { water.position.set(cam.position.x, 0, cam.position.z); for (const e of objs) { const l = S.copy(e.c).sub(cam.position).length() - e.r; e.o.visible = l < e.d * k; } } };
}
