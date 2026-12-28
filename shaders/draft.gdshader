shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_mix, depth_draw_never, cull_disabled;

// Luft und Staub, die durch das Loch hinausgesaugt werden. Jeder Streifen läuft von seinem Platz im Raum
// (Lage der Instanz) immer schneller zum Loch.
uniform vec3 hole = vec3(0.0);
uniform float strength = 0.0;

varying float fade;

vec3 path(vec3 start, vec3 swirl, float t) {
	float near = t * t;
	return mix(start, hole, near) + swirl * sin(t * 3.14159) * 0.35;
}

void vertex() {
	vec3 start = MODEL_MATRIX[3].xyz;
	float t = fract(TIME * INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y);
	vec3 swirl = vec3(INSTANCE_CUSTOM.z - 0.5, INSTANCE_CUSTOM.w - 0.5, INSTANCE_CUSTOM.y - 0.5);
	vec3 head = path(start, swirl, t);
	vec3 tail = path(start, swirl, max(t - 0.035, 0.0));
	vec3 along = head - tail;
	vec3 place = mix(tail, head, VERTEX.y + 0.5);
	vec3 side = normalize(cross(along + vec3(0.0, 0.0001, 0.0), CAMERA_POSITION_WORLD - place));
	place += side * VERTEX.x * mix(0.0035, 0.007, INSTANCE_CUSTOM.w);
	fade = strength * smoothstep(0.05, 0.4, t) * (1.0 - smoothstep(0.96, 1.0, t)) * smoothstep(0.25, 0.6, distance(place, CAMERA_POSITION_WORLD));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.95, 0.90, 0.86);
	ALPHA = fade * 0.8 * (1.0 - abs(UV.x * 2.0 - 1.0)) * (1.0 - UV.y * 0.7);
}
