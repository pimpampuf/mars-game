shader_type spatial;
render_mode specular_disabled;

// Die Höhe kommt aus einer Textur, alle Kacheln teilen sich dieselben Gitter.
uniform highp sampler2D height_map : filter_nearest, repeat_disable;
uniform sampler2D surface_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D detail_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float half_extent = 512.0;
uniform float spacing = 1.0;
uniform float surface_spacing = 1.0;

// Silhouette des Astronauten, aus Richtung der Sonne gesehen (scripts/silhouette_shadow.gd).
uniform sampler2D shadow_mask : filter_linear, repeat_disable;
uniform vec3 shadow_center = vec3(0.0, -10000.0, 0.0);
uniform mat3 shadow_basis = mat3(1.0);
uniform float shadow_extent = 0.0;

uniform vec3 color_dark : source_color = vec3(0.34, 0.225, 0.18);
uniform vec3 color_sand : source_color = vec3(0.60, 0.385, 0.27);
uniform vec3 color_dust : source_color = vec3(0.76, 0.56, 0.42);
uniform vec3 color_rock : source_color = vec3(0.31, 0.22, 0.19);

varying vec3 world_pos;
varying float sunlit;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ivec2 texel = ivec2(round((world.xz + half_extent) / spacing));
	// VERTEX.y ist nur an der Schürze ungleich 0, die Ritzen zwischen Kacheln verdeckt.
	VERTEX.y += texelFetch(height_map, texel, 0).r;
	NORMAL = vec3(0.0, 1.0, 0.0);
	world_pos = vec3(world.x, VERTEX.y, world.z);
}

vec3 unpack_normal(vec2 rg) {
	vec2 xz = rg * 2.0 - 1.0;
	return vec3(xz.x, sqrt(max(1.0 - dot(xz, xz), 0.0)), xz.y);
}

float object_shadow(vec3 pos) {
	vec3 offset = (pos - shadow_center) * shadow_basis;
	// offset.z zeigt zur Sonne: nur was hinter dem Objekt liegt, bekommt Schatten.
	if (shadow_extent <= 0.0 || offset.z > 0.5
			|| max(abs(offset.x), abs(offset.y)) > shadow_extent * 0.5) {
		return 0.0;
	}
	vec2 uv = vec2(offset.x, -offset.y) / shadow_extent + 0.5;
	// Je weiter vom Objekt weg, desto weicher und blasser.
	float distance_behind = max(-offset.z, 0.0);
	float blur = (0.008 + 0.006 * distance_behind) / shadow_extent;
	float mask = texture(shadow_mask, uv).a * 2.0;
	mask += texture(shadow_mask, uv + vec2(blur, blur * 0.4)).a;
	mask += texture(shadow_mask, uv + vec2(-blur * 0.4, blur)).a;
	mask += texture(shadow_mask, uv + vec2(-blur, -blur * 0.4)).a;
	mask += texture(shadow_mask, uv + vec2(blur * 0.4, -blur)).a;
	return mask / 6.0 * (1.0 - smoothstep(12.0, 30.0, distance_behind));
}

void fragment() {
	float texels = half_extent * 2.0 / surface_spacing + 1.0;
	vec2 uv = ((world_pos.xz + half_extent) / surface_spacing + 0.5) / texels;
	vec4 surface = texture(surface_map, uv);
	sunlit = min(surface.a, 1.0 - object_shadow(world_pos));
	vec3 near_detail = texture(detail_map, world_pos.xz / 4.0).rgb;
	// Zweite, gedrehte Lage bricht die Wiederholung auf.
	vec2 turned = vec2(world_pos.x * 0.8 - world_pos.z * 0.6, world_pos.x * 0.6 + world_pos.z * 0.8);
	vec3 far_detail = texture(detail_map, turned / 27.0).rgb;

	vec3 n = unpack_normal(surface.rg);
	float steep = smoothstep(0.90, 0.74, n.y);
	n.xz += (near_detail.rg * 2.0 - 1.0) * 0.5 + (far_detail.rg * 2.0 - 1.0) * 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n), 0.0)).xyz);

	float tone = clamp(surface.b + (far_detail.b - 0.5) * 0.35, 0.0, 1.0);
	vec3 color = mix(color_dark, color_sand, smoothstep(0.05, 0.5, tone));
	color = mix(color, color_dust, smoothstep(0.5, 1.0, tone));
	color = mix(color, color_rock, steep * 0.75);
	ALBEDO = color * (0.7 + 0.6 * near_detail.b);
	ROUGHNESS = 1.0;
}

void light() {
	// Die Geländeschatten stecken fertig berechnet in der Oberflächentextur.
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * sunlit * LIGHT_COLOR / PI;
}
