// Licht und Luft auf dem Mars, gemeinsam für Boden, Felsen, Modelle, Horizont und Himmel.
// Sonne und Himmelslicht gehören zu den Werten in scenes/main.tscn und tools/mars/bake_map.py.
const vec3 TO_SUN = vec3(0.69483, 0.25882, 0.67099);  // wie scripts/sun.gd
const float FLAT_SUN = 0.25882;  // so viel Sonne bekommt ebener Boden
const vec3 SUN_LIGHT = vec3(3.0, 2.36, 1.71);
const vec3 SKY_LIGHT = vec3(0.42, 0.25, 0.155);
const float HAZE = 1.0 / 12000.0;

// Hier wird überall mit linearem Licht gerechnet. Der Compatibility-Renderer erwartet ALBEDO und
// die Himmelsfarbe aber sRGB-kodiert und wandelt sie selbst zurück.
vec3 encoded(vec3 light) {
	return max(1.055 * pow(light, vec3(0.416666667)) - 0.055, vec3(0.0));
}

// Himmelsfarbe ohne Sonnenscheibe: am Horizont hell und staubig, oben dunkler, rund um die
// tiefe Sonne weißlich mit blauem Hof.
vec3 sky_color(vec3 dir) {
	float up = max(dir.y, 0.0);
	float angle = acos(clamp(dot(dir, TO_SUN), -1.0, 1.0));
	vec3 color = mix(vec3(1.02, 0.50, 0.245), vec3(0.300, 0.155, 0.084), 1.0 - exp(-up * 2.6));
	color *= 0.92 + 0.36 * exp(-angle * 1.4);
	color += vec3(0.42, 0.33, 0.24) * 0.6 * exp(-angle * 3.4);
	color += vec3(0.22, 0.42, 0.66) * 0.95 * exp(-angle * 8.0);
	return color;
}

// Staub in der Luft: Je weiter etwas weg ist, desto mehr nimmt es die Himmelsfarbe an.
vec3 through_air(vec3 color, vec3 place, vec3 eye) {
	vec3 way = place - eye;
	float far = length(way);
	vec3 dir = way / max(far, 0.001);
	dir.y = max(dir.y, 0.0);
	return mix(sky_color(dir), color, exp(-far * HAZE));
}
