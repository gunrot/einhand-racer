#include "surface.gdshaderinc"
// mode: 0 glatt, 1 Putz, 2 Textur über UV, 3 Stein über Weltlage, 4 Fels, 5 Kaktus, 6 Fensterscheibe
uniform vec3 tint = vec3(1.); uniform float rough = .8; uniform float metal = 0.; uniform float tscale = 1.; uniform vec3 glow = vec3(0.); uniform int mode = 0; uniform bool vc = false; uniform bool has_map = false; uniform bool glow_map = false; uniform vec3 rockc; uniform float ice = 0.; uniform float lit = 0.;
uniform sampler2D t_p : filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_map : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D t_rock : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 nw0;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; nw0 = MODEL_NORMAL_MATRIX * NORMAL; if (vc) COLOR.rgb *= 2.; }
void fragment(){ vec3 n = normalize(nw0) * (FRONT_FACING ? 1. : -1.), c = tint * (mode == 6 ? vec3(1.) : COLOR.rgb), e = glow;
#ifdef CUT
  if (tx(t_map, UV).a < .3) discard;
#endif
  if (has_map) c *= tx(t_map, UV).rgb; if (glow_map) e *= tx(t_map, UV).rgb;
  if (mode == 1) c *= (.35 + .85 * tx(t_p, vec2(wp.x + wp.z, wp.y) * .24).r) * (.78 + .4 * texture(t_noise, vec2((wp.x + wp.z) * .05, wp.y * .012)).r);
  else if (mode == 2) { float p = tx(t_p, UV * tscale).r; c *= .12 + 1.4 * p * p; if (ice > .5 && tscale > .4) c = mix(c, vec3(.60, .64, .76) * (.7 + .4 * p), smoothstep(.25, .6, n.y)); } else if (mode == 3) { float p = tx(t_p, vec2((wp.x + wp.z) * .7, wp.y) * .22).r; c *= .15 + 1.32 * p * p; }
  else if (mode == 4) { vec3 r = tx(t_rock, wp.xy * .22).rgb * .5 + tx(t_rock, wp.zy * .22).rgb * .5; c = rockc * (.3 + dot(r, vec3(1.7))) * (.5 + .5 * smoothstep(.1, 1.4, wp.y)); if (ice > .5) c = mix(c, vec3(.72, .76, .85), smoothstep(.35, .75, n.y)); }
  else if (mode == 6 && COLOR.r * 2. < lit) { c = vec3(.014, .007, .003); e = vec3(1., .376, .084) * 1.15; }
  else if (mode == 5) c *= .62 + .5 * abs(sin(atan(n.z, n.x) * 9.));
  ROUGHNESS = rough; METALLIC = metal; v_lit.y = 0.; FINISH(c, n, e) }
#include "light.gdshaderinc"
