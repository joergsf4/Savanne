shader_type spatial;
render_mode specular_disabled;

uniform sampler2D hmap : filter_nearest, repeat_disable;
uniform sampler2D cmap : source_color, filter_nearest, repeat_disable;
uniform sampler2D csoft : source_color, filter_linear, repeat_disable;
uniform sampler2D rmap : filter_linear, repeat_disable;

varying flat vec3 col;
varying vec3 wp;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ivec2 t = clamp(ivec2(round((w.xz + 2048.0) / 4.0)), ivec2(0), ivec2(1024));
	VERTEX.y += texelFetch(hmap, t, 0).r;
	col = texelFetch(cmap, t, 0).rgb;
	wp = vec3(w.x, VERTEX.y, w.z);
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	vec2 r = texture(rmap, (wp.xz + 2048.0) / 4096.0 * (1024.0 / 1025.0) + 0.5 / 1025.0).rg;
	float d = r.x * 24.0;
	// Facettenfarbe mit weichem, leicht verwirbeltem Übergang mischen
	vec2 wob = vec2(vnoise(wp.xz * 0.35), vnoise(wp.xz * 0.35 + 41.0)) * 5.0 - 2.5;
	vec3 soft = texture(csoft, (wp.xz + wob + 2048.0) / 4096.0 * (1024.0 / 1025.0) + 0.5 / 1025.0).rgb;
	vec3 base = mix(col, soft, 0.72);
	float near = 1.0 - smoothstep(60.0, 220.0, length(VERTEX));
	float ns = vnoise(wp.xz * 0.9);
	float edge = d + (ns - 0.5) * 1.6;
	float main_r = 1.0 - smoothstep(2.9, 3.5, edge);
	float track_r = (1.0 - smoothstep(1.9, 2.6, edge)) * 0.62;
	vec3 road = mix(vec3(0.60, 0.40, 0.26), vec3(0.68, 0.48, 0.32), smoothstep(0.4, 2.4, d));
	vec3 c = mix(base, road * road * 1.35, mix(main_r, track_r, r.y));
	c *= 1.0 + (vnoise(wp.xz * 2.3) - 0.5) * 0.14 * near;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
