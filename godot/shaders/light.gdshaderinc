void light(){
  vec3 h = normalize(LIGHT + VIEW); float nl = max(dot(NORMAL, LIGHT), 0.), nv = max(dot(NORMAL, VIEW), 1e-3), nh = clamp(dot(NORMAL, h), 0., 1.), vh = max(dot(VIEW, h), 0.), a = max(ROUGHNESS * ROUGHNESS, .002); vec3 lc = LIGHT_COLOR * ATTENUATION * v_lit.x * nl;
  float fc = pow(clamp(1. - vh, 0., 1.), 5.), cc = v_lit.y * (.04 + .96 * fc); vec3 f0 = mix(vec3(.04), ALBEDO, METALLIC);
  DIFFUSE_LIGHT += lc / PI * (1. - cc); SPECULAR_LIGHT += min(lc * ((f0 + (1. - f0) * fc) * ggx(nh, a) * vis(nl, nv, a) * (1. - cc) + cc * ggx(nh, .0018) * vis(nl, nv, .0018)), vec3(80.)); // Deckel: sonst läuft der Sonnenglanz über und das Leuchten verschmiert ihn
}
