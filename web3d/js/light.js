// Licht, Himmel, Dunst: ein gemeinsames Abendlicht für alle Materialien.
import { THREE, rng } from './util.js';
import { terrain, track as T, pos, quer, CROSS, MAP } from './track.js';
import { TH } from './themes.js';
export const SUN = new THREE.Vector3(.6, .3, -.7).normalize(); const col = () => ({ value: new THREE.Color() });
export const GRID = { nx: 416, nz: 320, c: 8, x0: -1664, z0: -1280 };
const G = GRID;
export const U = { // gemeinsame Uniforms
  uSun: { value: SUN }, uSunCol: { value: new THREE.Color(1.0, .66, .36) }, uTime: { value: 0 }, tBake: { value: null }, tHeight: { value: null }, tNoise: { value: null },
  uGrid: { value: new THREE.Vector4(G.x0, G.z0, 1 / (G.nx * G.c), 1 / (G.nz * G.c)) }, uA0: col(), uA1: col(), uS0: col(), uS1: col(), uC0: col(), uC1: col(), uGr: col(), uCl: { value: 1 }, uSchatt: { value: 1 }, uRoehre: { value: 1 }, uGlanz: { value: 1 }, uFogK: { value: 1 }, uNight: { value: 0 }, uIce: { value: 0 }, uHeadP: { value: new THREE.Vector3() }, uHeadD: { value: new THREE.Vector3(0, 0, 1) }, uHeadI: { value: 0 }, uLampK: { value: .12 }, uCamV: { value: new THREE.Vector3() }, uDach: { value: new THREE.Vector4(1, 0, 0, 0) }, uDachQ: { value: new THREE.Vector2() }, /* Dach über der Fahrbahn: Richtung, Anfang und Ende ab der Kamera, Querlage der Kamera, Höhe */ uIn: { value: 0 }, uPegel: { value: 0 }, tSky: { value: null },
};
export function applyTheme() { SUN.set(...TH.sun).normalize(); U.uRoehre.value = +!!TH.tunnels.length; const S = (k, a) => U[k].value.setRGB(...a); S('uSunCol', TH.sunCol); S('uA0', TH.air[0]); S('uA1', TH.air[1]); S('uS0', TH.sky[0]); S('uS1', TH.sky[1]); S('uC0', TH.cloud[0]); S('uC1', TH.cloud[1]); const g = TH.ice ? [.60, .64, .72] : TH.g.dry, k = (TH.night ? .12 : .55) * (TH.ice ? .5 : 1); /* Licht vom Boden, im Winter vom Schnee */ U.uSchatt.value = TH.night ? 1 : 1.5; S('uGr', [g[0] * k, g[1] * k, g[2] * k]); U.uCl.value = TH.cloudAmt; U.uFogK.value = TH.fog; U.uNight.value = TH.night ? (TH.disc && !TH.rain ? 2 : 1) : 0; /* 2 = Sterne */ U.uIce.value = TH.ice && !TH.sea && !TH.watt ? 1 : 0; U.uPegel.value = 0; /* Wasserstand, bewegt sich nur in watt.js */ U.uHeadI.value = TH.head; U.uGlanz.value = TH.disc ? TH.head > 0 ? .4 : 1 : 0; /* hinter Wolken spiegelt sich keine Sonne, der Mond auf nassem Asphalt sonst zu grell */ U.uLampK.value = TH.rost ? .012 : .12; /* hohe Brücken liegen weit über dem Gelände */ }
// Deckenlampen der Galerien, nur nachts. Im Takt der Laternen, damit in der Großstadt die Spiegelungen auf der Fahrbahn dazu passen
export function galerieLampen() { const L = []; if (TH.night) for (const [a, b] of TH.gallery) for (let i = Math.ceil((a * T.N + 1) / 7) * 7; i < b * T.N - 1; i += 7) for (const d of [-7, 7]) L.push({ i, d, x: T.x[i] - T.tz[i] * d, z: T.z[i] + T.tx[i] * d }); return L; }
export function lampSpots() { const L = [], o = {}; for (const [a, b] of TH.lamps) for (let i = Math.round(a * T.N); i < b * T.N - 3; i += 7) { const j = (i + T.N) % T.N; if ([1, 4, 6].includes(T.kind[j]) || CROSS.some(c => Math.abs(c.i - j) < 5)) continue; if (TH.map === 1 && j > .603 * T.N && j < .733 * T.N) { pos(i * T.ds, 0, o); L.push({ i, s: 0, x: o.x, z: o.z }); continue; } for (const s of [1, -1]) { const k = i + (s > 0 && !TH.night ? 3 : 0); pos(k * T.ds, quer((k + T.N) % T.N, s * 9.2), o); L.push({ i: k, s, x: o.x, z: o.z }); } } return L; }
export let H, HN;
export function hAt(x, z) { // bilineare Höhe
  const fx = (x - G.x0) / G.c - .5, fz = (z - G.z0) / G.c - .5, i = Math.floor(fx), j = Math.floor(fz); if (i < 0 || j < 0 || i >= G.nx - 1 || j >= G.nz - 1) return -14;
  const u = fx - i, v = fz - j, o = j * G.nx + i; return (H[o] * (1 - u) + H[o + 1] * u) * (1 - v) + (H[o + G.nx] * (1 - u) + H[o + G.nx + 1] * u) * v;
}
export function bakeTerrain() {
  const E = TH.map && MAP.F.ext; Object.assign(G, E ? { c: 16, x0: E[0], z0: E[1], nx: Math.ceil(E[2] / 16), nz: Math.ceil(E[3] / 16) } : { nx: 416, nz: 320, c: 8, x0: -1664, z0: -1280 }); U.uGrid.value.set(G.x0, G.z0, 1 / (G.nx * G.c), 1 / (G.nz * G.c)); // große Karte: gröberes Raster
  const n = G.nx * G.nz, cov = new Float32Array(n); H = new Float32Array(n); HN = new Float32Array(n); const B = new Uint8Array(n * 4);
  for (let j = 0; j < G.nz; j++) for (let i = 0; i < G.nx; i++) { const r = terrain(G.x0 + (i + .5) * G.c, G.z0 + (j + .5) * G.c); H[j * G.nx + i] = r.h; HN[j * G.nx + i] = r.q; cov[j * G.nx + i] = r.cov || 0; }
  const dirs = []; for (let a = 0; a < 8; a++) dirs.push([Math.cos(a * Math.PI / 4), Math.sin(a * Math.PI / 4)]);
  const hl = Math.hypot(SUN.x, SUN.z), sx = SUN.x / hl, sz = SUN.z / hl, st = SUN.y / hl;
  for (let j = 0; j < G.nz; j++) for (let i = 0; i < G.nx; i++) {
    const o = j * G.nx + i, h = H[o], x = G.x0 + (i + .5) * G.c, z = G.z0 + (j + .5) * G.c; let sh = 1, ao = 1;
    if (h > -13.5 || true) { for (let d = 12; d < 900; d *= 1.17) { const c = (h + 1.5 + d * st - hAt(x + sx * d, z + sz * d)) / (d * .045 + 1); if (c < sh) { sh = c; if (sh <= 0) { sh = 0; break; } } } }
    if (h > -13) { let s = 0; for (const [a, b] of dirs) { let m = 0; for (const d of [10, 24, 55, 120]) m = Math.max(m, (hAt(x + a * d, z + b * d) - h) / d); s += m / Math.sqrt(1 + m * m); } ao = 1 - s / 8; }
    B[o * 4] = Math.max(0, sh) * 255; B[o * 4 + 1] = ao * 255; B[o * 4 + 2] = 0; B[o * 4 + 3] = 255;
  }
  if (TH.night) { const g = new Float32Array(n); const extra = []; for (const c of CROSS) for (const d of [-78, -56, -34, -14, 0, 14, 34, 56, 78]) for (const o of d ? [-6, 6] : [0]) { const a = T; extra.push({ x: a.x[c.i] - a.tz[c.i] * d + a.tx[c.i] * o, z: a.z[c.i] + a.tx[c.i] * d + a.tz[c.i] * o }); } // Querstraßen mit ausleuchten
    for (const [a, b, st, ...D] of TH.leuchten || []) for (let i = Math.round(a * T.N); i <= b * T.N; i += st) { const k = (i + T.N) % T.N; for (const d of D) extra.push({ x: T.x[k] - T.tz[k] * d, z: T.z[k] + T.tx[k] * d }); } // Lampen und Glut an Bauwerken: von, bis, Schritt, Querlagen
    for (const l of [...lampSpots(), ...galerieLampen(), ...extra]) { const ci = (l.x - G.x0) / G.c - .5, cj = (l.z - G.z0) / G.c - .5; for (let j = Math.max(0, Math.floor(cj) - 3); j <= Math.min(G.nz - 1, cj + 4); j++) for (let i = Math.max(0, Math.floor(ci) - 3); i <= Math.min(G.nx - 1, ci + 4); i++) { const d = ((i - ci) ** 2 + (j - cj) ** 2) * G.c * G.c; g[j * G.nx + i] += Math.exp(-d / 130); if (l.d || l.i !== undefined && T.kind[(l.i + T.N) % T.N] === 2) B[(j * G.nx + i) * 4 + 3] = 0; } } for (let i = 0; i < n; i++) B[i * 4 + 2] = Math.min(255, g[i] * 170); }
  U.tBake.value?.dispose(); U.tHeight.value?.dispose(); const t = new THREE.DataTexture(B, G.nx, G.nz); t.minFilter = t.magFilter = THREE.LinearFilter; t.needsUpdate = true; U.tBake.value = t;
  const hf = new Uint16Array(n); for (let i = 0; i < n; i++) hf[i] = THREE.DataUtils.toHalfFloat(H[i] + cov[i]);
  const q = new THREE.DataTexture(hf, G.nx, G.nz, THREE.RedFormat, THREE.HalfFloatType); q.minFilter = q.magFilter = THREE.LinearFilter; q.needsUpdate = true; U.tHeight.value = q;
}
// kachelbares Rauschen: r,g = grob/fein, b,a = Wellen-Normalen
export function noiseTexture() {
  const N = 256, r = rng(5), f = (per, seed) => { const R = rng(seed), g = new Float32Array(per * per).map(() => R()); return (x, y) => { const a = x / N * per, b = y / N * per, i = Math.floor(a), j = Math.floor(b), u0 = a - i, v0 = b - j, u = u0 * u0 * (3 - 2 * u0), v = v0 * v0 * (3 - 2 * v0), q = (p, s) => g[(s % per) * per + p % per]; return (q(i, j) * (1 - u) + q(i + 1, j) * u) * (1 - v) + (q(i, j + 1) * (1 - u) + q(i + 1, j + 1) * u) * v; }; };
  const o = [4, 8, 16, 32, 64].map((p, i) => f(p, i + 11)), o2 = [16, 32, 64, 128].map((p, i) => f(p, i + 31)), w = [6, 13, 27, 55].map((p, i) => f(p, i + 51));
  const S = (L, x, y) => { let a = .5, s = 0, n = 0; for (const k of L) { s += a * k(x, y); n += a; a *= .5; } return s / n; }, W = new Float32Array(N * N); for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) W[y * N + x] = 1 - Math.abs(S(w, x, y) * 2 - 1);
  const d = new Uint8Array(N * N * 4); for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const i = (y * N + x) * 4; d[i] = S(o, x, y) * 255; d[i + 1] = S(o2, x, y) * 255; d[i + 2] = 127.5 + 700 * (W[y * N + x] - W[y * N + (x + 1) % N]); d[i + 3] = 127.5 + 700 * (W[y * N + x] - W[((y + 1) % N) * N + x]); }
  const t = new THREE.DataTexture(d, N, N); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.minFilter = THREE.LinearMipmapLinearFilter; t.magFilter = THREE.LinearFilter; t.generateMipmaps = true; t.anisotropy = 4; t.needsUpdate = true; U.tNoise.value = t; return t;
}
export const FOG_GLSL = /* glsl */`
uniform vec3 uSun, uSunCol, uA0, uA1; uniform float uFogK;
vec3 airColor(vec3 d){ float s = max(dot(d, uSun), 0.); vec3 c = mix(uA0, uA1, .25 + .55 * pow(s, 2.)); return c * .62 + uSunCol * (.42 * pow(s, 8.) + .5 * pow(s, 48.)); }
vec3 applyFog(vec3 c, vec3 wp){ vec3 v = wp - cameraPosition; float l = length(v); vec3 d = v / l; float hx = (wp.y - cameraPosition.y) * .006, hf = abs(hx) < .01 ? 1. - hx * .5 : clamp((1. - exp(-hx)) / hx, .1, 3.); float f = 1. - exp(-l * .00042 * uFogK * exp(-max(cameraPosition.y, 0.) * .004) * hf); vec3 ext = exp(-vec3(.8, 1., 1.3) * f * 1.5); f = min(f * 1.02, .94); return c * mix(vec3(1.), ext, .5) * (1. - f) + airColor(d) * f; }
`;
// ---- Shader-Bausteine ersetzen: Dunst + gebackener Schatten gelten überall ----
const C = THREE.ShaderChunk;
C.fog_pars_vertex = 'varying vec3 vWP;';
C.fog_vertex = `{ vec4 q = vec4(transformed, 1.);
#ifdef USE_INSTANCING
q = instanceMatrix * q;
#endif
vWP = (modelMatrix * q).xyz; }`;
C.fog_pars_fragment = 'varying vec3 vWP;\nuniform sampler2D tBake, tHeight; uniform vec4 uGrid; uniform vec3 uHeadP, uHeadD; uniform float uHeadI, uSchatt, uGlanz, uLampK, uRoehre;\n' + FOG_GLSL + 'float gTun; vec2 gBake;';
C.fog_fragment = 'gl_FragColor.rgb = applyFog(gl_FragColor.rgb, vWP);';
for (const k of ['sprite', 'basic']) { const L = THREE.ShaderLib[k]; for (const a of ['vertexShader', 'fragmentShader']) L[a] = L[a].replace(/#include <fog_\w+>/g, ''); } // Symbole und Bodenschatten ohne Dunst
const ao0 = C.aomap_fragment;
C.aomap_fragment = ao0 + /* glsl */`
#ifdef STANDARD
{ vec2 g = (vWP.xz - uGrid.xy) * uGrid.zw; vec4 bk = texture2D(tBake, g); vec2 b = bk.rg; float hh = texture2D(tHeight, g).r; float lift = clamp((vWP.y - hh) * .05, 0., 1.);
  #ifdef FERN
  lift = 0.; // ferne Bäume stehen ganz im Bergschatten
  #endif
  b.r = mix(b.r, 1., lift * .6); b.g = mix(b.g, 1., lift);
  gTun = uRoehre * smoothstep(4., 8., hh - vWP.y); // uRoehre = 0 ohne Tunnel: Wände unter einem Bahndamm bekämen sonst Lampenlicht
  #ifdef TUNNEL
  gTun = max(gTun, smoothstep(0., 4., min(vQ.x - uTun.x, uTun.y - vQ.x)));
  #endif
  #ifdef GELAENDE
  gTun = 0.; // steiler Fels liegt unter dem groben Höhenbild und leuchtete sonst wie ein Tunnel
  #endif
  #ifdef STRASSE
  if (sTun >= 0.) { gTun = sTun; b.r *= 1. - smoothstep(0., .02, sTun); } // Am Portal endet die Sonne sofort, das Himmelslicht erst nach und nach. Die Geländehöhe taugt dort nicht, das Lampenlicht begänne schon im Freien
  #endif
  b.r *= 1. - gTun; b.g *= 1. - .93 * gTun; gBake = b;
  float s = smoothstep(.0, .75, b.r);
  reflectedLight.directDiffuse *= s; reflectedLight.directSpecular *= s * uGlanz;
  reflectedLight.indirectDiffuse *= b.g * mix(uSchatt, 1., max(s, gTun)); /* Bergschatten am Tag etwas aufhellen */ reflectedLight.indirectSpecular *= mix(b.g, 1., .25) * (1. - .8 * gTun);
  float lo = 1.;
  #ifdef USE_CLEARCOAT
  clearcoatSpecularDirect *= s * min(uGlanz * 2.5, 1.); clearcoatSpecularIndirect *= 1. - .8 * gTun;
  vec3 lkN = (vec4(clearcoatNormal, 0.) * viewMatrix).xyz, lkV = normalize(vWP - cameraPosition), lkR = reflect(lkV, lkN); float lkF = .04 + .96 * pow(1. - min(abs(dot(lkV, lkN)), 1.), 5.); lo = .14 + .66 * smoothstep(-.2, 1., lkN.y); // Lampen stehen oben: Heck und Flanken dunkler als Dach und Haube
  clearcoatSpecularIndirect += gTun * lkF * vec3(1., .62, .30) * (.08 + .7 * smoothstep(.2, .95, lkR.y));
  if (uHeadI > 0.) { /* Klarlack spiegelt Straßenlampen und den hellen Boden darunter: Lampenkarte dort lesen, wo der gespiegelte Blick die Höhe der Lampen oder den Boden trifft */ float lw = (lkR.y > 0. ? 6. : .7) / max(abs(lkR.y), .04); vec4 lb = texture2D(tBake, (vWP.xz + lkR.xz * min(lw, 90.) - uGrid.xy) * uGrid.zw); float lk = lb.b;
    clearcoatSpecularIndirect += (1. - gTun) * lkF * vec3(1., .66, .34) * mix(.30 * lk, mix(4., 18., lb.a) /* in Galerien hängen die Lampen dicht */ * pow(lk, 5.) * smoothstep(90., 25., lw), smoothstep(-.03, .05, lkR.y)); }
  #endif
  if (uHeadI > 0.) { float ma = 1. - .55 * metalnessFactor; /* Lack streut wenig */
    reflectedLight.directDiffuse += lo * ma * min(diffuseColor.rgb, .28) /* Schnee sonst überstrahlt */ * vec3(1., .66, .34) * bk.b * (.35 + bk.b) * 2.3 * exp(-max(vWP.y - hh - 3., 0.) * uLampK * bk.a) /* a = 0 auf Brücken: das Gelände liegt weit darunter */ * (1. - gTun) * (.30 + (uLampK > .1 ? mix(.70, -.24, smoothstep(4.5, 6.5, vWP.y - hh) * bk.a) : .70) /* Dächer liegen über den Lampen */ * clamp((vec4(normal, 0.) * viewMatrix).y, 0., 1.));
    for (float se = -.62; se < 1.; se += 1.24) { /* zwei Lampen, ohne harten Rand */ vec3 L = vWP - uHeadP - vec3(-uHeadD.z, 0., uHeadD.x) * se; float dl = length(L); L /= dl; float ch = max(dot(L, uHeadD), 0.), cn = (.52 * pow(ch, 32.) + .16 * pow(ch, 6.)) * mix(1., .16, smoothstep(.02, .20, L.y - uHeadD.y * ch)) /* Abblendlicht: über der Fahrbahn schwach, sonst steht eine helle Scheibe an der Tunneldecke */; reflectedLight.directDiffuse += ma * min(diffuseColor.rgb, .45) * vec3(1., .95, .84) * uHeadI * cn * 9. / (4. + dl * dl * .012) * (.30 + .35 * max(dot(normal, normalize((viewMatrix * vec4(-L, 0.)).xyz)), 0.)); } /* Straße liegt fast längs zum Licht, Hecks stehen quer */ }
  reflectedLight.indirectDiffuse += gTun * (.2 + .8 * lo) * diffuseColor.rgb * vec3(1., .52, .20) * .55;
}
#endif`;
// Himmelslicht für matte Flächen: Der Weißabgleich einer Kamera nimmt den Schatten einen Teil des Blaus. Spiegelungen behalten die Himmelsfarbe
C.envmap_physical_pars_fragment = C.envmap_physical_pars_fragment.replace('return PI * envMapColor.rgb * envMapIntensity;', 'return PI * mix(vec3(dot(envMapColor.rgb, vec3(.3, .59, .11))), envMapColor.rgb, .5) * envMapIntensity;');
// Schattenränder: 3 x 3 Abfragen im gleichmäßigen Raster. Die Scheibe von three.js ließ Lücken (gezackte Kanten), ihre Zufallsdrehung gab ein Punktmuster
C.shadowmap_pars_fragment = C.shadowmap_pars_fragment.replace(/float phi = interleavedGradientNoise\( gl_FragCoord\.xy \) \* PI2;\s*shadow = \([\s\S]*?\) \* 0\.2;/, 'shadow = 0.0; for ( int i = 0; i < 9; i ++ ) shadow += texture( shadowMap, vec3( shadowCoord.xy + ( vec2( i % 3, i / 3 ) - 1.0 ) * radius, shadowCoord.z ) ); shadow /= 9.0;');
// Zwei Schattenkarten: Licht 0 ist die scharfe Karte um das Auto, Licht 1 (ohne Leuchtkraft) die grobe Karte für die Ferne. Am Rand der ersten gehen sie weich ineinander über
C.lights_fragment_begin = C.lights_fragment_begin.replace(/#if defined\( USE_SHADOWMAP \) && \( UNROLLED_LOOP_INDEX < NUM_DIR_LIGHT_SHADOWS \)([\s\S]*?)#endif\s*RE_Direct\(([^;]*);/, (_, alt, rd) => `#if defined( USE_SHADOWMAP ) && NUM_DIR_LIGHT_SHADOWS > 1
		#if UNROLLED_LOOP_INDEX == 0
		if (receiveShadow) { vec2 ka = abs(vDirectionalShadowCoord[ 0 ].xy - .5) * 2., kb = abs(vDirectionalShadowCoord[ 1 ].xy - .5) * 2.; float kf = smoothstep(.74, .97, max(ka.x, ka.y)), sa = 1., sb = 1., ra = mix(1.8, 1., smoothstep(.05, .45, dot(nonPerturbedNormal, directLight.direction))); // bei Streiflicht weicher, sonst gezackte Kanten
			if (kf < 1.) sa = getShadow( directionalShadowMap[ 0 ], directionalLightShadows[ 0 ].shadowMapSize, 1., directionalLightShadows[ 0 ].shadowBias, directionalLightShadows[ 0 ].shadowRadius * ra, vDirectionalShadowCoord[ 0 ] );
			if (kf > 0.) sb = mix(getShadow( directionalShadowMap[ 1 ], directionalLightShadows[ 1 ].shadowMapSize, 1., directionalLightShadows[ 1 ].shadowBias, directionalLightShadows[ 1 ].shadowRadius, vDirectionalShadowCoord[ 1 ] ), 1., smoothstep(.80, .98, max(kb.x, kb.y)));
			directLight.color *= mix(sa, sb, kf); }
		RE_Direct(${rd};
		#endif
		#else
		#if defined( USE_SHADOWMAP ) && ( UNROLLED_LOOP_INDEX < NUM_DIR_LIGHT_SHADOWS )${alt}#endif
		RE_Direct(${rd};
		#endif`);
if (!C.envmap_physical_pars_fragment.includes('vec3(.3, .59') || !C.lights_fragment_begin.includes('kf > 0.') || !C.shadowmap_pars_fragment.includes('i / 3')) console.error('Schatten-Baustein passt nicht zu dieser three.js-Fassung');
// Bewegtes gehört nicht in die ferne Karte, sie wird nur etwa einmal je Sekunde neu gezeichnet
const _nur = function (r, o, c, sc) { if (sc.userData.fern) this.modelViewMatrix.elements.fill(0); }; export const nurNah = m => { m.onBeforeShadow = _nur; return m; };
// Material an die gemeinsamen Werte hängen; patch(shader) für eigene Änderungen
export function W(m, patch, key) { const old = m.onBeforeCompile, ok = m.customProgramCacheKey?.call(m); m.fog = true; m.onBeforeCompile = (s, r) => { old && old.call(m, s, r); Object.assign(s.uniforms, U); patch && patch(s); }; m.customProgramCacheKey = () => (ok || '') + (key || ''); return m; }
// relief: Unebenheit einer Wand oder eines Dachs aus der Normalentextur. glas: leicht verzogene Scheiben, jede spiegelt etwas anderes
// Fenster mit Tiefe. blick(): Sehstrahl in Wandkoordinaten (längs, hoch, hinein). nische(): Öffnung, Laibung, Rahmen; p ab Fenstermitte, h = halbe Größe, v = Versatz bis zur Scheibe.
// zimmer(): Raum und Vorhang hinter der Scheibe, z = Zufall des Fensters, k = Helligkeit im Raum. laden(): Verkaufsraum hinter dem Schaufenster, p.x 0 bis 6.5 m. gI kommt als matte Farbe hinter das Spiegelbild
export const FENSTER = `vec3 gI = vec3(0.); float gSi = 1.; // 1: längs zeigt von vorn gesehen nach rechts
vec3 blick(vec2 p, vec3 nv){ vec3 n = normalize((vec4(nv, 0.) * viewMatrix).xyz), d = normalize(vWP - cameraPosition), t = normalize(cross(vec3(.001, 1., .001), n)); if (dot(d, n) > 0.) n = -n; float s = dFdx(p.x) * dot(dFdx(vWP), t) + dFdy(p.x) * dot(dFdy(vWP), t); gSi = s < 0. ? -1. : 1.; return vec3(dot(d, t) * gSi, d.y, max(-dot(d, n), .12)); }
float fz(float a, float b){ return fract(sin(a * 12.9898 + b * 78.233) * 43758.5453); }
vec3 nische(vec2 p, vec2 h, vec2 v, float a, float mid){ vec2 e = h - abs(p), q = p + v, g = h - abs(q); float l = 1. - smoothstep(-a, a, min(g.x, g.y)); return vec3(smoothstep(-a, a, min(e.x, e.y)), l, max(smoothstep(.07 + a, .07 - a, min(g.x, g.y)), smoothstep(.04 + a, .04 - a, abs(q.x - mid))) * (1. - l)); }
float laibung(vec2 q, vec2 h){ return q.y > h.y ? .42 : q.y < -h.y ? 1.12 : .68; }
vec3 wand(vec3 p, vec3 d, vec3 lo, vec3 hi, out float t){ vec3 r = d + (step(0., d) * 2. - 1.) * 1e-3, k = (mix(lo, hi, step(0., d)) - p) / r; t = min(k.x, min(k.y, k.z)); return p + d * t; }
vec3 zimmer(vec2 p, vec2 h, vec3 d, float z, float k){ float a = fract(z * 17.31), b = fract(z * 43.7), c = fract(z * 91.3), t; vec3 R = vec3(h + vec2(.9, .45), 3.2), e = wand(vec3(p, 0.), d, vec3(-R.xy, 0.), R, t), w = mix(vec3(.60, .52, .41), vec3(.48, .52, .53), a);
  if (e.z > 3.19) { float n = floor(e.x / .8 + b * 7.); w = mix(w, vec3(.20, .13, .08) * (.6 + .8 * fz(n, z)), step(e.y, -R.y + .5 + 1.5 * fz(n, a))); } else if (abs(e.y) > R.y - .01) w = e.y > 0. ? vec3(.62) : vec3(.20, .14, .09);
  w *= k * (1. - .22 * e.z); float x = abs(p.x) / h.x, f = .80 + .20 * sin(p.x * 55. + 3. * sin(p.x * 9. + z * 40.)); vec3 s = mix(vec3(.62, .59, .53), .26 + vec3(.14, .07, .10) * cos(6.28 * (b + vec3(0., .20, .55))), step(.72, a)); float m;
  if (c < .38) m = smoothstep(.50, .58, x + .3 * a - .1); else if (c < .55) { m = .72; s = vec3(.66, .66, .64); } else if (c < .74) { m = step(h.y * (1. - 1.7 * b), p.y); f = .86 + .14 * step(.18, fract(p.y / .09)); s = vec3(.60, .57, .50); } else m = 0.;
  return mix(w, s * f * mix(.45, 1., k), m); }
vec3 bunt(float h){ float g = fract(h * 57.); return mix(vec3(.12 + .5 * g), .22 + .18 * cos(6.28 * (h + vec3(0., .25, .55))), step(.45, fract(h * 23.))); } // Ware: viel Weiß, Grau und Schwarz
vec3 ware(float h, float z){ return mix(bunt(h), (vec3(.34, .29, .23) + .11 * cos(6.28 * (fract(z * 13.3) + vec3(0., .33, .67)))) * (.35 + 1.1 * fract(h * 57.)), .5); } // je Laden ein Farbton
vec3 laden(vec2 p, vec3 d, float z, vec3 sc){ float wa = fract(z * 31.7), t; vec2 fa = wa < .30 ? vec2(.17, .46) : wa < .55 ? vec2(.44, .60) : wa < .80 ? vec2(.10, .33) : vec2(1.25, 1.15); /* Bücher, Kartons, Flaschen, Bilder */ vec3 e = wand(vec3(p, 0.), d, vec3(-.6, .30, 0.), vec3(7.1, 3.5, 5.), t), w = sc * .42; // Rückwand mit Regalen, Decke mit Leuchten, Boden
  if (e.z > 4.99 || e.x < -.59 || e.x > 7.09) { vec2 r = vec2(e.x + e.z, e.y) / fa, i = floor(r), f = fract(r); vec3 wr = ware(fz(i.x, i.y + z * 9.), z) * .9; if (wa >= .80) { vec2 b = abs(f - .5); w = mix(w, mix(vec3(.10, .07, .05), wr * (.7 + .5 * f.y), step(max(b.x, b.y), .27)), step(max(b.x, b.y), .31) * step(.35, fz(i.x, z)) * step(abs(i.y - 1.), .1)); } else { w = mix(w * .5, wr, step(f.y, .35 + .5 * fz(i.x, i.y + 3.)) * step(.12, f.x) * step(.15 + .5 * fract(z * 5.3), fz(floor(r.x / 3.), i.y + z))); w *= 1. - .6 * step(.92, f.y); } w = mix(w, sc * (.34 + .22 * smoothstep(3.5, 2.6, e.y)), step(2.65, e.y)); }
  else if (e.y > 3.49) w = mix(sc * .30, vec3(1.9), step(abs(fract(e.x / 2.2) - .5), .28) * step(abs(fract(e.z / 1.7) - .5), .10)); else if (e.y < .31) w = sc * .20 * (.8 + .2 * step(.04, fract(e.x / .6)) * step(.04, fract(e.z / .6)));
  w *= (1. - .09 * e.z) * (.62 + .38 * smoothstep(.0, 2.6, e.y)); { vec2 q = p + d.xy / d.z * 2.6; float n = floor(q.x / 1.7), x = fract(q.x / 1.7) - .5, o = step(q.y, 1.25) * step(abs(x), .42) * step(.35, fz(n, z)); vec2 g = wa < .80 ? vec2(fa.x * 1.15, .4) : vec2(1.7, 1.25), i = floor(q / g); w = mix(w, wa < .80 ? mix(sc * .10, ware(fz(i.x, i.y + z), z) * .7, step(.18, fract(q.y / .4)) * step(.15, fract(q.x / g.x))) : sc * mix(.16, .40, step(1.17, q.y)), o); /* ohne Regale: Tresen */ } // Regalreihe im Raum
  { vec2 q = p + d.xy / d.z * .6; float n = floor(q.x / 1.3), h = fz(n, z + 2.), x = abs(fract(q.x / 1.3) - .5) * 1.3, y = q.y - .42, o; vec3 c = bunt(fz(n, z + 5.)); // Auslage: Puppen oder Tische mit Ware
    if (fract(z * 7.7) < .45) { float b = y > 1.42 ? .055 : y > 1.02 ? mix(.12, .20, (y - 1.02) * 2.5) : y > .5 ? mix(.24, .13, (y - .5) * 1.9) : .10; o = max(step(x, b) * step(y, 1.48) * step(0., y), step(length(vec2(x, (y - 1.62) * .8)), .095)); c = y > 1.42 ? vec3(.55, .48, .42) : y > 1.02 ? c : c.bgr * .7; c *= 1. - 1.6 * x; o = max(o * step(.25, h), step(y, 0.)); if (y < 0.) c = sc * .35; }
    else { float g = floor(q.x / .26), u = fz(g, z + n); o = max(step(y, .35) * step(x, .56), step(abs(fract(q.x / .26) - .5), .40) * step(y, .42 + .55 * u * h) * step(x, .5)); c = y < .35 ? vec3(.24, .16, .10) * (.8 + .2 * step(.06, fract(y / .17))) : bunt(u) * (1. - .5 * abs(fract(q.x / .26) - .5)); }
    w = mix(w, c * 1.15, o); }
  return w; }
`;
export const RELIEF = 'uniform sampler2D tRel;\nvec3 relief(vec3 n, vec2 uv, float k){ vec3 w = normalize((vec4(n, 0.) * viewMatrix).xyz), t = cross(vec3(0., 1., 0.), w); float l = length(t); t = l > .1 ? t / l : vec3(1., 0., 0.); vec2 m = texture2D(tRel, uv).xy * 2. - 1.; return normalize(n + (viewMatrix * vec4((t * m.x + cross(w, t) * m.y) * k, 0.)).xyz); }\n', KORN = `float korn(vec2 q, float z){ float n = texture2D(tNoise, q * .13 + z).g, a = fwidth(q.x) + fwidth(q.y); return (.60 + .60 * texture2D(tP, q * .87 + z).r) * (1. - .14 * smoothstep(.52, .78, texture2D(tNoise, vec2(q.x * .21 + n * .05, q.y * .019) + z).g)) * (.90 + .20 * n) * (1. - .30 * smoothstep(.004 + a * .05, 0., abs(texture2D(tNoise, q * .047 + z).r - .5)) * smoothstep(.52, .62, n) * (1. - smoothstep(.02, .06, a))); } // feiner Putz, Regenspuren, Haarrisse\n`, GLAS = 'vec3 glas(vec3 n){ vec2 m = texture2D(tNoise, vec2(vWP.x + vWP.z, vWP.y) * .021).ba - .5; return normalize(n + (viewMatrix * vec4(m.x * .16, m.y * .10, -m.x * .16, 0.)).xyz); }\n';

export const SKY_GLSL = /* glsl */`
uniform vec3 uS0, uS1, uC0, uC1, uGr; uniform float uCl, uNight;
float h21(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
// Zufall je Gitterpunkt nur mit ganzen Zahlen: h21 springt dort je nach Grafikkarte durch Rundung und zog Kanten durch die Wolken
float md(float x){ return floor(mod(x + .5, 289.)); }
float hi(vec2 i){ float a = md(md(i.x) * 34. * md(i.x) + md(i.x)); a = md(a + md(i.y)); a = md((a * 34. + 1.) * a); return fract((a + .5) * .02439); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*f*(f*(f*6.-15.)+10.); return mix(mix(hi(i), hi(i+vec2(1,0)), f.x), mix(hi(i+vec2(0,1)), hi(i+vec2(1,1)), f.x), f.y); }
float fb(vec2 p){ float a = .5, s = 0.; for(int i = 0; i < 7; i++){ s += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.1; a *= .5; } return s; }
float dens(vec2 p){ float b = fb(p * .55 + 3.); return smoothstep(.50, .86, fb(p + 1.3 * b) * .72 + b * .42); }
vec3 sky(vec3 d){ float y = max(d.y, 0.), s = max(dot(d, uSun), 0.);
  vec3 c = mix(uS0, uS1, smoothstep(.0, .55, y)); c = mix(airColor(d), c, smoothstep(-.02, .24, y));
  c += uSunCol * (.45 * pow(s, 10.) + 1.6 * pow(s, 120.) + 5. * pow(s, 1800.)) * .7;
  // hohe Schleierwolken und tiefere Haufen, von der Sonne angestrahlt
  vec2 p = d.xz / (y + .11); float ci = fb(p * vec2(1.1, 3.1) * .8 + 11.); ci = smoothstep(.46, .85, ci) * smoothstep(.03, .3, y); c = mix(c, uC1 * .92 * (.75 + .9 * pow(s, 3.)), ci * .55 * uCl);
  float cu = dens(p * .85), l = dens(p * .85 + normalize(uSun.xz) * .16); float li = clamp(.55 + (cu - l) * 1.5, 0., 1.); float edge = cu * (1. - cu) * 4.;
  vec3 cc = mix(uC0, uC1, li) + uSunCol * edge * (1.6 * pow(s, 6.) + .1); c = mix(c, cc, cu * smoothstep(.015, .16, y) * .92 * uCl);
  if (uNight > 1.5) { vec2 q = d.xz / (d.y + .35) * 210., g = floor(q); float h = h21(g + 3.), st = step(.988, h21(g)) * smoothstep(.5, .05, length(fract(q) - .5)) * smoothstep(.05, .3, y) * (1. - cu) * (1. - ci); c += mix(vec3(1., .82, .62), vec3(.68, .80, 1.), h21(g + 7.)) * st * (.07 + 1.3 * h * h * h * h * h * h); } // viele schwache, wenige helle
  return c; }`;
export function makeSky(renderer) {
  const mat = new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, uniforms: { ...U, uGround: { value: 0 }, uDisc: { value: 1 } }, vertexShader: 'varying vec3 p; void main(){ p = position; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }',
    fragmentShader: 'varying vec3 p; uniform float uGround, uDisc;' + FOG_GLSL + SKY_GLSL + `void main(){ vec3 d = normalize(p); vec3 c = sky(d); float s = dot(d, uSun); c += uSunCol * uDisc * 60. * smoothstep(.99978, .99992, s); c = mix(c, mix(vec3(dot(uGr, vec3(.33))), uGr, .25) /* neben Wiese liegt auch Straße, sonst werden Unterseiten gelb */, uGround * smoothstep(.01, -.12, d.y)); if (uGround > 0.) { vec2 q = normalize(d.xz); float h = ${TH.city || TH.map === 1 ? '.10 + .42 * hi(floor(q * 6.) + 40.)' : (TH.savanne || TH.sea || TH.watt ? '.02 + .10' : '.04 + .24') + ' * vn(q * 4. + 9.) + .05 * vn(q * 23. + 60.)'}; c = mix(c, mix(vec3(dot(uGr, vec3(.33))), uGr, .35) * .7 + airColor(d) * .28, smoothstep(h + .015, h - .015, d.y) * smoothstep(-.05, .01, d.y)); } /* Häuser und Bäume am Rand, nur für Spiegelungen in Lack und Glas */ gl_FragColor = vec4(c, 1.); }` });
  const sc = new THREE.Scene(); sc.add(new THREE.Mesh(new THREE.SphereGeometry(10, 48, 32), mat));
  const make = (n, g, d) => { mat.uniforms.uGround.value = g; mat.uniforms.uDisc.value = d; const rt = new THREE.WebGLCubeRenderTarget(n, { type: THREE.HalfFloatType, generateMipmaps: n < 1000, minFilter: n > 1000 ? THREE.LinearFilter : THREE.LinearMipmapLinearFilter }); new THREE.CubeCamera(.1, 50, rt).update(renderer, sc); return rt; };
  const bg = make(1024, 0, TH.disc), refl = make(256, 0, 0), gr = make(256, 1, 0); U.tSky.value = refl.texture;
  const pm = new THREE.PMREMGenerator(renderer), er = pm.fromCubemap(gr.texture); gr.dispose(); pm.dispose(); return { bg: bg.texture, env: er.texture, dispose() { bg.dispose(); refl.dispose(); er.dispose(); mat.dispose(); } };
}
export const HSCHNEE = 'diffuseColor.rgb = mix(diffuseColor.rgb, vec3(.72, .76, .85), smoothstep(.45, .8, (vec4(normalize(vNormal), 0.) * viewMatrix).y + (hn - .5) * .7));'; // Schnee auf Hecken
