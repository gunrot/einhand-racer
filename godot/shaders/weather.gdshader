shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
global uniform float g_time; global uniform vec3 g_camv; global uniform vec3 g_c1; uniform float snow; uniform float inside = 0.; global uniform vec4 g_grid; global uniform sampler2D t_height : filter_linear, repeat_disable;
varying vec2 u; varying float a;
void vertex(){ u = VERTEX.xy; vec3 s = INSTANCE_CUSTOM.rgb, bx = vec3(34., 18., 34.), vel = snow > .5 ? vec3(1.2, -2.2 - s.x, .6) : vec3(.8, -15., .4); vec3 p = s * bx + vel * g_time; if (snow > .5) p.x += sin(g_time * 1.3 + s.y * 40.) * .4;
  p = mod(p - CAMERA_POSITION_WORLD, bx) - bx * .5; float l = length(p); a = (1. - smoothstep(9., 17., l)) * smoothstep(.8 + inside * 1.5, 2.5 + inside * 1.7, l); p += CAMERA_POSITION_WORLD; a *= 1. - smoothstep(2., 4., textureLod(t_height, (p.xz - g_grid.xy) * g_grid.zw, 0.).r - p.y); vec3 st = (vel - g_camv) * (snow > .5 ? .010 : .016);
  vec4 c = VIEW_MATRIX * vec4(p, 1.), e = VIEW_MATRIX * vec4(p + st, 1.); vec2 d = e.xy - c.xy; float dl = length(d); vec2 dn = dl > 1e-4 ? d / dl : vec2(0., 1.); float w = snow > .5 ? .030 : .008;
  c.xyz += (e.xyz - c.xyz) * u.y * .5; c.xy += dn * u.y * w + vec2(-dn.y, dn.x) * u.x * w; POSITION = PROJECTION_MATRIX * c; }
void fragment(){ float r = snow > .5 ? (1. - smoothstep(.3, 1., length(u))) * .8 : (1. - abs(u.x)) * .46; ALBEDO = snow > .5 ? g_c1 * .7 + .42 : vec3(.55, .60, .70); ALPHA = r * a; }
