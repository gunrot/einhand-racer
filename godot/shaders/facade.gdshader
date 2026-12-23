shader_type spatial;
#include "surface.gdshaderinc"
uniform vec3 wall_a = vec3(.10, .10, .115); uniform vec3 wall_b = vec3(.20, .17, .15); uniform float lamps = 1.;
varying vec3 nw0;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; nw0 = MODEL_NORMAL_MATRIX * NORMAL; COLOR.rgb *= 2.; }
float hh2(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void fragment(){ vec3 col = COLOR.rgb, gE, alb; float gRo = .75, vTop = step(.5, nw0.y); vec2 vF = UV;
 float seed = floor(col.r * 91. + .5) + .37; vec3 base = mix(wall_a, wall_b, col.g) ; float ty = col.b;
      vec2 cs = ty < .35 ? vec2(1.7, 3.5) : (ty < .7 ? vec2(3.1, 3.5) : vec2(5.2, 3.5)); vec2 u = vF / cs, c = floor(u), f = fract(u), w = fwidth(u); vec2 lo = ty < .35 ? vec2(.07, .16) : vec2(.16, .24), hi = ty < .35 ? vec2(.93, .92) : vec2(.84, .82);
      vec2 e = smoothstep(lo - w, lo + w, f) * smoothstep(hi + w, hi - w, f); float win = e.x * e.y; float far = clamp(max(w.x, w.y) * 1.6 - .35, 0., 1.); win = mix(win, (hi.x - lo.x) * (hi.y - lo.y), far);
      float fl = hh2(vec2(c.y, seed)), r = hh2(c + seed); float on = step(r, mix(.20, .62, step(.72, fl))); on = mix(on, .3, far); vec3 lc = mix(vec3(1., .62, .30), vec3(.62, .80, 1.), step(.72, hh2(c * 1.7 + seed + 4.))); float br = .35 + .9 * hh2(c + 9.);
      float shop = step(vF.y, 4.6) * step(.3, vF.y); vec2 q = vec2(vF.x / 6.5, vF.y / 4.6); float sq = floor(q.x); float sw = smoothstep(.04, .06, fract(q.x)) * smoothstep(.96, .94, fract(q.x)) * step(.12, q.y) * step(q.y, .74); vec3 sc = mix(vec3(1., .72, .42), mix(vec3(.4, .9, 1.), vec3(1., .3, .5), hh2(vec2(sq, seed + 2.))), step(.6, hh2(vec2(sq, seed))) * .7);
      float wall = 1. - vTop; alb = mix(base, vec3(.012, .015, .02), win * wall * (1. - shop)); gRo = mix(.75, .10, win * wall); gE = lc * win * on * br * wall * (1. - shop) * .85 + sc * sw * shop * wall * (.9 + .5 * hh2(vec2(sq, 7.))) * step(.25, hh2(vec2(sq, seed + 5.))); 
  gE *= lamps; ROUGHNESS = gRo; METALLIC = .1; v_lit.y = 0.; FINISH(alb, normalize(nw0), gE) }
#include "light.gdshaderinc"
