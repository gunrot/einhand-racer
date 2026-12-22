// Hält das Spiel offline bereit. VERSION und FILES trägt bereitstellen.sh ein.
const VERSION = 'dev', FILES = [];
const NAME = 'einhand-racer-' + VERSION;
self.addEventListener('install', e => e.waitUntil(caches.open(NAME).then(c => c.addAll(FILES.map(f => new Request(f, { cache: 'reload' })))).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(k => Promise.all(k.filter(n => n.startsWith('einhand-racer-') && n !== NAME).map(n => caches.delete(n)))).then(() => self.clients.claim())));
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== location.origin) return;
  e.respondWith((async () => {
    const hit = await (await caches.open(NAME)).match(e.request, { ignoreSearch: true, ignoreVary: true }); if (!hit) return fetch(e.request);
    // Safari holt Musik in Stücken und braucht dafür Teilantworten
    const r = /^bytes=(\d+)-(\d*)$/.exec(e.request.headers.get('range') || ''); if (!r) return hit;
    const b = await hit.arrayBuffer(), a = +r[1], z = r[2] ? Math.min(+r[2], b.byteLength - 1) : b.byteLength - 1; if (a >= b.byteLength) return new Response(null, { status: 416, headers: { 'Content-Range': `bytes */${b.byteLength}` } });
    return new Response(b.slice(a, z + 1), { status: 206, headers: { 'Content-Type': hit.headers.get('Content-Type') || 'audio/mpeg', 'Content-Range': `bytes ${a}-${z}/${b.byteLength}`, 'Content-Length': String(z - a + 1), 'Accept-Ranges': 'bytes' } });
  })());
});
