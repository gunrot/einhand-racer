// Garage: Aussehen des eigenen Autos, je Auto gespeichert (er_stil). Nur Optik, keine Fahrwerte.
// Dazu das kleine Bild des Autos für Menü und Garage, aus dem echten Modell im Studiolicht.
import { THREE, clamp } from './util.js';
import { U } from './light.js';
import { RAD, EIGEN, felgen, wheelMats, kennzeichen } from './car.js';
import { FLAMME } from './fx.js';
import { tr } from './i18n.js';

const F = { rot: ['Rot', 0xb0101a], orange: ['Orange', 0xd9730a], gelb: ['Gelb', 0xe6b40a], gruen: ['Grün', 0x1f6b35], mint: ['Mint', 0x7fc4a4], hell: ['Hellblau', 0x5aa9d6], blau: ['Blau', 0x1c4fa8], lila: ['Lila', 0x5b2a86], rosa: ['Rosa', 0xd85a8c], weiss: ['Weiß', 0xe9e6dc], silber: ['Silber', 0x9ea3a8], schwarz: ['Schwarz', 0x111215], gold: ['Gold', 0xb8862b] };
const nur = (...k) => Object.fromEntries(k.map(k => [k, F[k]])), { gold, ...LACK } = F, ARTEN = { glanz: [.30, .05, 1, .035], metallic: [.34, .80, 1, .035], matt: [.62, .30, .10, .5] }, FELGEN = ['speichen', 'doppel', 'scheibe', 'stahl'];
// [Schlüssel, Name, Auswahl]; '' = ab Werk
const REIHEN = [
  ['lack', 'Lack', LACK], ['zwei', 'Zweitfarbe', LACK], ['art', 'Oberfläche', { glanz: ['Glanz'], metallic: ['Metallic'], matt: ['Matt'] }],
  ['felge', 'Felgen', { speichen: ['Speichen'], doppel: ['Doppelspeichen'], scheibe: ['Scheiben'], stahl: ['Stahl'] }], ['ffarbe', 'Felgenfarbe', nur('silber', 'schwarz', 'weiss', 'gold', 'rot', 'blau')],
  ['reifen', 'Reifenring', nur('weiss', 'rot', 'gelb', 'blau')], ['turbo', 'Turbolicht', nur('blau', 'gruen', 'lila', 'rosa', 'rot', 'weiss')],
];
const reihen = id => REIHEN.filter(([k]) => k !== 'zwei' || id !== 'strom'); // beim Stromer ist die Zweitfarbe das Turbolicht
const rein = t => String(t ?? '').toUpperCase().replace(/[^A-ZÄÖÜ0-9 -]/g, '').slice(0, 9);

export function garage(store) {
  let S; try { S = JSON.parse(store.get('stil')); } catch {} if (!S || typeof S !== 'object') S = {};
  const wert = (id, k) => { const v = S[id]?.[k]; return Object.hasOwn(REIHEN.find(r => r[0] === k)[2], v) ? v : ''; }, text = id => rein(S[id]?.text);
  const setze = (id, k, v) => { S[id] = { ...S[id], [k]: k === 'text' ? rein(v) : v }; store.set('stil', JSON.stringify(S)); };
  return {
    setze, eigen: id => Object.values(S[id] || {}).some(Boolean), leeren(id) { delete S[id]; store.set('stil', JSON.stringify(S)); },
    // Auf das Auto anwenden, das gerade im Spiel steht
    malen(game, id) {
      const c = game.p.g.userData, u = c.u, farbe = k => { const v = wert(id, k); return v && new THREE.Color(F[v][1]); }, voll = (ziel, f, a) => f ? ziel.value.set(f.r, f.g, f.b, a) : ziel.value.set(0, 0, 0, 0);
      const W = c.werk ||= { lack: (u.uCol1?.value || c.mat.color).clone(), zwei: (u.uDachF || u.uCol2).value.clone(), flop: u.uDachF && u.uCol2.value.clone(), art: u.uLack?.value.toArray() || [c.mat.roughness, c.mat.metalness, 1, .035] };
      const lack = farbe('lack') || W.lack, zwei = farbe('zwei') || (W.zwei.equals(W.lack) ? lack : W.zwei), art = ARTEN[wert(id, 'art')] || W.art, licht = farbe('turbo');
      if (u.uDachF) { u.uCol1.value.copy(lack); u.uDachF.value.copy(zwei); u.uCol2.value.copy(lack === W.lack ? W.flop : lack).multiplyScalar(lack === W.lack ? 1 : .35); u.uLack.value.fromArray(art); }
      else { c.mat.color.copy(lack); u.uCol2.value.copy(id === 'strom' ? licht || W.zwei : zwei); [c.mat.roughness, c.mat.metalness, c.mat.clearcoat, c.mat.clearcoatRoughness] = art; }
      game.cockpit.red.color.copy(lack);
      const art2 = FELGEN.indexOf(wert(id, 'felge')); felgen(c, art2 < 0 ? null : art2);
      const ff = farbe('ffarbe'), rim = wheelMats().own.rim, metall = ['silber', 'gold'].includes(wert(id, 'ffarbe')) ? .95 : .25; rim.color.set(ff || 0x7b7e86); rim.metalness = ff ? metall : .95; voll(RAD.uFelge, ff, metall); voll(RAD.uFlanke, farbe('reifen'), 1);
      voll(FLAMME, licht, 1); const s = game.schein.material.uniforms.c.value; licht ? s.copy(licht).multiplyScalar(.5) : s.setRGB(.02, .24, .40);
      kennzeichen().schild(text(id) || EIGEN, 0);
    },
    html: id => reihen(id).map(([k, n, L]) => `<div class="ln" role="group" aria-label="${tr(n)}"><span>${tr(n)}</span><div class="seg">${[['', ['Werk']], ...Object.entries(L)].map(([v, [t, f]]) => `<button data-g="${k}" data-v="${v}" aria-pressed="${v === wert(id, k)}"${f === undefined ? `>${tr(t)}` : ` class="fa" style="--f:#${f.toString(16).padStart(6, '0')}" aria-label="${tr(t)}" title="${tr(t)}">`}</button>`).join('')}</div></div>`).join('')
      + `<label class="ln"><span>${tr('Kennzeichen')}</span><input id="kenn" type="text" maxlength="9" autocomplete="off" autocapitalize="characters" spellcheck="false" enterkeyhint="done" placeholder="${EIGEN}" value="${text(id)}"></label>`,
  };
}

// Kleines Bild des Autos: nur das Auto (Ebene 1) im Studiolicht, freigestellt. Die Lackshader schreiben Alpha 0, der Hintergrund 1
const B = 224, H = 96; let T = null, nr = 0;
export function vergiss() { T = null; } // die Grafikkarte war weg
export async function bild(ren, scene, sun, sonne2, game, cv) {
  if (!T) {
    const raum = new THREE.Scene(), flaeche = (w, h, x, y, z, k) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ color: new THREE.Color(k, k, k), side: THREE.DoubleSide, fog: false })); m.position.set(x, y, z); m.lookAt(0, 0, 0); raum.add(m); };
    raum.background = new THREE.Color(.16, .17, .19); flaeche(14, 5, 0, 8, 0, 5); flaeche(3, 7, 9, 3, 4, 3); flaeche(3, 7, -9, 3, 2, 1.6); flaeche(30, 30, 0, -4, 0, .10);
    const pm = new THREE.PMREMGenerator(ren), hell = new THREE.DataTexture(new Uint8Array([255, 255, 0, 0]), 1, 1); hell.needsUpdate = true;
    T = { env: pm.fromScene(raum).texture, hell, rt: new THREE.WebGLRenderTarget(B, H, { type: THREE.HalfFloatType, samples: 4 }), cam: new THREE.PerspectiveCamera(9, B / H, 1, 60) }; pm.dispose(); T.cam.layers.set(1); for (const l of [sun, sonne2]) l.layers.enable(1);
  }
  const g = game.p.g, c = g.userData, k = ++nr, alt = { bg: scene.background, env: scene.environment, ei: scene.environmentIntensity, si: sun.intensity, sc: sun.color.clone(), ss: sun.shadow.intensity, au: ren.shadowMap.autoUpdate, bake: U.tBake.value, hi: U.uHeadI.value, gl: U.uGlanz.value, sh: U.uSchatt.value, cock: c.u.uCock.value };
  for (const o of [c.body, ...c.wheels]) o.traverse(o => o.layers.enable(1));
  g.updateMatrixWorld(true); const p = V => V.applyMatrix4(g.matrixWorld), m = new THREE.Vector3(0, .74, 0); T.cam.position.copy(p(new THREE.Vector3(10.4, 3.2, 10.2))); T.cam.up.set(0, 1, 0); T.cam.lookAt(p(m)); sun.position.copy(p(new THREE.Vector3(30, 60, 50))); sun.target.position.copy(p(new THREE.Vector3()));
  Object.assign(scene, { background: null, environment: T.env, environmentIntensity: 1 }); sun.intensity = 2.2; sun.color.set(0xffffff); sun.shadow.intensity = 0; ren.shadowMap.autoUpdate = false; U.tBake.value = T.hell; U.uHeadI.value = 0; U.uGlanz.value = U.uSchatt.value = 1;
  try { ren.setRenderTarget(T.rt); ren.render(scene, T.cam); } finally {
    ren.setRenderTarget(null); Object.assign(scene, { background: alt.bg, environment: alt.env, environmentIntensity: alt.ei }); sun.intensity = alt.si; sun.color.copy(alt.sc); sun.shadow.intensity = alt.ss; ren.shadowMap.autoUpdate = alt.au; U.tBake.value = alt.bake; U.uHeadI.value = alt.hi; U.uGlanz.value = alt.gl; U.uSchatt.value = alt.sh; // den Platz der Sonne setzt shade() vor jedem Bild neu
  }
  const R = new Uint16Array(B * H * 4); await ren.readRenderTargetPixelsAsync(T.rt, 0, 0, B, H, R); if (k !== nr) return false;
  const D = new ImageData(B, H), f = THREE.DataUtils.fromHalfFloat; for (let y = 0; y < H; y++) for (let x = 0; x < B; x++) { const i = (y * B + x) * 4, j = ((H - 1 - y) * B + x) * 4, a = clamp(1 - f(R[i + 3]), 0, 1); if (a < .01) continue; for (let q = 0; q < 3; q++) { const v = f(R[i + q]) / a; D.data[j + q] = 255 * Math.pow(clamp(v * (2.51 * v + .03) / (v * (2.43 * v + .59) + .14), 0, 1), 1 / 2.2); } D.data[j + 3] = 255 * a; }
  cv.width = B; cv.height = H; cv.getContext('2d').putImageData(D, 0, 0); return true; // false: ein neueres Bild ist unterwegs
}
