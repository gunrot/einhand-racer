// Hält das Spiel offline bereit, ohne Bauschritt und Dateiliste.
// Programm (html, js): immer zuerst aus dem Netz, damit neue Fassungen sofort gelten; ohne Netz aus dem Speicher.
// Bilder, Musik, Schrift: aus dem Speicher, im Hintergrund aufgefrischt.
const NAME = 'einhand-racer-1', CODE = /(\/|\.html|\.js|\.webmanifest)$/; let offline = false;
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(k => Promise.all(k.filter(n => n.startsWith('einhand-racer-') && n !== NAME).map(n => caches.delete(n)))).then(() => self.clients.claim())));
// Die Seite meldet nach dem ersten Start, was sie geladen hat
self.addEventListener('message', e => { if (Array.isArray(e.data)) e.waitUntil(caches.open(NAME).then(async c => { for (const u of e.data) if (new URL(u, location).origin === location.origin && !await c.match(u)) await load(c, u).catch(() => {}); })); });
async function load(c, url) { const r = await fetch(url, { cache: 'no-cache' }); if (r.ok) await c.put(url, r.clone()).catch(() => {}); /* Gerät voll: nur ohne Kopie, das Spiel lädt trotzdem */ return r; }
const limit = (p, ms) => Promise.race([p, new Promise((_, no) => setTimeout(() => no(new Error('zu langsam')), ms))]);
self.addEventListener('fetch', e => {
  const q = new URL(e.request.url); if (e.request.method !== 'GET' || q.origin !== location.origin) return; const url = q.origin + q.pathname, page = e.request.mode === 'navigate';
  e.respondWith((async () => {
    const c = await caches.open(NAME), hit = await c.match(url); if (page) offline = false;
    if (CODE.test(q.pathname)) {
      // Kam schon die Seite aus dem Speicher, dann auch der Rest: nie zwei Fassungen mischen
      // Nur die Seite selbst hat eine Frist, danach wird gewartet: eine alte Datei neben neuen gäbe eine kaputte Mischung
      if (offline && hit) return hit; try { return await (hit && page ? limit(load(c, url), 5000) : load(c, url)); } catch (x) { if (!hit) throw x; if (page) offline = true; return hit; }
    }
    let r = hit; if (hit) e.waitUntil(load(c, url).catch(() => {})); else r = await load(c, url);
    // Safari holt Musik in Stücken und braucht dafür Teilantworten
    const m = /^bytes=(\d+)-(\d*)$/.exec(e.request.headers.get('range') || ''); if (!m || !r.ok) return r;
    const b = await r.arrayBuffer(), a = +m[1], z = m[2] ? Math.min(+m[2], b.byteLength - 1) : b.byteLength - 1; if (a >= b.byteLength) return new Response(null, { status: 416, headers: { 'Content-Range': `bytes */${b.byteLength}` } });
    return new Response(b.slice(a, z + 1), { status: 206, headers: { 'Content-Type': r.headers.get('Content-Type') || 'audio/mpeg', 'Content-Range': `bytes ${a}-${z}/${b.byteLength}`, 'Content-Length': String(z - a + 1), 'Accept-Ranges': 'bytes' } });
  })());
});
