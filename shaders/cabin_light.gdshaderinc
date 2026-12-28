// Zustand der Beleuchtung in der Kapsel, setzt scripts/cabin_alarm.gd:
// x = Deckenlampen (1 = normal), y = Warnlampen, z = Notlicht, w = Drehung der Warnlampen
global uniform vec4 cabin_light;

const float ALARM_RANGE = 2.0;  // wie in tools/blender/interior.py
const vec3 BEACON = vec3(0.0, 2.41, 1.86);  // Warnlampen über Luke (-z) und Schränken (+z)

// Wie viel vom kreisenden Lichtkegel einer Warnlampe hier ankommt.
float sweep(vec3 place, float side) {
	vec2 way = place.xz - vec2(0.0, BEACON.z * side);
	float angle = cabin_light.w * side;
	float along = dot(normalize(way + vec2(0.0001)), vec2(sin(angle), cos(angle)));
	// Zwei Kegel, vorn und hinten. Direkt an der Lampe ist alles gleich hell, sonst gäbe es dort eine harte Kante.
	return mix(0.45, along * along * along * along, smoothstep(0.15, 1.1, length(way)));
}

// Womit das normale Licht malzunehmen ist, wenn die Deckenlampen aus sind. `share` ist die Wurzel der Anteile.
vec3 alarm_light(vec3 share, vec3 place) {
	share *= share * ALARM_RANGE;
	float red = 0.18 + 1.1 * (sweep(place, -1.0) + sweep(place, 1.0));
	return vec3(0.42, 0.45, 0.52) * share.r + vec3(0.50, 0.014, 0.008) * share.g * red * cabin_light.y
			+ vec3(0.36, 0.17, 0.05) * share.b * cabin_light.z;
}

// Die Warnlampen selbst leuchten, dazu ein Hof an der Wand.
vec3 beacon_glare(vec3 place) {
	vec3 to_front = place - BEACON * vec3(1.0, 1.0, -1.0);
	vec3 to_back = place - BEACON;
	float near = min(dot(to_front, to_front), dot(to_back, to_back));
	return cabin_light.y * vec3(1.0, 0.05, 0.03) * (4.0 * (1.0 - smoothstep(0.004, 0.0085, near)) + 0.35 * exp(-near * 18.0));
}
