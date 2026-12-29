// Spielregeln in „Hinterm Haus“ (TH.garten): Katze, Rasensprenger, Schnecke, im Winter Eis statt Sprenger und Schnecke.
// Kein Tier wird verletzt: Die Katze zieht die Pfote zurück, die Schnecke zuckt nur kurz zusammen.
import { THREE, clamp, lerp, damp, smooth, M } from './util.js';
import { track as T, LEN, RAMPS, pos, wrap, terrain } from './track.js';
import { TH } from './themes.js';
import { U, W, nurNah } from './light.js';
import { keepA } from './fx.js';
import { stoff } from './garten.js';
import { katze, schnecke } from './gartentiere.js';
const V = (x, y, z) => new THREE.Vector3(x, y, z), rel = (a, b) => { let d = (a - b) % LEN; if (d > LEN / 2) d -= LEN; if (d < -LEN / 2) d += LEN; return d; };
export const KATZE_D = -27, STRAHL = { d: -40, w: 1.2, flug: 3.05 }; // Sitzplatz der Katze; Sprenger: Querlage, Drehung in rad/s, Flugzeit der Tropfen
const KG = 1.1, NASS = 34; // Größe der Katze; so weit vor und hinter dem Sprenger trifft der Strahl die Fahrbahn
let S = null; // Zustand der laufenden Szene, sonst null
const _a = V(0, 0, 0), _p = V(0, 0, 0), _x = V(0, 0, 0), _y = V(0, 0, 0), _z = V(0, 0, 0);
// Glatter Belag auf der Fahrbahn: L = [Station, von, bis] in m, am Rand läuft er aus
function belag(L, farbe, deck, rauh) {
  const P = [], C = [], I = [], n = 8; L.forEach(([s, a, b, k = 1], i) => { for (let j = 0; j <= n; j++) { pos(s, lerp(a, b, j / n), _a); P.push(_a.x, _a.y + .035, _a.z); C.push(...farbe, deck * k * (j % n ? 1 : 0)); if (i && j < n) { const q = (i - 1) * (n + 1) + j, r = q + n + 1; I.push(q, q + 1, r, r, q + 1, r + 1); } } });
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(C, 4)); g.setIndex(I); g.computeVertexNormals(); { const m = g.attributes.normal; for (let i = 0; i < m.count; i++) if (m.getY(i) < 0) m.setXYZ(i, -m.getX(i), -m.getY(i), -m.getZ(i)); }
  const m = new THREE.Mesh(g, W(new THREE.MeshStandardMaterial({ vertexColors: true, transparent: true, depthWrite: false, roughness: rauh, side: THREE.DoubleSide, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2, blending: THREE.CustomBlending, ...keepA }), null, 'garbelag')); m.receiveShadow = true; m.renderOrder = 1; return m;
}
// Eis: [Mitte, halbe Länge, von, bis] in m. Die freie Seite wechselt
const EIS = [[-32, 26, -9.2, 1.4], [56, 26, -1.4, 9.2]];
const aufEis = (s, d) => EIS.some(([m, l, a, b]) => Math.abs(rel(s, S.wasser + m)) < l && d > a && d < b);
export function spiel(scene, tex) {
  S = null; if (!TH.garten) return; const neu = (g, m) => { const o = new THREE.Mesh(g, m); o.castShadow = o.receiveShadow = true; o.frustumCulled = false; scene.add(o); return nurNah(o); };
  const fell = stoff('fell', W, tex, { innen: 1 }), haut = stoff('haut', W, tex, { innen: 1 }), k = katze(), ks = Math.round(TH.katze * T.N) * T.ds, a = pos(ks, KATZE_D, _a), ort = V(_a.x, terrain(_a.x, _a.z).h, _a.z), R = V(-a.tz, 0, a.tx), L = V(a.tx, 0, a.tz);
  S = { ks, ort, R, L, dreh: Math.atan2(-a.tz, a.tx), koerper: [neu(k.fell, fell), neu(k.glatt, haut)], ober: neu(k.ober, fell), unter: neu(k.unter, fell), wasser: Math.round(TH.sprenger * T.N) * T.ds, nassZ: 0, haus: null };
  // Warnschatten der Pfote, je Fahrbahnhälfte einer: 90 m lang, weil man die Straße flach sieht. Nachts rot, Schwarz wäre dort unsichtbar
  S.schatten = [-1, 1].map(e => { const L = []; for (let u = -78; u <= 12; u += 3) L.push([ks + u, e < 0 ? -9.2 : .4, e < 0 ? -.4 : 9.2, clamp((u + 78) / 50, 0, 1) * clamp((12 - u) / 6, 0, 1)]); const o = belag(L, [1, 1, 1], 1, 1); o.material.dispose(); o.material = new THREE.MeshBasicMaterial({ color: TH.night ? 0x4a0b04 : 0x0a0202, vertexColors: true, transparent: true, depthWrite: false, fog: false, side: THREE.DoubleSide, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3, blending: THREE.CustomBlending, ...keepA }); o.renderOrder = 2; o.visible = false; scene.add(o); return o; });
  { const i = Math.round(S.wasser / T.ds) % T.N; S.wx = T.x[i] - T.tz[i] * STRAHL.d; S.wz = T.z[i] + T.tx[i] * STRAHL.d; }
  if (TH.ice) for (const [m, l, von, bis] of EIS) { const P = []; for (let u = -l; u <= l; u += 2) { const w = 1 - Math.pow(Math.abs(u) / l, 4), z = .6 * Math.sin(u * .43 + m) + .4 * Math.sin(u * 1.1); P.push([S.wasser + m + u, von > -5 ? von + z : von, bis < 5 ? bis + z : bis, clamp(w * 2.5, 0, 1)]); } scene.add(belag(P, [.34, .56, .74], .92, .04)); }
  else { const q = RAMPS.find(r => r.big && !r.fels && r.s > .3 * LEN); if (q) { S.d = q.d; S.s0 = q.s + q.L + 62; S.haus = neu(schnecke(), haut); S.haus.frustumCulled = true; const P = []; for (let u = -46; u <= 30; u += 1) P.push([S.s0 + u, S.d - 1.2 - .25 * Math.sin(u * .5), S.d + 1.2 + .25 * Math.sin(u * .37), clamp((u + 46) / 14, 0, 1)]); S.spur = belag(P, [.62, .66, .60], .42, .06); scene.add(S.spur); } } // sie sitzt dort, wo der Sprung von der Rampe am höchsten ist
  start();
}
export function start() { if (S) Object.assign(S, { ph: 0, t: 0, kd: 0, kh: 0, seite: 1, y: 0, zu: 0, s: S.s0, zuck: 0, last: 0, qa: 0, erwischt: 0, nassZ: 0, drin: 0, spritz: 0 }); }
const frei = r => r < -150 || r > 420;
// Fahrbahnhälfte, auf der die Pfote gleich landet, oder die Spur der Schnecke: für die Spurwahl der anderen und des Testfahrers
export const imWeg = (s, d, dir = 1, weit = 110) => { if (!S) return false; if (S.haus && Math.abs(d - S.d) < 3.2) { const q = rel(S.s, s) * dir; if (q > -7 && q < weit) return true; } if (S.ph && S.ph < 3 && d * S.seite > 0) { const q = rel(S.ks, s) * dir; if (q > -5 && q < weit) return true; } return false; };
export function takt(g, dt) {
  if (!S) return; const p = g.p, f0 = TH.grip || 1; g.grip = f0; if (g.mode === 'menu') return; const geist = g.ghost > 0, faehrt = p.st === 'drive' && !g.over, by = pos(p.s, p.d, _a) && _a.y;
  // ---- Katze: 1 = droht, 2 = schlägt zu, 3 = zieht zurück, 4 = Ruhe bis zur nächsten Runde
  const r = rel(S.ks, p.s); S.t += dt; if (S.ph === 4 && frei(r)) S.ph = 0;
  if (!S.ph && r > 60 && r < 300 && g.count <= 0 && faehrt) { S.ph = 1; S.t = 0; S.seite = (p.d > 0 ? 1 : -1) * (g.R() < .65 ? 1 : -1); S.kh = S.kd = S.seite * 4.6; S.y = 0; g.say(g.diff === 'schwer' ? 'Katze!' : S.seite > 0 ? 'Katze! Nach links!' : 'Katze! Nach rechts!', 1.6, 'red'); g.snd.fauch?.(); }
  if (S.ph === 1) { if (r < p.v * .27 + 3.5) { S.ph = 2; S.t = 0; S.ziel = S.seite * clamp(Math.abs(p.d) * (p.d * S.seite > 0 ? 1 : 0) || 4.6, 2.4, 7.6); g.snd.whoosh(); } }
  else if (S.ph === 2) { const k = S.t / .24; S.y = clamp(k, 0, 1); S.kd = k < 1 ? lerp(S.kh, S.ziel, k) : S.ziel - Math.min((S.t - .24) * 9, S.seite > 0 ? Math.abs(S.ziel) - 1.6 : 3); if (k >= 1 && !S.zu) { S.zu = 1; g.snd.hit(.35 * clamp(1.3 - Math.abs(r) / 90, 0, 1)); g.sh += .25 * clamp(1 - Math.abs(r) / 70, 0, 1); }
    if (k > .72) { const trifft = e => Math.abs(rel(S.ks, e.s)) < 1.6 + e.box.l && Math.abs(e.d - S.kd) < 1.7 + e.box.w; if (faehrt && !geist && trifft(p) && p.y - by < 2.6) { const v = p.v; S.erwischt = 1; g.crash('Katze'); if (p.st !== 'drive') { p.vs = v * .3; p.vd = -9; p.vy = 7; } } for (const A of [g.rivals, g.cops, g.traffic]) for (const e of A) if (e.active && e.st === 'drive' && trifft(e)) g.wreck(e, e.v * e.dir * .3, -9, 7); }
    if (S.t > .24 + .55) { S.ph = 3; S.t = 0; } }
  else if (S.ph === 3 && S.t > 1.1) { S.ph = 4; S.zu = S.erwischt = 0; }
  if (S.last > 0 && r <= 0 && S.last < 40 && S.ph && S.ph < 4 && faehrt && !S.erwischt) p.air && p.y - by > 2.6 && p.d * S.seite > 0 ? g.gain(.3, 800, 'Über die Pfote!', 'big') : g.gain(.25, 600, 'Pfote verfehlt!', 'big'); S.last = r;
  // ---- Rasensprenger: ein Strahl im festen Takt, gut fünf Sekunden je Umdrehung, im Winter Eis
  const w = rel(S.wasser, p.s), nah = Math.abs(w) < (TH.ice ? 66 : NASS);
  if (TH.ice) { if (nah && !p.air) { if (!S.drin) S.drin = 1; if (aufEis(p.s, p.d)) { if (S.drin === 1) { S.drin = 2; S.rutsch = g.R() < .5 ? -1 : 1; g.say('Eis!', 1, 'red'); } g.grip = f0 * .16; if (p.v > 30) p.vd += S.rutsch * 24 * dt; } } if (!nah && S.drin) { if (faehrt && w < 0) S.drin === 1 ? g.gain(.25, 600, 'Eis umfahren!', 'big') : g.gain(.12, 200, 'Übers Eis gerutscht!'); S.drin = 0; } }
  else if (!TH.rain) { S.nassZ = Math.max(0, S.nassZ - dt); if (nah && faehrt) { S.drin ||= 1; pos(p.s, p.d, _a); let q = (Math.atan2(_a.z - S.wz, _a.x - S.wx) - (U.uTime.value - STRAHL.flug) * STRAHL.w) % 6.2832; if (q > 3.1416) q -= 6.2832; if (q < -3.1416) q += 6.2832; if (Math.abs(q) < .14 && S.drin === 1 && !p.air && !geist) { S.drin = 2; S.nassZ = 1.8; S.spritz = 1; p.vd += 5; g.snd.whoosh(); g.sh += .2; g.say('Nass gespritzt!', 1, 'red'); } } if (!nah && S.drin) { if (S.drin === 1 && faehrt && w < 0) g.gain(.2, 400, 'Trocken geblieben!', 'big'); S.drin = 0; } if (S.nassZ > 0) g.grip = f0 * .4; }
  // ---- Schnecke: kriecht auf ihrer Spur, der Schleim ist glatt
  if (S.haus) { S.s = Math.min(S.s0 + 26, S.s + (g.count <= 0 ? .15 * dt : 0)); S.zuck = Math.max(0, S.zuck - dt); const q = rel(S.s, p.s), dd = Math.abs(p.d - S.d); if (!p.air && dd < 1.5 && q > 0 && rel(p.s, S.s0) > -46) g.grip = Math.min(g.grip, f0 * .3);
    if (S.qa > 0 && q <= 0 && S.qa < 40 && faehrt) { if (p.air && dd < 3) g.gain(.3, 800, 'Über die Schnecke!', 'big'); else if (dd < 4.2 && p.v > 45) g.gain(.08, 150, 'Vorfahrt missachtet!'); } S.qa = q;
    if (Math.abs(q) < 3.4 + p.box.l && dd < 1.15 + p.box.w && p.y - by < 4.2 && !geist) { if (p.st === 'drive') { const v = p.v; if (v > 16) g.crash('Schnecke'); S.zuck = 1.2; if (p.st === 'drive') { p.d = S.d - Math.sign(S.d) * (1.2 + p.box.w); p.v = Math.min(p.v, 26); p.vd = -Math.sign(S.d) * 3; p.psi = p.th = 0; g.snd.hit(.3); } else { p.vs = -v * .1; p.vd = -Math.sign(S.d) * 5; p.s = wrap(S.s - (3.5 + p.box.l) * Math.sign(q || 1)); } } else if (Math.abs(p.vs) > 1) { p.vs *= -.2; p.s = wrap(S.s - (3.5 + p.box.l) * Math.sign(q || 1)); } } }
}
// ---------------- Bild ----------------
const m4 = new THREE.Matrix4(), setz = (o, m) => { o.matrix.copy(m); o.matrixWorldNeedsUpdate = true; };
const knochen = (o, a, b, l) => { _z.copy(b).sub(a); const k = _z.length(); _z.divideScalar(k); _x.set(0, 1, 0).cross(_z).normalize(); _y.crossVectors(_z, _x); m4.makeBasis(_x.multiplyScalar(KG), _y.multiplyScalar(KG), _z.multiplyScalar(k / l)); m4.setPosition(a); setz(o, m4); }; // l = Länge des Knochens im Modell
export function bild(g, dt) {
  if (!S) return; const p = g.p, r = rel(S.ks, p.s), weit = Math.abs(r) < 1500, t = g.t; for (const o of [...S.koerper, S.ober, S.unter]) o.visible = weit;
  if (weit) { // vor: Körper beugt sich nach vorn, heb: Pfote über der Fahrbahn
    const heb = S.ph === 1 ? smooth(0, .7, S.t) : S.ph === 2 ? 1 : S.ph === 3 ? 1 - smooth(.1, 1, S.t) : 0, vor = heb * (S.ph === 2 ? 3 : 1.6), b = Math.sin(t * 1.3) * .05; m4.makeRotationY(S.dreh + clamp(-r / 400, -.12, .12) * heb).multiply(M(0, b, vor, .05 * heb, 0, 0, KG)).setPosition(S.ort.x + S.R.x * vor, S.ort.y + b - .1, S.ort.z + S.R.z * vor); for (const o of S.koerper) setz(o, m4);
    const lok = (v, x, y, z) => v.copy(S.ort).addScaledVector(S.L, x * KG).addScaledVector(S.R, z * KG).add(_x.set(0, y * KG, 0)), A = lok(V(0, 0, 0), 2.7, 5.2, 6.4 + vor / KG), Z = lok(V(0, 0, 0), 2.6, 1.25, 12.4), a = pos(S.ks, S.ph > 1 ? S.kd : S.kh, _p); if (S.ph !== 3) S.zy = S.ph === 2 ? lerp(7.4, 1.35, S.y * S.y) : 7.4 + Math.sin(t * 9) * .35; else if (S.t < .12) S.zy = 1.35 + S.t * 30;
    _p.y += S.zy ?? 7.4; Z.lerp(_p, heb); if (S.ph === 3) Z.y += Math.sin(heb * Math.PI) * 3; const E = A.clone().lerp(Z, .48); E.y += .6 + heb * (S.seite > 0 ? 5.2 : 3.2); knochen(S.ober, A, E, 10); knochen(S.unter, E, Z, 10);
    S.schatten.forEach((o, i) => { o.visible = (S.ph === 1 || S.ph === 2) && S.seite > 0 === !!i; o.material.opacity = (.35 + .6 * (S.ph === 2 ? 1 : smooth(0, 1.2, S.t))) * (.84 + .16 * Math.sin(t * 11)); });
  }
  if (S.haus) { const a = pos(S.s, S.d, _p), k = 1.35, z = Math.min(1, S.zuck * 3), w = .03 * Math.sin(t * 1.9); m4.makeRotationY(Math.atan2(a.tx, a.tz)); m4.scale(_x.set(k * (1 + .12 * z), k * (1 - .10 * z), k * (1 + w - .22 * z))); m4.setPosition(_p.x, _p.y + .02, _p.z); setz(S.haus, m4); S.spur.geometry.setDrawRange(0, Math.max(0, Math.floor(S.s - S.s0 + 46)) * 48); if (!S.haus.geometry.boundingSphere) S.haus.geometry.computeBoundingSphere(); }
  if (S.spritz) { S.spritz = 0; const a = pos(p.s, p.d, _a), c = TH.night ? .12 : .75; for (let i = 0; i < 46; i++) g.fx.add(_a.x + (Math.random() - .5) * 3, _a.y + .5 + Math.random() * 1.6, _a.z + (Math.random() - .5) * 3, a.tx * p.v * .6 + (Math.random() - .5) * 14, 2 + Math.random() * 6, a.tz * p.v * .6 + (Math.random() - .5) * 14, .8, .15, .9, c, c, c * 1.05, .5, 13); }
  else if (S.nassZ > 0 && p.st === 'drive' && !p.air && Math.random() < dt * 40) { const a = pos(p.s - 1.4, p.d + (Math.random() - .5) * 1.8, _a), c = TH.night ? .10 : .62; g.fx.add(_a.x, _a.y + .15, _a.z, a.tx * p.v * .5, 1.5 + Math.random() * 2, a.tz * p.v * .5, .5, .2, 1.1, c, c, c, .3, 9); }
}
