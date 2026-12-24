shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Der Flicken (scripts/patch.gd): graues Gewebe mit orangem Kleberand.
uniform sampler2D hole_map : filter_linear_mipmap, repeat_disable;  // Alpha = wie weit ihn das Loch einzieht
uniform vec2 half_size = vec2(0.305, 0.215);
uniform float turn = 0.0;  // so schief sitzt er an der Wand
uniform float wall_radius = 1.978;
uniform float bend = 0.0;  // 0 = flach, 1 = schmiegt sich an die runde Wand
uniform float sag = 0.0;  // 0 = glatt, 1 = vom Unterdruck in das Loch gezogen
uniform float front = 0.0;  // 1 = in der Hand: vor allem anderen, sonst steckt er in nahen Wänden

const vec2 HOLE_SIZE = vec2(0.90, 0.56);
const float CELL = 0.0052;

varying vec2 place;

vec2 turned(vec2 p, float angle) {
	return vec2(p.x * cos(angle) - p.y * sin(angle), p.x * sin(angle) + p.y * cos(angle));
}

vec2 on_map(vec2 p) {
	vec2 wall = turned(p, turn);
	return vec2(wall.x, -wall.y) / HOLE_SIZE + 0.5;
}

void vertex() {
	place = VERTEX.xy;
	vec2 wall = turned(VERTEX.xy, turn);
	float a = wall.x / wall_radius;
	VERTEX.xy = turned(vec2(mix(wall.x, wall_radius * sin(a), bend), wall.y), -turn);
	VERTEX.z += bend * wall_radius * (1.0 - cos(a));
	VERTEX.z -= sag * 0.022 * smoothstep(0.35, 1.0, textureLod(hole_map, on_map(place), 0.0).a);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z = mix(POSITION.z, POSITION.w, 0.6 * front);
}

void fragment() {
	vec2 q = abs(place) - half_size + 0.03;
	float rim = 0.03 - length(max(q, 0.0)) - min(max(q.x, q.y), 0.0);  // Abstand zum Rand
	vec2 at = on_map(place);
	vec2 tilt = vec2(texture(hole_map, at + vec2(0.0067, 0.0)).a - texture(hole_map, at - vec2(0.0067, 0.0)).a,
			texture(hole_map, at - vec2(0.0, 0.0107)).a - texture(hole_map, at + vec2(0.0, 0.0107)).a) * sag;
	// Gewebe, aus der Ferne ausgeblendet, sonst flimmert es
	vec2 thread = place / CELL;
	float over = mod(floor(thread.x) + floor(thread.y), 2.0);
	vec2 cell = abs(fract(thread) - 0.5);
	float close = 1.0 - smoothstep(0.25, 0.7, max(fwidth(thread.x), fwidth(thread.y)));
	float weave = 1.0 + (0.14 * smoothstep(0.1, 0.45, mix(cell.x, cell.y, over)) - 0.07) * close;
	vec3 color = vec3(0.50, 0.50, 0.49) * weave;
	color = mix(color, vec3(0.72, 0.20, 0.03), smoothstep(0.034, 0.0325, rim));
	color *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.0022, abs(rim - 0.0335)));
	color *= 1.0 + 0.30 * (1.0 - smoothstep(0.0, 0.0035, rim)) * sign(place.y);
	color *= clamp(1.0 + tilt.y * 2.4 - tilt.x * 0.8, 0.45, 1.6);
	color *= 1.0 + 0.045 * sin(place.x * 61.0 + sin(place.y * 47.0) * 1.6) * sin(place.y * 38.0 + place.x * 20.0);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;  // die Lampen sind oben
	ALBEDO = color * (0.63 + 0.22 * up);
}
