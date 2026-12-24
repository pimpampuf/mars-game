shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;

#include "atmosphere.gdshaderinc"
#include "silhouette.gdshaderinc"
#include "ground_look.gdshaderinc"
#include "ground_height.gdshaderinc"

// Fußabdruck im Staub: ein Stück Boden mit eingedrückter Sohle, beleuchtet wie der Boden selbst.
// Neben der Sohle sieht es genauso aus wie der Boden darunter, deshalb ist kein Rand zu sehen.
uniform sampler2D relief_map : filter_linear_mipmap, repeat_disable;
uniform vec2 size = vec2(0.22, 0.44);  // Breite und Länge des Bilds in Metern
uniform float newest = 0.0;
uniform float kept = 300.0;

const vec2 PIXELS = vec2(128.0, 256.0);
const float LOWEST = -0.016;
const float RANGE = 0.024;

varying vec3 world_pos;
varying vec2 right;
varying vec2 back;
varying float strength;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_pos = vec3(place.x, ground_height(place.xz) + 0.01, place.z);
	right = normalize(MODEL_MATRIX[0].xz);
	back = normalize(MODEL_MATRIX[2].xz);
	strength = INSTANCE_CUSTOM.y * (1.0 - smoothstep(0.85, 1.0, (newest - INSTANCE_CUSTOM.x) / kept));
	VERTEX = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
}

float relief(vec2 uv, float level) {
	return LOWEST + RANGE * textureLod(relief_map, uv, level).r;
}

void fragment() {
	vec2 pixel = fwidth(UV) * PIXELS;
	float level = max(log2(max(pixel.x, pixel.y)), 0.0);
	float here = relief(UV, level);
	vec2 side = vec2(1.5) / PIXELS * exp2(level);
	float across = (relief(UV + vec2(side.x, 0.0), level) - relief(UV - vec2(side.x, 0.0), level)) / (2.0 * side.x * size.x);
	float along = (relief(UV + vec2(0.0, side.y), level) - relief(UV - vec2(0.0, side.y), level)) / (2.0 * side.y * size.y);
	vec4 ground = ground_look(world_pos, distance(world_pos, CAMERA_POSITION_WORLD));
	vec4 info = textureLod(info_map, world_pos.xz / MAP_SIZE + 0.5, 0.0);
	float deep = strength * (1.0 - 0.85 * info.g);  // auf Fels bleibt kaum etwas zurück
	vec2 slope = (right * across + back * along) * deep;

	// Der Sonne ein Stück entgegen: Liegt dort etwas höher, wirft es hierher Schatten.
	vec2 towards = normalize(TO_SUN.xz);
	vec2 stride = vec2(dot(towards, right), dot(towards, back)) / size * 0.008;
	float rise = 0.008 * TO_SUN.y / length(TO_SUN.xz);
	float hidden = 0.0;
	for (float k = 1.0; k < 6.5; k++) {
		hidden = max(hidden, (relief(UV + stride * k, level) - here) * deep - rise * k);
	}
	float lit = max(TO_SUN.y - dot(slope, TO_SUN.xz), 0.0) / sqrt(1.0 + dot(slope, slope)) / FLAT_SUN;
	lit *= 1.0 - smoothstep(0.0, 0.0015, hidden);

	float pressed = clamp(-here / 0.012, 0.0, 1.0) * deep;
	vec3 color = ground.rgb * (1.0 - 0.16 * pressed);
	float sun = ground.a * lit * light_past_casters(world_pos, 0.5);
	color *= SKY_LIGHT * (1.0 - 0.25 * pressed) + SUN_LIGHT * sun;
	ALBEDO = encoded(through_air(color, world_pos, CAMERA_POSITION_WORLD));
}
