shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, skip_vertex_transform;

#include "atmosphere.gdshaderinc"
#include "silhouette.gdshaderinc"
#include "rock_place.gdshaderinc"

// Oberfläche aller Formen aus tools/mars/bake_rocks.py. Rot, Grün, Blau = Richtung der
// Oberfläche, Alpha = Helligkeit samt dunkler Ritzen. UV = Ecke der eigenen Form im Bild.
uniform sampler2D look_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D color_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D info_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D rock_shadow_map : filter_linear_mipmap, repeat_disable;

const float MAP_SIZE = 1024.0;
const vec2 SHEET = vec2(2048.0, 1024.0);
const float PAD = 8.0;
const float INSIDE = 496.0;

varying vec3 world_pos;
varying vec3 shape_pos;
varying vec3 normal_x;
varying vec3 normal_y;
varying vec3 normal_z;
varying float above;  // Höhe über dem Boden im Verhältnis zur Größe
varying float sun;  // ob die Sonne hierher kommt
varying float chance;  // Zufallszahl je Fels

void vertex() {
	mat3 turned = mat3(MODEL_MATRIX);
	vec3 origin = MODEL_MATRIX[3].xyz;
	chance = rock_chance(origin.zx);
	float shown = settle(origin, info_map, MAP_SIZE, distance(origin, CAMERA_POSITION_WORLD));
	shape_pos = VERTEX;
	world_pos = origin + turned * VERTEX * shown;
	mat3 upright = transpose(inverse(turned));
	normal_x = upright[0];
	normal_y = upright[1];
	normal_z = upright[2];
	float size = length(turned[0]);
	above = (world_pos.y - ground_height(world_pos.xz)) / size;
	// Kurz vor dem Fels messen, sonst läge er in seinem eigenen Schatten.
	vec2 ahead = (origin.xz + TO_SUN.xz * size * 1.7) / MAP_SIZE + 0.5;
	sun = textureLod(info_map, origin.xz / MAP_SIZE + 0.5, 0.0).a * textureLod(rock_shadow_map, ahead, 0.0).r;
	VERTEX = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
}

void fragment() {
	// Jede Richtung vom Mittelpunkt aus hat ihre Stelle im Bild (Oktaeder-Abbildung).
	vec3 way = normalize(shape_pos);
	way /= abs(way.x) + abs(way.y) + abs(way.z);
	vec2 at = way.xz;
	if (way.y < 0.0) {
		at = (1.0 - abs(way.zx)) * vec2(way.x < 0.0 ? -1.0 : 1.0, way.z < 0.0 ? -1.0 : 1.0);
	}
	float pixel = sqrt(length(dFdx(shape_pos)) * length(dFdy(shape_pos)));
	float level = clamp(log2(pixel * 187.0 + 0.001), 0.0, 4.0);
	vec4 look = textureLod(look_map, UV + (PAD + (at * 0.5 + 0.5) * INSIDE) / SHEET, level);
	look.a *= 1.67;
	vec3 turn = look.rgb * 2.0 - 1.0;
	vec3 n = normalize(normal_x * turn.x + normal_y * turn.y + normal_z * turn.z);

	vec3 ground = texture(color_map, world_pos.xz / MAP_SIZE + 0.5, 1.0).rgb;
	ground *= ground;
	vec3 stone = mix(vec3(0.115, 0.082, 0.064), vec3(0.285, 0.170, 0.100), chance);
	stone = mix(stone, ground * 0.85, 0.3) * look.a;
	// Staub liegt oben auf und sammelt sich am Fuß.
	float dust = smoothstep(0.55, 1.0, n.y) * (0.15 + 0.4 * fract(chance * 7.0));
	dust = max(dust, 0.9 * (1.0 - smoothstep(0.0, 0.16, above)));
	vec3 color = mix(stone, ground * mix(1.0, look.a, 0.6), dust);

	float up = n.y * 0.5 + 0.5;
	vec3 soft = SKY_LIGHT * up * (1.0 + 0.5 * dot(n.xz, TO_SUN.xz))
			+ ground * (SKY_LIGHT + SUN_LIGHT * FLAT_SUN * sun) * (1.0 - up);
	soft *= 0.4 + 0.6 * smoothstep(-0.05, 0.4, above);
	float direct = max(dot(n, TO_SUN), 0.0) * sun * light_past_casters(world_pos, 0.15);
	color *= soft + SUN_LIGHT * direct;
	ALBEDO = encoded(through_air(color, world_pos, CAMERA_POSITION_WORLD));
}
