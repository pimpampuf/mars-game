shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never;

#include "cabin_light.gdshaderinc"

// Schatten des Reparaturkastens an der Wand, gemessen von tools/blender/leak.py.
uniform sampler2D shade_map : filter_linear_mipmap, repeat_disable;

void fragment() {
	// Gemischt wird im fertigen Bild, deshalb hier mit der Helligkeit fürs Auge rechnen.
	ALBEDO = vec3(0.0);
	ALPHA = cabin_light.x * (1.0 - pow(texture(shade_map, UV).r, 0.4545));
}
