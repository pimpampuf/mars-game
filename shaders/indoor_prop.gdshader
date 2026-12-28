shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

#include "cabin_light.gdshaderinc"

// Gegenstände aus props.glb in der Kapsel, zum Beispiel das Funkgerät: einfaches Licht von der Decke.
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap;  // Alpha: 0,1 = leuchtet selbst
uniform float glow = 1.0;

void fragment() {
	vec4 orm = texture(orm_map, UV);
	vec2 bump = texture(normal_map, UV).rg * 2.0 - 1.0;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL + TANGENT * bump.x + BINORMAL * bump.y), 0.0)).xyz);
	vec3 color = texture(color_map, UV).rgb;
	float up = n.y * 0.5 + 0.5;
	vec3 light = vec3(1.0, 0.94, 0.85) * (0.22 + 0.55 * up) * cabin_light.x
			+ (1.0 - cabin_light.x) * (vec3(0.10) + vec3(0.8, 0.04, 0.03) * cabin_light.y * (0.5 + 0.5 * cos(cabin_light.w * 2.0)));
	ALBEDO = color * light * orm.r + color * glow * 1.6 * clamp((1.0 - orm.a) / 0.9, 0.0, 1.0);
}
