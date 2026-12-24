shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;

#include "atmosphere.gdshaderinc"
#include "veils.gdshaderinc"

// Alles, was weiter als 6 km weg ist, als Panorama auf einem Zylinder. Farbe = beleuchtetes
// Gelände, schon durch den Dunst abgeschwächt; Alpha = wie viel davon durch den Dunst dringt.
// Farben stehen in den Bildern als Wurzel, damit dunkle Töne genug Stufen haben.
uniform sampler2D horizon_map : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Nicht bis ganz an den Bildrand: Oben würde sonst die unterste Zeile durchscheinen.
	vec4 seen = texture(horizon_map, vec2(UV.x, clamp(UV.y, 0.01, 0.99)));
	vec3 dir = normalize(world_pos - CAMERA_POSITION_WORLD);
	// Unter dem Horizont wie im Dunst über dem Boden, darüber genau wie der Himmel dahinter.
	vec3 air = sky_color(vec3(dir.x, max(dir.y, 0.0), dir.z)) + veils(dir);
	ALBEDO = encoded(seen.rgb * seen.rgb + air * (1.0 - seen.a));
}
