uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;

// Dünne Schleier aus Eis und Staub, gemeinsam für Himmel und Horizont. Sie liegen flach über der
// Landschaft und rücken deshalb zum Horizont hin zusammen.
vec3 veils(vec3 dir) {
	float angle = acos(clamp(dot(dir, TO_SUN), -1.0, 1.0));
	vec2 at = dir.xz / (max(dir.y, 0.0) + 0.16);
	float thick = texture(cloud_map, at * 0.12 + vec2(0.35, 0.10)).r * smoothstep(0.02, 0.24, dir.y);
	return thick * (vec3(0.115, 0.088, 0.075) + vec3(0.40, 0.38, 0.37) * exp(-angle * 2.4));
}
