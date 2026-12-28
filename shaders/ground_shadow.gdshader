shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_mix, depth_draw_never, skip_vertex_transform;

#include "atmosphere.gdshaderinc"
#include "silhouette.gdshaderinc"
#include "ground_look.gdshaderinc"
#include "ground_height.gdshaderinc"

// Schatten eines Gegenstands auf dem Boden (scripts/ground_shadow.gd): ein Stück Gitter knapp über dem Gelände,
// das den Boden dort noch einmal ohne Sonne zeichnet, wo sie nicht mehr hinkommt. Abdunkeln durch
// Malnehmen geht nicht, weil die Tonwertkurve auch Weiß verändert.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec3 center;
uniform mat3 to_sun = mat3(1.0);
uniform float extent = 0.0;
uniform float strength = 1.0;

varying vec3 world_pos;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_pos = vec3(place.x, ground_height(place.xz) + 0.012, place.z);
	// Ein wenig zur Kamera hin, sonst flimmert er aus der Ferne.
	vec3 drawn = mix(world_pos, CAMERA_POSITION_WORLD, 0.004);
	VERTEX = (VIEW_MATRIX * vec4(drawn, 1.0)).xyz;
}

void fragment() {
	float shade = silhouette_shadow(mask, center, to_sun, extent, world_pos, extent * 0.5) * strength;
	if (shade < 0.01) {
		discard;
	}
	vec4 ground = ground_look(world_pos, distance(world_pos, CAMERA_POSITION_WORLD));
	ALBEDO = encoded(through_air(ground.rgb * SKY_LIGHT, world_pos, CAMERA_POSITION_WORLD));
	ALPHA = shade;
}
