shader_type spatial;
render_mode cull_back, specular_disabled, diffuse_lambert_wrap;
// Pflanzen: Wind, Durchlicht der Sonne, Gras übernimmt die Bodenfarbe

uniform sampler2D cmap : source_color, filter_linear, repeat_disable;
uniform float ground_tint = 0.0;
uniform float sway = 0.035;
uniform float fade_far = 0.0;

varying vec3 ground;
varying float tip;

vec3 lin(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float gust = 0.55 + 0.45 * sin(TIME * 0.6 + o.x * 0.03 + o.z * 0.02);
	float a = sin(TIME * 1.9 + o.x * 0.35 + o.z * 0.27 + h * 0.5) * gust;
	float amp = sway * (ground_tint > 0.0 ? h * h * 1.6 : clamp(h - 1.0, 0.0, 5.0) * 0.35);
	w.x += (a + 0.35) * amp;
	w.z += cos(TIME * 1.5 + o.z * 0.4) * amp * 0.5;
	if (fade_far > 0.0) {
		float d = distance(o, CAMERA_POSITION_WORLD);
		w.y -= h * smoothstep(fade_far * 0.6, fade_far, d);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	ground = textureLod(cmap, (o.xz + 2048.0) / 4096.0, 0.0).rgb;
	tip = clamp(h * 2.2, 0.0, 1.0);
	if (ground_tint > 0.0) {
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
	}
}

void fragment() {
	vec3 c = lin(COLOR.rgb);
	if (ground_tint > 0.0) {
		c = mix(ground * mix(0.72, 1.0, tip), c * mix(0.7, 1.12, tip), mix(1.0 - ground_tint, 0.62, tip));
		BACKLIGHT = c * 0.55 * tip;
	} else {
		BACKLIGHT = c * 0.18;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
