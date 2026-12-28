shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Innenraum des Wohnmoduls. Das ganze Licht steckt fertig in zwei Texturen (tools/blender/habitat.py):
// tagsüber mit allen Lampen, nachts nur mit der Bettlampe. Hier kommen die Spiegelungen dazu, weil sie sich
// mit dem Blick bewegen.
uniform sampler2D light_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D night_map : source_color, filter_linear_mipmap;
uniform float night : hint_range(0.0, 1.0) = 0.0;  // 0 = Tag, 1 = Nacht
uniform float exposure = 0.55;
uniform float light_range = 2.5;  // wie RANGE in habitat.py
uniform float night_range = 1.25;  // wie NIGHT_RANGE in habitat.py

const float ROOM_RADIUS = 2.7;
const vec4 WINDOW = vec4(0.5236, 0.1885, 1.05, 1.95);  // Winkel, halbe Breite, unten, oben
const vec4 DAY_LAMP = vec4(0.0, 2.55, 0.0, 0.24);  // Papierlampe: Mitte und Radius
const vec4 NIGHT_LAMP = vec4(-2.19, 0.78, -1.17, 0.10);  // Bettlampe
const vec3 DAY_LIGHT = vec3(1.0, 0.82, 0.58) * 2.2;
const vec3 NIGHT_LIGHT = vec3(1.0, 0.62, 0.28) * 1.1;
const vec3 DAY_SKY = vec3(0.86, 0.60, 0.40);
const vec3 NIGHT_SKY = vec3(0.012, 0.020, 0.050);

varying vec3 pos;
varying vec3 normal;
varying vec3 way;  // vom Auge zur Fläche

void vertex() {
	pos = VERTEX;
	normal = NORMAL;
	way = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// Was man im Spiegelbild sieht: Lampe, Fenster, sonst die helle Stoffwand über dem Holz.
vec3 room(vec3 from, vec3 dir, float blur) {
	vec3 wall = mix(vec3(0.20, 0.125, 0.065), vec3(0.36, 0.30, 0.22), smoothstep(-0.25, 0.25, dir.y));
	vec3 seen = wall * mix(1.0, 0.07, night);
	vec4 lamp = night < 0.5 ? DAY_LAMP : NIGHT_LAMP;
	vec3 to_lamp = lamp.xyz - from;
	float far = length(to_lamp);
	float angle = acos(clamp(dot(dir, to_lamp / far), -1.0, 1.0));
	float size = lamp.w / far;
	float wide = size + blur;
	seen += mix(DAY_LIGHT, NIGHT_LIGHT, night) * (size * size / (wide * wide)) * 2.5
			* (1.0 - smoothstep(size * 0.8, size + blur * 1.8 + 0.01, angle));
	float a = max(dot(dir.xz, dir.xz), 0.0001);
	float b = dot(from.xz, dir.xz);
	float c = min(dot(from.xz, from.xz) - ROOM_RADIUS * ROOM_RADIUS, 0.0);
	float t = (-b + sqrt(b * b - a * c)) / a;
	vec3 hit = from + dir * t;
	float soft = 0.02 + blur * t * 0.6;
	float sideways = (abs(abs(atan(hit.x, -hit.z)) - WINDOW.x) - WINDOW.y) * ROOM_RADIUS;
	seen += mix(DAY_SKY, NIGHT_SKY, night) * (1.0 - smoothstep(-soft, soft, sideways))
			* smoothstep(WINDOW.z - soft, WINDOW.z + soft, hit.y) * (1.0 - smoothstep(WINDOW.w - soft, WINDOW.w + soft, hit.y));
	return seen;
}

void fragment() {
	vec4 baked = texture(light_map, UV);
	vec3 color = mix(baked.rgb * light_range, texture(night_map, UV).rgb * night_range, night);
	float shine = clamp((baked.a - 0.1) / 0.9, 0.0, 1.0);
	vec3 n = normalize(normal);
	vec3 view = normalize(way);
	float facing = clamp(-dot(n, view), 0.0, 1.0);
	float grazing = pow(1.0 - facing, 5.0);
	// Glatte Flächen über 0,35 sind Metall und spiegeln stark, der Rest nur flach von der Seite.
	float metal = smoothstep(0.30, 0.60, shine);
	float strength = mix(0.04 + 0.5 * grazing * shine, 0.55 + 0.35 * grazing, metal) * smoothstep(0.0, 0.15, shine);
	float blur = mix(0.30, 0.10, shine);
	ALBEDO = (color + room(pos + n * 0.01, reflect(view, n), blur) * strength) * exposure;
}
