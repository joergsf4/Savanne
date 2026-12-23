shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Ein Viereck je Stern, immer gleich viele Bildpunkte groß. Wolken und Dunst verdecken sie.
#include "sky_common.gdshaderinc"

uniform float size = 1.0;
uniform float gain = 1.0;
varying flat vec4 v_col;
varying vec2 v_uv;

void vertex() {
	vec3 d = normalize(mat3(MODEL_MATRIX) * VERTEX);
	float mag = UV2.x;
	float seed = UV2.y;
	float air = exp(-max(d.y, 0.0) * 9.0);
	// In der Dämmerung kommen die hellen zuerst
	float on = smoothstep(0.0, 0.35, stars - 0.62 * clamp((mag + 1.0) / 7.0, 0.0, 1.0));
	float tw = 1.0 + (0.10 + 0.55 * air) * (sin(TIME * (5.0 + seed * 7.0) + seed * 80.0) * 0.6 + sin(TIME * (11.0 + seed * 9.0) + seed * 31.0) * 0.4);
	float lum = pow(10.0, -0.4 * (mag - 2.6) * 0.80);
	float px = clamp(0.85 + 0.62 * sqrt(lum), 1.0, 3.4) * size * max(VIEWPORT_SIZE.y / 900.0, 0.9);
	float hide = smoothstep(0.99965, 0.99985, dot(d, normalize(moon_dir)));
	vec4 k = cloud_map(d);
	float vis = on * tw * (1.0 - k.a) * (1.0 - 0.25 * k.b) * (1.0 - hide) * smoothstep(0.005, 0.16, d.y);
	v_col = vec4(mix(COLOR.rgb, COLOR.rgb * vec3(1.0, 0.72, 0.5), air * 0.6), min(lum * 1.25 + 0.05, 3.2) * vis * gain);
	v_uv = UV * 2.0 - 1.0;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * d * 4100.0, 1.0);
	POSITION.xy += v_uv * px * 2.6 / VIEWPORT_SIZE * 2.0 * POSITION.w;
	if (vis < 0.004) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

void fragment() {
	float r = dot(v_uv, v_uv);
	float core = exp(-r * 9.0);
	float halo = exp(-r * 2.6) * 0.10;
	float edge = 1.0 - smoothstep(0.7, 1.0, r);
	ALBEDO = mix(v_col.rgb, vec3(1.0), core * 0.45) * v_col.a * (core + halo) * edge;
}
