shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_add;
// Schutzring um das eigene Auto, wie ring() in web3d/js/fx.js
global uniform float g_time; uniform float k = 1.; uniform float a = 1.; uniform vec3 c = vec3(1.); varying vec2 q;
void vertex(){ q = VERTEX.xz; }
void fragment(){ vec2 e = vec2(1.62, 2.95); float d = (length(q / e) - 1.) * mix(e.x, e.y, abs(normalize(q).y)); float an = abs(atan(q.x / e.x, -q.y / e.y)) / 3.1416; an = an < .5 ? an * 1.76 : .76 + an * .24; float on = smoothstep(k + .012, k - .012, an);
  float l = smoothstep(.11, .06, abs(d)), gl = exp(-abs(d) * 5.) * .30, in_ = step(d, 0.) * .05; ALBEDO = c * a * ((l * 1.2 + gl) * mix(.10, 1., on) + in_) * (.92 + .08 * sin(g_time * 9.)); }
