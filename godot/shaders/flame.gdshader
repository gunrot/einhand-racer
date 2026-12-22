shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_add;
global uniform float g_time; uniform float k = 0.; varying float z;
void vertex(){ z = .5 - VERTEX.y; VERTEX.xz *= 1. + z * .36 * sin(g_time * 71. + z * 9.); VERTEX.y = -z * k * (1.1 + .25 * sin(g_time * 93.)); }
void fragment(){ ALBEDO = mix(vec3(.45, .75, 1.6), vec3(1.6, .42, .08), smoothstep(.05, .6, z)) * (1. - z) * 3.2 * k; }
