shader_type spatial;
render_mode specular_disabled;

#include "atmosphere.gdshaderinc"
#include "silhouette.gdshaderinc"

// Für Modelle mit gemalten Texturen (Astronaut, Kapsel). Rechnet Sonne, Schatten und
// Spiegelungen des Marshimmels selbst, weil es keine Echtzeit-Schatten gibt.
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
// Rot = Umgebungsschatten, Grün = Rauheit, Blau = Metall. Alpha = ob die Sonne hinkommt,
// vorberechnet für Dinge, die sich nie bewegen (0,1 = Schatten, 1 = Sonne). Mit glow > 0
// bedeutet Alpha stattdessen: 0,1 = leuchtet selbst, 1 = normal.
uniform sampler2D orm_map : filter_linear_mipmap;
uniform float glow = 0.0;

// Bodenkarte, Alpha = ob die Sonne hinkommt, dazu die Schatten der Felsen
uniform sampler2D info_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D rock_shadow_map : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform float map_size = 1024.0;
// Bodenhöhe unter dem Objekt und Richtung zur Sonne, für Schatten in der richtigen Höhe.
uniform float ground_height = 0.0;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);

varying vec3 world_pos;
varying float sunlit;
varying vec3 glint;  // Farbe des Sonnenglanzes: bei Metall die des Metalls

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ground_light(vec2 xz) {
	vec2 uv = xz / map_size + 0.5;
	return textureLod(info_map, uv, 0.0).a * textureLod(rock_shadow_map, uv, 0.0).r;
}

// Ein Punkt liegt nur dann im Schatten, wenn sowohl der Boden senkrecht unter ihm als auch
// der Boden in Verlängerung des Sonnenstrahls dunkel ist.
float static_light(vec3 pos) {
	float height = max(pos.y - ground_height, 0.0);
	return max(ground_light(pos.xz), ground_light(pos.xz - to_sun.xz * height / to_sun.y));
}

// Was sich spiegelt: vereinfachter Himmel, darunter der Boden. Absichtlich dunkler und röter als
// der echte Himmel, sonst sehen Folie und Visier fahl aus.
vec3 surroundings(vec3 direction, float roughness) {
	float up = max(direction.y, 0.0);
	vec3 sky = mix(vec3(0.75, 0.46, 0.26), vec3(0.34, 0.18, 0.107), pow(up, 0.55));
	float angle = acos(clamp(dot(direction, to_sun), -1.0, 1.0));
	sky += vec3(0.75, 0.46, 0.26) * 0.35 * exp(-angle * 1.8);
	sky += vec3(0.34, 0.48, 0.64) * 1.6 * (1.0 - roughness) * exp(-angle * mix(12.0, 4.0, roughness));
	vec3 ground = vec3(0.30, 0.115, 0.045) * mix(1.0, 0.55, clamp(-direction.y, 0.0, 1.0));
	float soft = 0.02 + roughness * 0.7;
	return mix(ground, sky, smoothstep(-soft, soft, direction.y));
}

void fragment() {
	vec3 base = texture(color_map, UV).rgb;
	vec4 orm = texture(orm_map, UV);
	float shade = orm.r;
	float roughness = max(orm.g, 0.05);
	float metal = orm.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	float marked = clamp((orm.a - 0.1) / 0.9, 0.0, 1.0);
	sunlit = (glow > 0.0 ? 1.0 : marked) * static_light(world_pos) * light_past_casters(world_pos, 0.0);

	// NORMAL_MAP wirkt erst nach fragment(), für die Spiegelung hier selbst rechnen.
	vec3 bump = NORMAL_MAP * 2.0 - 1.0;
	bump.z = sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.0));
	vec3 n = normalize(TANGENT * bump.x + BINORMAL * bump.y + NORMAL * bump.z);
	vec3 world_n = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 mirrored = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 f0 = mix(vec3(0.04), base, metal);
	vec3 fresnel = f0 + (max(vec3(1.0 - roughness), f0) - f0) * pow(1.0 - facing, 5.0);

	// Farbiges Metall etwas kräftiger, sonst bleicht Gold im hellen Glanz ins Gelbgrüne aus.
	vec3 hue = base / max(max(base.r, max(base.g, base.b)), 0.001);
	glint = mix(vec3(0.04), base * mix(vec3(1.0), hue, 0.5) * 0.9, metal);

	ALBEDO = base * (1.0 - metal);
	ROUGHNESS = roughness;
	METALLIC = metal;
	SPECULAR = 0.5;
	// Von unten kommt weniger Himmelslicht, dafür etwas rötliches vom Boden.
	AO = shade * mix(0.5, 1.0, world_n.y * 0.5 + 0.5);
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = surroundings(mirrored, roughness) * fresnel * shade * (1.0 + 0.35 * metal)
			+ ALBEDO * vec3(0.16, 0.055, 0.02) * shade * clamp(0.35 - world_n.y * 0.65, 0.0, 1.0)
			+ base * glow * (1.0 - marked);
	vec3 way = world_pos - CAMERA_POSITION_WORLD;
	FOG = vec4(sky_color(normalize(vec3(way.x, max(way.y, 0.0), way.z))), 1.0 - exp(-length(way) * HAZE));
}

void light() {
	float towards = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 sun = ATTENUATION * sunlit * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += towards * sun;
	// Glanzlicht nach GGX
	vec3 half_way = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, half_way), 0.0, 1.0);
	float a = ROUGHNESS * ROUGHNESS;
	float a2 = max(a * a, 0.0006);
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float peak = a2 / (d * d) * 0.25;
	float shine = peak / (1.0 + peak * 0.25) / max(mix(1.0, clamp(dot(LIGHT, half_way), 0.0, 1.0), 0.9), 0.2);
	SPECULAR_LIGHT += towards * sun * shine * glint;
}
