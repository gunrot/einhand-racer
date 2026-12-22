// Diagnoseanzeige (F3): Bildrate, Verlauf der Bildzeiten, Ruckler mit vermuteter Ursache.
import { L, tr } from './i18n.js';
const HITCH = 33.4, N = 240, f1 = v => v.toFixed(1).replace('.', L.sep);
export class Diag {
  constructor(ren) {
    this.ren = ren; this.gl = ren.getContext(); this.ext = this.gl.getExtension('EXT_disjoint_timer_query_webgl2'); this.on = false; this.q = []; this.free = []; this.gpu = 0; this.t = new Float32Array(N); this.i = 0; this.note = ''; this.reset();
    const e = this.el = document.createElement('div'); e.id = 'diag'; e.hidden = true; e.innerHTML = '<div class="a"></div><canvas width="480" height="120"></canvas><div class="b"></div><div class="c"></div>'; document.body.append(e);
    this.a = e.querySelector('.a'); this.b = e.querySelector('.b'); this.c = e.querySelector('.c'); this.x = e.querySelector('canvas').getContext('2d');
  }
  reset() { this.n = 0; this.sum = 0; this.hit = 0; this.worst = 0; this.log = []; this.clock = 0; this.win = []; this.prog = this.ren.info.programs?.length || 0; }
  toggle(v) { this.on = v; this.el.hidden = !v; this.reset(); this.t.fill(0); for (const q of this.q) this.gl.deleteQuery(q); this.q = []; this.gpu = 0; this.next = 0; }
  // Rechenzeit der Grafikkarte, sofern der Browser sie herausgibt
  begin() { if (!this.on || !this.ext || this.q.length > 5) return; const q = this.free.pop() || this.gl.createQuery(); this.gl.beginQuery(this.ext.TIME_ELAPSED_EXT, q); this.cur = q; }
  end() {
    if (this.cur) { this.gl.endQuery(this.ext.TIME_ELAPSED_EXT); this.q.push(this.cur); this.cur = null; }
    while (this.q.length && this.gl.getQueryParameter(this.q[0], this.gl.QUERY_RESULT_AVAILABLE)) { const q = this.q.shift(); if (!this.gl.getParameter(this.ext.GPU_DISJOINT_EXT)) this.gpu = this.gl.getQueryParameter(q, this.gl.QUERY_RESULT) / 1e6; this.free.push(q); }
  }
  // ms = Abstand zum vorigen Bild, js = Rechenzeit des Bildes davor (die hat den Abstand verursacht)
  frame(ms, js, play, info) {
    if (!this.on) return; const pr = this.ren.info.programs?.length || 0, fresh = pr > this.prog; this.prog = pr;
    if (play) {
      this.t[this.i = (this.i + 1) % N] = ms; this.n++; this.sum += ms; this.clock += ms / 1000; this.win.push([this.clock, ms, js]); while (this.win[0][0] < this.clock - 1) this.win.shift(); this.worst = Math.max(this.worst, ms);
      if (ms > HITCH) { this.hit++; const why = this.note || (fresh ? 'neues Material übersetzt' : js > ms * .55 ? 'Prozessor' : this.gpu > ms * .55 ? 'Grafikkarte' : this.ext ? 'Browser oder System' : 'Grafikkarte oder Browser'); this.log.unshift([this.clock, ms, why]); this.log.length = Math.min(this.log.length, 4); }
    }
    this.note = ''; const now = performance.now(); if (now < this.next) return; this.next = now + 250; this.draw(info());
  }
  draw(o) {
    const W = this.win, s = W.reduce((a, v) => a + v[1], 0), fps = s ? Math.round(W.length * 1000 / s) : 0, mx = W.reduce((a, v) => Math.max(a, v[1]), 0), js = W.length ? W.reduce((a, v) => a + v[2], 0) / W.length : 0;
    this.a.innerHTML = `<b>${fps}</b> FPS <span>${tr('Mittel ').trim()} ${this.sum ? Math.round(this.n * 1000 / this.sum) : 0}</span><span>${tr('längstes Bild')} ${Math.round(mx)} ms</span><span${this.hit ? ' class="w"' : ''}>${tr('Ruckler')} ${this.hit}</span>`;
    this.b.innerHTML = `${tr('Prozessor')} ${f1(js)} ms · ${tr('Grafikkarte')} ${this.ext && this.gpu ? f1(this.gpu) + ' ms' : tr('nicht messbar')}<br>${o.w} × ${o.h} · ${tr('Qualität')} ${tr(o.q)}<br>${o.calls} ${tr('Zeichenaufrufe')} · ${Math.round(o.tris / 1000)}k ${tr('Dreiecke')}`;
    this.c.innerHTML = this.log.length ? this.log.map(l => `${L.lang === 'de' ? 'vor ' : ''}${Math.round(this.clock - l[0])} s${L.lang === 'de' ? '' : ' ago'}: ${Math.round(l[1])} ms, ${tr(l[2])}`).join('<br>') : tr('Noch kein Ruckler (Bild länger als 33 ms)');
    // Verlauf der letzten 240 Bilder, Linien bei 60 und 30 Bildern pro Sekunde
    const x = this.x, H = 120, y = ms => H - Math.min(ms, 60) * 2; x.clearRect(0, 0, 480, H); for (let k = 0; k < N; k++) { const v = this.t[(this.i + 1 + k) % N]; if (!v) continue; x.fillStyle = v > HITCH ? '#ff5a3c' : v > 18.5 ? '#e9b872' : '#7fcf8f'; x.fillRect(k * 2, y(v), 2, H); } x.fillStyle = 'rgba(255,255,255,.45)'; x.fillRect(0, y(16.7), 480, 1); x.fillRect(0, y(33.3), 480, 1); x.font = '17px sans-serif'; x.fillText('60', 3, y(16.7) - 3); x.fillText('30', 3, y(33.3) - 3);
  }
}
