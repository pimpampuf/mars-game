shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

#include "atmosphere.gdshaderinc"
#include "silhouette.gdshaderinc"
#include "ground_look.gdshaderinc"

// Begehbare Karte. Die Höhe kommt aus einer Textur, alle Kacheln teilen sich dieselben Gitter.
uniform highp sampler2D height_map : filter_nearest, repeat_disable;

varying vec3 world_pos;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// VERTEX.y ist nur an der Schürze ungleich 0, die Ritzen zwischen Kacheln verdeckt.
	VERTEX.y += texelFetch(height_map, ivec2(round(world.xz + MAP_SIZE * 0.5)), 0).r;
	world_pos = vec3(world.x, VERTEX.y, world.z);
}

void fragment() {
	vec4 ground = ground_look(world_pos, distance(world_pos, CAMERA_POSITION_WORLD));
	vec3 color = ground.rgb * (SKY_LIGHT + SUN_LIGHT * ground.a * light_past_casters(world_pos, 0.5));
	ALBEDO = encoded(through_air(color, world_pos, CAMERA_POSITION_WORLD));
}
