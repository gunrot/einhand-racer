// Prüft das Spiel in einem unsichtbaren Chrome: node tools/test.mjs [Strecke …]. Braucht Node 22 und Chrome, sonst nichts.
// Ohne Angabe kommen alle Strecken dran. Die echte Bestenliste wird nie gefragt, der kleine Server hier spielt sie nach.
import assert from 'node:assert/strict'; import http from 'node:http'; import { spawn } from 'node:child_process'; import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync } from 'node:fs'; import { tmpdir } from 'node:os'; import { extname, join, normalize } from 'node:path'; import { fileURLToPath } from 'node:url';
const WEB = fileURLToPath(new URL('../web3d/', import.meta.url)), TYP = { '.html': 'text/html', '.js': 'text/javascript', '.jpg': 'image/jpeg', '.png': 'image/png', '.webmanifest': 'application/json' };
const CHROME = [process.env.CHROME, 'C:/Program Files/Google/Chrome/Application/chrome.exe', process.env.LOCALAPPDATA + '/Google/Chrome/Application/chrome.exe', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome'].find(p => p && existsSync(p)); if (!CHROME) throw Error('Chrome nicht gefunden, Pfad in CHROME angeben');

let sperre = '', langsam = '', geloescht = 0; // sperre: diese Datei fehlt gerade, langsam: diese kommt 2 s später
const server = http.createServer((q, a) => {
  const p = decodeURIComponent(new URL(q.url, 'http://x').pathname), s = (n, t, b) => a.writeHead(n, { 'Content-Type': t, 'Cache-Control': 'no-store' }).end(b);
  if (p.startsWith('/dienst/')) { if (p === '/dienst/loeschen') geloescht++; return s(200, 'application/json', '{"m":"x","weg":true,"liste":[]}'); }
  const f = normalize(join(WEB, p === '/' ? 'index.html' : p)); if (!f.startsWith(normalize(WEB)) || !existsSync(f) || sperre && p.endsWith(sperre)) return s(404, 'text/plain', '');
  setTimeout(() => s(200, TYP[extname(f)] || 'application/octet-stream', readFileSync(f)), langsam && p.endsWith(langsam) ? 2000 : 0);
}); await new Promise(r => server.listen(0, '127.0.0.1', r));
const ORT = `http://127.0.0.1:${server.address().port}/`, warte = ms => new Promise(r => setTimeout(r, ms));

// Ein Browser mit einer Seite. js() führt Code in der Seite aus, $ und W stehen dort bereit
const FRIST = 180000, offen = []; process.on('exit', () => offen.forEach(([c]) => c.kill())); process.on('SIGINT', () => process.exit(130)); // auch nach Strg+C bleibt kein Chrome zurück
for (const d of readdirSync(tmpdir())) if (/^racer-\w{6}$/.test(d)) try { const p = join(tmpdir(), d); if (Date.now() - statSync(p).birthtimeMs > 36e5) rmSync(p, { recursive: true, force: true }); } catch {} // Profile abgebrochener Läufe, je 50 MB
async function seite(t = 'costa') {
  const prof = mkdtempSync(join(tmpdir(), 'racer-')), c = spawn(CHROME, ['--headless=new', '--no-first-run', '--window-size=1280,720', '--autoplay-policy=no-user-gesture-required', '--mute-audio', '--user-data-dir=' + prof, '--remote-debugging-port=0', 'about:blank'], { stdio: 'ignore' }), auf = [c, prof]; offen.push(auf);
  const f = join(prof, 'DevToolsActivePort'); for (let k = 0; k < 120 && !existsSync(f); k++) await warte(100); await warte(100); const port = readFileSync(f, 'utf8').split('\n')[0];
  const ziel = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(x => x.type === 'page'), ws = new WebSocket(ziel.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
  let n = 0; const W = {}, fehler = []; ws.onmessage = m => { const d = JSON.parse(m.data); if (d.method === 'Runtime.exceptionThrown') fehler.push(d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text); W[d.id]?.(d.result); };
  // Antwortet die Seite nicht mehr, schlagen diese und alle weiteren Prüfungen darauf fehl, statt ewig zu warten
  let tot = ''; const ende = {}, aus = grund => { tot ||= grund; for (const k in ende) ende[k](Error(tot)); }; ws.onclose = () => aus('Chrome ist abgestürzt');
  const cmd = (method, params = {}) => new Promise((r, x) => { if (tot) return x(Error(tot)); const id = ++n, uhr = setTimeout(() => aus('Die Seite antwortet seit ' + FRIST / 1000 + ' s nicht'), FRIST), weg = f => v => { clearTimeout(uhr); delete W[id]; delete ende[id]; f(v); }; W[id] = weg(r); ende[id] = weg(x); ws.send(JSON.stringify({ id, method, params })); }); auf.push(() => ws.send('{"id":0,"method":"Browser.close"}'));
  const js = async e => { const r = await cmd('Runtime.evaluate', { expression: `(async () => { const $ = s => document.querySelector(s), W = ms => new Promise(r => setTimeout(r, ms)), bis = async (f, max = 15000) => { for (const t = performance.now(); !f() && performance.now() - t < max;) await W(50); }, ergebnis = () => bis(() => !$('#res').hidden); ${e} })()`, returnByValue: true, awaitPromise: true }); if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text); return r.result.value; };
  await cmd('Runtime.enable'); await cmd('Page.navigate', { url: `${ORT}?shot&fix&t=${t}&liste=${ORT}dienst` }); let da = false; for (let k = 0; k < 1200 && !da; k++) { await warte(100); da = await js("return document.title === 'ok'"); } assert.ok(da, 'Das Spiel startet nicht: ' + fehler[0]); return { js, fehler, cmd };
}
let gut = 0; const test = async (name, f) => { try { await f(); gut++; console.log('ok     ' + name); } catch (e) { process.exitCode = 1; console.log('FEHLER ' + name + '\n       ' + e.message.split('\n').slice(0, 6).join('\n       ')); } };

async function strecken(ids) {
  const s = await seite(ids[0]); for (const id of ids) await test('Strecke ' + id, async () => {
    // Endlos und Jagd mit fünf Streifen, beide mit Turbo, dann ein ganzes Rennen auf „Leicht“ ohne Turbo und Bremse: Das darf niemand gewinnen
    const suv = id.length % 2, [endlos, jagd, rennen, netze, rest, schilder] = await s.js(`await __o({ land: '${suv ? 'winter' : 'auto'}' }, '${id}'); __g.diff = 'leicht'; __g.auto = true; const R = [], alt = __g.ui.finish; let ende = null; __g.ui.finish = r => { ende = r; };
      for (const [art, auto, max] of [['endlos', '${suv ? 'sport' : 'suv'}', 1500], ['jagd', '${suv ? 'klein' : 'acht'}', 1500], ['race', '${suv ? 'suv' : 'sport'}', 24000]]) { await __g.setCar(auto); if (art === 'race') __g.bot = function () { return { ...Object.getPrototypeOf(this).bot.call(this), boost: false, brake: false }; }; __g.setup(art); __g.count = 0; if (art === 'jagd') __g.tds = 4; ende = null; let kaputt = 0;
        for (let n = 0; n < max && !ende; n++) { if (art !== 'race') { __g.clock = 20; __g.lives = 3; } __g.update(1 / 60); for (const e of [__g.p, ...__g.traffic, ...__g.rivals, ...__g.cops, ...__g.crossing]) if ((e.active || e.player) && ![e.s, e.d, e.y, e.v].every(Number.isFinite)) kaputt++; } __f(1 / 60); R.push([kaputt, Math.round(__g.p.prog), ende]); }
      delete __g.bot; __g.auto = false; __g.ui.finish = alt; const { NAH } = await import('/js/tiere.js'), F = new Set(NAH.flatMap(e => e.L)); /* Tiere haben zwei Fassungen, in der Szene hängt nur eine */ let netze = 0; const rest = new Set(F); F.forEach(g => g.addEventListener('dispose', () => rest.delete(g))); const P = [], { lampSpots } = await import('/js/light.js'), { nearest, terrain, track: T, RAMPS, GATES } = await import('/js/track.js'), masten = lampSpots(); __g.scene.traverse(o => { if (o.geometry) F.add(o.geometry); const q = o.geometry?.parameters; if (q?.width === 6.4 && q.height === 3.2) { const a = o.geometry.attributes.position.array; P.push([(a[0] + a[9]) / 2, (a[2] + a[11]) / 2]); } }); const { Raycaster, Vector3 } = await import('/vendor/three.min.js'), boden = []; __g.scene.traverse(o => { if (o.isMesh && o.geometry.attributes.road) boden.push(o); }); let loch = 0; for (let i = 0; i < T.N; i++) { if (T.kind[i] !== 2) continue; const h = terrain(T.x[i], T.z[i]).h; if (h > 1 && T.y[i] - h > 3 && !new Raycaster(new Vector3(T.x[i], h + 2.5, T.z[i]), new Vector3(0, -1, 0), 0, 12).intersectObjects(boden, false).length) loch++; } F.forEach(g => { const p = g.attributes.position; if (!p) return; if (g.index?.array.some(i => i >= p.count) || p.array.some(v => !Number.isFinite(v))) netze++; }); const schilder = [P.length, P.some((a, i) => P.some((b, j) => j > i && Math.hypot(a[0] - b[0], a[1] - b[1]) < 20)), P.filter(([x, z]) => { const n = nearest(x, z), i = n.i, s = Math.sign((z - T.z[i]) * T.tx[i] - (x - T.x[i]) * T.tz[i]); return masten.some(l => { const v = (i - l.i + T.N) % T.N; return l.s === s && v > 1 && v < 4; }) || RAMPS.some(r => r.d * s > 0 && i * T.ds > r.s && i * T.ds < r.s + r.L + 20) || GATES.some(g => i * T.ds > g && i * T.ds < g + 25); }).length, loch]; if (rest.size) await __o({}, 'costa'); return [...R, netze, rest.size, schilder]; /* Dreiecke ohne Punkt ragen als Stäbe heraus */`); assert.equal(netze, 0, 'kaputte Formen'); assert.equal(rest, 0, 'Tierformen nach dem Wechsel noch im Speicher'); assert.deepEqual(schilder, [10, false, 0, 0], 'Sprücheschilder: Zahl, aufeinander, hinter Laternen, Rampen oder Toren, dazu Löcher im Boden unter Brücken: ' + schilder);
    for (const [kaputt, weg] of [endlos, jagd, rennen]) { assert.equal(kaputt, 0, 'ungültige Werte'); assert.ok(weg > 600, 'nur ' + weg + ' m gefahren'); } const e = rennen[2]; assert.ok(e && (e.timeout || e.dead || e.rank > 1), 'ohne Turbo und Bremse gewonnen: ' + JSON.stringify(e)); assert.deepEqual(s.fehler.splice(0), []);
  });
}
async function watt() {
  const s = await seite('ebbe');
  await test('Ebbe und Flut: rechts erst frei, dann überflutet, der Verkehr bleibt auf dem Damm', async () => {
    const r = await s.js(`const { LEN, track: T } = await import('./js/track.js'), L = [], lauf = (runde, f, schild) => { __g.setup('race'); __g.count = 0; __g.nCars = () => 0; for (const e of [...__g.traffic, ...__g.rivals]) e.active = false; Object.assign(__g.p, { s: f * LEN, prog: (runde + f) * LEN, v: 60, d: 5.6, inv: 0 }); __g.shield = schild; __g.nextGate = () => 1e12; for (let n = 0; n < 150; n++) { __g.clock = 60; __g.inp.st = ((__g.p.hoch || __g.p.d < 0 ? -1.9 : 5.6) - __g.p.d) * .3; __g.update(1 / 60); } delete __g.nCars; delete __g.nextGate; L.push([__g.lives, Math.round(__g.p.v)]); };
      lauf(0, .21, 0); lauf(1, .205, 0); lauf(1, .65, 0); lauf(1, .65, 9); __g.inp.st = 0; __g.setup('race'); __g.count = 0; Object.assign(__g.p, { s: .64 * LEN, prog: 1.64 * LEN, v: 60 }); __g.auto = true; __g.diff = 'normal'; let neben = 0, gegen = 0; for (let n = 0; n < 900; n++) { __g.clock = 60; __g.lives = 3; __g.update(1 / 60); for (const e of __g.traffic) if (e.active && e.st === 'drive' && T.watt[Math.floor(e.s / T.ds) % T.N] > .9) { neben += e.d > 1.5 && __g.t - e.lastHit > 3; /* ein Rempler schiebt schon mal über die Kante */ gegen += n > 300 && e.dir < 0; } } __g.auto = false; __g.setup('menu'); return [L, neben, gegen];`);
    const [[trocken, seicht, tief, schild], neben, gegen] = r; assert.equal(trocken[0], 3); assert.equal(seicht[0], 3); assert.ok(seicht[1] < trocken[1] - 10, 'flaches Wasser bremst nicht: ' + r); assert.equal(tief[0], 2, 'die Flut kostet kein Leben'); assert.equal(schild[0], 3, 'der Schild hilft nicht'); assert.equal(neben, 0, 'Verkehr im Watt'); assert.equal(gegen, 0, 'Gegenverkehr auf dem überfluteten Damm'); assert.deepEqual(s.fehler.splice(0), []);
  });
}
// Fahrt auf vorgegebener Querlage ohne andere Autos: [Leben, Grund, letzter Bonus, Turbo, größte Höhe über der Straße, gefahrene Meter]
const fahrt = `const { LEN, pos } = await import('./js/track.js'), { TH } = await import('./js/themes.js'), fahr = (f, v, spur, n) => { __g.diff = 'leicht'; __g.setup('race'); __g.count = 0; __g.nCars = () => 0; __g.nextGate = () => 1e12; for (const e of [...__g.traffic, ...__g.rivals]) e.active = false; const p = __g.p, alt = __g.ui.crash, R = __g.R; let warum = '', bonus = ''; __g.ui.crash = w => { if (w) warum = w; }; __g.gain = (b, k, t) => { if (/Kugel|geschnappt|Brocken|Windschatten|Lava|Haken|Birne/.test(t)) bonus = t; }; __g.R = () => 0; Object.assign(p, { s: f * LEN, prog: f * LEN, d: spur(0), v, inv: 0, boost: 0 }); let hoch = 0;
  for (let k = 0; k < n && !warum; k++) { __g.clock = 60; p.v = v; p.d = spur(k); p.vd = 0; __g.update(1 / 60); const o = {}; pos(p.s, p.d, o); hoch = Math.max(hoch, p.y - o.y); } delete __g.nCars; delete __g.nextGate; delete __g.gain; __g.R = R; __g.ui.crash = alt; const r = [__g.lives, warum, bonus, p.boost, hoch, p.prog - f * LEN]; __g.setup('menu'); return r; };`;
async function dschungel() {
  let s = await seite('urwald2');
  await test('Anakonda: das Krokodil trifft nur die bedrohte Fahrbahnhälfte', async () => {
    const [drin, weg] = await s.js(fahrt + `const f = TH.kroko[0] - 260 / LEN; return [fahr(f, 60, () => 4.6, 330), fahr(f, 60, k => Math.max(-4.6, 4.6 - Math.max(0, k - 60) * .12), 330)];`);
    assert.equal(drin[1], 'Krokodil'); assert.equal(weg[1], '', 'trifft auch die freie Seite'); assert.equal(weg[2], 'Daneben geschnappt!'); assert.deepEqual(s.fehler.splice(0), []);
  });
  s = await seite('urwald3');
  await test('Stufentempel: die Steinkugel holt nur ein, wer trödelt', async () => {
    const [lahm, flott] = await s.js(fahrt + `const f = TH.kugel[0] - 60 / LEN; return [fahr(f, 38, () => 1.9, 1500), fahr(f, 74, () => 1.9, 1500)];`);
    assert.equal(lahm[1], 'Steinkugel'); assert.equal(flott[1], ''); assert.equal(flott[2], 'Kugel abgehängt!'); assert.deepEqual(s.fehler.splice(0), []);
  });
}
async function savanne() {
  let s = await seite('savanne2');
  await test('Elefant: Windschatten der Strauße lädt den Turbo, eine Windhose wirft nur in die Luft', async () => {
    const [mit, ohne, wind] = await s.js(fahrt + `const f = TH.strausse[0] - 40 / LEN, dran = () => 3.7 + 1.9 * Math.sin(__g.t * .5); return [fahr(f, 66, dran, 420), fahr(f, 66, () => -5.6, 420), fahr(TH.teufel[0] - 90 / LEN, 60, () => 6.4 * Math.sin(__g.t * .4), 150)];`);
    assert.equal(mit[2], 'Windschatten!'); assert.ok(mit[3] > ohne[3] + .3, 'Turbo ' + mit[3] + ' statt ' + ohne[3]); assert.equal(mit[1], ''); assert.ok(wind[4] > 1.5, 'nur ' + wind[4] + ' m hoch'); assert.deepEqual([wind[0], wind[1]], [mit[0], '']); assert.deepEqual(s.fehler.splice(0), []);
  });
  s = await seite('savanne3');
  await test('Kraterrand: Lavabrocken und Lavastrom treffen nur ihre Spur', async () => {
    const [drin, weg, heiss, vorbei] = await s.js(fahrt + `const { imWeg } = await import('./js/savannenspiel.js'), f = TH.bomben[0], l = TH.lava[0]; let d = 1.9; const aus = () => { const z = [1.9, 5.6, -1.9].find(x => !imWeg(__g.p.s, x)) ?? d; return d += Math.max(-.1, Math.min(.1, z - d)); };
      return [fahr(f, 60, () => 1.9, 900), fahr(f, 60, aus, 900), fahr(l[0] - 40 / LEN, 40, () => l[2] * 6, 200), fahr(l[0] - 40 / LEN, 40, () => l[2] * 1.9, 200)];`);
    assert.equal(drin[1], 'Brocken'); assert.equal(weg[1], '', 'trifft auch, wer ausweicht'); assert.equal(weg[2], 'Brocken ausgewichen!'); assert.equal(heiss[1], 'Lava'); assert.equal(vorbei[1], ''); assert.equal(vorbei[2], 'An der Lava vorbei!'); assert.deepEqual(s.fehler.splice(0), []);
  });
}
async function dorf() {
  const s = await seite('hicken2');
  await test('Dorfrunde: echte Straßenbreite, je Richtung eine Spur, niemand auf dem Feldweg', async () => {
    const [breit, rampen, abstand, feld, quer] = await s.js(`const { track: T, MAP, RAMPS, RAND, nearest } = await import('./js/track.js'), [a, b] = MAP.F.feld, B = [...T.eng].map(e => 2 * (RAND - e)); let ab = 0, feld = 0, quer = 0;
      for (let i = 0; i < T.N; i += 7) for (const d of [2, 9.4, 14]) { const w = T.eng[i], q = d < RAND ? d * (1 - w / RAND) : d - w, n = nearest(T.x[i] - T.tz[i] * q, T.z[i] + T.tx[i] * q); if (Math.abs(n.i - i) < 2) ab = Math.max(ab, Math.abs(n.d - d)); }
      __g.diff = 'schwer'; __g.auto = true; __g.setup('race'); __g.count = 0; for (let n = 0; n < 6000; n++) { __g.clock = 60; __g.lives = 3; __g.gi = 0; __g.nextGate = () => 1e12; __g.update(1 / 60); for (const e of __g.traffic) if (e.active && e.st === 'drive') { const i = e.s / T.ds; feld += i > a && i < b && Math.abs(i - __g.p.s / T.ds) < 37; quer += Math.sign(e.home) !== e.dir; } } delete __g.nextGate; __g.auto = false; __g.setup('menu'); return [[Math.min(...B), Math.max(...B)], RAMPS.length, ab, feld, quer];`);
    assert.ok(breit[0] < 6.5 && breit[1] < 9, 'zu breit: ' + breit); assert.equal(rampen, 0); assert.ok(abstand < 1.2, 'Abstand zur Straße falsch: ' + abstand); assert.equal(feld, 0, 'Verkehr auf dem Feldweg'); assert.equal(quer, 0, 'Verkehr auf der falschen Seite'); assert.deepEqual(s.fehler.splice(0), []);
  });
  await test('Dorfrunde: vor Orts- und Sprücheschildern steht kein Baum', async () => {
    const nah = await s.js(`const { track: T, MAP, quer } = await import('./js/track.js'), P = MAP.F.ort.flatMap(o => [(o[0] + 2) % T.N, o[1] % T.N]).map(i => { const d = quer(i, 11.2); return [T.x[i] - T.tz[i] * d, T.z[i] + T.tx[i] * d]; }), L = []; let baeume = 0;
      __g.scene.traverse(o => { const q = o.geometry?.parameters; if (q?.width === 6.4 && q.height === 3.2) { const p = o.geometry.attributes.position.array; P.push([(p[0] + p[9]) / 2, (p[2] + p[11]) / 2]); } });
      __g.scene.traverse(o => { if (!o.isInstancedMesh || !o.material.alphaTest) return; o.geometry.computeBoundingBox(); if (o.geometry.boundingBox.max.y < 5) return; const m = o.instanceMatrix.array; for (let k = 0; k < o.count; k++) { baeume++; const x = m[k * 16 + 12], z = m[k * 16 + 14]; for (const [a, b] of P) if (Math.hypot(a - x, b - z) < 3.5) L.push([Math.round(a), Math.round(b)]); } }); return [P.length, baeume, L];`);
    assert.ok(nah[0] >= 12 && nah[1] > 200, 'Schilder oder Bäume nicht gefunden: ' + nah.slice(0, 2)); assert.deepEqual(nah[2], []); assert.deepEqual(s.fehler.splice(0), []);
  });
  await test('Dorfrunde: auf „Schwer“ reicht die Zeit mit Turbo', async () => { // einmal kam niemand bis zum ersten Tor
    const r = await s.js(`let r = 0; __g.diff = 'schwer'; __g.auto = true; for (let k = 0; k < 3 && r < 4; k++) { /* mit viel Pech im Verkehr scheitert eins von 24 Rennen */ __g.setup('race'); __g.count = 0; for (let n = 0; n < 9000 && !__g.over && __g.gi < 4; n++) { __g.lives = 3; __g.update(1 / 60); } r = Math.max(r, __g.gi); } __g.auto = false; __g.setup('menu'); return r;`);
    assert.equal(r, 4, 'Zeit abgelaufen nach Tor ' + r); assert.deepEqual(s.fehler.splice(0), []);
  });
}
async function menue() {
  const s = await seite(), { js, cmd } = s;
  await test('Unfallauto fliegt nicht durch Rampen: vorn hinauf, seitlich und hinten prallt es ab', async () => {
    const r = await js(`const { RAMPS, LEN, track: T, pos } = await import('./js/track.js'), { Vector3 } = await import('/vendor/three.min.js'), q = RAMPS.find(q => q.big && q.d > 0), v = new Vector3(), O = [];
      for (const [du, d, h, vs, vd] of [[-25, q.d, 0, 40, 0], [-12, q.d, 3, 45, 0], [q.L * .8, q.d - 6, 0, 0, 14], [q.L + 5, q.d, 0, -12, 0], [-8, q.d + q.w + .6, 0, 30, 0]]) for (const psi of [0, 1.2]) { __g.setup('race'); __g.count = 0; const p = __g.p; Object.assign(p, { s: q.s + du, d, inv: 0 }); __g.wreck(p, vs, vd, 2); p.psi = psi; p.y = pos(p.s, p.d, v).y + h; let drin = 0, hoch = 0, sprung = 0;
        for (let n = 0; n < 240; n++) { const d0 = p.d, s0 = p.s; __g.body(p, 1 / 60); const u = p.s - q.s, t = u / q.L, y = p.y - pos(p.s, p.d, v).y; sprung = Math.max(sprung, Math.abs(p.d - d0), Math.abs(p.s - s0)); if (u > 0 && u < q.L && Math.abs(p.d - q.d) < q.w) { drin = Math.max(drin, q.H * t * (.55 + .45 * t) - y); hoch = Math.max(hoch, y); } }
        O.push([drin, hoch, sprung].map(v => +v.toFixed(2))); } return O;`);
    for (const [drin, , sprung] of r) { assert.ok(drin < .75, 'steckt in der Rampe: ' + JSON.stringify(r)); assert.ok(sprung < 1.6, 'springt: ' + JSON.stringify(r)); } assert.ok(r[2][1] > 1.5 && r[3][1] > 1.5, 'rutscht nicht hinauf: ' + JSON.stringify(r));
  });
  await test('Doppelklick löscht keine Einträge', async () => {
    await js(`localStorage.setItem('er_id', 'a'.repeat(32)); $('#menu [data-a=bl]').click(); await W(300); const b = $('[data-a=bldel]'); b.click(); b.click(); await W(300);`); assert.equal(geloescht, 0); // der zweite Klick kam zu schnell
    await js(`await W(500); $('[data-a=bldel]').click(); for (let k = 0; k < 100 && localStorage.getItem('er_id'); k++) await W(50); $('[data-a=blx]').click();`); assert.equal(geloescht, 1); assert.equal(await js("return localStorage.getItem('er_id')"), null);
  });
  await test('Fehlende Kartendatei: alte Strecke bleibt, später klappt es', async () => {
    sperre = 'fuerth.js'; const r = await js(`await __t('fuerth'); return [$('#load').hidden, $('[data-t=costa]').getAttribute('aria-pressed')];`); sperre = ''; assert.deepEqual(r, [true, 'true']);
    assert.equal(await js(`await __t('fuerth'); const r = $('[data-t=fuerth]').getAttribute('aria-pressed'); await __t('costa'); return r;`), 'true');
  });
  const wahl = v => `{ const e = $('[data-w=time]'); e.value = '${v}'; e.dispatchEvent(new Event('change')); }`, fertig = `await bis(() => $('#load').hidden, 60000); await W(300);`, faehrt = nacht => `{ const m = await import('./js/themes.js'); await bis(() => $('#load').hidden && document.body.classList.contains('play') && !!m.TH.night === ${nacht}, 60000); }`, NACHT = `!!(await import('./js/themes.js')).TH.night`;
  await test('Wetter ändern und sofort starten', async () => assert.deepEqual(await js(`${wahl('nacht')} $('#menu [data-a=race]').click(); ${faehrt(true)} const r = [__g.mode, document.body.classList.contains('play'), ${NACHT}]; __g.count = 0; __g.auto = true; for (let i = 0; i < 200; i++) __g.update(1 / 60); __g.auto = false; return [...r, __g.p.v > 20];`), ['race', true, true, true]));
  await test('Karte schon geladen, Datei weg: Wetter ändern und starten geht trotzdem', async () => {
    await js(`await __t('fuerth');`); sperre = 'hickengrund.js'; await js(`await __t('hicken');`); sperre = 'fuerth.js'; // nach einem Fehlversuch holt karte() unter neuer Nummer
    const r = await js(`const vorher = ${NACHT}; ${wahl('morgen')} $('#menu [data-a=race]').click(); ${faehrt(false)} return [vorher, document.body.classList.contains('play'), ${NACHT}];`); sperre = ''; await js(`__g.setup('menu'); await __t('costa');`); /* vor der Prüfung, sonst scheitern die nächsten mit */ assert.deepEqual(r, [true, true, false]);
  });
  await test('Altes Ergebnis stört das neue Rennen nicht', async () => assert.deepEqual(await js(`const taste = () => dispatchEvent(new KeyboardEvent('keydown', { code: 'Escape' })); __start('race'); __g.count = 0; __g.finish(); taste(); const b = $('#pause [data-a=again]'); b.click(); await W(600); b.click(); await W(1800); return [$('#res').hidden, __g.over];`), [true, false]));
  await test('Pause direkt nach dem Ziel verschluckt das Ergebnis nicht', async () => assert.equal(await js(`__start('race'); __g.finish(); dispatchEvent(new KeyboardEvent('keydown', { code: 'Escape' })); $('#pause [data-a=resume]').click(); await ergebnis(); return $('#res').hidden;`), false));
  await test('Musik schweigt, wenn der Tab beim Ergebnis verdeckt ist', async () => assert.deepEqual(await js(`const zu = v => { Object.defineProperty(document, 'hidden', { configurable: true, get: () => v }); document.dispatchEvent(new Event('visibilitychange')); }, L = []; __s.pause(false); await W(100); L.push(__s.el.paused); zu(true); L.push(__s.el.paused); zu(false); await W(100); L.push(__s.el.paused); $('#res [data-a=menu]').click(); return [...L, __s.el.paused];`), [false, true, false, true]));
  await test('Gehaltene Leertaste im Ziel drückt nicht „Nochmal“', async () => {
    const taste = (type, autoRepeat = false) => cmd('Input.dispatchKeyEvent', { type, autoRepeat, code: 'Space', key: ' ', windowsVirtualKeyCode: 32, ...(type === 'keyDown' ? { text: ' ' } : {}) });
    await js(`__start('race'); __g.count = 0;`); await taste('keyDown'); await js(`__g.finish();`); for (let k = 0; k < 100 && await js(`return $('#res').hidden;`); k++) { await taste('keyDown', true); await warte(30); }
    assert.equal(await js(`return document.activeElement.dataset.a;`), 'again'); for (let k = 0; k < 3; k++) await taste('keyDown', true); await taste('keyUp'); await warte(200); assert.deepEqual(await js(`return [$('#res').hidden, __g.over];`), [false, true]);
  });
  await test('Einstellungen kurz vor dem Ergebnis geöffnet: Motor bleibt hörbar', async () => assert.deepEqual(await js(`__start('race'); __g.finish(); $('#gear').click(); const auf = !$('#opt').hidden; await ergebnis(); const da = !$('#res').hidden; $('#res [data-a=again]').click(); const still = __s.still; __g.setup('menu'); return [auf, da, still];`), [true, true, false]));
  await test('Endlos: Kilometer als Rekord mit Marke an der Straße, Etappen, keine Polizei', async () => {
    const r = await js(`const D = __g.diff, k = 'er_weit_costa_' + D, b = 'er_best_costa_endlos_' + D, alt = [k, b].map(x => localStorage.getItem(x)), say = __g.say, G = []; localStorage.setItem(k, 2500); localStorage.setItem(b, 90000); __start('endlos'); __g.count = 0; __g.say = function (t, ...a) { G.push(t); return say.call(this, t, ...a); };
      const { LEN } = await import('./js/track.js'), fahr = (m, n) => { Object.assign(__g.p, { prog: m, s: m % LEN, v: 40, d: 1.9, inv: 9 }); while (__g.nextGate() < m) __g.gi++; __g.clock = 60; for (let i = 0; i < n; i++) __g.update(1 / 60); return [__g.stufe(), !!__g.marke?.visible, __g.vorbei]; };
      const A = [fahr(500, 2), fahr(2100, 2), fahr(2480, 40)], polizei = __g.cops.some(e => e.active || e.wait < 1); for (const e of __g.cops) e.wait = .01; __g.update(1 / 60); const da = __g.cops.some(e => e.active); __g.p.prog = 2987; __g.finish(); await W(1900); const E = [localStorage.getItem(k), localStorage.getItem(b), !$('#res em').hidden, $('#res .alt').textContent];
      delete __g.say; __g.setup('menu'); [k, b].forEach((x, i) => alt[i] === null ? localStorage.removeItem(x) : localStorage.setItem(x, alt[i])); return [A, G.filter(t => t === 'Neuer Rekord' || t === 'Der Verkehr zieht an'), polizei || da, E];`);
    assert.deepEqual(r, [[[0, false, false], [1, true, false], [1, true, true]], ['Der Verkehr zieht an', 'Neuer Rekord'], false, ['2980', '90000', true, 'Bisher: 2,50 km']]);
  });
  await test('Jagd: jeder Abschuss bringt eine Streife mehr, Abschüsse zählen vor Punkten', async () => {
    const r = await js(`const D = __g.diff, k = 'er_jagd_costa_' + D, alt = localStorage.getItem(k), Z = []; for (const t of [0, 1, 4, 9]) { __start('jagd'); __g.count = 0; __g.tds = t; for (const e of __g.cops) e.wait = 0; __g.update(1 / 60); Z.push(__g.cops.filter(e => e.active).length); }
      const E = []; localStorage.setItem(k, 5090000); for (const [tds, score] of [[4, 99000], [5, 90000], [5, 95000], [6, 100]]) { __start('jagd'); __g.count = 0; __g.tds = tds; __g.score = score; __g.dead = true; __g.finish(); await ergebnis(); E.push([!$('#res em').hidden, localStorage.getItem(k)]); } await bis(() => $('#res .pts b').textContent === '6 Abschüsse'); const T = $('#res .pts b').textContent;
      __g.setup('menu'); alt === null ? localStorage.removeItem(k) : localStorage.setItem(k, alt); return [Z, E, T];`);
    assert.deepEqual(r, [[1, 2, 5, 5], [[false, '5090000'], [false, '5090000'], [true, '5095000'], [true, '6000100']], '6 Abschüsse']);
  });
  await test('SUV lädt noch: Das Rennen wartet darauf', async () => {
    langsam = 'suv.bin'; const wagen = v => `{ const e = $('[data-c]'); e.value = '${v}'; e.dispatchEvent(new Event('change')); }`, r = await js(`dispatchEvent(new KeyboardEvent('keydown', { code: 'Escape' })); $('#pause [data-a=menu]').click(); await W(600); $('#pause [data-a=menu]').click(); await W(300); ${wagen('suv')} $('#menu [data-a=race]').click(); await W(500); const faehrt = () => document.body.classList.contains('play'), frueh = faehrt(); for (let k = 0; k < 100 && !faehrt(); k++) await W(50); return [frueh, faehrt(), $('#load').hidden, __g.p.f.top];`); langsam = '';
    assert.deepEqual(r, [false, true, true, .935]); await js(`${wagen('sport')} await W(100); __g.setup('menu');`);
  });
  await test('Achtzylinder: wählbar, Driften lädt den Turbo doppelt, nur lenken gewinnt nicht', async () => {
    const r = await js(`const e = $('[data-c]'), A = []; for (const v of ['sport', 'acht']) { e.value = v; e.dispatchEvent(new Event('change')); await bis(() => __g.p.g.userData === __g.garage[v]); __g.setup('race'); __g.count = 0; __g.nCars = () => 0; for (const q of [...__g.traffic, ...__g.rivals]) q.active = false;
        const p = __g.p; Object.assign(p, { s: 400, prog: 400, d: 1.9, v: 60, boost: 0, inv: 0 }); for (let n = 0; n < 100; n++) { p.d = 1.9; p.v = 60; Object.assign(__g.inp, { st: n < 70 ? .6 : 0, brake: n < 70, boost: false }); __g.update(1 / 60); } Object.assign(__g.inp, { st: 0, brake: false }); A.push(p.boost, p.drift); }
      const balken = $('#werte').textContent; __g.diff = 'leicht'; __g.auto = true; const alt = __g.ui.finish; let ende; __g.ui.finish = r => { ende = r; }; delete __g.nCars; __g.bot = function () { return { ...Object.getPrototypeOf(this).bot.call(this), boost: false, brake: false }; }; __g.setup('race'); __g.count = 0; for (let n = 0; n < 24000 && !ende; n++) __g.update(1 / 60); delete __g.bot; __g.auto = false; __g.ui.finish = alt; __g.setup('menu'); e.value = 'sport'; e.dispatchEvent(new Event('change')); await bis(() => __g.p.f.top === 1); return [...A, balken, ende];`);
    assert.ok(r[0] > .1 && r[1] === 0 && r[3] === 0 && Math.abs(r[2] / r[0] - 2) < .15, 'Turbo nach dem Drift: ' + r.slice(0, 4)); assert.match(r[4], /Driften lädt/); assert.ok(r[5].timeout || r[5].dead || r[5].rank > 1, 'nur gelenkt und gewonnen: ' + JSON.stringify(r[5]));
  });
  await test('Kleinwagen: wählbar, knappes Überholen lädt mehr Turbo, nur lenken gewinnt nicht', async () => {
    const r = await js(`const e = $('[data-c]'), A = []; for (const v of ['sport', 'klein']) { e.value = v; e.dispatchEvent(new Event('change')); await bis(() => __g.p.g.userData === __g.garage[v]); __g.setup('race'); __g.count = 0; __g.nCars = () => 0; for (const q of [...__g.traffic, ...__g.rivals]) q.active = false;
        const p = __g.p, q = __g.traffic[0]; Object.assign(p, { s: 400, prog: 400, d: 1.9, v: 60, boost: 0, inv: 0 }); Object.assign(q, { active: true, s: 406, d: -.7, v: 25, v0: 25, dir: 1, st: 'drive', vd: 0, last: 6, lastHit: -9 }); for (let n = 0; n < 30; n++) { p.d = 1.9; p.v = 60; q.d = -.7; __g.update(1 / 60); } A.push(p.boost); }
      const balken = $('#werte').textContent; __g.diff = 'leicht'; __g.auto = true; const alt = __g.ui.finish; let ende; __g.ui.finish = r => { ende = r; }; delete __g.nCars; __g.bot = function () { return { ...Object.getPrototypeOf(this).bot.call(this), boost: false, brake: false }; }; __g.setup('race'); __g.count = 0; for (let n = 0; n < 24000 && !ende; n++) __g.update(1 / 60); delete __g.bot; __g.auto = false; __g.ui.finish = alt; __g.setup('menu'); e.value = 'sport'; e.dispatchEvent(new Event('change')); await bis(() => __g.p.f.top === 1); return [...A, balken, ende];`);
    assert.ok(r[0] > .05 && r[1] > r[0] * 1.5, 'Turbo nach knappem Überholen: ' + r.slice(0, 2)); assert.match(r[2], /Knappes Überholen/); assert.ok(r[3].timeout || r[3].dead || r[3].rank > 1, 'nur gelenkt und gewonnen: ' + JSON.stringify(r[3]));
  });
  await test('Zwei Änderungen kurz nacheinander: die letzte gilt', async () => assert.deepEqual(await js(`${wahl('tag')} await W(450); ${wahl('nacht')} ${fertig} return [$('[data-w=time]').value, ${NACHT}];`), ['nacht', true]));
  await test('Zweiter Finger nimmt das Lenkrad nicht weg', async () => assert.equal(await js(`const P = (t, id, x) => $('#c').dispatchEvent(new PointerEvent(t, { pointerId: id, clientX: x, clientY: 400, bubbles: true })); __start('race'); __g.count = 0; P('pointerdown', 1, 300); P('pointermove', 1, 360); P('pointerdown', 2, 700); P('pointerup', 2, 700); __f(1 / 60); const st = __g.inp.st; P('pointerup', 1, 360); return st;`), 1));
  await test('Grafikkarte kurz weg: danach stimmt die Helligkeit', async () => {
    const hell = `(() => { const c = $('#c'), g = c.getContext('webgl2'), p = new Uint8Array(4); let s = 0; for (let i = 0; i < 40; i++) __f(1 / 60); for (let i = 0; i < 60; i++) { g.readPixels((i % 10 + .5) * c.width / 10 | 0, ((i / 10 | 0) + .5) * c.height / 6 | 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, p); s += p[0] + p[1] + p[2]; } return s / 180; })()`;
    const [a, b, art] = await js(`await __o({ time: 'tag' }, 'costa'); __g.setup('menu'); const a = ${hell}, x = $('#c').getContext('webgl2').getExtension('WEBGL_lose_context'); x.loseContext(); await W(500); x.restoreContext(); await W(500); ${fertig} return [a, ${hell}, $('#menu').hidden];`); assert.ok(a > 20 && Math.abs(a - b) < a * .15, `vorher ${a.toFixed()}, nachher ${b.toFixed()}`); assert.equal(art, false);
  });
  await test('Keine Fehler in der Seite', async () => assert.deepEqual(s.fehler, []));
}
await test('Offline-Speicher: volles Gerät lädt trotzdem', async () => {
  const H = {}, c = { match: async () => undefined, put: async () => { throw new DOMException('voll', 'QuotaExceededError'); } }, self = { addEventListener: (n, f) => H[n] = f }; new Function('self', 'caches', 'fetch', 'location', readFileSync(WEB + 'sw.js', 'utf8'))(self, { open: async () => c }, async () => new Response('x'), { origin: 'https://x' });
  for (const u of ['js/main.js', 'tex/a.jpg']) { let p; H.fetch({ request: { url: 'https://x/' + u, method: 'GET', mode: 'cors', headers: new Headers() }, respondWith: q => p = q, waitUntil() {} }); assert.equal((await p).status, 200); }
});
await test('Bildautomatik: 50 und 30 Hz bleiben scharf, eine langsame Grafikkarte wird entlastet', async () => {
  const code = readFileSync(WEB + 'js/main.js', 'utf8').match(/let ft = \[\].*/)[0], lauf = bild => new Function('bild', `let scale = 1.5, tier = 0; const Q = new Map(), O = { gfx: 'auto' }, document = {}, touch = false, maxScale = 1.5, size = () => {}, quality = k => { tier = k; }; ${code} for (let n = 0; n < 3000; n++) adapt(bild(scale, tier)); return [scale, tier];`)(bild);
  for (const ms of [16.7, 20, 33.3]) assert.deepEqual(lauf(() => ms), [1.5, 0], ms + ' ms je Bild');
  for (const last of [30, 60]) { const stufen = (s, t) => Math.ceil(last * (s / 1.5) ** 2 * (1 - t * .15) / 16.7) * 16.7, [s, t] = lauf(stufen); assert.ok(stufen(s, t) < stufen(1.5, 0), last + ' ms Rechenzeit: ' + [s, t]); } // Bilder erscheinen nur zum nächsten Takt des Bildschirms
});
const { THEMES, JOKES } = await import('../web3d/js/themes.js'), { L, tr, missing } = await import('../web3d/js/i18n.js'), { verlauf } = await import('../web3d/js/track.js'), alle = Object.keys(THEMES);
await test('Sprücheschilder: jeder Spruch ist übersetzt und passt aufs Schild', () => {
  L.lang = 'en'; for (const s of new Set([...JOKES, ...Object.values(THEMES).map(t => t.spruch).filter(Boolean)])) { const en = tr(s); assert.ok(!missing.has(s), 'keine Übersetzung: ' + s); for (const u of [s, en]) { const z = u.split('\n'); assert.ok(z.length <= 3 && z.every(l => l.length <= 20), 'zu lang: ' + u); } }
});
await test('Routen: Die Bestenliste kennt jede, kein Stück Straße liegt zu nah am nächsten', () => {
  const dienst = readFileSync(WEB + '../bestenliste/src/index.js', 'utf8').match(/SZENEN = \[.*?\]/)[0];
  for (const k of alle) { assert.ok(dienst.includes(`'${k}'`), k + ' fehlt im Dienst'); if (!THEMES[k].weg) continue; const P = verlauf(THEMES[k]), N = P.length; for (let i = 0; i < N; i += 3) for (let j = i + 1; j < N; j += 3) { const d = Math.hypot(P[i][0] - P[j][0], P[i][2] - P[j][2]), w = Math.min(j - i, N - j + i) * 4; assert.ok(d > 78 || w < 1.7 * d + 20, `${k}: ${d.toFixed()} m Abstand bei ${(i / N).toFixed(3)} und ${(j / N).toFixed(3)}`); } }
});
const ids = process.argv.slice(2); for (const i of ids) if (!alle.includes(i)) throw Error('unbekannte Strecke ' + i);
async function detroit() {
  let s = await seite('detroit2');
  await test('Schraubenschlüssel: der Container trifft nur eine Hälfte, oben in der Steilkurve lädt der Turbo', async () => {
    const [drin, weg, oben, unten] = await s.js(fahrt + `const { imWeg } = await import('./js/detroitspiel.js'), f = TH.kran[0] - 160 / LEN, q = TH.steil[0] + .06, zu = () => imWeg(__g.p.s, 5.7) ? 1 : -1; return [fahr(f, 60, () => 5.7 * zu(), 200), fahr(f, 60, () => -5.7 * zu(), 200), fahr(q, 60, () => 5.6, 240), fahr(q, 60, () => 1.9, 240)];`);
    assert.equal(drin[1], 'Container'); assert.equal(weg[1], '', 'trifft auch die freie Seite'); assert.equal(weg[2], 'Unterm Haken durch!'); assert.ok(oben[3] > unten[3] + .3, 'Turbo ' + oben[3] + ' statt ' + unten[3]); assert.deepEqual(s.fehler.splice(0), []);
  });
  await test('Regen: im Schiff bleibt es trocken, davor nicht', async () => {
    const [innen, vor, weit] = await s.js(`await __o({ sky: 'regen' }, 'detroit2'); const { LEN } = await import('./js/track.js'), { TH } = await import('./js/themes.js'), { U } = await import('./js/light.js'), [a, b] = TH.schiff; __g.setup('race'); return [(a + b) / 2, a, a - 80 / LEN].map(f => { __g.p.s = f * LEN; __g.first = true; __f(1 / 60); return U.uDach.value.toArray().slice(2); });`);
    assert.deepEqual(innen, [-99, 99]); assert.ok(vor[0] > 0 && vor[0] < 15 && vor[1] === 99, 'vor dem Tor: ' + vor); assert.deepEqual(weit, [0, 0]); assert.deepEqual(s.fehler.splice(0), []);
  });
  await test('Schneefall: in Galerie und Tunnel fällt nichts und die Straße haftet voll, gebremst wird überall gleich', async () => {
    const r = await s.js(`await __o({ land: 'winter', sky: 'schnee' }, 'alpen'); const { LEN } = await import('./js/track.js'), { U } = await import('./js/light.js'), { TH } = await import('./js/themes.js'), mitte = ([a, b]) => (a + b) / 2, bremse = f => { __g.setup('race'); __g.count = 0; Object.assign(__g.p, { s: f * LEN, d: 1.9, v: 50 }); __g.update(1 / 60); const v = __g.p.v; __g.inp.brake = true; __g.update(1 / 60); __g.inp.brake = false; const h = __g.grip; __g.first = true; __f(1 / 60); return [h, v - __g.p.v, ...U.uDach.value.toArray().slice(2)]; }; return [mitte(TH.gallery[0]), mitte(TH.tunnels[0]), TH.gallery[0][0] - 60 / LEN].map(bremse);`);
    const [galerie, tunnel, draussen] = r; assert.equal(galerie[0], 1); assert.equal(tunnel[0], 1); assert.ok(Math.abs(draussen[0] - .76) < 1e-6, 'draußen: ' + r); assert.ok(Math.abs(galerie[1] - draussen[1]) < .15, 'bremst unterschiedlich: ' + JSON.stringify(r)); assert.deepEqual([galerie, tunnel, draussen].map(o => o.slice(2)), [[-99, 99], [-99, 99], [0, 0]]); assert.deepEqual(s.fehler.splice(0), []);
  });
  s = await seite('detroit3');
  await test('Zahnrad: Fließband schiebt rechts und bremst links, die Abrissbirne trifft nur ihre Hälfte', async () => {
    const [mit, gegen, zu, frei] = await s.js(fahrt + `const f = TH.fabrik[0][0] + 5 / LEN, [b, h] = TH.birne[0], R = d => Array.from({ length: 8 }, (_, k) => fahr(b - (90 + k * 30) / LEN, 60, () => h * d, 130 + k * 30)); return [fahr(f, 40, () => 5, 180)[5], fahr(f, 40, () => -5, 180)[5], R(5.6), R(-1.9)];`);
    assert.ok(mit - gegen > 35 && mit - gegen < 48, 'Band: ' + mit + ' und ' + gegen); assert.ok(zu.some(r => r[1] === 'Abrissbirne'), 'trifft nie'); assert.ok(frei.every(r => !r[1] && r[2] === 'Birne verfehlt!'), 'trifft auch die freie Seite: ' + JSON.stringify(frei)); assert.deepEqual(s.fehler.splice(0), []);
  });
}
{ const L = ids.length ? ids : alle, gruppen = [0, 1, 2].map(k => L.filter((_, i) => i % 3 === k)).filter(g => g.length), lauf = p => p.catch(e => { process.exitCode = 1; console.log('ABBRUCH ' + e.message); }); /* die übrigen laufen weiter */ await Promise.all([lauf(menue().then(() => L.includes('ebbe') && watt()).then(() => L.includes('hicken2') && dorf()).then(() => L.includes('urwald2') && dschungel()).then(() => L.includes('savanne2') && savanne()).then(() => L.includes('detroit2') && detroit())), ...gruppen.map(g => lauf(strecken(g)))]); }
await Promise.all(offen.map(async ([c, prof, zu]) => { const weg = new Promise(r => c.on('exit', r)); zu ? zu() : c.kill(); /* hart beendet hält Chrome sein Profil noch minutenlang fest */ await Promise.race([weg, warte(15000)]); await warte(300); try { rmSync(prof, { recursive: true, force: true, maxRetries: 8, retryDelay: 250 }); } catch { console.log('Profil bleibt bis zum nächsten Lauf liegen: ' + prof); } }));
server.close(); console.log(gut + ' Prüfungen bestanden'); process.exit();
