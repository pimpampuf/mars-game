shader_type spatial;
// Straßen: UV = (Meter entlang, Meter quer), UV2 = (Art, Viertel). Art 0 Gehweg, 1 Bordstein, 2 Asphalt, 3 Markierung
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 own[9];
uniform float schnee = 0.0;
uniform float strom = 1.0;
varying vec3 w;
varying flat vec2 id;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; id = UV2; }
void fragment() {
	int k = int(id.x + 0.5); vec4 o = own[int(id.y + 0.5)]; vec3 col; float rough = 0.9; vec3 em = vec3(0.0);
	if (k == 0) {
		vec2 g = UV / vec2(1.6, 1.4); vec2 f = fract(g); float fade = clamp(1.0 - fwidth(w.x) * 2.0, 0.0, 1.0);
		col = vec3(0.80, 0.70, 0.58) * (0.93 + 0.10 * h2(floor(g))) * (1.0 - (1.0 - smoothstep(0.02, 0.05, min(f.x, f.y))) * 0.22 * fade);
	} else if (k == 1) { col = mix(vec3(0.62, 0.56, 0.5), o.rgb, o.a); em = o.rgb * o.a * 0.25; }
	else if (k == 2) {
		float n = n2(w.xz * 0.35) * 0.6 + n2(w.xz * 1.7) * 0.4; col = mix(vec3(0.245, 0.235, 0.27), vec3(0.30, 0.285, 0.31), n);
		col = mix(col, vec3(0.20, 0.19, 0.22), smoothstep(0.72, 0.78, n2(w.xz * 0.13 + 20.0)) * 0.5); rough = 0.8;
	} else { col = mix(vec3(0.93, 0.88, 0.74), vec3(0.6, 0.56, 0.5), smoothstep(0.6, 0.9, n2(w.xz * 2.3)) * 0.5); }
	if (schnee > 0.0) {   // Gehwege weiß, auf der Fahrbahn festgefahrener Schnee und blanke Eisflecken
		float n = n2(w.xz * 0.5) * 0.6 + n2(w.xz * 2.1) * 0.4; float eis = smoothstep(0.58, 0.72, n2(w.xz * 0.16 + 4.0)) * (k == 2 || k == 3 ? 1.0 : 0.0);
		vec3 sn = k == 2 ? mix(vec3(0.66, 0.72, 0.80), vec3(0.86, 0.90, 0.97), n) : vec3(0.92, 0.95, 1.0); sn = mix(sn, vec3(0.52, 0.70, 0.84), eis * 0.8);
		col = mix(col, sn, schnee * (k == 1 ? 0.45 : k == 3 ? 0.7 : 0.9)); rough = mix(rough, 0.12, eis * schnee);
	}
	em *= strom;
	ALBEDO = col * col * 0.35 + col * 0.65 * col + col * 0.12; EMISSION = em; ROUGHNESS = rough; SPECULAR = 0.25;
}
