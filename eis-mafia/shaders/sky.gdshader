shader_type sky;
uniform float nacht = 0.0;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void sky() {
	float y = EYEDIR.y; vec3 c = mix(vec3(0.99, 0.80, 0.58), vec3(0.42, 0.70, 0.90), smoothstep(-0.02, 0.42, y)); c = mix(c, vec3(0.16, 0.42, 0.78), smoothstep(0.35, 1.0, y));
	if (y > 0.01) {
		vec2 p = EYEDIR.xz / (y + 0.12) * 1.1 + TIME * 0.004; float n = n2(p) * 0.5 + n2(p * 2.1) * 0.28 + n2(p * 4.3) * 0.15 + n2(p * 9.0) * 0.07;
		float k = smoothstep(0.52, 0.64, n) * smoothstep(0.02, 0.22, y); c = mix(c, mix(vec3(1.0, 0.80, 0.66), vec3(1.0, 0.98, 0.94), smoothstep(0.52, 0.75, n)), k * 0.9);
	}
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0); c += vec3(1.0, 0.75, 0.4) * (pow(s, 900.0) * 4.0 + pow(s, 18.0) * 0.28);
	if (nacht > 0.0) {
		vec3 d = mix(vec3(0.030, 0.045, 0.10), vec3(0.006, 0.010, 0.035), smoothstep(0.0, 0.6, y)); vec2 q = EYEDIR.xz / (max(y, 0.0) + 0.35) * 60.0; vec2 f = fract(q) - 0.5; float h = h2(floor(q));
		d += vec3(0.8, 0.88, 1.0) * step(0.93, h) * smoothstep(0.16, 0.02, length(f)) * smoothstep(0.02, 0.25, y) * (0.5 + 0.5 * h2(floor(q) + 3.0));
		d += vec3(0.9, 0.93, 1.0) * smoothstep(0.9993, 0.9995, s) * 1.6 + vec3(0.10, 0.13, 0.22) * pow(s, 60.0); c = mix(c, d, nacht);
	}
	COLOR = c;
}
