shader_type spatial;
render_mode specular_disabled;

#include "silhouette.gdshaderinc"

// Für alles, was auf dem Gelände steht. Steht es im vorberechneten Schatten eines
// Hügels, bekommt es kein Sonnenlicht.
uniform vec3 albedo : source_color = vec3(0.8);
uniform float gloss : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D surface_map : filter_linear_mipmap, repeat_disable;
uniform float map_size = 1024.0;

varying float sunlit;
varying vec3 world_normal;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sunlit = textureLod(surface_map, world_pos.xz / map_size + 0.5, 0.0).a;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = 1.0;
	// Von unten kommt weniger Himmelslicht.
	AO = mix(0.55, 1.0, normalize(world_normal).y * 0.5 + 0.5);
	// Der Himmel spiegelt sich angedeutet im Visier.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.55, 0.43, 0.33) * gloss * rim * 0.8;
}

void light() {
	float sun = ATTENUATION * sunlit * light_past_casters(world_pos, 0.0);
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * sun * LIGHT_COLOR / PI;
	float shine = pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), 90.0);
	SPECULAR_LIGHT += shine * gloss * sun * LIGHT_COLOR / PI * 2.0;
}
