shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// Instrumente (hdr = 0) und Spiegel (hdr = 1): zeigen das Bild einer anderen Ansicht
uniform sampler2D pic : filter_linear; uniform float hdr = 0.; uniform vec3 tint = vec3(1.);
vec3 lin(vec3 c){ return mix(pow((c + .055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(.04045))); }
void fragment(){ vec3 c = texture(pic, vec2(UV.x, 1. - UV.y)).rgb; ALBEDO = (hdr > .5 ? c : lin(c)) * tint; }
