shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Bildschirme in der Kapsel. Bei Alarm flackern sie, einer ist seit dem Absturz kaputt.
uniform int mode = 0;  // 0 = Kurve, 1 = Balken, 2 = Druckanzeige, 3 = kaputt
uniform vec3 tint : source_color = vec3(0.35, 0.9, 1.0);
uniform float trouble = 0.0;  // 1 = Alarm
uniform float level = 1.0;  // Füllung der Druckanzeige

float random(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float jump = random(vec2(floor(TIME * 9.0), float(mode)));
	uv.x += trouble * step(0.72, jump) * 0.10 * (random(vec2(floor(UV.y * 14.0), floor(TIME * 24.0))) - 0.5);
	vec2 grid = abs(fract(uv * vec2(10.0, 6.0)) - 0.5);
	float value = 0.10 * smoothstep(0.44, 0.5, max(grid.x, grid.y));
	vec3 color = tint;
	float power = 1.0 - trouble * (0.25 * step(0.8, jump) + 0.6 * step(0.95, jump));
	if (mode == 0) {
		float x = uv.x * 9.0 - TIME * 0.8;
		float wild = 1.0 + trouble * 1.3;
		float curve = 0.5 + 0.16 * wild * sin(x * wild) + 0.09 * wild * sin(x * 2.3 * wild + 1.0);
		value += 1.0 - smoothstep(0.012, 0.035, abs(uv.y - curve));
	} else if (mode == 1) {
		float bar = floor(uv.x * 8.0);
		float height = 0.35 + 0.3 * sin(bar * 1.9) + 0.06 * sin(TIME * 1.3 + bar * 2.0);
		value += 0.8 * step(1.0 - uv.y, height) * step(0.2, fract(uv.x * 8.0)) * step(0.08, 1.0 - uv.y);
	} else if (mode == 2) {
		color = mix(vec3(1.0, 0.06, 0.03), vec3(0.12, 1.0, 0.35), smoothstep(0.55, 0.85, level));
		vec2 in_bar = vec2((UV.x - 0.06) / 0.88, (UV.y - 0.60) / 0.27);
		vec2 off = max(abs(in_bar - 0.5) - 0.5, 0.0);
		float inside = 1.0 - step(0.0001, off.x + off.y);
		float block = step(0.14, fract(in_bar.x * 20.0));
		float full = step(floor(in_bar.x * 20.0) / 20.0, level - 0.02);
		value = inside * block * mix(0.10, 1.0, full);
		// Bei Gefahr blinkt der Rand
		vec2 edge = min(UV, 1.0 - UV) * vec2(1.75, 1.0);
		value += (1.0 - smoothstep(0.02, 0.03, min(edge.x, edge.y) - 0.025)) * trouble * step(0.5, fract(TIME * 1.2)) * step(0.045, min(edge.x, edge.y) + 0.02);
		power = 1.0;
	} else {
		value = 0.10 * random(floor(UV * vec2(90.0, 50.0)) + floor(TIME * 20.0)) * step(0.55, random(vec2(floor(TIME * 5.0), 3.0)));
		vec2 from = UV - vec2(0.63, 0.40);
		float way = atan(from.y, from.x);
		float line = abs(fract(way * 1.75 + 0.05 * sin(length(from) * 40.0)) - 0.5) / 1.75 * length(from);
		value += 0.5 * (1.0 - smoothstep(0.0015, 0.004, line)) * step(0.02, length(from));
		value += 0.35 * (1.0 - smoothstep(0.0, 0.035, length(from)));
		color = vec3(0.75, 0.78, 0.80);
		power = 1.0;
	}
	vec2 rim = smoothstep(vec2(0.0), vec2(0.03, 0.05), min(UV, 1.0 - UV));
	ALBEDO = (vec3(0.012, 0.02, 0.026) + color * value * 0.9 * power) * rim.x * rim.y;
}
