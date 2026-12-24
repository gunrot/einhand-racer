shader_type spatial;
#include "surface.gdshaderinc"
uniform sampler2D t_as : filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_as_n : filter_linear_mipmap_anisotropic, repeat_enable; uniform vec3 edge; uniform float wet; uniform float ice; uniform float night; uniform float map = 0.; uniform vec2 ped; uniform vec2 zones[12]; uniform float dark = 1.;
varying vec3 nw0; varying vec2 vt;
void vertex(){ wp = VERTEX; nw0 = NORMAL; vt = UV2; }
float ln(float d, float w, float a){ return clamp((w - abs(d)) / a + .5, 0., 1.) * min(1., 2. * w / a + .15); }
void fragment(){ float d = UV.x, l = UV.y, fw = fwidth(UV.x) + 1e-5; vec2 q = wp.xz; vec3 no = texture(t_noise, q * .013).rgb, n2 = texture(t_noise, vec2(l * .011, d * .16)).rgb;
  float g1 = tx(t_as, q * .37).r, g2 = tx(t_as, q * .083 + .37).r, g = g1 * .7 + g2 * .3; vec3 c = mix(vec3(.125, .120, .120), vec3(.185, .172, .160), no.r) * (.42 + .8 * g);
  float lane = abs(fract((d + 7.4) / 3.7) - .5) * 3.7, tr = 1. - smoothstep(0., .55, abs(lane - .82)); c *= 1. - .20 * tr; float ro = mix(.80, .60, tr * .8) + (g1 - .75) * .35 - .10 * smoothstep(.45, .65, n2.r);
  float pa = smoothstep(.61, .625, textureLod(t_noise, vec2(floor(l / 9.) * .137, floor((d + 7.4) / 3.7) * .31), 0.).g) * step(abs(d), 7.3); c *= 1. - .22 * pa;
  float wear = smoothstep(.18, .62, g1 * .55 + no.g * .5 + .06), dash = step(fract(l / 12.), .42); float m = max(ln(abs(d) - 7.35, .075, fw), ln(abs(d) - 3.7, .06, fw) * dash); m = max(m, ln(abs(d) - .13, .055, fw)); if (map > 0.) for (int i = 0; i < 12; i++) m *= 1. - smoothstep(zones[i].x, zones[i].x + 5., l) * smoothstep(zones[i].y, zones[i].y - 5., l);   // Kreuzungsflächen ohne Markierung
  vec3 mc = abs(d) < 1. && map < .5 ? vec3(.62, .40, .10) : vec3(.62, .60, .55); c = mix(c, mc * (.7 + .4 * g), m * wear * .92); ro = mix(ro, .55, m * wear);
  float ed = smoothstep(7.7, 8.5, abs(d) + (no.g - .5) * 1.4); c = mix(c, edge * (.5 + .6 * g), ed * .75); ro = clamp(mix(ro, .95, ed), .3, 1.);
  if (map > 0.) { float pz = smoothstep(ped.x - 5., ped.x, l) * smoothstep(ped.y + 5., ped.y, l);   // Fußgängerzone: Granitplatten mit Läuferbändern
    vec2 pg = vec2(d / .7, l / .45); pg.x += .5 * mod(floor(pg.y), 2.); vec2 pf = fract(pg), pw = fwidth(vec2(d / .7, l / .45)); float fade = 1. - clamp(max(pw.x, pw.y) * 1.4 - .3, 0., 1.), jo = 1. - min(smoothstep(0., .05 + pw.x, min(pf.x, 1. - pf.x)), smoothstep(0., .07 + pw.y, min(pf.y, 1. - pf.y))); float hs = fract(sin(dot(floor(pg), vec2(12.9898, 78.233))) * 43758.5453);
    float ba = max(step(abs(fract(l / 11.) - .5), .045), step(abs(abs(d) - 4.6), .28)); vec3 pc = mix(vec3(.36, .335, .30), vec3(.20, .185, .175), ba) * (.84 + .3 * mix(.5, hs, fade)) * (.72 + .4 * g) * (1. - .32 * jo * fade); c = mix(c, pc, pz); ro = mix(ro, .72, pz); c *= dark; }
  vec3 an = tx(t_as_n, q * .37).xyz * 2. - 1.; vec3 gn = vec3(an.x, 0., an.y) * .5 * (1. - smoothstep(8., 60., length(wp - CAMERA_POSITION_WORLD))), lamp = vec3(0.);
  if (wet > 0.) { float pu = smoothstep(.40, .62, no.r * .6 + no.g * .3 + .1 * g1) * wet; c *= 1. - .5 * wet; ro = mix(ro, mix(.34, .07, pu), wet); gn *= 1. - pu; }
  if (ice > 0.) { float sn = clamp(smoothstep(.40, .62, abs(lane - .82) * .55 + no.r * .5 + no.g * .28 - .1) * .85 + smoothstep(6.4, 7.8, abs(d) + no.g * 1.2), 0., 1.); c = mix(c * .8, vec3(.66, .70, .80) * (.8 + .25 * g), sn * .82); ro = mix(.32, .7, sn); }
  if (night > 0.) { vec3 V = normalize(wp - CAMERA_POSITION_WORLD); vec3 v = vec3(-V.x * vt.y + V.z * vt.x, V.y, V.x * vt.x + V.z * vt.y); v.x += an.x * .05 + (no.g - .5) * .05; v = normalize(vec3(v.x, -v.y, v.z)); float k0 = floor(l / 28.);
    for (int i = 0; i < 6; i++) for (int e = 0; e < 2; e++) { vec3 L = vec3((e == 0 ? 9.2 : -9.2) - d, 5.5, (k0 + float(i) + (v.z > 0. ? 0. : -5.)) * 28. - l); float ll = length(L); L /= ll; float dx = v.x - L.x, dy = v.y - L.y; lamp += vec3(1., .60, .28) * exp(-dx * dx * 900. - dy * dy * (dy > 0. ? 26. : 60.)) / (1. + ll * .02); } lamp *= .55 * (.35 + pow(max(1. - abs(V.y), 0.), 4.)) * (.5 + .5 * smoothstep(.35, .6, no.r)); }
  vec3 nn = normalize(normalize(nw0) + gn); NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.)).xyz); ROUGHNESS = ro; METALLIC = 0.; v_lit.y = 0.; FINISH(c, nn, lamp) }
#include "light.gdshaderinc"
