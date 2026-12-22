shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
uniform sampler2D t_map : source_color, filter_linear_mipmap_anisotropic;
void vertex(){ MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment(){ vec4 t = texture(t_map, UV); ALBEDO = t.rgb * 1.9; ALPHA = t.a; }
