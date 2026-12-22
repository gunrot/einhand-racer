#include "common.gdshaderinc"
varying vec3 wp; varying vec2 v_lit; // x = Sonne aus gebackenem Schatten, y = Klarlack
// liefert Umgebungslicht-Anteil (x), Tunnel (y), Lampe (z) am Weltpunkt
vec4 bake_at(vec3 p){ vec2 g = (p.xz - g_grid.xy) * g_grid.zw; vec3 bk = texture(t_bake, g).rgb; float hh = texture(t_height, g).r; float lift = clamp((p.y - hh) * .05, 0., 1.);
  float tun = smoothstep(4., 8., hh - p.y); float s = mix(bk.r, 1., lift * .6) * (1. - tun); float ao = mix(bk.g, 1., lift) * (1. - .93 * tun); return vec4(smoothstep(0., .75, s), ao, tun, bk.b * (.35 + bk.b) * 2.3 * exp(-max(p.y - hh - 3., 0.) * .12) * (1. - tun)); }
vec3 extra_light(vec3 p, vec3 n, vec4 b){ vec3 e = b.z * vec3(1., .52, .20) * .55; if (g_headi > 0.) { e += vec3(1., .66, .34) * b.w * (.30 + .70 * clamp(n.y, 0., 1.)); vec3 L = p - g_headp; float dl = length(L); L /= dl; float cn = smoothstep(.87, .99, dot(L, g_headd)); e += vec3(1., .95, .84) * g_headi * cn * 9. / (4. + dl * dl * .012) * (.10 + .8 * max(dot(n, -L), 0.)); } return e; }
float ggx(float nh, float a){ float a2 = a * a, d = nh * nh * (a2 - 1.) + 1.; return a2 / (PI * d * d); }
float vis(float nl, float nv, float a){ float a2 = a * a; return .5 / max(nl * sqrt(a2 + (1. - a2) * nv * nv) + nv * sqrt(a2 + (1. - a2) * nl * nl), 1e-5); }
// Abschluss für fragment(): Dunst, Umgebungsverdeckung, Zusatzlicht
#define FINISH(ALB, NW, EMI) { vec4 bk_ = bake_at(wp); v_lit.x = bk_.x; float f_ = fog_amount(wp, CAMERA_POSITION_WORLD); vec3 t_ = fog_tint(f_); ALBEDO = (ALB) * t_; AO = bk_.y; EMISSION = ((EMI) + (ALB) * extra_light(wp, NW, bk_)) * t_; FOG = vec4(air_color(normalize(wp - CAMERA_POSITION_WORLD)), min(f_ * 1.02, .94)); }
