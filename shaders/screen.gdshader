shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Bildschirme in der Kapsel, reine Deko.
uniform int mode = 0;  // 0 = Kurve, 1 = Balken
uniform vec3 tint : source_color = vec3(0.35, 0.9, 1.0);

void fragment() {
	vec2 grid = abs(fract(UV * vec2(10.0, 6.0)) - 0.5);
	float value = 0.10 * smoothstep(0.44, 0.5, max(grid.x, grid.y));
	if (mode == 0) {
		float x = UV.x * 9.0 - TIME * 0.8;
		float curve = 0.5 + 0.16 * sin(x) + 0.09 * sin(x * 2.3 + 1.0);
		value += 1.0 - smoothstep(0.012, 0.035, abs(UV.y - curve));
	} else {
		float bar = floor(UV.x * 8.0);
		float height = 0.35 + 0.3 * sin(bar * 1.9) + 0.06 * sin(TIME * 1.3 + bar * 2.0);
		value += 0.8 * step(1.0 - UV.y, height) * step(0.2, fract(UV.x * 8.0)) * step(0.08, 1.0 - UV.y);
	}
	vec2 rim = smoothstep(vec2(0.0), vec2(0.03, 0.05), min(UV, 1.0 - UV));
	ALBEDO = (vec3(0.012, 0.02, 0.026) + tint * value * 0.9) * rim.x * rim.y;
}
