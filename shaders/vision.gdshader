shader_type canvas_item;

// Was mit der Sicht passiert, wenn die Luft knapp wird, und die Augenlider beim Aufwachen (scripts/vision.gd).
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur = 0.0;
uniform float dark = 0.0;  // dunkler Rand
uniform float lids = 0.0;  // 1 = Augen zu
uniform vec3 tint = vec3(0.0);  // Farbe des Rands

void fragment() {
	vec2 off = (SCREEN_UV - 0.5) * 2.0;
	float edge = dot(off, off);
	vec4 seen = vec4(tint, 0.0);
	if (blur > 0.01) {
		float pulse = blur * (0.55 + 0.45 * smoothstep(0.0, 1.2, edge));
		vec2 split = vec2(0.010, 0.004) * pulse * sin(TIME * 1.9);
		float level = pulse * 3.6;
		vec3 color = 0.5 * (textureLod(screen, SCREEN_UV + split, level).rgb + textureLod(screen, SCREEN_UV - split, level).rgb);
		float grey = dot(color, vec3(0.3, 0.59, 0.11));
		seen = vec4(mix(color, vec3(grey), 0.45 * blur), 1.0);
	}
	float shade = dark * smoothstep(1.35 - 1.25 * dark, 1.9 - 0.9 * dark, edge);
	float open = (1.0 - lids) * 1.5;
	float lid = lids <= 0.0 ? 0.0 : smoothstep(open - 0.25, open + 0.05, abs(off.y) + 0.35 * off.x * off.x);
	shade = max(shade, lid);
	COLOR = vec4(mix(seen.rgb, tint * (1.0 - lid), shade), max(seen.a, shade));
}
