// Bestenliste für den Einhand-Racer: Cloudflare Worker mit D1-Datenbank.
// GET  /liste?b=costa.race.leicht   die besten zehn
// POST /start   { b }               Startmarke, beweist später, dass der Lauf wirklich so lange gedauert hat
// POST /eintrag { m, id, name, punkte, zeit, auto, v }
// POST /loeschen { id }             alle Einträge eines Spielers
// Die Anfragen kommen als text/plain, das spart dem Browser die Vorabfrage.
// costa2 bis schnee2 gibt es im Spiel nicht mehr, ihre Einträge bleiben erhalten
const SZENEN = ['costa', 'costa2', 'costa3', 'costa4', 'staub', 'staub2', 'staub3', 'staub4', 'wald', 'wald2', 'wald3', 'wald4', 'wein', 'wein2', 'wein3', 'wein4', 'alpen', 'alpen2', 'alpen3', 'alpen4', 'schnee', 'schnee2', 'schnee3', 'schnee4', 'stadt2', 'stadt3', 'garten2', 'garten3', 'urwald', 'urwald2', 'urwald3', 'ebbe', 'ebbe2', 'ebbe3', 'savanne', 'savanne2', 'savanne3', 'stadt', 'detroit', 'detroit2', 'detroit3', 'fuerth', 'hicken', 'hicken2', 'garten'], ARTEN = ['race', 'jagd', 'endlos', 'weit', 'fang'], STUFEN = { leicht: .7, normal: 1, schwer: 1.5 }, AUTOS = ['sport', 'suv', 'klein', 'acht', 'strom', 'pick'];
const ZEIGEN = 10, BEHALTEN = 100, ALT = 6 * 3600e3, LUFT = 5;
// Mehr ist nicht glaubhaft: Grundbetrag für einzelne Glückstreffer (Salto mit voller Serie) und Punkte je Sekunde, mal Schwierigkeit
const SOCKEL = 120000, JE_SEKUNDE = 2500;
// „weit“ ist Endlos ab Spielversion 216: punkte sind Meter, schneller als 110 m/s fährt kein Auto. „endlos“ sind die Punkte von früher
// „fang“ ist die Jagd ab 217: Abschüsse mal 1.000.000 plus Punkte. Fünf Streifen, jede fehlt nach einem Abschuss gut 6 Sekunden. „jagd“ sind die Punkte von früher
const glaubhaft = (brett, p, zeit) => { const [, art, stufe] = brett.split('.'), punkte = (SOCKEL + JE_SEKUNDE * zeit) * STUFEN[stufe]; return art === 'weit' ? p <= 500 + 110 * zeit : art === 'fang' ? Math.floor(p / 1e6) <= 5 + zeit && p % 1e6 <= 2 * punkte : p <= punkte; };
// Grobes und Verbotenes, geprüft ohne Leerzeichen und mit zurückübersetzten Ziffern
const SPERRE = /fuck|fick|fotz|^hure|nutte|wichs|arschl|schlamp|^cunt|bitch|whore|nigger|nigga|^neger|kanak|faggot|schwuchtel|retard|spast|hitler|^nazi|nazi$|siegheil|heilh|rapist|vergewalt|porn|kinderf/;

class Fehler extends Error { constructor(status, grund) { super(grund); this.status = status; } }
const enc = new TextEncoder(), hex = b => [...new Uint8Array(b)].map(v => v.toString(16).padStart(2, '0')).join('');
const brettOk = b => { const t = typeof b === 'string' ? b.split('.') : []; return t.length === 3 && SZENEN.includes(t[0]) && ARTEN.includes(t[1]) && Object.hasOwn(STUFEN, t[2]); };

async function schluessel(env) { if (!env.GEHEIM || env.GEHEIM.length < 16) throw new Error('GEHEIM fehlt'); return crypto.subtle.importKey('raw', enc.encode(env.GEHEIM), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign', 'verify']); }
async function marke(env, brett, jetzt) { const t = brett + '~' + jetzt.toString(36) + '~' + hex(crypto.getRandomValues(new Uint8Array(12))); return t + '~' + hex(await crypto.subtle.sign('HMAC', await schluessel(env), enc.encode(t))); }
async function lies(env, m) {
  const f = typeof m === 'string' && m.length < 200 ? m.split('~') : []; if (f.length !== 4 || !/^[0-9a-f]{64}$/.test(f[3])) throw new Fehler(400, 'marke');
  const sig = Uint8Array.from(f[3].match(/../g), h => parseInt(h, 16)); if (!await crypto.subtle.verify('HMAC', await schluessel(env), sig, enc.encode(f.slice(0, 3).join('~')))) throw new Fehler(403, 'marke');
  return { brett: f[0], start: parseInt(f[1], 36), lauf: f[2] };
}
async function spieler(id) { if (typeof id !== 'string' || !/^[0-9a-f]{32}$/.test(id)) throw new Fehler(400, 'id'); return hex(await crypto.subtle.digest('SHA-256', enc.encode(id))); }
export function pruefName(n) {
  if (typeof n !== 'string') throw new Fehler(400, 'name'); n = n.normalize('NFKC').replace(/\s+/g, ' ').trim();
  const laenge = [...n].length; if (laenge < 2 || laenge > 14 || !/^[\p{L}\p{M}\p{N} _\-!]+$/u.test(n) || !/[\p{L}\p{N}]/u.test(n) || /\p{M}{3}/u.test(n)) throw new Fehler(400, 'name');
  const k = n.toLowerCase().replace(/[013457!]/g, z => ({ 0: 'o', 1: 'i', 3: 'e', 4: 'a', 5: 's', 7: 't', '!': 'i' })[z]).normalize('NFD').replace(/[^\p{L}]/gu, ''); if (SPERRE.test(k)) throw new Fehler(400, 'wort');
  return n;
}
const reihe = r => ({ name: r.name, punkte: r.punkte, auto: r.auto });
async function beste(env, brett, n) { return (await env.DB.prepare('SELECT nr, spieler, name, punkte, auto FROM eintrag WHERE brett = ? ORDER BY punkte DESC, nr LIMIT ?').bind(brett, n).all()).results; }

async function eintragen(env, d, jetzt) {
  const { brett, start, lauf } = await lies(env, d.m), wer = await spieler(d.id), name = pruefName(d.name);
  if (!brettOk(brett) || !AUTOS.includes(d.auto) || !Number.isInteger(d.v) || d.v < 1 || d.v > 1e6) throw new Fehler(400, 'angaben');
  if (!Number.isInteger(d.punkte) || d.punkte < 10 || d.punkte % 10 || !Number.isFinite(d.zeit) || d.zeit < 5) throw new Fehler(400, 'angaben');
  if (jetzt - start > ALT) throw new Fehler(403, 'alt');
  if (d.zeit > (jetzt - start) / 1000 + LUFT || !glaubhaft(brett, d.punkte, d.zeit)) throw new Fehler(403, 'unglaubhaft');
  const zeile = [brett, wer, name, d.punkte, Math.round(d.zeit), d.auto, d.v, lauf, new Date(jetzt).toISOString().slice(0, 10)];
  const fremd = await env.DB.prepare('SELECT 1 FROM eintrag WHERE lauf = ? AND spieler <> ?').bind(lauf, wer).first(); if (fremd) throw new Fehler(409, 'lauf');
  await env.DB.batch([
    // Je Auto ein Eintrag. Der alte weicht nur einem besseren und nur, wenn der neue Lauf noch nicht gezählt wurde
    env.DB.prepare('DELETE FROM eintrag WHERE spieler = ? AND brett = ? AND auto = ? AND punkte < ? AND NOT EXISTS (SELECT 1 FROM eintrag WHERE lauf = ?)').bind(wer, brett, d.auto, d.punkte, lauf),
    env.DB.prepare('INSERT OR IGNORE INTO eintrag (brett, spieler, name, punkte, zeit, auto, fassung, lauf, tag) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)').bind(...zeile),
    env.DB.prepare('UPDATE eintrag SET name = ? WHERE spieler = ? AND name <> ?').bind(name, wer, name),
    env.DB.prepare('DELETE FROM eintrag WHERE brett = ? AND nr NOT IN (SELECT nr FROM eintrag WHERE brett = ? ORDER BY punkte DESC, nr LIMIT ?)').bind(brett, brett, BEHALTEN),
  ]);
  const alle = await beste(env, brett, BEHALTEN), i = alle.findIndex(r => r.spieler === wer && r.auto === d.auto);
  return { name, rang: i + 1, punkte: i < 0 ? 0 : alle[i].punkte, liste: alle.slice(0, ZEIGEN).map(reihe) };
}

async function antwort(q, env) {
  const u = new URL(q.url), weg = q.method + ' ' + u.pathname, ip = q.headers.get('cf-connecting-ip') || '-';
  const bremse = weg === 'GET /liste' ? env.LESEN : env.SCHREIBEN; if (bremse && !(await bremse.limit({ key: ip })).success) throw new Fehler(429, 'langsam');
  if (weg === 'GET /liste') { const b = u.searchParams.get('b'); if (!brettOk(b)) throw new Fehler(400, 'brett'); return { liste: (await beste(env, b, ZEIGEN)).map(reihe) }; }
  if (q.method !== 'POST') throw new Fehler(404, 'weg');
  if (!erlaubt(q, env)) throw new Fehler(403, 'seite');
  if (+(q.headers.get('content-length') || 0) > 2000) throw new Fehler(413, 'lang');
  const text = await q.text(); if (text.length > 2000) throw new Fehler(413, 'lang'); let d; try { d = JSON.parse(text); } catch { } if (!d || typeof d !== 'object') throw new Fehler(400, 'json');
  if (weg === 'POST /start') { if (!brettOk(d.b)) throw new Fehler(400, 'brett'); return { m: await marke(env, d.b, Date.now()) }; }
  if (weg === 'POST /eintrag') return eintragen(env, d, Date.now());
  if (weg === 'POST /loeschen') return { weg: (await env.DB.prepare('DELETE FROM eintrag WHERE spieler = ?').bind(await spieler(d.id)).run()).meta.changes > 0 };
  throw new Fehler(404, 'weg');
}
const erlaubt = (q, env) => { const o = q.headers.get('origin'); return !!o && (env.ERLAUBT || '').split(',').map(s => s.trim()).includes(o); };

export default {
  async fetch(q, env) {
    const kopf = { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', Vary: 'Origin' }; if (erlaubt(q, env)) kopf['Access-Control-Allow-Origin'] = q.headers.get('origin');
    try { return new Response(JSON.stringify(await antwort(q, env)), { headers: kopf }); }
    catch (e) { const s = e instanceof Fehler ? e.status : 500; if (s === 500) console.error(e); return new Response(JSON.stringify({ fehler: s === 500 ? 'dienst' : e.message }), { status: s, headers: kopf }); }
  },
};
