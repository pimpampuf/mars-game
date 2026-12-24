#include "ground_detail.gdshaderinc"

// Aussehen des Bodens auf der begehbaren Karte, gemeinsam für das Gelände selbst und für die
// Schatten der Felsen darauf.

// Wurzel der Farbe aus Satellitenbildern
uniform sampler2D color_map : filter_linear_mipmap_anisotropic, repeat_disable;
// Sonnenlicht auf dem Boden samt Schatten der Hügel, aber ohne die Schatten der Felsen
uniform sampler2D light_map : filter_linear_mipmap_anisotropic, repeat_disable;
// Rot = Sand, Grün = Fels, Blau = wie viele kleine Steine liegen, Alpha = ob die Sonne hinkommt
uniform sampler2D info_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D rock_shadow_map : filter_linear_mipmap_anisotropic, repeat_disable;

const float MAP_SIZE = 1024.0;
// Bis hierhin zeichnet rock_shadow.gdshader die Schatten der Felsen gestochen scharf, danach
// übernimmt die fertige Schattenkarte.
const vec2 SHARP_SHADOWS = vec2(38.0, 52.0);

// Nah vor der Kamera sind die Bildpunkte der Satellitenbilder zu groß, dort zeichnen wir sie
// weich und überlassen die Einzelheiten den Nahaufnahmen.
vec4 satellite(sampler2D map, vec2 uv, vec2 dx, vec2 dy, float level, float soft) {
	vec4 sum = vec4(0.0);
	if (soft > 0.0) {
		sum += textureLod(map, uv, level) * soft;
	}
	if (soft < 1.0) {
		sum += textureGrad(map, uv, dx, dy) * (1.0 - soft);
	}
	return sum;
}

// Rot, Grün, Blau = Farbe, Alpha = Sonnenlicht
vec4 ground_look(vec3 place, float far) {
	vec2 uv = place.xz / MAP_SIZE + 0.5;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float soft = 1.0 - smoothstep(60.0, 220.0, far);
	vec3 color = satellite(color_map, uv, dx, dy, 2.0, soft).rgb;
	color *= color;
	float light = satellite(light_map, uv, dx, dy, 3.2, soft).r;
	if (far < DETAIL_END) {
		vec4 info = textureLod(info_map, uv, 0.0);
		vec4 detail = ground_close_up(place.xz, info.rg, far);
		color *= detail.rgb;
		light = add_relief(light, detail.a, info.a);
	}
	if (far > SHARP_SHADOWS.x) {
		light *= mix(1.0, textureGrad(rock_shadow_map, uv, dx, dy).r, smoothstep(SHARP_SHADOWS.x, SHARP_SHADOWS.y, far));
	}
	return vec4(color, light);
}
