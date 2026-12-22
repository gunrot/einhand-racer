// Bildnachbearbeitung: HDR mit Kantenglättung, Leuchten, Bewegungsunschärfe, Farbstimmung.
import { THREE } from './util.js';
const VS = 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = vec4(position.xy, 0., 1.); }';
const mat = (fs, u, d) => new THREE.ShaderMaterial({ vertexShader: VS, fragmentShader: fs, uniforms: u, defines: d || {}, depthTest: false, depthWrite: false, toneMapped: false });
export class Post {
  constructor(r, samples) {
    this.r = r; this.samples = samples; this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1); this.quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); this.quad.frustumCulled = false; this.sc = new THREE.Scene(); this.sc.add(this.quad); this.prev = new THREE.Matrix4(); this.first = true;
    this.down = mat(`varying vec2 vUv; uniform sampler2D t; uniform vec2 px; uniform float th; void main(){ vec3 c = texture2D(t, vUv).rgb * 4.; vec2 o = px; c += texture2D(t, vUv + o).rgb + texture2D(t, vUv - o).rgb + texture2D(t, vUv + vec2(o.x, -o.y)).rgb + texture2D(t, vUv - vec2(o.x, -o.y)).rgb; c /= 8.; if (th > 0.) { c = min(c, vec3(40.)); float l = max(c.r, max(c.g, c.b)); c *= smoothstep(th, th * 2.4, l); } gl_FragColor = vec4(c, 1.); }`, { t: { value: null }, px: { value: new THREE.Vector2() }, th: { value: 0 } });
    this.up = mat(`varying vec2 vUv; uniform sampler2D t, t2; uniform vec2 px; uniform float k; void main(){ vec3 c = vec3(0.); for(int i = -1; i <= 1; i++) for(int j = -1; j <= 1; j++) c += texture2D(t, vUv + vec2(float(i), float(j)) * px).rgb * (2. - abs(float(i))) * (2. - abs(float(j))); gl_FragColor = vec4(texture2D(t2, vUv).rgb + c / 16. * k, 1.); }`, { t: { value: null }, t2: { value: null }, px: { value: new THREE.Vector2() }, k: { value: .9 } });
    this.fin = mat(/* glsl */`varying vec2 vUv; uniform sampler2D t, tD, tB; uniform mat4 inv, prev; uniform float uBlur, uExp, uTime, uBoost, uHurt, uSlow; uniform vec2 px, sunP; uniform vec3 sunC;
      vec3 aces(vec3 x){ x = mat3(.59719,.076,.0284,.35458,.90834,.13383,.04823,.01566,.83777) * x; x = (x * (x + .0245786) - .000090537) / (x * (.983729 * x + .4329510) + .238081); return clamp(mat3(1.60475,-.10208,-.00327,-.53108,1.10813,-.07276,-.07367,-.00605,1.07602) * x, 0., 1.); }
      void main(){ vec4 c0 = texture2D(t, vUv); vec3 col = c0.rgb; float dith = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(.06711056, .00583715))));
        #if TAPS > 0
        if (uBlur > 0. && c0.a > .5) { float z = texture2D(tD, vUv).r; vec4 p = inv * vec4(vUv * 2. - 1., z * 2. - 1., 1.); p /= p.w; vec4 q = prev * p; vec2 v = (vUv - (q.xy / q.w * .5 + .5)) * uBlur; v += (vUv - vec2(.5, .56)) * dot(vUv - .5, vUv - .5) * .11 * uBoost; float l = length(v); v *= min(1., .045 / max(l, 1e-5)); if (l > .0007) { float w = 1.; for (int i = 1; i <= TAPS; i++) { vec4 s = texture2D(t, vUv - v * ((float(i) - dith) / float(TAPS) - .35)); float a = step(.5, s.a); col += s.rgb * a; w += a; } col /= w; } }
        #endif
        vec2 r = vUv - .5; float rd = dot(r, r);
        
        col += texture2D(tB, vUv).rgb * .12; 
        col *= uExp; col = aces(col); col = pow(col, vec3(1. / 2.2));
        // Farbstimmung: kühle Schatten, warme Lichter
        float l = dot(col, vec3(.3, .59, .11)); col = mix(vec3(l), col, mix(1.10, .35, uSlow)); col += (vec3(-.012, .002, .022) * (1. - l) + vec3(.022, .008, -.02) * l); col = mix(col, col * col * (3. - 2. * col), .22);
        col *= 1. - smoothstep(.2, .7, rd) * .42; col = mix(col, vec3(.55, .05, .02), uHurt * smoothstep(.08, .5, rd)); col += (dith - .5) * .018; gl_FragColor = vec4(col, 1.); }`,
      { t: { value: null }, tD: { value: null }, tB: { value: null }, inv: { value: new THREE.Matrix4() }, prev: { value: this.prev }, uBlur: { value: 1 }, uExp: { value: 1.3 }, uTime: { value: 0 }, uBoost: { value: 0 }, uHurt: { value: 0 }, uSlow: { value: 0 }, px: { value: new THREE.Vector2() }, sunP: { value: new THREE.Vector2() }, sunC: { value: new THREE.Color() } }, { TAPS: 8 });
  }
  setSize(w, h) { this.w = w; this.h = h; this.main?.dispose(); this.m?.forEach(a => { a[0].dispose(); a[1].dispose(); }); const o = { type: THREE.HalfFloatType, depthBuffer: false }; this.main = new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType, samples: this.samples, depthTexture: new THREE.DepthTexture(w, h, THREE.UnsignedIntType) }); this.m = []; let a = w >> 1, b = h >> 1; for (let i = 0; i < 6 && Math.min(a, b) > 6; i++) { this.m.push([new THREE.WebGLRenderTarget(a, b, o), new THREE.WebGLRenderTarget(a, b, o)]); a >>= 1; b >>= 1; } this.first = true; }
  pass(m, t) { this.quad.material = m; this.r.setRenderTarget(t); this.r.render(this.sc, this.cam); }
  render(scene, cam, blur = 1) {
    const r = this.r; r.setRenderTarget(this.main); r.clear(); r.render(scene, cam); let src = this.main; const d = this.down.uniforms, u = this.up.uniforms, f = this.fin.uniforms;
    this.m.forEach((p, i) => { d.t.value = src.texture; d.px.value.set(1 / src.width, 1 / src.height); d.th.value = i ? 0 : 1.05; this.pass(this.down, p[0]); src = p[0]; });
    for (let i = this.m.length - 2; i >= 0; i--) { u.t.value = src.texture; u.t2.value = this.m[i][0].texture; u.px.value.set(1 / src.width, 1 / src.height); this.pass(this.up, this.m[i][1]); src = this.m[i][1]; }
    const vp = new THREE.Matrix4().multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); if (this.first) { this.prev.copy(vp); this.first = false; } f.t.value = this.main.texture; f.tD.value = this.main.depthTexture; f.tB.value = src.texture; f.inv.value.copy(vp).invert(); f.uBlur.value = blur; this.pass(this.fin, null); this.prev.copy(vp);
  }
}
