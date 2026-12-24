shader_type spatial;
render_mode specular_disabled;

#include "silhouette.gdshaderinc"

// Für alles, was auf dem Gelände steht. Steht es im vorberechneten Schatten eines
// Hügels, bekommt es kein Sonnenlicht.
uniform vec3 albedo : source_color = vec3(0.8);
uniform float gloss : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D surface_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D rock_shadow_map : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform float map_size = 1024.0;
// Bodenhöhe unter dem Objekt und Richtung zur Sonne, für Schatten in der richtigen Höhe.
uniform float ground_height = 0.0;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);

varying vec3 world_normal;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float ground_light(vec2 xz) {
	vec2 uv = xz / map_size + 0.5;
	return min(textureLod(surface_map, uv, 0.0).a, textureLod(rock_shadow_map, uv, 0.0).r);
}

// Ein Punkt liegt nur dann im Schatten, wenn sowohl der Boden senkrecht unter ihm als auch
// der Boden in Verlängerung des Sonnenstrahls dunkel ist. So wird man von unten nach oben
// dunkel, wenn man in den Schatten eines niedrigen Felsens läuft.
float static_light(vec3 pos) {
	float height = max(pos.y - ground_height, 0.0);
	return max(ground_light(pos.xz), ground_light(pos.xz - to_sun.xz * height / to_sun.y));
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
	float sun = ATTENUATION * static_light(world_pos) * light_past_casters(world_pos, 0.0);
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * sun * LIGHT_COLOR / PI;
	float shine = pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), 90.0);
	SPECULAR_LIGHT += shine * gloss * sun * LIGHT_COLOR / PI * 2.0;
}
