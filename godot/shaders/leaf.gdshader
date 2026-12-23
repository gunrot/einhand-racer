shader_type spatial;
render_mode cull_disabled;
#include "surface.gdshaderinc"
uniform sampler2D t_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable; uniform vec3 tint; uniform float cut = .42; uniform float ice = 0.;
varying vec3 nw0;
void vertex(){ vec3 o = MODEL_MATRIX[3].xyz; float k = g_time * 1.7 + o.x * .3 + o.z * .2; VERTEX.xz += vec2(sin(k + VERTEX.y), cos(k * .8 + VERTEX.x)) * .018 * max(VERTEX.y, 0.); wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; nw0 = MODEL_NORMAL_MATRIX * NORMAL; COLOR.rgb *= 2.; if (ice > .5) COLOR.rgb = vec3(min(dot(COLOR.rgb, vec3(.3, .55, .15)), 1.)); }
void fragment(){ vec4 t = tx(t_map, UV); if (t.a < cut) discard; vec3 n = normalize(nw0), c = t.rgb * tint * COLOR.rgb; if (ice > .5) c = mix(c, vec3(.72, .76, .85), smoothstep(.05, .55, n.y) * .85);
  NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.)).xyz); ROUGHNESS = .85; METALLIC = 0.; v_lit.y = 0.; vec3 V = normalize(wp - CAMERA_POSITION_WORLD); float th = pow(max(dot(V, g_sun), 0.), 3.); FINISH(c, n, vec3(0.)) EMISSION += ALBEDO * g_suncol * (th * 1.3 + .30) * v_lit.x; }
#include "light.gdshaderinc"
