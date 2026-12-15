extends RefCounted
## Shader-Quelltexte; keine Abhängigkeit von den Grafik-Erzeugern.



# ---------------------------------------------------------------- Autos
const PAINT_SHADER := """
shader_type spatial;
uniform vec3 base_color : source_color = vec3(1.0);
// Vorgetäuschte Umgebungsspiegelung wie bei Burnout: Himmel oben, heller Horizont, dunkler Boden und eine
// Silhouette aus Bäumen/Häusern, die mit der gefahrenen Strecke (env_scroll) über den Lack zieht.
uniform vec3 env_sky : source_color = vec3(0.62, 0.74, 0.90);
uniform vec3 env_horizon : source_color = vec3(0.92, 0.90, 0.86);
uniform vec3 env_ground : source_color = vec3(0.09, 0.09, 0.10);
uniform vec3 env_sil : source_color = vec3(0.16, 0.20, 0.14);
uniform float env_strength = 0.6;
uniform float env_scroll = 0.0;
uniform float glass_amount = 0.0;   // 1 = Scheibe (Modellautos ohne Vertexfarben)
float hash1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float vnoise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f));
}
varying float local_y;
varying vec3 local_p;
void vertex() {
	local_y = VERTEX.y;
	local_p = VERTEX;
}
void fragment() {
	vec3 vc = COLOR.rgb;
	// nach unten gewandte Flächen spiegeln die Straße, nicht den hellen Himmel; unten etwas Bodenschatten
	float down = 0.5 * smoothstep(0.10, -0.75, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	float ao = mix(0.72, 1.0, smoothstep(0.12, 0.40, local_y));
	// Scheiben sind in den Vertexfarben dunkelblau codiert: dort glänzt es wie Glas
	float gl = max(smoothstep(0.025, 0.07, vc.b - vc.r), glass_amount);
	vec3 paint = base_color * vc;
	vec3 glass = vec3(0.020, 0.028, 0.034);   // fast schwarzes Glas, lebt von der Spiegelung
	ALBEDO = mix(paint, glass, gl) * ao;
	// Lack: Metallic-Grundierung unter einer glatten Klarlackschicht, Glas fast spiegelglatt
	METALLIC = mix(0.18, 0.0, gl);
	SPECULAR = mix(0.50, 0.85, gl) * mix(1.0, 0.2, down);
	ROUGHNESS = mix(0.32, 0.04, gl);
	CLEARCOAT = (1.0 - gl) * (1.0 - down);
	CLEARCOAT_ROUGHNESS = 0.06;
	// GHOST_ALPHA
	// Flachwinkel-Reflexion: Scheiben und Lack bekommen einen hellen Rand
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float h = r.y;
	vec3 env = mix(env_ground, env_horizon, smoothstep(-0.10, 0.03, h));   // Horizontlinie, leicht weich
	env = mix(env, env_sky, smoothstep(0.05, 0.60, h));
	// Silhouette knapp über dem Horizont: seitlich gespiegelt zieht sie nach hinten weg
	float along = r.z / max(abs(r.x), 0.25);
	float top = 0.05 + 0.13 * vnoise(along * 2.0 + env_scroll * 0.22) + 0.05 * vnoise(along * 9.0 + env_scroll * 0.9);
	float sil = smoothstep(-0.01, 0.01, h) * (1.0 - smoothstep(top - 0.015, top + 0.015, h)) * smoothstep(0.2, 0.6, abs(r.x));
	env = mix(env, env_sil, sil * 0.85);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	// Lack: Spiegelung begrenzt, damit die Farbe auch an flach angesehenen Seiten erhalten bleibt
	float refl = mix(min(0.05 + 0.40 * fres, 0.38), 0.22 + 0.70 * fr, gl);
	// Glas: diagonaler Glanzstreifen
	float streak = smoothstep(0.55, 0.95, sin((local_p.x * 1.1 + local_p.y * 2.2 + local_p.z * 0.7) * 2.6)) * gl;
	env += vec3(0.55) * streak;
	EMISSION = (vec3(0.30, 0.34, 0.40) * fr * mix(0.05, 0.04, gl) + env * refl * env_strength) * ao * (1.0 - 0.7 * down);
}
"""


## Asphalt -> biome shoulder -> terrain, all in one opaque surface.
const ROAD_SHOULDER_SHADER := """
shader_type spatial;
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terrain_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 road_tint = vec3(0.078, 0.084, 0.089);
uniform vec3 wet_road_tint = vec3(0.040, 0.045, 0.051);
uniform vec3 gravel_tint = vec3(0.18, 0.17, 0.133);
uniform vec3 terrain_tint = vec3(0.084, 0.233, 0.022);
uniform float shoulder_width = 3.6;
uniform float edge_drop = 0.32;
uniform float segment_length = 8.6;
uniform float wet = 0.0;
void vertex() {
	VERTEX.y -= smoothstep(0.48, 1.0, UV.x) * edge_drop;
}
void fragment() {
	vec2 uv = vec2(UV.x * shoulder_width, UV.y * segment_length);
	float n = texture(grain, uv * 0.65).r;
	float grit = texture(grain, uv * 3.5).r;
	float edge = UV.x + (n - 0.75) * 0.10;
	float gravel = smoothstep(0.10, 0.27, edge);
	float grass = smoothstep(0.55, 0.94, edge + (grit - 0.75) * 0.16);
	// Linear equivalents of the StandardMaterial3D road/ground tints.
	vec3 road_c = texture(asphalt, uv / 2.5).rgb * mix(road_tint, wet_road_tint, wet);
	vec3 gravel_c = gravel_tint * (0.68 + grit * 0.35) * mix(1.0, 0.73, wet);
	vec3 grass_c = terrain_tint * texture(terrain_grain, uv / (segment_length * 0.5)).rgb * mix(1.0, 0.70, wet);   // nahtlos je Stück
	ALBEDO = mix(mix(road_c, gravel_c, gravel), grass_c, grass);
	ROUGHNESS = mix(mix(0.92, 0.98, gravel), mix(0.32, 0.80, gravel), wet);
}
"""


const ALPINE_SHOULDER_SHADER = ROAD_SHOULDER_SHADER


## Gebirge am Horizont: ein Shader rechnet pro Pixel ein echtes 3D-Gelände aus (Raymarching).
## Dadurch gibt es Grate, Täler, Schattenwurf, Wald, Fels, Schnee und Dunst, ohne ein einziges Dreieck.
const MOUNTAIN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float desert = 0.0;
uniform float snowy = 0.0;
uniform float alpine = 0.0;
uniform float night = 0.0;
uniform float rain = 0.0;
uniform float live = 0.0;   // 1 = Farben folgen Sky3D (night stufenlos, Dunst immer aus haze_c)
uniform float sky_light = 1.0;
uniform int max_steps = 80;
uniform int sh_steps = 14;
uniform float step_k = 1.0;
uniform vec3 haze_c = vec3(0.66, 0.73, 0.82);
uniform sampler2D hash_lut : filter_nearest, repeat_disable;
uniform bool bake = false;          // true: rechnet die ganze Fläche in eine Textur (MountainBake), Blick von bake_eye
uniform vec3 bake_eye = vec3(0.0, 3.0, 8.2);
uniform float bake_scale = 0.5;     // Reserve über 1,0 für helle Schneehänge in der 8-Bit-Textur

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (bake) {   // die Fläche füllt genau den Back-Viewport, Textur-UV = Mesh-UV
		POSITION = vec4(UV.x * 2.0 - 1.0, UV.y * 2.0 - 1.0, 0.5, 1.0);   // Clip-Raum von Godot: y nach unten wie die UV
	}
}

float hash(vec2 p) {
	ivec2 cell = ivec2(p);
	if (any(lessThan(cell, ivec2(-256))) || any(greaterThan(cell, ivec2(255)))) {
		p = fract(p * vec2(123.34, 456.21));
		p += dot(p, p + 45.32);
		return fract(p.x * p.y);
	}
	return texelFetch(hash_lut, cell + ivec2(256), 0).r;
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float terrain(vec2 p, int oct) {
	float m = (alpine > 0.5 || desert > 0.5) ? smoothstep(520.0, 2000.0, length(p)) : smoothstep(900.0, 3300.0, length(p));   // Alpen: Flanken beginnen viel näher
	vec2 q = p + vec2(137.0, 311.0);
	float massif = 0.25 + 0.75 * smoothstep(0.25, 0.75, vnoise(q * 0.0006));
	float h = 0.0;
	float a = 0.5;
	float f = 0.0011;
	float prev = 1.0;
	for (int i = 0; i < oct; i++) {
		float n = vnoise(q * f + float(i) * 7.3);
		float r = 1.0 - abs(2.0 * n - 1.0);
		r = r * r;
		h += a * r * prev;
		prev = clamp(r * 2.0, 0.3, 1.0);   // Feinheiten vor allem auf den Graten
		f *= 2.07;
		a *= 0.5;
	}
	if (desert > 0.5) {
		// Tafelberge: Höhe in Stufen mit steilen Kanten
		float hh = 640.0 * m * massif * h;
		float st = hh / 55.0;
		hh = (floor(st) + smoothstep(0.55, 1.0, fract(st))) * 55.0;
		return -6.0 + hh;
	}
	return -6.0 + (alpine > 0.5 ? 1150.0 : 820.0) * m * massif * h;
}

vec3 srgb(vec3 c) {
	return pow(c, vec3(2.2));
}

void fragment() {
	vec3 ro = bake ? bake_eye : CAMERA_POSITION_WORLD;
	vec3 rd = normalize(wpos - ro);
	float t = 500.0;
	float mind = 1e9;
	float tmin = t;
	bool hit = false;
        // Coarse presets trace a smoother height field rather than skipping
        // thin ridges with large strides. Fewer noise octaves offset the search.
        int trace_octaves = max_steps <= 40 ? 2 : (max_steps <= 58 ? 3 : 4);
	for (int i = 0; i < 80; i++) {
		if (i >= max_steps) {
			break;
		}
		vec3 p = ro + rd * t;
                float d = p.y - terrain(p.xz, trace_octaves);
		float rel = d / t;
		if (rel < mind) {
			mind = rel;
			tmin = t;
		}
		if (d < t * 0.0008) {
			hit = true;
			break;
		}
		if (p.y > 1000.0 && rd.y > 0.0) {
			break;
		}
                t += max(d * 0.45, t * 0.004) * min(step_k, 1.0);
		if (t > 9000.0) {
			break;
		}
	}
        // Nearly horizontal rays can exhaust the adaptive budget above low
        // foothills before reaching the massif. Search the remaining distance
        // instead of treating an unfinished trace as empty sky.
        if (!hit && t < 9000.0 && rd.y < 0.16) {
                float start = t;
                float previous = t;
                int search_steps = clamp(max_steps / 4, 10, 20);
                for (int i = 1; i <= 20; i++) {
                        if (i > search_steps) { break; }
                        float probe = mix(start, 9000.0, float(i) / float(search_steps));
                        vec3 sample_p = ro + rd * probe;
                        if (sample_p.y <= terrain(sample_p.xz, trace_octaves)) {
                                float lo = previous;
                                float hi = probe;
                                for (int j = 0; j < 5; j++) {
                                        float mid = (lo + hi) * 0.5;
                                        vec3 mp = ro + rd * mid;
                                        if (mp.y <= terrain(mp.xz, trace_octaves)) { hi = mid; }
                                        else { lo = mid; }
                                }
                                t = hi;
                                hit = true;
                                break;
                        }
                        previous = probe;
                }
        }
        float tt = hit ? t : tmin;
	vec3 p = ro + rd * tt;
	float e = max(tt * 0.0022, 6.0);
	vec3 n = normalize(vec3(
		terrain(p.xz - vec2(e, 0.0), 5) - terrain(p.xz + vec2(e, 0.0), 5),
		2.0 * e,
		terrain(p.xz - vec2(0.0, e), 5) - terrain(p.xz + vec2(0.0, e), 5)));
	float alt = p.y;
	float slope = 1.0 - n.y;
	float nz = vnoise(p.xz * 0.012) * 0.5 + vnoise(p.xz * 0.05) * 0.3 + vnoise(p.xz * 0.2) * 0.2;
	vec3 forest = srgb(vec3(0.10, 0.16, 0.12));
	vec3 meadow = srgb(alpine > 0.5 ? vec3(0.30, 0.46, 0.17) : vec3(0.27, 0.33, 0.19));
	vec3 rock = srgb(vec3(0.40, 0.36, 0.33));
	vec3 snow = srgb((snowy > 0.5 || alpine > 0.5) ? vec3(0.92, 0.95, 0.99) : vec3(0.80, 0.83, 0.88));
	vec3 alb = mix(meadow, forest, smoothstep(10.0, 90.0, alt + (nz - 0.5) * 80.0));
	float rock_amt = max(smoothstep(210.0, 340.0, alt + (nz - 0.5) * 150.0), smoothstep(0.30, 0.55, slope + (nz - 0.5) * 0.25));
	alb = mix(alb, rock * (0.75 + 0.5 * nz), clamp(rock_amt, 0.0, 1.0));
	float s_lo = snowy > 0.5 ? 15.0 : (alpine > 0.5 ? 190.0 : 360.0);
	float s_hi = snowy > 0.5 ? 140.0 : (alpine > 0.5 ? 330.0 : 430.0);
	float snow_amt = smoothstep(s_lo, s_hi, alt + (nz - 0.5) * 110.0) * (1.0 - smoothstep(0.45, 0.85, slope + (nz - 0.5) * 0.2));
	alb = mix(alb, snow, snow_amt);
	if (desert > 0.5) {
		// Sandstein in Schichten: rotbraun, orange und helle Sandkanten auf den Plateaus
		float band = 0.5 + 0.5 * sin(alt * 0.19 + nz * 4.0);
		vec3 c1 = srgb(vec3(0.58, 0.27, 0.16));
		vec3 c2 = srgb(vec3(0.84, 0.55, 0.32));
		vec3 c3 = srgb(vec3(0.80, 0.68, 0.46));
		alb = mix(c1, c2, band) * (0.8 + 0.4 * nz);
		alb = mix(alb, c3, smoothstep(0.30, 0.05, slope));
	}

	vec3 L = normalize(vec3(-0.55, 0.42, 0.40));
	float diff = max(dot(n, L), 0.0);
	float sh = 1.0;
	for (int i = 1; i < 14; i++) {
		if (i > sh_steps) {
			break;
		}
		float s = 25.0 + float(i) * 55.0;
		vec3 sp = p + L * s;
		float dh = sp.y - terrain(sp.xz, 3);
		sh = min(sh, clamp(5.0 * dh / s, 0.0, 1.0));
	}
	vec3 sun = desert > 0.5 ? vec3(1.0, 0.80, 0.58) : vec3(1.0, 0.92, 0.78);
	vec3 amb = (desert > 0.5 ? srgb(vec3(0.78, 0.62, 0.50)) : srgb(vec3(0.50, 0.58, 0.72))) * (0.55 + 0.45 * n.y);
	vec3 col = alb * (amb * 0.9 + sun * diff * sh * 1.25);
	vec3 ncol = alb * (srgb(vec3(0.07, 0.10, 0.22)) + srgb(vec3(0.30, 0.40, 0.70)) * diff * sh * 0.30);
	col = mix(col, ncol, clamp(night, 0.0, 1.0));
	col *= sky_light;

	// Dunst: je weiter weg und je tiefer, desto dichter (Talnebel)
	col = mix(col, vec3(dot(col, vec3(0.333))) * 0.8, rain * 0.6);
	float fogamt = 1.0 - exp(-tt * (0.00035 + 0.0022 * exp(-max(alt, 0.0) * 0.012)) * (desert > 0.5 ? 0.55 : 1.0) * (1.0 + rain * 2.5));
	vec3 haze = (night > 0.5 || live > 0.5) ? srgb(haze_c) : (desert > 0.5 ? srgb(vec3(0.90, 0.70, 0.50)) : srgb(haze_c));
	col = mix(col, haze, clamp(fogamt, 0.0, 1.0));

	if (live > 0.5) {
                // Keep terrain hits opaque: fading their alpha exposes sky through
                // foreground foothills even when a taller mountain stands behind.
                col = mix(haze, col, smoothstep(-5.0, 45.0, alt));
	}
        ALBEDO = col * (bake ? bake_scale : 1.0);
        // Keep the accepted-hit threshold continuous so grazing rays do not
        // flicker between opaque terrain and transparent sky as the camera moves.
        ALPHA = 1.0 - smoothstep(0.0008, 0.0016, mind);
}
"""


## Wiese: Boden-Textur mit Normalen und Rauheit wie ein StandardMaterial3D, dazu große Farbflecken (trockenere,
## sattere Stellen) in einem Durchgang. Koordinaten der Flecken an der Strecke verankert (course_distance).
const GRASS_SHADER := """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.3, 0.5, 0.2);
uniform vec2 uv_scale = vec2(1.0);
uniform float rough = 0.95;
uniform float normal_depth = 0.2;
uniform float course_distance = 0.0;
uniform float strength = 1.0;
uniform vec3 dry = vec3(1.12, 1.02, 0.70);    // trockene, gelbliche Stellen
uniform vec3 lush = vec3(0.74, 0.90, 0.70);   // satte, dunklere Stellen
varying vec2 q;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	q = vec2(wp.x, wp.z - course_distance);
	UV *= uv_scale;
}
void fragment() {
	float n = texture(noise, q / 90.0).r * 0.6 + texture(noise, q / 27.0 + 0.31).r * 0.4;
	vec3 patch = mix(lush, dry, smoothstep(0.40, 0.62, n));
	patch *= 0.90 + 0.10 * texture(noise, q / 7.0 + 0.7).r;
	patch = mix(vec3(1.0), patch, clamp(strength, 0.0, 1.0));
	// Fotoboden an der Strecke verankert (alle 3,5 m wiederholt): keine Nähte zwischen den Bodenstücken
	vec2 tuv = q / 3.5;
	ALBEDO = tint * texture(albedo_tex, tuv).rgb * patch;
	NORMAL_MAP = texture(normal_tex, tuv).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = rough * texture(rough_tex, UV).r;
}
"""


## Zeigt die gebackenen Berge (MountainBake): vormultipliziertes Alpha, Helligkeit wieder auf 1/bake_scale.
const MOUNTAIN_VIEW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;

uniform sampler2D baked : source_color, filter_linear, repeat_disable;
uniform float gain = 2.0;

void fragment() {
	vec4 t = texture(baked, UV);
	ALBEDO = t.rgb * gain;
	ALPHA = t.a;
}
"""


const LAKE_SHORE_SHADER := """
shader_type spatial;
// Road and terrain shadow maps cut the shallow basin into dark rectangular
// panels at their boundaries. Keep diffuse light without those projected maps.
render_mode fog_disabled, shadows_disabled;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 grass : source_color = vec3(0.28, 0.39, 0.19);
uniform vec3 gravel : source_color = vec3(0.55, 0.52, 0.44);
uniform vec3 wet_gravel : source_color = vec3(0.30, 0.34, 0.27);
uniform float wet = 0.0;
uniform bool fine_detail = true;
uniform float course_distance = 0.0;
uniform vec3 haze_c : source_color = vec3(0.78, 0.85, 0.94);
varying vec3 shore_pos;
varying float bank_depth;
float patch(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    vec4 h = fract(sin(vec4(dot(i, vec2(127.1,311.7)), dot(i+vec2(1,0), vec2(127.1,311.7)), dot(i+vec2(0,1), vec2(127.1,311.7)), dot(i+vec2(1,1), vec2(127.1,311.7)))) * 43758.5453);
    return mix(mix(h.x,h.y,f.x), mix(h.z,h.w,f.x), f.y);
}
void vertex() {
    shore_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    shore_pos.z -= course_distance;
    bank_depth = max(0.0, -VERTEX.y - 0.38);
    float clearance = smoothstep(14.0, 24.0, abs(shore_pos.x));
    float shore_curve = smoothstep(0.0, 4.0, bank_depth) * clearance;
    // Continuous across mesh joins; no repeated triangular bays per road piece.
    VERTEX.x += (sin(shore_pos.z * 0.065) * 1.8 + sin(shore_pos.z * 0.13 + 1.7) * 0.6) * shore_curve;
    VERTEX.z += sin(shore_pos.x * 0.075 + 0.8) * 1.2 * shore_curve;
}
void fragment() {
    float broad = patch(shore_pos.xz * 0.11);
    float fine = texture(grain, shore_pos.xz * 0.65).r;
    float grass_mix = 1.0 - smoothstep(0.35, 3.8, bank_depth + (broad - 0.5) * 5.0 + (fine - 0.35) * 1.4);
    float damp = smoothstep(4.8, 7.4, bank_depth + (broad - 0.5) * 1.2);
    vec3 dry = mix(gravel, grass * mix(0.85, 1.12, broad), grass_mix);
    float pebbles = 0.5;
    if (fine_detail) {
        float footprint = length(fwidth(shore_pos.xz * 6.0));
        pebbles = mix(patch(shore_pos.xz * 6.0), 0.5, smoothstep(0.25, 0.8, footprint));
    }
    vec3 color = mix(dry, wet_gravel, damp) * (0.72 + fine * 0.55 + pebbles * 0.32) * mix(1.0, 0.78, wet);
    float haze = 1.0 - exp(-max(length(VERTEX) - 100.0, 0.0) * 0.0016);
    ALBEDO = color * (1.0 - haze);
    EMISSION = haze_c * haze * 0.35;
    ROUGHNESS = mix(mix(0.96, 0.80, wet), 0.65, damp);
    SPECULAR = mix(0.12, 0.28, max(damp, wet * 0.5));
}
"""

const LAKE_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;

uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float wet = 0.0;
uniform bool fine_detail = true;
uniform float course_distance = 0.0;
uniform vec3 deep : source_color = vec3(0.035, 0.22, 0.23);
uniform vec3 shallows : source_color = vec3(0.12, 0.42, 0.34);
uniform vec3 haze_c : source_color = vec3(0.78, 0.85, 0.94);
uniform float haze_k = 0.0016;
uniform float tile = 9.0;
varying vec3 lpos;
varying vec3 lake_world;

void vertex() {
	lpos = VERTEX;
	lake_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lake_world.z -= course_distance;
}

void fragment() {
	// Reconstruct the actual bank below the surface, including its curved edge.
	float depth_sample = texture(scene_depth, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_sample);
	if (CLIP_SPACE_FAR == -1.0) { ndc.z = depth_sample * 2.0 - 1.0; }
	vec4 below = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	// Use vertical water depth, not distance along the viewing ray: cockpit
	// and overhead views must reveal the same strip of submerged gravel.
	float depth = 40.0;
	if (below.w > 0.00001) {
		vec3 bed = below.xyz / below.w;
		depth = clamp((INV_VIEW_MATRIX * vec4(VERTEX - bed, 0.0)).y, 0.0, 40.0);
	}
	// Depth hits on bridge supports are not shallow gravel. Keep the road
	// corridor opaque instead of exposing long submerged pillars as ghost images.
	depth = mix(40.0, depth, smoothstep(14.0, 24.0, abs(lake_world.x)));
	float shore = 1.0 - smoothstep(0.3, 4.5, depth);
	vec2 uv = lake_world.xz / tile;
	// Subpixel waves should fade into a broad highlight rather than sparkle
	// as the low-resolution cockpit camera advances towards the bank.
	float footprint = max(length(dFdx(uv)), length(dFdy(uv)));
	float wave_detail = 1.0 - smoothstep(0.08, 0.35, footprint);
	vec3 wave_a = texture(waves, uv + TIME * vec2(0.004, 0.003)).rgb;
	vec3 wave_b = wave_a;
	if (fine_detail) { wave_b = texture(waves, uv * 1.73 + TIME * vec2(-0.003, 0.004)).rgb; }
	float f = 1.0 - exp(-length(VERTEX) * haze_k);
	float ripple = mix(wave_a.r, wave_b.g, 0.45);
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
	vec3 water = mix(deep, shallows, shore * 0.90);
	// A restrained sky tint, not the environment's reflected mountain/sky image.
	float daylight = clamp(dot(haze_c, vec3(0.2126, 0.7152, 0.0722)) * 2.0, 0.08, 1.0);
	water *= daylight * mix(1.0, 0.82, wet);
	water = mix(water, haze_c * 0.12, fresnel * 0.12);
	float soft_wave = sin(lake_world.x * 0.7 + lake_world.z * 0.45 + TIME * 0.35) * sin(lake_world.z * 0.63 - TIME * 0.22);
	ALBEDO = mix(water * (1.0 + ((ripple - 0.5) * 0.18 + soft_wave * 0.045) * wave_detail), haze_c * 0.28, f);
	// Let wet gravel show through, then build water colour over several metres.
	float edge_width = clamp(fwidth(depth), 0.03, 0.25);
	ALPHA = smoothstep(0.03, 0.65 + edge_width, depth) * mix(0.28, 1.0, smoothstep(0.0, 4.5, depth));
}
"""


# ---------------------------------------------------------------- Laub und Nadeln aus Karten
## Bäume bestehen aus Stamm/Ästen (Fläche 0, Vertexfarben) und vielen Karten mit Blatt- bzw. Nadeltextur
## (Fläche 1). Die Beleuchtung der Karten folgt einer Kugel um die Krone: dadurch wirkt sie weich und rund.
const FOLIAGE_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float cutoff = 0.42;
uniform float snow = 0.0;
uniform float wind = 1.0;
// Fototexturen: Farbton aus der Textur, Helligkeit aus der Vertexfarbe (Selbstverschattung der Krone).
uniform float photo = 0.0;
uniform float photo_gain = 2.0;
// Windschwanken auf der GPU: der Wipfel schwingt stärker als der Fuß, die Blätter flattern zusätzlich.
// Die Phase hängt nur von x ab (z wandert mit dem Laufband und würde flimmern).
void vertex() {
	float h = max(VERTEX.y, 0.0);
	float ph = TIME * 1.6 + NODE_POSITION_WORLD.x * 0.31;
	float sway = sin(ph) * 0.6 + sin(ph * 2.3 + 1.7) * 0.4;
	VERTEX.x += sway * h * 0.018 * wind;
	VERTEX.z += sin(ph * 0.8 + 0.9) * h * 0.010 * wind;
	float rad = length(VERTEX.xz);
	float flutter = sin(TIME * 4.2 + VERTEX.x * 3.1 + VERTEX.z * 2.7 + VERTEX.y * 1.9);
	VERTEX += vec3(flutter, flutter * 0.6, -flutter) * 0.014 * rad * wind;
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec3 lum = vec3(dot(t.rgb, vec3(0.3, 0.5, 0.2)));
	vec3 base = mix(t.rgb * COLOR.rgb, t.rgb * dot(COLOR.rgb, vec3(0.3, 0.5, 0.2)) * photo_gain, photo);
	ALBEDO = mix(base, COLOR.rgb * (0.34 + lum * 0.62), snow);
	// In kleinen Mipmap-Stufen wird das Alpha weicher: anheben, damit ferne Kronen nicht ausdünnen.
	vec2 texel = fwidth(UV) * vec2(textureSize(tex, 0));
	float mip = max(0.0, log2(max(sqrt(texel.x * texel.y), 1.0)));   // Mittel: schräge Karten nicht zu dicht
	ALPHA = clamp(t.a * (1.0 + mip * 0.22 * photo), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ROUGHNESS = 0.9;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = ALBEDO * 0.3;
}
"""


const HILL_SHADER := """
shader_type spatial;
render_mode cull_disabled;
instance uniform float k_far = 1.0;
instance uniform float k_near = 1.0;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rock_strength = 1.0;
varying vec3 lpos;
varying vec3 lnrm;
void vertex() {
	float t = clamp((VERTEX.z + 4.3) / 8.6, 0.0, 1.0);
	VERTEX.y *= mix(mix(k_far, k_near, t), 1.0, 1.0 - COLOR.a);   // Alpha 0: Punkt behält seine Höhe (Rand der Tunnelöffnung)
	lpos = VERTEX;
	lnrm = NORMAL;
}
void fragment() {
	// Felsstruktur: Farbe der Vertices bleibt, die Textur liefert nur die Struktur darauf (um 1 gemittelt).
	// Koordinaten im Stück (Kachel 4 m, teilt die 8-m-Stücke): Nachbarstücke schließen ohne Naht aneinander.
	vec3 wn = abs(normalize(lnrm));
	wn = wn * wn;
	vec3 tx = texture(rock_tex, lpos.zy * 0.25).rgb;
	vec3 ty = texture(rock_tex, lpos.xz * 0.25).rgb;
	vec3 tz = texture(rock_tex, lpos.xy * 0.25).rgb;
	vec3 tex = (tx * wn.x + ty * wn.y + tz * wn.z) / max(wn.x + wn.y + wn.z, 0.001);
	vec3 avg = textureLod(rock_tex, vec2(0.5), 9.0).rgb;
	vec3 detail = clamp(tex / max(avg, vec3(0.05)), 0.5, 1.7);
	// Nur auf Fels: Gras (grünlich) und Schnee (hell, bläulich) behalten ihre Farbe
	float grass = smoothstep(0.0, 0.04, COLOR.g - COLOR.r * 1.35);
	float snow = smoothstep(0.30, 0.55, COLOR.b);
	float amt = (1.0 - grass) * (1.0 - snow) * rock_strength;
	ALBEDO = COLOR.rgb * mix(vec3(1.0), detail, amt);
	ROUGHNESS = 0.95;
}
"""


# ---------------------------------------------------------------- Stadt
## Häuserwände: Fensterraster mit Rahmen, Sprossen, Fensterbank, Geschossbändern und Pilastern.
## UV = Meter (u entlang der Wand, v = Höhe). Vertexfarbe als Kennung: r = Dach, g = 1 Markise / 0.5 Leuchtreklame
## (b = Farbton), b = Gesims/Zierleiste, a = 0 dunkles Metall (Geländer, Antenne).
## Nachts leuchtet ein Teil der Fenster, das Erdgeschoss hat durchgehende Schaufenster.
const CITY_SHADER := """
shader_type spatial;
uniform sampler2D surface_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wet = 0.0;

uniform vec3 wall : source_color = vec3(0.7, 0.7, 0.7);
uniform vec3 glass : source_color = vec3(0.3, 0.4, 0.5);
uniform vec3 awn : source_color = vec3(0.75, 0.15, 0.12);
uniform float night = 0.0;
uniform float seed = 0.0;

float h21(vec2 p) {
	return fract(sin(dot(p + vec2(seed * 3.1, seed * 1.7), vec2(127.1, 311.7))) * 43758.5453);
}

vec3 hue(float h) {
	return clamp(abs(fract(vec3(h) + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec3 alb = wall;
	float rough = 0.9;
	float spec = 0.2;
	vec3 em = vec3(0.0);
	if (COLOR.a < 0.5) {
		alb = vec3(0.07, 0.07, 0.08);
		rough = 0.5;
	} else if (COLOR.g > 0.9) {
		float stp = mod(floor(UV.x / 0.7), 2.0);
		alb = mix(awn, vec3(0.88), stp);
	} else if (COLOR.g > 0.3) {
		vec3 c = hue(COLOR.b);
		alb = mix(c, vec3(1.0), 0.3);
		em = c * night * 2.4;
	} else if (COLOR.b > 0.5) {
		alb = wall * 1.12 + 0.03;
	} else if (COLOR.r > 0.5) {
		alb = vec3(0.20, 0.20, 0.22);
	} else {
		vec2 cell = UV / vec2(2.3, 3.0);
		vec2 id = floor(cell);
		vec2 f = fract(cell);
		bool shop = abs(id.y) < 0.5;
		vec2 lo = shop ? vec2(0.05, 0.14) : vec2(0.20, 0.20);
		vec2 hi = shop ? vec2(0.95, 0.80) : vec2(0.80, 0.80);
		vec2 q = (f - lo) / (hi - lo);
		bool inw = q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0;
		float r = h21(id);
		alb = wall * (0.92 + 0.14 * h21(id + vec2(7.0, 3.0)));
		// Geschossband und Pilaster
		if (f.y < 0.05) { alb *= 0.80; }
		if (!shop && mod(id.x, 4.0) < 0.5 && f.x < 0.10) { alb = wall * 1.10 + 0.02; }
		if (!inw) {
			// Fensterbank
			if (f.x > lo.x - 0.03 && f.x < hi.x + 0.03 && f.y > lo.y - 0.07 && f.y < lo.y) {
				alb = wall * 1.20 + 0.04;
			}
		} else {
			float fw = shop ? 0.04 : 0.10;
			bool frame = q.x < fw || q.x > 1.0 - fw || q.y < fw * 0.8 || q.y > 1.0 - fw * 0.8;
			bool mull = abs(q.x - 0.5) < 0.03 || (!shop && abs(q.y - 0.62) < 0.025);
			vec3 fcol = seed < 2.0 ? vec3(0.10, 0.10, 0.12) : vec3(0.86, 0.86, 0.84);
			if (frame || mull) {
				alb = fcol;
				rough = 0.6;
			} else {
				vec3 gl = glass * (0.70 + 0.5 * r) * mix(1.25, 0.65, q.y);
				if (q.y > 0.90) { gl *= 0.6; }
				if (q.x < 0.12) { gl *= 0.8; }
				alb = gl;
				rough = 0.18;
				spec = 0.8;
				float lit = step(shop ? 0.15 : 0.58, r) * night;
				float br = 0.5 + 0.9 * h21(id + vec2(5.0, 2.0));
				vec3 warm = vec3(1.0, 0.76, 0.42);
				vec3 cool = vec3(0.68, 0.84, 1.0);
				em = (h21(id + vec2(3.0, 9.0)) > 0.82 ? cool : warm) * lit * br * 1.1;
			}
		}
	}
	// Grain affects plaster and trim; glass and emissive signage keep their finish.
	float plaster = step(0.55, rough);
	float grain = texture(surface_grain, UV * 0.31).r;
	ALBEDO = alb * mix(1.0, 0.93 + grain * 0.10, plaster) * mix(1.0, 0.88, wet * plaster);
	ROUGHNESS = rough * mix(1.0, 0.82, wet * plaster);
	SPECULAR = spec;
	EMISSION = em;
}
"""
