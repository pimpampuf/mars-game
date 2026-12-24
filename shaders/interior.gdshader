shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

// Innenraum der Kapsel. Rechnet sein Licht selbst: Lampenring, Himmelslicht aus den
// Fenstern und Sonnenflecken, die wirklich durch die Fensteröffnungen fallen.
uniform vec3 albedo : source_color = vec3(0.8);
uniform float glow = 0.0;
uniform int pattern = 0;  // 1 = Wandplatten, 2 = Bodenrost
uniform float room_radius = 2.0;
uniform vec4 window = vec4(0.61, 0.26, 1.2, 2.05);  // Winkel, halbe Breite, unten, oben
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);

varying vec3 pos;
varying vec3 normal;

void vertex() {
	pos = VERTEX;
	normal = NORMAL;
}

float sun_through_windows(vec3 p) {
	float a = dot(to_sun.xz, to_sun.xz);
	float b = dot(p.xz, to_sun.xz);
	float c = min(dot(p.xz, p.xz) - room_radius * room_radius, 0.0);
	float t = (-b + sqrt(b * b - a * c)) / a;
	vec3 hit = p + to_sun * t;
	float soft = 0.006 + 0.01 * t;
	float sideways = (abs(abs(atan(hit.x, -hit.z)) - window.x) - window.y) * room_radius;
	return (1.0 - smoothstep(-soft, soft, sideways))
			* smoothstep(window.z - soft, window.z + soft, hit.y)
			* (1.0 - smoothstep(window.w - soft, window.w + soft, hit.y));
}

float seam(float value, float spacing, float width) {
	float d = abs(fract(value / spacing + 0.5) - 0.5) * spacing;
	return 1.0 - smoothstep(width * 0.5, width * 0.5 + fwidth(value) + 0.002, d);
}

void fragment() {
	vec3 n = normalize(normal);
	vec3 color = albedo;
	float edge = room_radius - length(pos.xz);
	float corner = 1.0;
	if (pattern == 1) {
		float along_wall = atan(pos.x, -pos.z) * room_radius;
		float lines = max(seam(along_wall, room_radius * 0.5235988, 0.012), seam(pos.y, 0.575, 0.012));
		color *= 1.0 - 0.55 * lines;
		color = mix(color, vec3(0.65, 0.12, 0.012), step(1.09, pos.y) * step(pos.y, 1.135));
		color *= pos.y < 1.09 ? 0.62 : 1.0;
		corner = mix(0.45, 1.0, smoothstep(0.0, 0.5, pos.y)) * mix(0.7, 1.0, smoothstep(0.0, 0.25, 2.3 - pos.y));
	} else if (pattern == 2) {
		color *= 1.0 - 0.6 * max(seam(pos.x, 0.1, 0.018), seam(pos.z, 0.1, 0.018));
		corner = mix(0.5, 1.0, smoothstep(0.1, 0.9, edge));
	}

	vec3 light = vec3(0.36, 0.34, 0.32) * (0.85 + 0.15 * n.y);
	vec3 lamp = vec3(0.0, 2.65, 0.0) - pos;
	float d = length(lamp);
	light += vec3(1.0, 0.90, 0.76) * 1.5 * max(dot(n, lamp / d) * 0.75 + 0.25, 0.0) / (1.0 + 0.4 * d * d);
	for (int k = 0; k < 2; k++) {
		float angle = k == 0 ? -window.x : window.x;
		vec3 outward = vec3(sin(angle), 0.0, -cos(angle));
		vec3 v = outward * (room_radius + 0.1) + vec3(0.0, (window.z + window.w) * 0.5, 0.0) - pos;
		float w = length(v);
		light += vec3(0.95, 0.72, 0.52) * 0.9 * max(dot(n, v / w), 0.0) * max(dot(outward, v / w), 0.0) / (0.5 + w * w);
	}
	light *= corner;
	light += vec3(1.0, 0.86, 0.68) * 2.6 * max(dot(n, to_sun), 0.0) * sun_through_windows(pos);
	ALBEDO = color * light + albedo * glow;
}
