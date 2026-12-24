// Nahaufnahmen des Bodens aus tools/mars/bake_ground.py. Rot, Grün, Blau = Farbe im Vergleich zum
// Durchschnitt, Alpha = Sonnenlicht samt Schatten der kleinen Steine. Nie drehen, sonst fallen
// die Schatten falsch.
uniform sampler2D gravel_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bedrock_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patch_map : filter_linear_mipmap, repeat_enable;  // weiches Rauschen

const vec3 TILE_METERS = vec3(4.0, 5.0, 6.0);

// Die Kachel liegt je nach Ort in acht verschiedenen Verschiebungen, dazwischen wird überblendet.
// So sieht man die Wiederholung nicht.
vec4 tile(sampler2D map, vec2 at, vec2 dx, vec2 dy, float mixer) {
	float n = mixer * 8.0;
	float a = floor(n);
	float blend = smoothstep(0.35, 0.65, n - a);
	vec4 sum = vec4(0.0);
	if (blend < 1.0) {
		sum += textureGrad(map, at + sin(vec2(3.0, 7.0) * a), dx, dy) * (1.0 - blend);
	}
	if (blend > 0.0) {
		sum += textureGrad(map, at + sin(vec2(3.0, 7.0) * (a + 1.0)), dx, dy) * blend;
	}
	return sum;
}

// kinds: x = Sand, y = Fels, der Rest ist Kies. Liefert Farbe (1 = Durchschnitt) und Licht.
vec4 ground_detail(vec2 place, vec2 dx, vec2 dy, vec3 weight) {
	float mixer = textureLod(patch_map, place / 90.0, 0.0).r;
	vec4 sum = vec4(0.0);
	if (weight.x > 0.03) {
		sum += tile(gravel_map, place / TILE_METERS.x, dx / TILE_METERS.x, dy / TILE_METERS.x, mixer) * weight.x;
	}
	if (weight.y > 0.03) {
		sum += tile(sand_map, place / TILE_METERS.y, dx / TILE_METERS.y, dy / TILE_METERS.y, mixer) * weight.y;
	}
	if (weight.z > 0.03) {
		sum += tile(bedrock_map, place / TILE_METERS.z, dx / TILE_METERS.z, dy / TILE_METERS.z, mixer) * weight.z;
	}
	return vec4(sum.rgb * sum.rgb * 2.0, sum.a);
}

const float DETAIL_END = 700.0;
const float STAGE = 4.5;  // so viel größer ist die Kachel in der nächsten Stufe

// Je weiter weg der Boden, desto größer liegt die Kachel, in Stufen mit weichem Übergang. So sieht
// man bis rund 30 m jeden Kiesel in echter Größe und auf fernen Hängen immer noch Brocken.
vec4 ground_close_up(vec2 place, vec2 kinds, float far) {
	vec3 weight = vec3(max(1.0 - kinds.x - kinds.y, 0.0), kinds);
	weight /= weight.x + weight.y + weight.z;
	vec2 dx = dFdx(place);
	vec2 dy = dFdy(place);
	float stage = max(log(far / 13.0) / log(STAGE), 0.0);
	float blend = smoothstep(0.35, 0.75, fract(stage));
	float scale = pow(STAGE, floor(stage));
	vec4 detail = vec4(0.0);
	if (blend < 1.0) {
		detail += ground_detail(place / scale, dx / scale, dy / scale, weight) * (1.0 - blend);
	}
	if (blend > 0.0) {
		scale *= STAGE;
		detail += ground_detail(place / scale, dx / scale, dy / scale, weight) * blend;
	}
	float strength = 1.0 - 0.1 * smoothstep(20.0, 60.0, far) - 0.9 * smoothstep(200.0, DETAIL_END, far);
	return mix(vec4(1.0, 1.0, 1.0, FLAT_SUN), detail, strength);
}

// Sonnenlicht einer Stelle samt den kleinen Unebenheiten der Nahaufnahme. `seen` = ob die Sonne
// hinkommt. Auf hellen Hängen etwas kräftiger, sonst sehen sie glatt aus.
float add_relief(float light, float detail, float seen) {
	return max(light + (detail - FLAT_SUN) * seen * sqrt(max(light / FLAT_SUN, 1.0)), 0.0);
}
