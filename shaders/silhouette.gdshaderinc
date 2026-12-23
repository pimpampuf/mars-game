// Schatten aus einer Silhouette, siehe scripts/silhouette_shadow.gd.
// `front`: wie weit vor der Mitte des Objekts, zur Sonne hin, noch Schatten fallen darf.
float silhouette_shadow(sampler2D mask, vec3 center, mat3 to_sun, float extent, vec3 pos,
		float front) {
	vec3 offset = (pos - center) * to_sun;
	if (extent <= 0.0 || offset.z > front
			|| max(abs(offset.x), abs(offset.y)) > extent * 0.5) {
		return 0.0;
	}
	vec2 uv = vec2(offset.x, -offset.y) / extent + 0.5;
	// Je weiter vom Objekt weg, desto weicher und blasser.
	float behind = max(-offset.z, 0.0);
	float blur = (0.008 + 0.006 * behind) / extent;
	float shade = textureLod(mask, uv, 0.0).a * 2.0;
	shade += textureLod(mask, uv + vec2(blur, blur * 0.4), 0.0).a;
	shade += textureLod(mask, uv + vec2(-blur * 0.4, blur), 0.0).a;
	shade += textureLod(mask, uv + vec2(-blur, -blur * 0.4), 0.0).a;
	shade += textureLod(mask, uv + vec2(blur * 0.4, -blur), 0.0).a;
	return shade / 6.0 * (1.0 - smoothstep(4.0, 9.0, behind / extent));
}

uniform sampler2D player_mask : filter_linear, repeat_disable;
uniform vec3 player_center = vec3(0.0);
uniform mat3 player_to_sun = mat3(1.0);
uniform float player_extent = 0.0;
uniform sampler2D lander_mask : filter_linear, repeat_disable;
uniform vec3 lander_center = vec3(0.0);
uniform mat3 lander_to_sun = mat3(1.0);
uniform float lander_extent = 0.0;

// 1 = volle Sonne, 0 = im Schatten von Astronaut oder Landemodul. `reach` als Anteil
// der Objektgröße: am Boden 0.5, bei stehenden Dingen kleiner.
float light_past_casters(vec3 pos, float reach) {
	return (1.0 - silhouette_shadow(player_mask, player_center, player_to_sun, player_extent, pos,
			player_extent * reach))
			* (1.0 - silhouette_shadow(lander_mask, lander_center, lander_to_sun, lander_extent, pos,
			lander_extent * reach));
}
