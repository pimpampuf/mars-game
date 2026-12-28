shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled;

// Nachthimmel vor den Fenstern des Wohnmoduls, denn draußen steht die Sonne fest.
uniform float night = 0.0;

float random(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 cell = UV * vec2(150.0, 34.0);
	vec2 id = floor(cell);
	vec2 at = fract(cell) - 0.5 - 0.6 * (vec2(random(id), random(id + 7.0)) - 0.5);
	float star = step(0.90, random(id + 3.0)) * (1.0 - smoothstep(0.03, 0.13, length(at)));
	float ground = smoothstep(0.52, 0.54, UV.y + 0.02 * sin(UV.x * 21.0) + 0.012 * sin(UV.x * 57.0));
	vec3 color = mix(mix(vec3(0.015, 0.020, 0.050), vec3(0.05, 0.05, 0.09), UV.y), vec3(0.008, 0.007, 0.010), ground);
	ALBEDO = color + vec3(0.8, 0.85, 1.0) * star * (1.0 - ground);
	ALPHA = night;
}
