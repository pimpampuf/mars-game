shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;

#include "atmosphere.gdshaderinc"
#include "ground_look.gdshaderinc"
#include "rock_place.gdshaderinc"

// Schatten der Felsen in der Nähe: dieselbe Form noch einmal, von der Sonne flach auf den Boden
// gedrückt und in der Farbe des Bodens ohne Sonne gezeichnet. Das ergibt scharfe, genau passende
// Schatten, ganz ohne Schattenkarte.
varying vec3 world_pos;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float far = distance(origin, CAMERA_POSITION_WORLD);
	float size = settle(origin, info_map, MAP_SIZE, far);
	vec3 corner = origin + mat3(MODEL_MATRIX) * VERTEX * size;
	// Dem Sonnenstrahl nach unten folgen, bis er den Boden trifft
	float way = 0.0;
	for (int k = 0; k < 5; k++) {
		float gap = corner.y - TO_SUN.y * way - ground_height(corner.xz - TO_SUN.xz * way);
		way = max(way + 0.7 * gap / TO_SUN.y, 0.0);
	}
	way *= 1.0 - smoothstep(SHARP_SHADOWS.x, SHARP_SHADOWS.y, far);
	vec2 place = corner.xz - TO_SUN.xz * way;
	// Etwas anheben, weil der Boden zwischen den Eckpunkten nicht ganz eben ist
	float lift = 0.004 + 0.03 * length(MODEL_MATRIX[0].xyz);
	world_pos = vec3(place.x, ground_height(place) + lift, place.y);
	VERTEX = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
}

void fragment() {
	vec4 ground = ground_look(world_pos, distance(world_pos, CAMERA_POSITION_WORLD));
	ALBEDO = encoded(through_air(ground.rgb * SKY_LIGHT, world_pos, CAMERA_POSITION_WORLD));
}
