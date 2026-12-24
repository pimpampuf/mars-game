shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;

// Senkrechter Lichtstrahl, an dem man das Landemodul auch hinter Hügeln wiederfindet.
// Dreht sich zur Kamera, bleibt aus der Ferne sichtbar breit und verschwindet in der Nähe.
uniform vec3 color : source_color = vec3(0.74, 0.93, 1.0);
uniform float width = 0.8;
uniform float min_angle = 0.02;
uniform float strength = 0.95;

varying float fade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 away = origin.xz - CAMERA_POSITION_WORLD.xz;
	float far = length(away);
	vec2 side = vec2(-away.y, away.x) / max(far, 0.01);
	vec3 world = origin + vec3(0.0, VERTEX.y, 0.0);
	world.xz += side * VERTEX.x * max(width, far * min_angle);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	fade = strength * smoothstep(25.0, 90.0, far) * (0.8 + 0.2 * sin(TIME * 2.0));
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = color;
	ALPHA = fade * across * pow(UV.y, 0.8);  // nach oben hin schwächer
}
