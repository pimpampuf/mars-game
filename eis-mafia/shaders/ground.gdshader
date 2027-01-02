shader_type spatial;
// Boden der Insel: Rasen, Pflaster, Hafenboden, Strand. Die Form der Viertel ist dieselbe Formel wie in city.gd. Straßen liegen als Netz darüber.
render_mode diffuse_burley, specular_schlick_ggx;
uniform float amp[8];
uniform float pha[8];
uniform float schnee = 0.0;
varying vec3 w;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float border(int k, float r) { return (float(k) * 45.0 - 22.5) * 0.01745329 + amp[k] * sin((clamp(r, 50.0, 178.0) - 52.0) / 118.0 * TAU * 0.7 + pha[k]); }
float wrapa(float a) { return a - TAU * floor((a + PI) / TAU); }
int sector(float a, float r) {
	int k = int(mod(a + PI / 8.0, TAU) / (PI / 4.0)) % 8;
	if (wrapa(a - border(k, r)) < 0.0) k = (k + 7) % 8;
	else if (wrapa(a - border((k + 1) % 8, r)) >= 0.0) k = (k + 1) % 8;
	return k;
}
void fragment() {
	vec2 p = w.xz; float r = length(p); float a = atan(p.x, -p.y);
	float n = n2(p * 0.35) * 0.6 + n2(p * 1.7) * 0.4; float big = n2(p * 0.11 + 7.0);
	bool mid = r < 56.0 + 3.5 * sin(2.0 * a + 0.5) + 2.0 * sin(3.0 * a + 1.0);
	int k = mid ? 8 : sector(a, r);
	vec3 grass = mix(vec3(0.30, 0.50, 0.14), vec3(0.42, 0.62, 0.20), n); grass = mix(grass, vec3(0.55, 0.64, 0.24), smoothstep(0.6, 0.85, big) * 0.5);
	float fade = clamp(1.0 - fwidth(p.x) * 2.0, 0.0, 1.0);
	vec2 tq = fract(p / 1.6); float tile = 1.0 - (1.0 - smoothstep(0.02, 0.05, min(tq.x, tq.y))) * 0.22 * fade;
	vec3 pave = vec3(0.72, 0.60, 0.46) * (0.9 + 0.16 * h2(floor(p / 1.6))) * tile;
	vec3 sand = mix(vec3(0.93, 0.78, 0.50), vec3(0.99, 0.88, 0.64), n);
	vec3 col = grass;
	if (mid) {
		// Marktplatz: Pflaster in Kreisen
		float rr = r / 1.4; float row = floor(rr); float cell = a * floor(row * 4.0 + 6.0) / TAU; float j = min(fract(rr), fract(cell + row * 0.37));
		vec3 ring = vec3(0.82, 0.66, 0.50) * (0.86 + 0.22 * h2(vec2(row, floor(cell + row * 0.37)))) * (1.0 - (1.0 - smoothstep(0.03, 0.09, j)) * 0.25 * fade);
		ring = mix(ring, vec3(0.80, 0.40, 0.32), step(0.5, fract(row / 4.0 + 0.1)) * step(r, 8.6) * 0.45); col = r < 24.0 ? ring : pave;
	}
	else if (k == 1 || k == 3) col = mix(vec3(0.50, 0.46, 0.42), vec3(0.60, 0.55, 0.48), n);                                        // Hafen, Industrie
	else if (k == 0 || k == 7 || k == 4) col = mix(pave, grass, smoothstep(0.50, 0.58, big));
	else if (k == 2) col = mix(sand, grass, smoothstep(0.60, 0.68, big) * step(r, 160.0));                                                 // Strand
	else if (k == 6) { float path = abs(n2(p * 0.045 + 3.0) - 0.5); col = mix(vec3(0.80, 0.68, 0.48), grass, smoothstep(0.022, 0.032, path)); }   // Park mit Wegen
	float shore = 197.0 + 3.0 * sin(3.0 * a + 2.0) + 1.6 * sin(8.0 * a);
	float beach = k == 2 ? 172.0 : k == 1 ? 300.0 : 186.0 + 3.0 * n2(p * 0.2);
	if (k == 1 && !mid && r > 176.0) col = vec3(0.62, 0.58, 0.54) * tile;
	col = mix(col, sand, smoothstep(beach, beach + 0.7, r)); col = mix(col, col * 0.62, smoothstep(shore - 4.0, shore - 0.5, r));
	col = mix(col, mix(vec3(0.84, 0.89, 0.97), vec3(0.97, 0.98, 1.0), n), schnee * smoothstep(shore + 1.0, shore - 5.0, r) * 0.96);
	ALBEDO = col * col * 0.35 + col * 0.65 * col + col * 0.12; ROUGHNESS = 0.95; SPECULAR = 0.2;
}
