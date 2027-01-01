// Zweites Fahrerauto: SUV nach "Opel Grandland X" von Nieve5677 (CC BY 4.0), ohne Embleme und Schriftzüge, vereinfacht.
// Daten: models/suv.bin, erzeugt von tools/suv. Farben, Lichter und Schäden entstehen hier im Shader.
import { THREE } from './util.js';
import { W as lit, nurNah } from './light.js';
import { KENN, RAD, kennzeichen } from './car.js';

// Umriss für Kollisionen (siehe solid.js), Achsen und Räder
export const SUVX = {
  id: 5, z0: -2.22, z1: 2.25, axF: 1.335, axR: -1.335, rF: .355, rR: .355, track: .77, tw: .24,
  W: [[-2.2, .50], [-2.0, .81], [-1.6, .907], [0, .90], [1.4, .908], [1.8, .895], [2.0, .825], [2.22, .59]],
  sh: [[-2.2, .86], [-1.6, 1.05], [0, 1.08], [1.2, 1.06], [2.0, .95], [2.22, .80]],
  c: [[-2.2, .90], [-1.6, 1.15], [0, 1.15], [1.2, 1.13], [1.8, 1.08], [2.22, .92]],
  s: [[-2.2, .32], [-1.8, .27], [1.8, .25], [2.22, .27]],
  roof: [[-2.0, 1.28], [-1.7, 1.49], [-1.2, 1.60], [-.4, 1.62], [.2, 1.58], [.8, 1.35], [1.2, 1.14]],
  gr: [[-2.0, .60], [-1, .56], [0, .57], [.8, .62], [1.2, .72]], sideR: [-1.8, .9],
};
const PARTS = { body: null, rad: null };
async function load() {
  if (PARTS.body) return PARTS; const r = await fetch(new URL('../models/suv.bin', import.meta.url)); if (!r.ok) throw new Error('suv.bin ' + r.status);
  const b = await r.arrayBuffer(), n = new DataView(b).getUint32(0, true), head = JSON.parse(new TextDecoder().decode(new Uint8Array(b, 4, n)).trim()); let o = 4 + n; const al = k => o += k + 3 & ~3;
  for (const h of head) {
    const g = new THREE.BufferGeometry(), p = Float32Array.from(new Int16Array(b, o, h.v * 3), v => v / 12000); al(h.v * 6); const m = new Int8Array(b.slice(o, o + h.v * 3)); al(h.v * 3); const t = Float32Array.from(new Uint8Array(b, o, h.v)); al(h.v); const a = new Uint8Array(b.slice(o, o + h.v)); al(h.v); const x = new Uint16Array(b.slice(o, o + h.i * 2)); al(h.i * 2);
    g.setAttribute('position', new THREE.BufferAttribute(p, 3)); g.setAttribute('normal', new THREE.BufferAttribute(m, 3, true)); g.setAttribute('part', new THREE.BufferAttribute(t, 1)); g.setAttribute('ao', new THREE.BufferAttribute(a, 1, true)); g.setIndex(new THREE.BufferAttribute(x, 1));
    if (h.klar) { g.addGroup(0, h.i - h.klar, 0); g.addGroup(h.i - h.klar, h.klar, 1); } PARTS[h.n] = g;
  }
  return PARTS;
}
function material(u, rad) {
  const m = new THREE.MeshPhysicalMaterial({ color: 0xffffff, metalness: .5, roughness: .4, clearcoat: 1, clearcoatRoughness: .04, side: THREE.DoubleSide });
  m.onBeforeCompile = s => {
    Object.assign(s.uniforms, u);
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nattribute float part, ao; varying vec3 vL; varying float vPart, vAo; uniform float uDamage;').replace('#include <begin_vertex>', `#include <begin_vertex>
      ${rad ? '' : '{ float k = uDamage * uDamage * (.012 + .055 * smoothstep(.9, 2.2, abs(position.z))); vec3 q = position * vec3(4.1, 5.3, 3.7); transformed += k * vec3(sin(q.z + q.y * 1.3), sin(q.x * 1.2 + q.z * 1.7) - .5, sin(q.x + q.y * 1.9) - .6 * sign(position.z)); }'}\nvL = position; vPart = part; vAo = ao;`);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vL; varying float vPart, vAo; uniform sampler2D tNoise; uniform float uBrake, uHead, uDamage, uCock; uniform vec3 uCol1, uCol2, uDachF, uLack; uniform vec4 uFelge, uFlanke; vec3 gEmit; float gRough, gMetal, gClear, gLack = 0.; uniform sampler2D tKenn; const float uKenn = 0.; float cov(float d){ float w = fwidth(d) + 1e-5; return clamp(.5 - d / w, 0., 1.); }\n' + KENN)
      .replace('#include <color_fragment>', `#include <color_fragment>
      { int t = int(vPart + .5); vec3 col = vec3(.02); gEmit = vec3(0.); gRough = .3; gMetal = 0.; gClear = 0.; vec3 p = vL;
        ${rad ? '' : 'if (uCock > .5 && p.z < 1.22 && abs(p.x) < .915 && !(abs(p.x) > .845 && p.y > 1.087 && p.z > .57 && p.z < .775)) discard; // Cockpit: nur Haube und Spiegel bleiben'}
        if (t == 10 || t == 21) { col = t == 21 ? uDachF : uCol1; gRough = uLack.x; gMetal = uLack.y; gClear = uLack.z; gLack = 1.; } // Karosserie und Dach
        
        else if (t == 11) { col = vec3(.008); gRough = .12; gClear = 1.; }
        else if (t == 12) { col = vec3(.022, .022, .024); gRough = .68; }
        else if (t == 13) { col = vec3(.78); gRough = .10; gMetal = 1.; }
        else if (t == 14) { col = vec3(.52); gRough = .30; gMetal = 1.; }
        else if (t == 15) { col = vec3(.006, .008, .010); gRough = .04; gClear = 1.; }
        else if (t == 16) { col = vec3(.62); gRough = .25; gEmit = vec3(1., .96, .90) * 2.6 * uHead; }
        else if (t == 17) { col = vec3(.03); gRough = .05; gClear = 1.; gEmit = vec3(1., .96, .90) * .9 * uHead; }
        else if (t == 18) { col = vec3(.24, .008, .010); gRough = .12; gClear = 1.; gEmit = vec3(1., .03, .015) * (.42 + 4.6 * uBrake); }
        else if (t == 20) { col = vec3(.6); gRough = .15; gClear = 1.; }
        else if (t == 30) { col = vec3(.012); gRough = .22; gClear = .8; }
        else if (t == 31) { col = mix(vec3(.66), uFelge.rgb, step(.01, uFelge.a)); gRough = .26; gMetal = uFelge.a > 0. ? uFelge.a : 1.; }
        else if (t == 32) { float r = length(p.yz); col = mix(vec3(.014), uFlanke.rgb, uFlanke.a * smoothstep(.292, .295, r) * smoothstep(.316, .313, r)); gRough = .88; }
        else if (t == 33) { col = vec3(.30); gRough = .34; gMetal = .9; }
        else if (t == 34) { col = vec3(.05); gRough = .5; }
        ${rad ? '' : `if (p.z < -2.05) { vec2 kp = vec2(p.x, p.y - .80); vec4 kz = kenn(kp, vec2(.235, .050)); float ra = cov(max(abs(kp.x) - .246, abs(kp.y) - .061)); col = mix(mix(col, vec3(.01), ra), kz.rgb * .85, kz.a); gEmit += kz.rgb * kz.a * .05 * uHead; gRough = mix(gRough, .35, ra); gMetal *= 1. - ra; gLack *= step(ra, .5); } // Kennzeichen
        float n = texture2D(tNoise, p.xz * .13 + p.y * .11).r * .55 + texture2D(tNoise, vec2(p.x + p.y, p.z) * .9).g * .45, dm = uDamage * smoothstep(.62 - uDamage * .2, .70, n + uDamage * .06); col = mix(col, vec3(.05, .048, .045), dm * .8); gRough = mix(gRough, .8, dm); gClear *= 1. - dm; gEmit *= 1. - .8 * dm;
        float st = .26 * smoothstep(.45, .12, p.y); col = mix(col, vec3(.09, .075, .06), st); gClear *= 1. - st;`}
        diffuseColor.rgb = col * mix(.45, 1., vAo); }`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = gRough;').replace('#include <metalnessmap_fragment>', 'float metalnessFactor = gMetal;').replace('#include <emissivemap_fragment>', `totalEmissiveRadiance += gEmit;
      if (gLack > .5) { // Metallic: flach gesehen kippt der Ton ins Dunkle, von nah glitzern feine Plättchen
        float nv = clamp(abs(dot(normal, normalize(vViewPosition))), 0., 1.); vec3 flop = uCol2 / max(uCol1, vec3(.001)); vec2 fp = (vL.xz + vL.yy * vec2(.7, .3)) * 420.; float fl = fract(sin(dot(floor(fp), vec2(12.99, 78.23))) * 43758.5), nah = 1. - smoothstep(.25, .9, max(fwidth(fp.x), fwidth(fp.y)));
        diffuseColor.rgb *= mix(flop, vec3(1.), smoothstep(.0, .75, nv)) * (1. + nah * (step(.93, fl) * 1.6 - .1)); }`)
      .replace('#include <lights_physical_fragment>', '#include <lights_physical_fragment>\nmaterial.clearcoat *= gClear;')
      .replace('#include <aomap_fragment>', '#include <aomap_fragment>\n{ float a = smoothstep(0., .85, vAo); reflectedLight.indirectDiffuse *= a; reflectedLight.indirectSpecular *= .25 + .75 * a; clearcoatSpecularIndirect *= .3 + .7 * a; }')
      .replace('#include <dithering_fragment>', '#include <dithering_fragment>\ngl_FragColor.a = 0.;'); // keine Bewegungsunschärfe
  };
  m.customProgramCacheKey = () => 'suv' + (rad ? 'r' : 'b'); return lit(m);
}
// klare Abdeckung der Leuchten: nur Spiegelungen
function klar(u) {
  const m = new THREE.MeshPhysicalMaterial({ color: 0x000000, metalness: 0, roughness: .03, clearcoat: 1, clearcoatRoughness: .02, transparent: true, opacity: .16, depthWrite: false });
  m.onBeforeCompile = s => { s.uniforms.uCock = u.uCock; s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vL;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvL = position;'); s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vL; uniform float uCock;').replace('#include <color_fragment>', '#include <color_fragment>\nif (uCock > .5 && vL.z < 1.22) discard;'); };
  m.customProgramCacheKey = () => 'suvk'; return lit(m);
}
// color: Lack, color2: sein dunkler Ton bei flachem Blick
export async function makeSuv(color, color2) {
  const G = await load(), C = c => new THREE.Color(c), u = { uBrake: { value: 0 }, uHead: { value: 1 }, uDamage: { value: 0 }, uSiren: { value: 0 }, uCock: { value: 0 }, tKenn: { value: kennzeichen() }, uCol1: { value: C(color) }, uCol2: { value: C(color2) }, uDachF: { value: C(color) }, uLack: { value: new THREE.Vector3(.38, .85, 1) }, ...RAD }; // uLack: Rauheit, Metall, Klarlack
  const body = new THREE.Group(), mat = material(u), mesh = new THREE.Mesh(G.body, [mat, klar(u)]), wm = material(u, true), wheels = []; mesh.castShadow = mesh.receiveShadow = true; body.add(nurNah(mesh));
  for (const [z, f] of [[SUVX.axF, 1], [SUVX.axR, 0]]) for (const x of [1, -1]) { const w = new THREE.Group(), o = new THREE.Mesh(G.rad, wm); o.castShadow = true; w.add(nurNah(o)); w.position.set(x * SUVX.track, SUVX.rF, z); if (x < 0) w.scale.x = -1; w.userData = { spin: o, front: f, r: SUVX.rF }; wheels.push(w); }
  return { body, mesh, mat, u, wheels, S: SUVX, kind: 'SUVX' };
}
