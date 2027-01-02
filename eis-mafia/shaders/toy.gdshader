// Ein Shader für alles: UV2.x nennt die Zeile in der Materialtabelle (assets/mats.res).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D mats : filter_nearest, repeat_disable;
instance uniform vec4 c0 : source_color = vec4(0.8, 0.3, 0.2, 1.0);
instance uniform vec4 c1 : source_color = vec4(0.4, 0.2, 0.2, 1.0);
instance uniform vec4 c2 : source_color = vec4(0.9, 0.7, 0.55, 1.0);
instance uniform vec4 c3 : source_color = vec4(0.2, 0.1, 0.05, 1.0);
instance uniform float flash = 0.0;
instance uniform float wetter = 0.0;   // 1: Schnee liegt obendrauf, -1: Stromausfall
varying float up;
varying flat int id;
varying vec3 mp;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { id = int(UV2.x); mp = VERTEX; up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y; }
vec4 T(int row) { return texelFetch(mats, ivec2(id, row), 0); }
void fragment() {
	vec4 a = T(0), b = T(1), k = T(2);
	// z und w der dritten Zeile: diese Farbe kommt aus c0 bis c3 (1 bis 4), so werden auch Muster eingefärbt
	if (k.z > 0.5) a.rgb = k.z < 1.5 ? c0.rgb : k.z < 2.5 ? c1.rgb : k.z < 3.5 ? c2.rgb : c3.rgb;
	if (k.w > 0.5) b.rgb = k.w < 1.5 ? c0.rgb : k.w < 2.5 ? c1.rgb : k.w < 3.5 ? c2.rgb : c3.rgb;
	vec3 col = a.rgb; float rough = a.a; int cls = int(k.x + 0.5); float metal = 0.0; vec3 em = vec3(0.0);
	if (cls == 1) { metal = 0.75; rough = max(rough, 0.28); }
	else if (cls == 2) { em = col * min(b.a, 6.0) * 0.55; }
	else if (cls == 3) {
		float w = fwidth(UV.x), f = fract(UV.x);
		float s = smoothstep(b.a + w, b.a, f) * smoothstep(0.0, w, f);
		s = mix(s, b.a, clamp(w * 2.0 - 0.5, 0.0, 1.0));
		if (a.r < 0.01 && a.g > 0.98) { col = mix(c2.rgb, c2.rgb * 0.6, s); }
		else { col = mix(a.rgb, b.rgb, s); }
	} else if (cls == 4) {
		float p = UV.x + UV.y, q = UV.x - UV.y;
		float h = max(abs(fract(p) - 0.5), abs(fract(q) - 0.5));
		col = mix(b.rgb, a.rgb, mix(smoothstep(0.3, 0.43, h), 0.6, clamp(fwidth(p) * 1.5 - 0.3, 0.0, 1.0)));
	} else if (cls == 5) {
		float w = fwidth(UV.x) * 30.0, f = fract(UV.x * 30.0);
		col = mix(a.rgb, b.rgb, mix(smoothstep(0.13 + w, 0.13, f), 0.13, clamp(w * 2.0 - 0.5, 0.0, 1.0)));
		float d = abs(UV.x - 0.5), v = (UV.y - 0.45) * 0.23, e = fwidth(UV.x);
		col = mix(col, T(5).rgb, smoothstep(v * 1.75 + e, v * 1.75, d) * step(0.0, v));
		col = mix(col, T(3).rgb, smoothstep(v + e, v, d) * step(0.0, v));
		col = mix(col, T(4).rgb, smoothstep(min(v, 0.026) + e, min(v, 0.026), d) * step(0.0, v));
	} else if (cls == 6) { int i = int(b.a + 0.5); col = i == 0 ? c0.rgb : i == 1 ? c1.rgb : i == 2 ? c2.rgb : c3.rgb; }
	else if (cls == 8) { col = mix(a.rgb, b.rgb, smoothstep(0.42, 0.58, noise(mp * k.y))); }
	else if (cls == 9) {   // Glitzer
		vec3 q = mp * k.y * 0.8; float w = clamp(length(fwidth(q)) * 1.2 - 0.3, 0.0, 1.0), h = hash(floor(q)); col = mix(a.rgb, b.rgb, mix(h, 0.5, w)); metal = 0.35; rough = mix(0.18 + 0.4 * fract(h * 7.0), 0.4, w);
	} else if (cls == 10) {   // Punkte, jede zweite Reihe versetzt
		vec2 q = UV; q.x += 0.5 * mod(floor(q.y), 2.0); float d = length(fract(q) - 0.5), w = fwidth(UV.y); col = mix(a.rgb, b.rgb, mix(smoothstep(0.27 + w, 0.27 - w, d), 0.23, clamp(w * 2.0 - 0.5, 0.0, 1.0)));
	} else if (cls == 11) {   // Karo
		vec2 f = fract(UV); vec2 w = fwidth(UV); vec2 s = smoothstep(vec2(0.5) + w, vec2(0.5) - w, f) * 0.5; col = mix(a.rgb, b.rgb, mix(s.x + s.y, 0.5, clamp(max(w.x, w.y) * 2.0 - 0.5, 0.0, 1.0)));
	}
	if (wetter > 0.0) { float sn = smoothstep(0.45, 0.7, up + 0.18 * (noise(mp * 3.0) - 0.5)) * wetter; col = mix(col, vec3(0.90, 0.94, 1.0), sn); rough = mix(rough, 0.9, sn); metal *= 1.0 - sn; em *= 1.0 - sn; }
	else if (wetter < 0.0) em = vec3(0.0);
	ALBEDO = flash < 0.0 ? mix(col * 0.12, vec3(0.05, 0.04, 0.04), 0.5) : mix(col, vec3(1.0), flash * 0.6);
	ROUGHNESS = rough; METALLIC = metal; SPECULAR = 0.45;
	RIM = 0.25; RIM_TINT = 0.6;
	EMISSION = flash < 0.0 ? vec3(0.0) : em + vec3(flash * 0.4);
}
