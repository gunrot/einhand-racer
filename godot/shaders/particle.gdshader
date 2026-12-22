shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_premul_alpha;
#include "common.gdshaderinc"
varying vec2 u; varying vec4 c; varying float tt; varying vec3 w;
void vertex(){ u = VERTEX.xy; c = COLOR; vec3 v = MODEL_MATRIX[0].xyz, s = MODEL_MATRIX[1].xyz; tt = MODEL_MATRIX[2].x; w = MODEL_MATRIX[3].xyz; vec4 m = VIEW_MATRIX * vec4(w, 1.); vec2 q;
  if (c.a < 0.) { vec4 m2 = VIEW_MATRIX * vec4(w - v * .035, 1.); vec2 d = m.xy - m2.xy; float l = length(d); d = l > 1e-4 ? d / l : vec2(0., 1.); q = d * u.y * (s.x + l * .5) + vec2(-d.y, d.x) * u.x * s.x; }
  else { float r = s.y * 6. + tt * (s.z > 0. ? .8 : -.8); q = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * u * s.x; }
  m.xy += q; POSITION = PROJECTION_MATRIX * m; }
void fragment(){ float r = length(u); if (r > 1.) discard;
  if (c.a > 0.) { float n = texture(t_noise, u * .16 + c.a * 3.1 + tt * .05).r * .65 + texture(t_noise, u * .4 + tt * .1).g * .35; float al = (1. - smoothstep(.1, 1., r + (n - .5) * 1.3)) * (1. - tt) * (1. - tt) * c.a; ALBEDO = apply_fog(c.rgb * (.65 + .25 * u.y + .4 * n), w, CAMERA_POSITION_WORLD) * al; ALPHA = al; }
  else { ALBEDO = c.rgb * (1. - r) * (1. - tt * tt) * -c.a; ALPHA = 0.; } }
