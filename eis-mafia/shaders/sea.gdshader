shader_type spatial;
render_mode specular_schlick_ggx;
varying vec3 w;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz; float t = TIME; float a = n2(p * 0.22 + vec2(t * 0.35, t * 0.1)); float b = n2(p * 0.5 - vec2(t * 0.3, -t * 0.25));
	float an = atan(p.x, -p.y); float d = length(p) - (197.0 + 3.0 * sin(3.0 * an + 2.0) + 1.6 * sin(8.0 * an)) + sin(t * 0.8 + an * 9.0) * 0.9;
	if (d < -2.5) discard;
	vec3 deep = vec3(0.02, 0.30, 0.44), sh = vec3(0.12, 0.62, 0.62); vec3 c = mix(sh, deep, smoothstep(0.0, 45.0, d));
	float l = smoothstep(0.62, 0.68, a * 0.6 + b * 0.5); c = mix(c, vec3(0.75, 0.95, 0.95), l * 0.35);
	float foam = smoothstep(1.6, 0.6, d + b * 1.2) ; c = mix(c, vec3(0.95), foam);
	if (d < 0.0) discard;
	ALBEDO = c; ROUGHNESS = 0.12; SPECULAR = 0.6;
}
