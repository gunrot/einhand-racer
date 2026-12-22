shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "common.gdshaderinc"
uniform vec3 s0; uniform vec3 s1; uniform vec3 c0; uniform vec3 c1; uniform vec3 ground; uniform float cl; uniform float night;
float h21(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*f*(f*(f*6.-15.)+10.); return mix(mix(h21(i), h21(i+vec2(1.,0.)), f.x), mix(h21(i+vec2(0.,1.)), h21(i+vec2(1.,1.)), f.x), f.y); }
float fb(vec2 p){ float a = .5, s = 0.; for(int i = 0; i < 7; i++){ s += a * vn(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.1; a *= .5; } return s; }
float dens(vec2 p){ float b = fb(p * .55 + 3.); return smoothstep(.50, .86, fb(p + 1.3 * b) * .72 + b * .42); }
vec3 sky(vec3 d){ float y = max(d.y, 0.), s = max(dot(d, g_sun), 0.);
  vec3 c = mix(s0, s1, smoothstep(.0, .55, y)); c = mix(air_color(d), c, smoothstep(-.02, .24, y));
  c += g_suncol * (.45 * pow(s, 10.) + 1.6 * pow(s, 120.) + 5. * pow(s, 1800.)) * .7;
  // hohe Schleierwolken und tiefere Haufen, von der Sonne angestrahlt
  vec2 p = d.xz / (y + .11); float ci = fb(p * vec2(1.1, 3.1) * .8 + 11.); ci = smoothstep(.46, .85, ci) * smoothstep(.03, .3, y); c = mix(c, c1 * .92 * (.75 + .9 * pow(s, 3.)), ci * .55 * cl);
  float cu = dens(p * .85), l = dens(p * .85 + normalize(g_sun.xz) * .16); float li = clamp(.55 + (cu - l) * 1.5, 0., 1.); float edge = cu * (1. - cu) * 4.;
  vec3 cc = mix(c0, c1, li) + g_suncol * edge * (1.6 * pow(s, 6.) + .1); c = mix(c, cc, cu * smoothstep(.015, .16, y) * .92 * cl);
  if (night > .5) { vec2 q = floor(d.xz / (d.y + .35) * 210.); float st = step(.9965, h21(q)) * smoothstep(.05, .3, y) * (1. - cu) * (1. - ci); c += vec3(.7, .8, 1.) * st * (.25 + h21(q + 3.)); }
  return c; }
void fragment(){ float a = (UV.x - .5) * TAU, e = (.5 - UV.y) * PI; vec3 d = vec3(sin(a) * cos(e), sin(e), -cos(a) * cos(e)); vec3 c = sky(d); c = mix(c, ground, 1. - smoothstep(-.12, .01, d.y)); COLOR = vec4(max(c, vec3(0.)), 1.); }
