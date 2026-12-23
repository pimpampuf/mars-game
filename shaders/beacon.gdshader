shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;

// Blinklicht, das zur Kamera zeigt und in der Ferne nicht kleiner als ein paar Pixel wird.
uniform vec3 color : source_color = vec3(1.0, 0.25, 0.08);
uniform float size = 0.5;
uniform float min_angle = 0.016;

varying float pulse;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float scale = max(size, length(center) * min_angle);
	pulse = 0.3 + 0.7 * smoothstep(0.1, 0.8, sin(TIME * 3.6));
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy * scale * (0.6 + 0.4 * pulse), 0.0), 1.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.12, 0.32, r);
	ALBEDO = mix(color, vec3(1.0, 0.92, 0.85), core);
	ALPHA = max(core, 0.75 * pow(max(1.0 - r, 0.0), 2.0)) * pulse;
}
