shader_type canvas_item;
// Ausschnitt aus dem Grundbild der Karte: verschoben, gedreht, rund ausgeschnitten.
uniform sampler2D map : filter_linear, repeat_disable;
uniform vec2 mid = vec2(0.5);
uniform float half_ = 0.2;
uniform float rot = 0.0;
uniform float round_ = 1.0;
uniform vec4 sea : source_color = vec4(0.31, 0.706, 0.839, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float s = sin(rot), c = cos(rot);
	mat2 m = mat2(vec2(c, -s), vec2(s, c)); vec2 dx = dFdx(p) * 0.25, dy = dFdy(p) * 0.25; vec3 col = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 q = p + (i < 2 ? dx : -dx) + ((i & 1) == 0 ? dy : -dy); vec2 u = mid + (m * q) * half_;
		bool in_ = u.x > 0.0 && u.y > 0.0 && u.x < 1.0 && u.y < 1.0; col += in_ ? textureLod(map, u, 0.0).rgb : sea.rgb;
	}
	float l = length(p), e = fwidth(l);
	COLOR = vec4(col * 0.25 * (1.0 - 0.22 * smoothstep(0.72, 1.0, l)), mix(1.0, 1.0 - smoothstep(1.0 - e, 1.0, l), round_));
}
