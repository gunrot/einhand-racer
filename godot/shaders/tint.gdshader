shader_type canvas_item;
render_mode unshaded;
uniform float hurt = 0.;
void fragment(){ vec2 r = UV - .5; float d = dot(r, r); float v = smoothstep(.2, .7, d) * .42; float h = hurt * smoothstep(.08, .5, d); COLOR = vec4(mix(vec3(0.), vec3(.55, .05, .02), h / max(h + v, 1e-4)), 1. - (1. - v) * (1. - h)); }
