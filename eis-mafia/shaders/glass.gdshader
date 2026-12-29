shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
void fragment() { ALBEDO = vec3(0.45, 0.72, 0.85); ROUGHNESS = 0.05; SPECULAR = 0.8; float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0); ALPHA = mix(0.16, 0.7, f); }
