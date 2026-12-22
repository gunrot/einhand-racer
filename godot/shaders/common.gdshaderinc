// Gemeinsames Licht: Dunst, gebackener Sonnenschatten, Straßenlampen, Scheinwerfer.
global uniform vec3 g_sun; global uniform vec3 g_suncol; global uniform vec3 g_a0; global uniform vec3 g_a1; global uniform float g_fogk;
global uniform vec4 g_grid; global uniform vec3 g_headp; global uniform vec3 g_headd; global uniform float g_headi; global uniform float g_time;
global uniform sampler2D t_bake : filter_linear, repeat_disable; global uniform sampler2D t_height : filter_linear, repeat_disable; global uniform sampler2D t_noise : filter_linear_mipmap_anisotropic, repeat_enable;
vec3 air_color(vec3 d){ float s = max(dot(d, g_sun), 0.); vec3 c = mix(g_a0, g_a1, .25 + .55 * s * s); return c * .62 + g_suncol * (.42 * pow(s, 8.) + .5 * pow(s, 48.)); }
float fog_amount(vec3 p, vec3 cam){ float l = length(p - cam), dy = p.y - cam.y; float hf = clamp((1. - exp(-dy * .006)) / (dy * .006 + 1e-4), .1, 3.); return 1. - exp(-l * .00042 * g_fogk * exp(-max(cam.y, 0.) * .004) * hf); }
vec3 fog_tint(float f){ return mix(vec3(1.), exp(-vec3(.8, 1., 1.3) * f * 1.5), .5); }
vec3 apply_fog(vec3 c, vec3 p, vec3 cam){ float f = fog_amount(p, cam); vec3 t = fog_tint(f); f = min(f * 1.02, .94); return c * t * (1. - f) + air_color(normalize(p - cam)) * f; }
#define tx(T, U) texture(T, vec2((U).x, 1. - (U).y)) // Bilder liegen mit v nach oben
