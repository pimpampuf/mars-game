shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

#include "atmosphere.gdshaderinc"
#include "ground_detail.gdshaderinc"

// Umland bis 6 km. Wurzel der Farbe aus Satellitenbildern, Alpha = Sonnenlicht samt Schatten.
uniform sampler2D mid_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D far_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float mid_half = 1536.0;
uniform float far_half = 6144.0;
uniform bool with_detail = false;  // nur für die Kacheln direkt am Kartenrand

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float away = max(abs(world_pos.x), abs(world_pos.z));
	vec4 mid = texture(mid_map, world_pos.xz / (mid_half * 2.0) + 0.5);
	vec4 wide = texture(far_map, world_pos.xz / (far_half * 2.0) + 0.5);
	vec4 ground = mix(mid, wide, smoothstep(mid_half - 120.0, mid_half - 10.0, away));
	vec3 color = ground.rgb * ground.rgb;
	float light = ground.a;
	float far = distance(world_pos, CAMERA_POSITION_WORLD);
	if (with_detail && far < DETAIL_END) {
		vec4 detail = ground_close_up(world_pos.xz, COLOR.rg, far);
		color *= detail.rgb;
		light = add_relief(light, detail.a, smoothstep(0.0, 0.12, light));
	}
	color *= SKY_LIGHT + SUN_LIGHT * light;
	ALBEDO = encoded(through_air(color, world_pos, CAMERA_POSITION_WORLD));
}
