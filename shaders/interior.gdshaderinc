// Gemeinsamer Teil für alles in der Kapsel. Das ganze Licht steckt fertig in der Textur
// (tools/blender/interior.py), hier kommen nur die Spiegelungen dazu, weil sie sich mit dem Blick bewegen.
// Mit HOLE kommt das Loch in der Wand dazu, siehe interior_hole.gdshader.
uniform sampler2D light_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D alarm_map : filter_linear_mipmap;  // Anteile von Tageslicht, Warnlampen und Notlicht
uniform float light_range = 2.5;  // wie RANGE in tools/blender/interior.py
uniform float exposure = 0.55;
uniform float room_radius = 2.0;
uniform vec4 window = vec4(0.61, 0.26, 1.2, 2.05);  // Winkel, halbe Breite, unten, oben

#ifdef HOLE
// Karte aus tools/blender/leak.py: Rot = Abstand zum Rand, Grün = Haarrisse, Blau = Flecken
uniform sampler2D hole_map : filter_linear_mipmap, repeat_disable;
uniform vec3 hole_place;  // Winkel ab der Luke, Höhe, Radius der Wand
const vec2 HOLE_SIZE = vec2(0.90, 0.56);
const float HOLE_RANGE = 0.10;
#endif

#include "cabin_light.gdshaderinc"

const vec3 LAMP = vec3(1.0, 0.92, 0.80);
const vec3 OUTSIDE = vec3(0.80, 0.52, 0.32);
const vec2 LAMP_RING = vec2(1.46, 2.58);  // Radius, Höhe

varying vec3 pos;
varying vec3 normal;

void vertex() {
	pos = VERTEX;
	normal = NORMAL;
}

// Was man im Spiegelbild sieht: Lampenring, Fenster, sonst die graue Wand.
vec3 room(vec3 from, vec3 dir, float blur) {
	vec3 seen = vec3(0.10, 0.095, 0.088);
	float up = (LAMP_RING.y - from.y) / max(dir.y, 0.001);
	float ring = abs(length(from.xz + dir.xz * up) - LAMP_RING.x);
	float width = 0.05 + blur * up * 0.9;
	seen *= mix(0.25, 1.0, cabin_light.x);
	seen += LAMP * 2.6 * cabin_light.x * step(0.01, dir.y) * (0.05 / width) * (1.0 - smoothstep(width * 0.5, width * 1.6, ring));
	float a = max(dot(dir.xz, dir.xz), 0.0001);
	float b = dot(from.xz, dir.xz);
	float c = min(dot(from.xz, from.xz) - room_radius * room_radius, 0.0);
	float t = (-b + sqrt(b * b - a * c)) / a;
	vec3 hit = from + dir * t;
	float soft = 0.02 + blur * t * 0.6;
	float sideways = (abs(abs(atan(hit.x, -hit.z)) - window.x) - window.y) * room_radius;
	seen += OUTSIDE * (1.0 - smoothstep(-soft, soft, sideways)) * smoothstep(window.z - soft, window.z + soft, hit.y)
			* (1.0 - smoothstep(window.w - soft, window.w + soft, hit.y));
	return seen;
}

void fragment() {
	vec4 baked = texture(light_map, UV);
	vec3 color = baked.rgb * light_range;
	float shine = clamp((baked.a - 0.1) / 0.9, 0.0, 1.0);
#ifdef HOLE
	vec2 spot = vec2((atan(pos.x, -pos.z) - hole_place.x) * hole_place.z, hole_place.y - pos.y) / HOLE_SIZE + 0.5;
	vec3 here = texture(hole_map, spot).rgb;
	float away = (here.r - 0.5) * HOLE_RANGE;
	vec2 step_x = vec2(0.004, 0.0);
	vec2 step_y = vec2(0.0, 0.0064);
	vec2 slope = vec2(texture(hole_map, spot + step_x).r - texture(hole_map, spot - step_x).r,
			texture(hole_map, spot - step_y).r - texture(hole_map, spot + step_y).r);
	slope /= max(length(slope), 0.0001);
	if (away < -0.0004) {
		discard;
	}
	// Das Blech ist zum Loch hin nach außen gebogen: über dem Loch dunkler, darunter heller.
	float bend = 1.0 - smoothstep(0.0, 0.034, away);
	color *= 1.0 - slope.y * 0.55 * bend * bend;
	// Ruß, abgeplatzter Lack, blankes Metall an der Kante
	color *= mix(1.0, 0.45, (1.0 - smoothstep(0.004, 0.05, away)) * smoothstep(0.30, 0.75, here.b));
	vec3 light = vec3(0.62, 0.58, 0.52) * (1.0 - slope.y * 0.45);
	float chipped = 1.0 - smoothstep(0.0, 0.0012, away - 0.004 - 0.012 * smoothstep(0.35, 0.8, here.b));
	color = mix(color, vec3(0.20, 0.19, 0.18) * light, chipped);
	float bare = 1.0 - smoothstep(0.0018, 0.0030, away - 0.002 * here.b);
	color = mix(color, vec3(0.95, 0.93, 0.90) * light, bare);
	color *= mix(1.0, 0.07, here.g);
	shine *= 1.0 - chipped;
#endif
	vec3 n = normalize(normal);
	vec3 view = normalize(pos - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz);
	float facing = clamp(-dot(n, view), 0.0, 1.0);
	float grazing = pow(1.0 - facing, 5.0);
	// Glatte Flächen über 0,35 sind Metall und spiegeln stark, der Rest nur flach von der Seite.
	float metal = smoothstep(0.30, 0.60, shine);
	float strength = mix(0.04 + 0.5 * grazing * shine, 0.55 + 0.35 * grazing, metal) * smoothstep(0.0, 0.15, shine);
	float blur = mix(0.30, 0.10, shine);
	color *= mix(alarm_light(texture(alarm_map, UV).rgb, pos), vec3(1.0), cabin_light.x);
	ALBEDO = (color + beacon_glare(pos) + room(pos + n * 0.01, reflect(view, n), blur) * strength) * exposure;
}
