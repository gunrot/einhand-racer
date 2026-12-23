shader_type spatial;
render_mode cull_disabled;
// Innenraum: Innen fällt kein direktes Sonnenlicht ein, nur ein Rest als Aufhellung; dafür mehr Umgebungslicht
#include "surface.gdshaderinc"
uniform vec3 tint; uniform float rough; uniform float metal;
varying vec3 nw0;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; nw0 = MODEL_NORMAL_MATRIX * NORMAL; }
void fragment(){ vec4 b = bake_at(wp); v_lit = vec2(b.x, 0.); vec3 e = b.z * vec3(1., .52, .20) * .55 + vec3(1., .66, .34) * b.w * .12 * step(.01, g_headi); ALBEDO = tint; ROUGHNESS = rough; METALLIC = metal; AO = b.y * 2.1; EMISSION = tint * e; }
void light(){ float nl = max(dot(NORMAL, LIGHT), 0.); DIFFUSE_LIGHT += LIGHT_COLOR * v_lit.x * nl * .10 / PI; }
