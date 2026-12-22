shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void fragment(){ vec2 q = abs(UV - .5) * vec2(2.7, 5.4) - vec2(.72, 1.95); float d = length(max(q, 0.)); ALBEDO = vec3(0.); ALPHA = .78 * (1. - smoothstep(0., .62, d)); }
