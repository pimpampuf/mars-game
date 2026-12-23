shader_type sky;

uniform vec3 color_zenith : source_color = vec3(0.62, 0.465, 0.36);
uniform vec3 color_horizon : source_color = vec3(0.88, 0.71, 0.55);
// Auf dem Mars ist der Himmel rund um die tiefe Sonne bläulich.
uniform vec3 color_halo : source_color = vec3(0.62, 0.72, 0.82);
uniform float halo_energy = 0.9;
uniform float sun_energy = 9.0;

float dither(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))) - 0.5;
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 color = mix(color_horizon, color_zenith, pow(up, 0.55));

	float angle = acos(clamp(dot(EYEDIR, LIGHT0_DIRECTION), -1.0, 1.0));
	// Weite, helle Staubaufhellung zur Sonne hin, darin der blaue Hof.
	color += color_horizon * 0.35 * exp(-angle * 1.8);
	float halo = exp(-angle * 5.5);
	color = mix(color, color_halo, halo * 0.75) + color_halo * halo_energy * exp(-angle * 14.0);
	if (!AT_CUBEMAP_PASS) {
		color += vec3(1.0, 0.97, 0.92) * sun_energy * (1.0 - smoothstep(0.0075, 0.0095, angle));
		// Feines Rauschen gegen sichtbare Farbstufen.
		color += dither(FRAGCOORD.xy) / 160.0;
	}
	COLOR = color;
}
