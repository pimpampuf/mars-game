uniform highp sampler2D height_map : filter_nearest, repeat_disable;

// Bodenhöhe auf der begehbaren Karte, mit denselben Dreiecken wie Gitter und Kollision
// (siehe Terrain.get_height).
float ground_height(vec2 place) {
	ivec2 last = textureSize(height_map, 0) - 1;
	vec2 at = clamp(place + vec2(last) * 0.5, vec2(0.0), vec2(last) - 0.001);
	ivec2 cell = ivec2(at);
	vec2 f = at - vec2(cell);
	float right = texelFetch(height_map, cell + ivec2(1, 0), 0).r;
	float below = texelFetch(height_map, cell + ivec2(0, 1), 0).r;
	if (f.x + f.y < 1.0) {
		float near = texelFetch(height_map, cell, 0).r;
		return near + (right - near) * f.x + (below - near) * f.y;
	}
	float far = texelFetch(height_map, cell + ivec2(1, 1), 0).r;
	return far + (below - far) * (1.0 - f.x) + (right - far) * (1.0 - f.y);
}
