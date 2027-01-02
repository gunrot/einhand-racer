// Zentrale Bestenliste. Den Dienst dazu enthält ../../bestenliste. Ist DIENST leer, gibt es im Spiel keine Bestenliste.
import { L, tr, km, fang, punkteVon } from './i18n.js'; import { THEMES, ORDER, routen } from './themes.js'; import { VERSION } from './version.js';
const DIENST = 'https://einhand-racer-bestenliste.gunrot.workers.dev', LOKAL = /^(localhost|127\.0\.0\.1)$/.test(location.hostname);
const ORT = (LOKAL && new URLSearchParams(location.search).get('liste')) || DIENST; // ?liste=http://127.0.0.1:8787 nur beim Entwickeln
export const GIBTS = !!ORT;
const ARTEN = { race: 'Rennen', fang: 'Jagd', weit: 'Endlos' }, STUFEN = { leicht: 'Leicht', normal: 'Normal', schwer: 'Schwer' }, AUTOS = { sport: 'Sportwagen', suv: 'SUV', klein: 'Kleinwagen', acht: 'Achtzylinder', strom: 'Stromer', pick: 'Pick-up' };
// Endlos zählt seit Version 216 Meter, Jagd seit 217 Abschüsse (jagdWert() in i18n.js). Die alten Punkte liegen beim Dienst unter „endlos“ und „jagd“
const brettArt = a => ({ endlos: 'weit', jagd: 'fang' })[a] || a, inKm = b => b.includes('.weit.'), inFang = b => b.includes('.fang.');
const GRUND = { name: 'Bitte 2 bis 14 Buchstaben oder Ziffern.', wort: 'Dieser Name geht leider nicht.', langsam: 'Zu viele Anfragen. Bitte kurz warten.' };

async function frage(weg, d) { // Fehler tragen den Grund des Dienstes, ohne Netz „netz“
  const a = new AbortController(), t = setTimeout(() => a.abort(), 8000);
  try { const r = await fetch(ORT + weg, { signal: a.signal, credentials: 'omit', referrerPolicy: 'no-referrer', ...(d && { method: 'POST', body: JSON.stringify(d), headers: { 'Content-Type': 'text/plain' } }) }), j = await r.json(); if (!r.ok) throw new Error(j.fehler || 'dienst'); return j; }
  catch (e) { throw e instanceof TypeError || e instanceof SyntaxError || e.name === 'AbortError' ? new Error('netz') : e; } finally { clearTimeout(t); }
}
const el = (n, k, t) => { const e = document.createElement(n); if (k) e.className = k; if (t !== undefined) e.textContent = t; return e; };

// store: Speicher im Browser, form(): Umriss einer Strecke als SVG, an(): Bestenliste eingeschaltet, fair(): Verkehr und Zeit unverändert
export function bestenliste({ store, form, an, fair }) {
  const $ = s => document.querySelector(s); let lauf = null, nr = 0, wahl = null;
  const eigen = (b, auto) => +store.get('ol_' + b + '.' + auto) || 0, frueher = b => +store.get('ol_' + b) || 0; // je Auto; bis Version 157 stand das Auto nicht dabei
  // Eintrag aus der Zeit davor in der Liste wiederfinden und dem Auto zuordnen, sonst wirkt ein schlechterer Lauf wie ein besserer
  function ordne(b, liste) { const p = frueher(b), r = p && liste.find(r => r.punkte === p && r.name === store.get('name')); if (!r) return; if (p > eigen(b, r.auto)) store.set('ol_' + b + '.' + r.auto, p); store.weg(k => k === 'ol_' + b); }
  const zahl = (b, p) => inKm(b) ? km(p) : inFang(b) ? Math.floor(p / 1e6) + ' · ' + (p % 1e6).toLocaleString(L.loc) : p.toLocaleString(L.loc), mitPunkten = (t, p, b) => tr(t) + ' ' + (inFang(b) ? fang(p) + ', ' + punkteVon(p) : zahl(b, p) + (inKm(b) ? '' : ' ' + tr('Punkte'))) + '.', BLEIBT = 'Nicht besser als dein Eintrag mit diesem Auto. Er bleibt:', BESSER = 'Besser als dein Eintrag mit diesem Auto, bisher';
  // Plätze zeichnen. Ohne Liste stehen Platzhalter da, damit nichts verrutscht, wenn die Antwort kommt
  function zeichne(o, liste, brett) {
    const name = store.get('name'), mein = r => r.name === name && [eigen(brett, r.auto), frueher(brett)].includes(r.punkte); o.replaceChildren(...Array.from({ length: 10 }, (_, i) => { const r = liste?.[i], z = el('li', r && mein(r) ? 'ich' : ''); z.append(el('i', '', i + 1 + '.'), el('b', '', r ? r.name : '–'), el('small', '', r ? tr(AUTOS[r.auto] || '') : ''), el('span', '', r ? zahl(brett, r.punkte) : '')); return z; }));
  }
  const sag = (e, t) => { e.textContent = t ? tr(t) : ''; };
  // Ohne Verbindung statt leerer Plätze ein Knopf zum Wiederholen
  const da = (o, ok) => { $(o + ' ol').hidden = !ok; $(o + ' [data-a=blneu]').hidden = ok; };
  return {
    // Rennen beginnt: Startmarke holen, sie enthält nur Szene, Spielart und Schwierigkeit
    beginn(szene, art, stufe) { nr++; lauf = null; if (!GIBTS || !an()) return; const l = lauf = { brett: [szene, brettArt(art), stufe].join('.'), fair: fair(), m: null }; l.warten = frage('/start', { b: l.brett }).then(j => { l.m = j.m; }, () => {}); },
    geaendert() { if (lauf && !fair()) lauf.fair = false; },
    raus: () => !!lauf && !lauf.fair,
    // Ergebnisbild: Liste und, wenn es sich lohnt, das Feld für den Namen
    async ergebnis(r, auto) {
      const o = $('#rl'), l = lauf, n = nr; o.hidden = !l; if (!l) return; const f = $('#ein'), h = $('#rl p'), ol = $('#rl ol'); f.hidden = true; sag(h, ''); da('#rl', true); zeichne(ol, null, l.brett); l.r = { punkte: r.score, zeit: r.time, auto };
      const [j] = await Promise.all([frage('/liste?b=' + l.brett).catch(() => null), l.warten]); if (n !== nr) return; if (j) { ordne(l.brett, j.liste); zeichne(ol, j.liste, l.brett); } const alt = eigen(l.brett, auto);
      if (!j) { da('#rl', false); sag(h, 'Die Bestenliste ist gerade nicht erreichbar.'); } else if (!l.m) sag(h, 'Beim Start fehlte die Verbindung zur Bestenliste. Dieser Lauf lässt sich nicht eintragen.'); else if (!l.fair) sag(h, 'Zählt nicht für die Bestenliste, weil Verkehr oder Zeit in den Einstellungen geändert sind.'); else if (r.score <= alt) h.textContent = mitPunkten(BLEIBT, alt, l.brett);
      else if (r.score >= 10 && r.time >= 5) { f.hidden = false; f.elements.name.placeholder = tr('Spitzname'); f.elements.name.value = store.get('name') || ''; f.elements.los.disabled = false; if (alt) h.textContent = mitPunkten(BESSER, alt, l.brett); else sag(h, inFang(l.brett) ? 'Name, Abschüsse, Punkte und Auto sind für alle sichtbar. Nimm einen Spitznamen.' : inKm(l.brett) ? 'Name, Kilometer und Auto sind für alle sichtbar. Nimm einen Spitznamen.' : 'Name, Punkte und Auto sind für alle sichtbar. Nimm einen Spitznamen.'); }
    },
    nochmal() { const r = lauf?.r; if (r) this.ergebnis({ score: r.punkte, time: r.zeit }, r.auto); },
    async eintragen() {
      const l = lauf, n = nr, f = $('#ein'), h = $('#rl p'), name = f.elements.name.value.trim(); if (!l?.r || !l.m || f.elements.los.disabled) return; f.elements.los.disabled = true;
      let id = store.get('id'); if (!id) { id = [...crypto.getRandomValues(new Uint8Array(16))].map(v => v.toString(16).padStart(2, '0')).join(''); store.set('id', id); }
      try { const j = await frage('/eintrag', { m: l.m, id, name, ...l.r, v: VERSION }); store.set('name', j.name); if (j.rang) store.set('ol_' + l.brett + '.' + l.r.auto, j.punkte); if (n !== nr) return; f.hidden = true; f.elements.name.blur(); zeichne($('#rl ol'), j.liste, l.brett); h.textContent = j.punkte > l.r.punkte ? mitPunkten(BLEIBT, j.punkte, l.brett) : j.rang ? tr('Eingetragen. Dein Platz:') + ' ' + j.rang : tr('Für die besten 100 hat es noch nicht gereicht.'); }
      catch (e) { if (n !== nr) return; f.elements.los.disabled = false; sag(h, GRUND[e.message] || (e.message === 'netz' || e.message === 'dienst' ? 'Hat nicht geklappt. Bitte noch einmal versuchen.' : 'Dieser Lauf wurde nicht angenommen.')); }
    },
    // Seite im Menü
    async zeige(szene, art, stufe) {
      wahl = { szene: szene || wahl.szene, art: art ? brettArt(art) : wahl.art, stufe: stufe || wahl.stufe }; const w = wahl, b = [w.szene, w.art, w.stufe].join('.'), h = $('#bl p'), ol = $('#bl ol'), s = $('#bszene');
      s.replaceChildren(...ORDER.flatMap(routen).map(k => { const t = THEMES[k], e = el('option'); e.innerHTML = form(k); e.append(tr(t.name) + (t.route ? ': ' + tr(t.route) : '')); e.value = k; return e; })); s.value = w.szene;
      for (const [q, M, k] of [['#bart', ARTEN, 'art'], ['#bstufe', STUFEN, 'stufe']]) $(q).replaceChildren(...Object.entries(M).map(([v, t]) => { const e = el('button', '', tr(t)); e.dataset[k === 'art' ? 'ba' : 'bs'] = v; e.setAttribute('aria-pressed', v === w[k]); return e; }));
      const x = $('[data-a=bldel]'); x.hidden = !store.get('id'); x.textContent = tr('Meine Einträge löschen'); da('#bl', true); zeichne(ol, null, b); sag(h, 'Wird geladen …');
      try { const j = await frage('/liste?b=' + b); if (w !== wahl) return; ordne(b, j.liste); zeichne(ol, j.liste, b); sag(h, j.liste.length ? inFang(b) ? 'Links die Abschüsse, rechts die Punkte.' : '' : 'Noch kein Eintrag. Freie Bahn.'); } catch { if (w === wahl) { da('#bl', false); sag(h, 'Die Bestenliste ist gerade nicht erreichbar.'); } }
    },
    // Löscht beim Dienst und vergisst Namen und Schlüssel. Die Rückfrage stellt main.js
    async loeschen() {
      const id = store.get('id'); if (!id) return;
      try { await frage('/loeschen', { id }); store.weg(k => k === 'id' || k === 'name' || k.startsWith('ol_')); await this.zeige(); sag($('#bl p'), 'Deine Einträge sind gelöscht.'); } catch { sag($('#bl p'), 'Hat nicht geklappt. Bitte noch einmal versuchen.'); }
    },
  };
}
