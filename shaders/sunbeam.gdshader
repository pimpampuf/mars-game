shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, depth_draw_never, cull_disabled;

// Sonnenstrahl durch das Loch: ein Schlauch in Richtung des Lichts, am Rand weich, mit wirbelndem Staub.
uniform float strength = 0.0;

varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float dust = 0.75 + 0.25 * sin(pos.x * 9.0 + TIME * 1.7 + sin(pos.y * 13.0 - TIME)) * sin(pos.z * 11.0 - TIME * 1.3);
	ALBEDO = vec3(1.0, 0.72, 0.46);
	ALPHA = strength * 0.80 * facing * facing * dust * (1.0 - 0.75 * UV.y) * smoothstep(0.0, 0.04, UV.y);
}
