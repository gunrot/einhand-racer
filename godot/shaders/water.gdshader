shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "common.gdshaderinc"
global uniform sampler2D t_sky : filter_linear_mipmap, repeat_enable; uniform float ice; uniform float night; varying vec3 wp;
vec3 skyr(vec3 d){ d = normalize(d); return textureLod(t_sky, vec2(atan(d.x, -d.z) / TAU + .5, .5 - asin(clamp(d.y, -1., 1.)) / PI), 1.).rgb; }
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
void fragment(){  vec3 v = wp - CAMERA_POSITION_WORLD; float l = length(v); vec3 d = v / l; float t = g_time;
      vec2 a = texture(t_noise, wp.xz * .055 + vec2(.021, .013) * t).ba - .5, b = texture(t_noise, wp.xz * .021 - vec2(.007, .011) * t).ba - .5, c = texture(t_noise, wp.zx * .0052 + vec2(.0021, -.0016) * t).ba - .5;
      float far = 1. - smoothstep(300., 2600., l); vec2 s = (a * .30 + b * .34) * mix(.35, 1., far) + c * .26; vec3 n = normalize(vec3(s.x, 1., s.y)); 
      vec2 g = (wp.xz - g_grid.xy) * g_grid.zw; float ins = step(0., g.x) * step(g.x, 1.) * step(0., g.y) * step(g.y, 1.); float h = mix(-14., texture(t_height, g).r, ins); float sh = mix(1., texture(t_bake, g).r, ins);
      vec3 r = reflect(d, n); r.y = abs(r.y); float f = .02 + .98 * pow(clamp(1. - dot(-d, n), 0., 1.), 5.); f = min(f, .75);
      float dep = clamp(-h / 13., 0., 1.); vec3 deep = vec3(.010, .052, .078), sha = vec3(.045, .22, .215); vec3 body = mix(sha, deep, smoothstep(.0, .75, dep)) * (.55 + .6 * sh); body += vec3(.01, .05, .045) * clamp((s.x + s.y) * 1.6 + .3, 0., 1.);
      vec3 col = mix(body, skyr(r), f);
      float sp = max(dot(r, g_sun), 0.); col += g_suncol * (pow(sp, 420.) * 26. + pow(sp, 60.) * .55) * sh;
      float nz = texture(t_noise, wp.xz * .07 + t * .012).g, nz2 = texture(t_noise, wp.xz * .019 - t * .006).r; float wv = sin((h * 1.35 + nz2 * 5.) + t * .9); float foam = smoothstep(-2.6, -.2, h + (nz - .5) * 1.8) + smoothstep(-6.5, -2., h) * smoothstep(.72, .98, wv) * smoothstep(.42, .60, nz); float cap = smoothstep(.665, .75, nz2 * .55 + nz * .5) * .35 * far; foam = clamp(foam * smoothstep(.30, .56, nz + .12) + cap, 0., 1.);
      col = mix(col, vec3(.72, .69, .66) * (.42 + .6 * sh), foam * .85);
      col *= 1. - .0 * night; if (night > .5) col = mix(vec3(.004, .007, .012), skyr(r), f) + vec3(1., .55, .25) * .05 * pow(max(1. - abs(d.y), 0.), 6.) * nz;
      if (ice > .5) { float cr = smoothstep(.485, .5, abs(texture(t_noise, wp.xz * .011).r - .5) * -1. + .5); vec3 ic = mix(vec3(.30, .42, .52), vec3(.70, .74, .82), smoothstep(.40, .60, nz2 + (nz - .5) * .3)); ic = mix(ic, vec3(.8), cr * .35) * (.42 + .5 * sh); vec3 q = reflect(d, vec3(0., 1., 0.)); col = mix(ic, skyr(q), f * .7); }
       ALBEDO = apply_fog(col, wp, CAMERA_POSITION_WORLD); }
