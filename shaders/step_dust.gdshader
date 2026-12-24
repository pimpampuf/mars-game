shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;

#include "atmosphere.gdshaderinc"
#include "ground_height.gdshaderinc"

// Ein Wölkchen Staub. Die Flugbahn ergibt sich aus Start, Tempo und Alter, siehe scripts/step_dust.gd.
uniform sampler2D color_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D info_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D patch_map : filter_linear_mipmap, repeat_enable;
uniform float now = 0.0;

const float MAP_SIZE = 1024.0;
const float BRAKE = 3.2;  // so schnell bremst die Luft den feinen Staub
const float SINK = 0.12;

varying vec2 at;
varying vec2 pattern;
varying float above;
varying float density;
varying vec3 tone;

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float part = clamp(age / INSTANCE_CUSTOM.y, 0.0, 1.0);
	float size = INSTANCE_CUSTOM.z * (0.3 + 0.7 * sqrt(part));
	vec3 center = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - exp(-age * BRAKE)) / BRAKE;
	center.y -= SINK * age * age;
	at = VERTEX.xy * 2.0;
	pattern = center.xz * 0.31 + at * 0.14 + INSTANCE_CUSTOM.x * 1.7;
	vec3 world = center + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	above = (world.y - ground_height(world.xz)) / size;
	density = INSTANCE_CUSTOM.w * smoothstep(0.0, 0.08, part) * pow(1.0 - part, 1.5);
	vec2 uv = center.xz / MAP_SIZE + 0.5;
	vec3 ground = textureLod(color_map, uv, 2.0).rgb;
	vec3 view = normalize(world - CAMERA_POSITION_WORLD);
	// Staub schwebt voll in der Sonne und ist feiner als der Boden, also heller. Gegen die Sonne leuchtet er auf.
	float glow = 0.6 + 0.9 * exp(-2.2 * acos(clamp(dot(view, TO_SUN), -1.0, 1.0)));
	tone = ground * ground * 1.35 * (SKY_LIGHT * 1.3 + SUN_LIGHT * glow * textureLod(info_map, uv, 0.0).a);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	float cloud = texture(patch_map, pattern).r;
	float shape = smoothstep(1.0, 0.0, length(at) + 0.35 * (cloud - 0.5));
	ALBEDO = encoded(tone);
	ALPHA = density * shape * smoothstep(0.0, 0.3, above);
}
