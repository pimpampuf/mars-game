shader_type spatial;
render_mode specular_disabled;

#include "silhouette.gdshaderinc"

uniform sampler2D detail_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D surface_map : filter_linear_mipmap, repeat_disable;
uniform float map_size = 1024.0;
uniform float view_distance = 0.0;
uniform vec3 color_rock : source_color = vec3(0.47, 0.345, 0.28);
uniform vec3 color_dark : source_color = vec3(0.33, 0.245, 0.21);
uniform vec3 color_sand : source_color = vec3(0.60, 0.385, 0.27);

varying vec3 world_pos;
varying vec3 world_normal;
varying float hill_light;
varying float base;
varying float tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	if (view_distance > 0.0) {
		// Am Rand der Sichtweite schrumpfen, statt plötzlich zu verschwinden.
		VERTEX *= 1.0 - smoothstep(view_distance * 0.75, view_distance, distance(origin, CAMERA_POSITION_WORLD));
	}
	base = 1.0 - smoothstep(-0.45, 0.1, VERTEX.y);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL);
	hill_light = textureLod(surface_map, origin.xz / map_size + 0.5, 0.0).a;
	tint = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 side = texture(detail_map, vec2(world_pos.x + world_pos.z, world_pos.y) * 0.45).rgb;
	vec3 top = texture(detail_map, world_pos.xz * 0.45).rgb;
	vec3 grain = mix(side, top, smoothstep(0.35, 0.75, abs(n.y)));
	n = normalize(n + vec3(grain.r - 0.5, 0.0, grain.g - 0.5) * 0.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	vec3 color = mix(color_dark, color_rock, 0.35 + 0.65 * tint) * (0.55 + 0.9 * grain.b);
	// Staub liegt oben auf und sammelt sich am Fuß.
	float dust = max(smoothstep(0.55, 0.95, n.y) * 0.65, base * 0.8);
	ALBEDO = mix(color, color_sand * (0.7 + 0.6 * grain.b), dust);
	ROUGHNESS = 1.0;
	AO = mix(0.5, 1.0, n.y * 0.5 + 0.5) * (1.0 - 0.35 * base);
}

void light() {
	float sun = ATTENUATION * hill_light * light_past_casters(world_pos, 0.15);
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * sun * LIGHT_COLOR / PI;
}
