shader_type sky;

#include "atmosphere.gdshaderinc"
#include "veils.gdshaderinc"

uniform float sun_energy = 9.0;

float dither(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))) - 0.5;
}

void sky() {
	vec3 color = sky_color(EYEDIR);
	if (!AT_CUBEMAP_PASS) {
		color += veils(EYEDIR);
		float angle = acos(clamp(dot(EYEDIR, TO_SUN), -1.0, 1.0));
		color += vec3(1.0, 0.97, 0.92) * sun_energy * (1.0 - smoothstep(0.0075, 0.0095, angle));
		// Feines Rauschen gegen sichtbare Farbstufen
		color += dither(FRAGCOORD.xy) / 160.0;
	}
	COLOR = encoded(max(color, vec3(0.0)));
}
