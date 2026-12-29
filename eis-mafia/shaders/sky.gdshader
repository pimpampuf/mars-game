shader_type sky;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void sky() {
	float y = EYEDIR.y; vec3 c = mix(vec3(0.99, 0.80, 0.58), vec3(0.42, 0.70, 0.90), smoothstep(-0.02, 0.42, y)); c = mix(c, vec3(0.16, 0.42, 0.78), smoothstep(0.35, 1.0, y));
	if (y > 0.01) {
		vec2 p = EYEDIR.xz / (y + 0.12) * 1.1 + TIME * 0.004; float n = n2(p) * 0.5 + n2(p * 2.1) * 0.28 + n2(p * 4.3) * 0.15 + n2(p * 9.0) * 0.07;
		float k = smoothstep(0.52, 0.64, n) * smoothstep(0.02, 0.22, y); c = mix(c, mix(vec3(1.0, 0.80, 0.66), vec3(1.0, 0.98, 0.94), smoothstep(0.52, 0.75, n)), k * 0.9);
	}
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0); c += vec3(1.0, 0.75, 0.4) * (pow(s, 900.0) * 4.0 + pow(s, 18.0) * 0.28);
	COLOR = c;
}
