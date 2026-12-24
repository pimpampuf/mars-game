// Lage eines Felsens, gemeinsam für den Felsen selbst und für seinen Schatten.
#include "ground_height.gdshaderinc"

// Kleine Steine kommen aus wenigen Mustern (scripts/stone_carpet.gd). Ihre Höhe
// bekommen sie erst hier, und wo laut Bodenkarte (Blau) wenige liegen sollen, bleiben welche weg.
uniform bool scattered = false;
uniform float view_distance = 0.0;

float rock_chance(vec2 place) {
	return fract(sin(dot(place, vec2(12.9898, 78.233))) * 43758.5453);
}

// Verschiebt den Mittelpunkt auf den Boden und liefert, wie groß der Fels gezeichnet wird.
float settle(inout vec3 origin, sampler2D ground_info, float map_size, float far) {
	float size = 1.0;
	if (scattered) {
		float crowd = textureLod(ground_info, origin.xz / map_size + 0.5, 0.0).b;
		size = smoothstep(0.0, 0.08, crowd - rock_chance(origin.xz));
		origin.y += ground_height(origin.xz);
	}
	if (view_distance > 0.0) {
		// Am Rand der Sichtweite schrumpfen, statt plötzlich zu verschwinden.
		size *= 1.0 - smoothstep(view_distance * 0.75, view_distance, far);
	}
	return size;
}
