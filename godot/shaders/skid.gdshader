shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
void vertex(){ VERTEX.y += .01; }
void fragment(){ ALBEDO = vec3(.008); ALPHA = COLOR.a * smoothstep(0., .15, UV.x) * smoothstep(1., .85, UV.x); }
