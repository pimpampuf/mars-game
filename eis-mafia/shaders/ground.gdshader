shader_type spatial;
// Boden der ganzen Stadt: Straßen, Gehwege, Rasen, Strand. Alles aus der Position berechnet.
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 own[9];           // Farbe des Besitzers, a = 1 wenn besetzt
uniform float glow = 0.0;
varying vec3 w;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float st(float e, float x) { float a = fwidth(x) + 0.0001; return smoothstep(e - a, e + a, x); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz; vec2 g = (p + 180.0) / 60.0; vec2 c = (fract(g + 0.5) - 0.5) * 60.0; vec2 a = abs(c);
	float road = min(a.x, a.y);
	int d = clamp(int((p.x + 180.0) / 120.0), 0, 2) + clamp(int((p.y + 180.0) / 120.0), 0, 2) * 3;
	float n = n2(p * 0.35) * 0.6 + n2(p * 1.7) * 0.4;
	vec3 grass = mix(vec3(0.30, 0.50, 0.14), vec3(0.42, 0.62, 0.20), n); vec3 pave = vec3(0.72, 0.60, 0.46);
	vec2 tq = fract(p / 1.6); float tile = 1.0 - (1.0 - st(0.03, min(tq.x, tq.y))) * 0.22 * clamp(1.0 - fwidth(p.x) * 2.0, 0.0, 1.0);
	pave *= (0.9 + 0.16 * h2(floor(p / 1.6))) * tile;
	vec3 in_ = grass; float rough = 0.95;
	if (d == 2 || d == 8 || d == 7) in_ = mix(vec3(0.50, 0.46, 0.42), vec3(0.60, 0.55, 0.48), n);
	else if (d == 4 || d == 1 || d == 0) in_ = mix(pave, grass, smoothstep(0.52, 0.60, n2(p * 0.12 + 7.0)));
	else if (d == 5) in_ = mix(vec3(0.93, 0.78, 0.50), vec3(0.98, 0.86, 0.62), n);
	vec3 walk = vec3(0.80, 0.70, 0.58) * tile * (0.93 + 0.1 * h2(floor(p / 1.6)));
	vec3 asph = mix(vec3(0.245, 0.235, 0.27), vec3(0.30, 0.285, 0.31), n);
	bool cross_ = a.x < 5.5 && a.y < 5.5; float along = a.x < a.y ? p.y : p.x; float other = max(a.x, a.y);
	if (!cross_) {
		float dash = step(0.5, fract(along / 4.0)); float mid = (1.0 - st(0.09, road)) * dash * step(10.5, other);
		asph = mix(asph, vec3(0.95, 0.86, 0.62), mid * 0.85);
		float zeb = step(6.6, other) * (1.0 - step(9.4, other)) * step(0.5, fract(road / 1.1 + 0.25)); asph = mix(asph, vec3(0.93, 0.90, 0.84), zeb * 0.8 * (1.0 - step(5.2, road)));
	}
	vec3 col = mix(asph, walk, st(5.5, road)); col = mix(col, in_, st(8.3, road));
	float curb = st(5.38, road) * (1.0 - st(5.75, road)); vec4 o = own[d];
	vec3 cc = mix(vec3(0.62, 0.56, 0.5), o.rgb, o.a); col = mix(col, cc, curb);
	float band = st(5.95, road) * (1.0 - st(6.25, road)) * o.a; col = mix(col, o.rgb, band * 0.75);
	EMISSION = o.rgb * (curb + band * 0.4) * o.a * 0.25;
	float sea = p.x - 193.0 + n2(vec2(p.y * 0.12, 1.0)) * 3.0; vec3 sand = mix(vec3(0.93, 0.78, 0.50), vec3(0.99, 0.88, 0.64), n);
	if (p.x > 188.3) { col = mix(sand, sand * 0.72, smoothstep(-3.0, 0.0, sea)); EMISSION = vec3(0.0); }
	else if (abs(p.x) > 188.3 || abs(p.y) > 188.3) { col = grass; EMISSION = vec3(0.0); }
	ALBEDO = col * col * 0.35 + col * 0.65 * col + col * 0.12; ROUGHNESS = mix(0.8, rough, st(5.5, road)); SPECULAR = 0.25;
}
