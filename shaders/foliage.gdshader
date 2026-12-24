shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, world_vertex_coords;
// Bäume, Büsche, Palmen, Schilf: Kronen wiegen sich in Böen, Stämme bleiben ruhig.
// UV.x = Beweglichkeit (0 am Stamm, 1 am Kronenrand), UV.y = Laub (Durchlicht), siehe Flora.
// Modelle ohne UV (Felsen, Termitenhügel) stehen still.

uniform float sway = 0.22;
uniform float fade_far = 0.0;

varying vec3 tone;
varying float leaf;

vec3 lin(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#endif
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = VERTEX.y - o.y;
	if (UV.x > 0.0) {
		// Dieselbe Böenwelle wie im Gras
		vec2 wd = vec2(0.94, 0.34);
		float gust = 0.5 + 0.5 * sin(dot(o.xz, wd) * 0.09 - TIME * 1.15 + 1.4 * sin(dot(o.xz, vec2(-0.02, 0.055)) + TIME * 0.17));
		float slow = sin(TIME * 1.25 + o.x * 0.31 + o.z * 0.23);
		VERTEX.xz += wd * ((0.25 + 0.75 * gust) * (0.55 + 0.45 * slow)) * UV.x * sway;
		float fl = sin(TIME * 3.3 + dot(VERTEX, vec3(1.7, 0.9, 1.3))) * UV.x * UV.y * (0.3 + 0.7 * gust);
		VERTEX += vec3(0.028, 0.034, -0.022) * fl;
	}
	if (fade_far > 0.0) {
		// Am Rand der Sichtweite aus dem Boden wachsen statt aufzuploppen
		float f = 1.0 - smoothstep(fade_far * 0.78, fade_far, distance(o, CAMERA_POSITION_WORLD));
		VERTEX = o + (VERTEX - o) * f;
	}
	leaf = UV.y;
	// Bodennah dunkler
	tone = lin(COLOR.rgb) * mix(0.58, 1.0, smoothstep(-0.05, 0.75, h));
}

void fragment() {
	// Laub leuchtet von beiden Seiten gleich, die Normalen kommen fertig aus dem Modell
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = tone;
	BACKLIGHT = tone * vec3(0.62, 0.66, 0.34) * leaf;
	ROUGHNESS = 1.0;
}
