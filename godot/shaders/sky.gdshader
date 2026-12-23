shader_type sky;
uniform float disc = 1.; uniform sampler2D pan : filter_linear, repeat_enable; global uniform vec3 g_sun; global uniform vec3 g_suncol;
void sky(){ vec3 d = EYEDIR; vec2 u = vec2(atan(d.x, -d.z) / TAU + .5, .5 - asin(clamp(d.y, -1., 1.)) / PI); COLOR = textureLod(pan, u, 0.).rgb; if (!AT_CUBEMAP_PASS) COLOR += g_suncol * disc * 60. * smoothstep(.99978, .99992, dot(d, g_sun)); }
