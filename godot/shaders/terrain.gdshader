shader_type spatial;
#include "surface.gdshaderinc"
uniform sampler2D t_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_rock_n : filter_linear_mipmap, repeat_enable; uniform sampler2D t_grass : filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_grass_n : filter_linear_mipmap, repeat_enable;
uniform vec3 rock_a; uniform vec3 rock_b; uniform vec3 dry; uniform vec3 grn; uniform vec3 soil; uniform vec3 sand; uniform vec3 gravel; uniform vec2 gmix; uniform vec2 slope; uniform float snow; uniform float banded; uniform float ice; uniform float map = 0.; uniform sampler2D t_green : filter_linear;
varying vec3 nw0; varying float vroad;
void vertex(){ wp = VERTEX; nw0 = NORMAL; vroad = UV2.x; }
void fragment(){ vec3 n = normalize(nw0), p = wp; float dist = length(p - CAMERA_POSITION_WORLD);
  vec3 no = texture(t_noise, p.xz * .0035).rgb, nf = texture(t_noise, p.xz * .031).rgb; float big = no.r, fine = nf.g;
  vec3 w = pow(abs(n), vec3(4.)); w /= w.x + w.y + w.z; float sc = .085;
  vec3 r1 = tx(t_rock, p.zy * sc).rgb * w.x + tx(t_rock, p.xz * sc).rgb * w.y + tx(t_rock, p.xy * sc).rgb * w.z;
  vec3 r2 = tx(t_rock, p.zy * sc * .17).rgb * w.x + tx(t_rock, p.xz * sc * .17).rgb * w.y + tx(t_rock, p.xy * sc * .17).rgb * w.z;
  float rl = dot(r1, vec3(.4)) * 3.2, rl2 = dot(r2, vec3(.4)) * 3.2; float strat = texture(t_noise, vec2((p.y + big * 26.) * .021, big * .4)).r; if (banded > .5) strat = smoothstep(.30, .70, strat) * .8 + .2 * texture(t_noise, vec2(p.y * .11 + big, .3)).g;
  vec3 rock = mix(rock_a, rock_b, strat) * (.35 + .55 * rl) * (.55 + .5 * rl2);
  vec3 nx = tx(t_rock_n, p.zy * sc).xyz * 2. - 1., ny = tx(t_rock_n, p.xz * sc).xyz * 2. - 1., nz = tx(t_rock_n, p.xy * sc).xyz * 2. - 1.;
  vec3 rn = normalize(n + (vec3(0., nx.y, nx.x) * w.x + vec3(ny.x, 0., ny.y) * w.y + vec3(nz.x, nz.y, 0.) * w.z) * 1.3);
  float gt = tx(t_grass, p.xz * .23).r, gt2 = tx(t_grass, p.xz * .049).r; vec3 gn = tx(t_grass_n, p.xz * .23).xyz * 2. - 1.;
  vec3 gr = mix(dry, grn, smoothstep(gmix.x, gmix.y, big * .7 + fine * .3)) * (.5 + .75 * gt) * (.6 + .55 * gt2); gr = mix(gr, soil * (.55 + .6 * gt), smoothstep(.55, .70, nf.r) * .8);
  float st = n.y + (rl - .8) * .10 + (fine - .5) * .16, kr = 1. - smoothstep(slope.y, slope.x, st);
  float beach = (1. - smoothstep(1.6, 3.6, p.y + (fine - .5) * 2.)) * (1. - kr); gr = mix(gr, sand * (.8 + .3 * gt), beach);
  if (map > 0.) { float gm = smoothstep(.35, .65, texture(t_green, (p.xz + vec2(1700., 1300.)) / vec2(3400., 2600.)).r + (fine - .5) * .4); gr = mix(mix(vec3(.23, .215, .19), vec3(.31, .285, .25), fine) * (.55 + .6 * gt), gr, gm); kr = 0.; }   // Stadt: Pflaster, nur Parks sind grün
  float gv = vroad * smoothstep(.28, .6, vroad + (fine - .5) * .9); gr = mix(gr, gravel * (.6 + .55 * gt), gv * (1. - kr));
  vec3 c = mix(gr, rock, kr); float ro = mix(.96, .82, kr); float sn = smoothstep(snow - 45., snow + 45., p.y + (big - .5) * 90.) * smoothstep(.50, .72, n.y + (fine - .5) * .35 + (rl - .8) * .08); c = mix(c, vec3(.72, .76, .85) * (.86 + .2 * gt), sn); kr *= 1. - .8 * sn; ro = mix(ro, .62, sn);
  float wet = (1. - smoothstep(.2, 1.6, p.y)) * (1. - ice); c *= 1. - .55 * wet; ro = mix(ro, .35, wet);
  vec3 g = mix(normalize(n + vec3(gn.x, 0., gn.y) * .55 * (1. - smoothstep(20., 120., dist))), rn, kr); g = normalize(mix(g, n, smoothstep(200., 900., dist) * .6));
  NORMAL = normalize((VIEW_MATRIX * vec4(g, 0.)).xyz); ROUGHNESS = ro; METALLIC = 0.; v_lit.y = 0.; FINISH(c, g, vec3(0.)) }
#include "light.gdshaderinc"
