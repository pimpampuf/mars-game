shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

#include "cabin_light.gdshaderinc"

// Der Flicken (scripts/patch.gd): gestepptes Gewebe im Gummirahmen, gezeichnet von tools/patch/make_patch.py.
// Beim Abdichten quillt am Rand Dichtschaum heraus, die Leuchtleiste wechselt von Rot auf Grün.
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // Alpha = Leuchtleiste
uniform sampler2D detail_map : filter_linear_mipmap_anisotropic, repeat_disable;  // Normale, Umgebungsschatten, Glanz
uniform sampler2D hole_map : filter_linear_mipmap, repeat_disable;  // Alpha = wie weit ihn das Loch einzieht
uniform vec2 half_size = vec2(0.305, 0.215);
uniform float turn = 0.0;  // so schief sitzt er an der Wand
uniform float wall_radius = 1.978;
uniform float bend = 0.0;  // 0 = flach, 1 = schmiegt sich an die runde Wand
uniform float sag = 0.0;  // 0 = glatt, 1 = vom Unterdruck in das Loch gezogen
uniform float foam = 0.0;  // 0 = kein Schaum, 1 = rundum abgedichtet
uniform float tight = 0.0;  // 0 = Leiste rot, 1 = grün
uniform float front = 0.0;  // 1 = in der Hand: vor allem anderen, sonst steckt er in nahen Wänden

const vec2 HOLE_SIZE = vec2(0.90, 0.56);

varying vec2 place;

vec2 turned(vec2 p, float angle) {
	return vec2(p.x * cos(angle) - p.y * sin(angle), p.x * sin(angle) + p.y * cos(angle));
}

vec2 on_map(vec2 p) {
	vec2 wall = turned(p, turn);
	return vec2(wall.x, -wall.y) / HOLE_SIZE + 0.5;
}

float bumps(vec2 p) {
	return sin(p.x * 97.0 + sin(p.y * 61.0) * 1.8) * sin(p.y * 113.0 + sin(p.x * 53.0) * 1.7);
}

void vertex() {
	place = VERTEX.xy;
	vec2 wall = turned(VERTEX.xy, turn);
	float a = wall.x / wall_radius;
	VERTEX.xy = turned(vec2(mix(wall.x, wall_radius * sin(a), bend), wall.y), -turn);
	VERTEX.z += bend * wall_radius * (1.0 - cos(a));
	VERTEX.z -= sag * 0.030 * smoothstep(0.35, 1.0, textureLod(hole_map, on_map(place), 0.0).a);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z = mix(POSITION.z, POSITION.w, 0.6 * front);
}

void fragment() {
	// Der Schaum steht über den Rahmen hinaus, deshalb ist das Gitter etwas größer als der Flicken.
	vec2 q = abs(place) - half_size + 0.03;
	float rim = 0.03 - length(max(q, 0.0)) - min(max(q.x, q.y), 0.0) + 0.0015 * bumps(place * 0.4);
	float bead = foam * (0.017 + 0.0045 * bumps(place));  // so weit quillt der Schaum hinaus
	if (rim < -bead) {
		discard;
	}
	vec2 uv = vec2(place.x, -place.y) / half_size * 0.5 + 0.5;
	vec4 look = texture(color_map, uv);
	vec4 detail = texture(detail_map, uv);
	vec2 bump = (detail.rg - 0.5) * 2.0;
	vec3 color = look.rgb;
	float shade = detail.b;
	float shine = (detail.a - 0.1) / 0.9;
	vec2 at = on_map(place);
	vec2 tilt = vec2(texture(hole_map, at + vec2(0.0067, 0.0)).a - texture(hole_map, at - vec2(0.0067, 0.0)).a,
			texture(hole_map, at - vec2(0.0, 0.0107)).a - texture(hole_map, at + vec2(0.0, 0.0107)).a) * sag;
	bump += tilt * 2.2;
	float covered = 1.0 - smoothstep(-0.001, 0.001, rim - foam * (0.006 + 0.0035 * bumps(place * 1.3 + 4.0)));
	covered *= step(0.01, foam);
	if (covered > 0.0) {
		float across = clamp((rim + bead) / max(bead + 0.007, 0.001), 0.0, 1.0);  // rund wie eine Wulst
		vec2 out_way = normalize(max(q, vec2(0.0001))) * sign(place);
		bump = mix(bump, out_way * (0.5 - across) * 1.7 + vec2(bumps(place * 2.1), bumps(place.yx * 2.3)) * 0.28, covered);
		color = mix(color, vec3(0.93, 0.74, 0.36), covered);
		shade = mix(shade, 0.62 + 0.38 * sin(across * 3.14), covered);
		shine = mix(shine, 0.35, covered);
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL + TANGENT * bump.x + BINORMAL * bump.y), 0.0)).xyz);
	vec3 way = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec3 mirrored = reflect(way, n);
	float up = n.y * 0.5 + 0.5;
	// Deckenlampen von oben, Warnlampe als kreisendes Rot, Notlicht von unten
	vec3 light = vec3(1.0, 0.94, 0.85) * (0.30 + 0.62 * up) * cabin_light.x;
	float round = 0.5 + 0.5 * cos(cabin_light.w * 2.0);
	light += (1.0 - cabin_light.x) * (vec3(0.27, 0.27, 0.29) + vec3(1.0, 0.06, 0.04) * (0.10 + 0.75 * round * round) * cabin_light.y * (0.4 + 0.6 * up)
			+ vec3(1.0, 0.5, 0.16) * 0.22 * cabin_light.z * (1.0 - 0.6 * up));
	float lamp = smoothstep(0.45, 0.95, mirrored.y) * shine * shine;
	vec3 lit = color * light * shade + light * lamp * 0.35 * shade;
	vec3 led = mix(vec3(1.0, 0.10, 0.04) * (0.55 + 0.45 * round), vec3(0.10, 1.0, 0.32), tight);
	lit += led * 1.5 * (look.a - 0.1) / 0.9 * (1.0 - covered);
	ALBEDO = lit;
}
