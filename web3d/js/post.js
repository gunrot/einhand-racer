// Bildnachbearbeitung: HDR mit Kantenglättung, Leuchten, Bewegungsunschärfe, Farbstimmung.
import { THREE } from './util.js';
const VS = 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = vec4(position.xy, 0., 1.); }';
const mat = (fs, u, d) => new THREE.ShaderMaterial({ vertexShader: VS, fragmentShader: fs, uniforms: u, defines: d || {}, depthTest: false, depthWrite: false, toneMapped: false });
export class Post {
  constructor(r, samples) {
    this.r = r; this.samples = samples; this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1); this.quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); this.quad.frustumCulled = false; this.sc = new THREE.Scene(); this.sc.add(this.quad); this.prev = new THREE.Matrix4(); this.first = true;
    this.down = mat(`varying vec2 vUv; uniform sampler2D t; uniform vec2 px; uniform float th; void main(){ vec3 c = texture2D(t, vUv).rgb * 4.; vec2 o = px; c += texture2D(t, vUv + o).rgb + texture2D(t, vUv - o).rgb + texture2D(t, vUv + vec2(o.x, -o.y)).rgb + texture2D(t, vUv - vec2(o.x, -o.y)).rgb; c /= 8.; if (th > 0.) { c = min(c, vec3(40.)); float l = max(c.r, max(c.g, c.b)); c *= smoothstep(th, th * 2.4, l); } gl_FragColor = vec4(c, 1.); }`, { t: { value: null }, px: { value: new THREE.Vector2() }, th: { value: 0 } });
    this.up = mat(`varying vec2 vUv; uniform sampler2D t, t2; uniform vec2 px; uniform float k; void main(){ vec3 c = vec3(0.); for(int i = -1; i <= 1; i++) for(int j = -1; j <= 1; j++) c += texture2D(t, vUv + vec2(float(i), float(j)) * px).rgb * (2. - abs(float(i))) * (2. - abs(float(j))); gl_FragColor = vec4(texture2D(t2, vUv).rgb + c / 16. * k, 1.); }`, { t: { value: null }, t2: { value: null }, px: { value: new THREE.Vector2() }, k: { value: .9 } });
    // Umgebungsverdeckung: weiche Schatten in Ecken, unter Autos und Dachkanten, in halber Auflösung aus der Bildtiefe. r = Licht, g = Entfernung
    this.ver = mat(`varying vec2 vUv; uniform sampler2D tD; uniform mat4 ip; uniform vec2 px, f;
      vec3 P(vec2 u){ vec4 p = ip * vec4(vec3(u, texture2D(tD, u).r) * 2. - 1., 1.); return p.xyz / p.w; }
      void main(){ vec3 p = P(vUv); float z = -p.z; if (z > 170.) { gl_FragColor = vec4(1., z, 0., 1.); return; }
        vec3 l = p - P(vUv - vec2(px.x, 0.)), r = P(vUv + vec2(px.x, 0.)) - p, u = p - P(vUv - vec2(0., px.y)), o = P(vUv + vec2(0., px.y)) - p, n = normalize(cross(abs(l.z) < abs(r.z) ? l : r, abs(u.z) < abs(o.z) ? u : o));
        float R = 1.7 + z * .022, s = min(R * f.y * .5 / z, .16); R = s * z / f.y * 2.; float a = 0., w = fract(52.9829189 * fract(dot(floor(gl_FragCoord.xy), vec2(.06711056, .00583715)))) * 6.2832;
        for (int i = 0; i < 12; i++) { float k = (float(i) + .5) / 12., t = w + float(i) * 2.4; vec3 v = P(vUv + vec2(cos(t) * f.x / f.y, sin(t)) * s * k) - p; float d = dot(v, v), q = max(1. - d / (R * R), 0.); a += q * max(dot(v, n) - .012 * z * .2 - .015, 0.) / (sqrt(d) + .02); }
        gl_FragColor = vec4(mix(max(1. - a / 12. * 5., 0.), 1., smoothstep(70., 170., z)), z, 0., 1.); }`, { tD: { value: null }, ip: { value: null }, px: { value: new THREE.Vector2() }, f: { value: new THREE.Vector2() } });
    this.wei = mat(`varying vec2 vUv; uniform sampler2D t; uniform vec2 px; void main(){ vec2 c = texture2D(t, vUv).rg; float a = 0., w = 0.; for (int i = -2; i < 2; i++) for (int j = -2; j < 2; j++) { vec2 s = texture2D(t, vUv + (vec2(float(i), float(j)) + .5) * px).rg; float k = max(1. - abs(s.g - c.g) / (.03 * c.g + .05), 0.) + 1e-4; a += s.r * k; w += k; } gl_FragColor = vec4(a / w, c.g, 0., 1.); }`, { t: { value: null }, px: { value: new THREE.Vector2() } });
    this.fin = mat(/* glsl */`varying vec2 vUv; uniform sampler2D t, tD, tB, tV; uniform float uVer, uScharf; uniform mat4 inv, prev; uniform float uBlur, uExp, uTime, uBoost, uHurt, uSlow; uniform vec2 px, sunP; uniform vec3 sunC;
      // Filmkurve AgX: Kräftige Farben werden in den Lichtern blasser statt greller. Ergebnis ist schon für den Bildschirm kodiert
      vec3 agx(vec3 x){ x = mat3(.842479, .0423283, .0423756, .0784336, .878469, .0784336, .0792237, .0791661, .879142) * x; x = clamp((log2(max(x, 1e-6)) + 12.47393) / 16.5, 0., 1.);
        vec3 a = x * x, b = a * a; x = 15.5 * b * a - 40.14 * b * x + 31.96 * b - 6.868 * a * x + .4298 * a + .1191 * x - .00232; x = pow(max(x, 0.), vec3(1.80)); float l = dot(x, vec3(.2126, .7152, .0722)); x = l + (x - l) * 1.20;
        return clamp(mat3(1.19688, -.0528969, -.0529716, -.0980209, 1.1519, -.0980435, -.0990297, -.0989611, 1.15107) * x, 0., 1.); }
      void main(){ vec4 c0 = texture2D(t, vUv); vec3 col = c0.rgb; float dith = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(.06711056, .00583715))));
        vec2 e = px; vec3 um = texture2D(t, vUv + vec2(e.x, 0.)).rgb + texture2D(t, vUv - vec2(e.x, 0.)).rgb + texture2D(t, vUv + vec2(0., e.y)).rgb + texture2D(t, vUv - vec2(0., e.y)).rgb; col = clamp(col * (1. + 4. * uScharf) - um * uScharf, min(col, um * .25) * .82, max(col, um * .25) * 1.18); // leicht nachschärfen, ohne Säume
        #if TAPS > 0
        if (uBlur > 0. && c0.a > .5) { float z = texture2D(tD, vUv).r; vec4 p = inv * vec4(vUv * 2. - 1., z * 2. - 1., 1.); p /= p.w; vec4 q = prev * p; vec2 v = (vUv - (q.xy / q.w * .5 + .5)) * uBlur; v += (vUv - vec2(.5, .56)) * dot(vUv - .5, vUv - .5) * .11 * uBoost; float l = length(v); v *= min(1., .045 / max(l, 1e-5)); if (l > .0007) { float w = 1.; for (int i = 1; i <= TAPS; i++) { vec4 s = texture2D(t, vUv - v * ((float(i) - dith) / float(TAPS) - .35)); float a = step(.5, s.a); col += s.rgb * a; w += a; } col /= w; } }
        #endif
        vec2 r = vUv - .5; float rd = dot(r, r);
        if (uVer > 0.) col *= mix(texture2D(tV, vUv).r, 1., smoothstep(.6, 2.5, dot(col, vec3(.3, .59, .11))));
        col += texture2D(tB, vUv).rgb * .12; 
        col = agx(col * uExp * 1.8); { float g = max(col.g - max(col.r, col.b), 0.); col += vec3(.16, -.34, .10) * g; } // Kameras zeigen Grün matter und gelblicher
        // Farbstimmung: kühle Schatten, warme Lichter
        float l = dot(col, vec3(.3, .59, .11)); col = mix(vec3(l), col, mix(1., .35, uSlow)); col += vec3(-.004, 0., .007) * (1. - l) + vec3(.010, .004, -.010) * l;
        col *= 1. - smoothstep(.2, .7, rd) * .30; col = mix(col, vec3(.55, .05, .02), uHurt * smoothstep(.08, .5, rd)); col += (fract(sin(dot(gl_FragCoord.xy + fract(uTime) * 61., vec2(12.9898, 78.233))) * 43758.5453) - .5) * .030 * (1. - .6 * l); /* Filmkorn */ gl_FragColor = vec4(col, 1.); }`,
      { t: { value: null }, tD: { value: null }, tB: { value: null }, tV: { value: null }, uVer: { value: 0 }, uScharf: { value: .22 }, inv: { value: new THREE.Matrix4() }, prev: { value: this.prev }, uBlur: { value: 1 }, uExp: { value: 1.3 }, uTime: { value: 0 }, uBoost: { value: 0 }, uHurt: { value: 0 }, uSlow: { value: 0 }, px: { value: new THREE.Vector2() }, sunP: { value: new THREE.Vector2() }, sunC: { value: new THREE.Color() } }, { TAPS: 8 });
  }
  setSize(w, h) { this.w = w; this.h = h; this.main?.dispose(); this.m?.forEach(a => { a[0].dispose(); a[1].dispose(); }); const o = { type: THREE.HalfFloatType, depthBuffer: false }; this.main = new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType, samples: this.samples, depthTexture: new THREE.DepthTexture(w, h, THREE.UnsignedIntType) }); this.v?.forEach(a => a.dispose()); this.v = [0, 1].map(() => new THREE.WebGLRenderTarget(w >> 1, h >> 1, o)); this.m = []; let a = w >> 1, b = h >> 1; for (let i = 0; i < 6 && Math.min(a, b) > 6; i++) { this.m.push([new THREE.WebGLRenderTarget(a, b, o), new THREE.WebGLRenderTarget(a, b, o)]); a >>= 1; b >>= 1; } this.first = true; }
  pass(m, t) { this.quad.material = m; this.r.setRenderTarget(t); this.r.render(this.sc, this.cam); }
  render(scene, cam, blur = 1) {
    const r = this.r; r.setRenderTarget(this.main); r.clear(); r.render(scene, cam); let src = this.main; const d = this.down.uniforms, u = this.up.uniforms, f = this.fin.uniforms;
    if (this.fin.uniforms.uVer.value = this.tief ? 1 : 0) { const v = this.ver.uniforms, w = this.wei.uniforms, e = cam.projectionMatrix.elements; v.tD.value = this.main.depthTexture; v.ip.value = cam.projectionMatrixInverse; v.px.value.set(2 / this.w, 2 / this.h); v.f.value.set(e[0], e[5]); this.pass(this.ver, this.v[0]); w.t.value = this.v[0].texture; w.px.value.copy(v.px.value); this.pass(this.wei, this.v[1]); f.tV.value = this.v[1].texture; }
    this.m.forEach((p, i) => { d.t.value = src.texture; d.px.value.set(1 / src.width, 1 / src.height); d.th.value = i ? 0 : 1.05; this.pass(this.down, p[0]); src = p[0]; });
    for (let i = this.m.length - 2; i >= 0; i--) { u.t.value = src.texture; u.t2.value = this.m[i][0].texture; u.px.value.set(1 / src.width, 1 / src.height); this.pass(this.up, this.m[i][1]); src = this.m[i][1]; }
    const vp = new THREE.Matrix4().multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); if (this.first) { this.prev.copy(vp); this.first = false; } f.t.value = this.main.texture; f.tD.value = this.main.depthTexture; f.tB.value = src.texture; f.inv.value.copy(vp).invert(); f.uBlur.value = blur; f.uTime.value = Math.random(); f.px.value.set(1 / this.w, 1 / this.h); this.pass(this.fin, null); this.prev.copy(vp);
  }
}
