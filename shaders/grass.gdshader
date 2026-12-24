shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, world_vertex_coords;
// Grasbüschel. UV.y = Höhe am Halm (0 Wurzel, 1 Spitze), UV.x: 0 ferne Lage, 0.5 nahe Lage,
// 0.7 = Blüte, 1 = Samenstand (nur nah und nur an hohen Büscheln). NORMAL = Breitenrichtung des Halms.

uniform sampler2D cmap : source_color, filter_linear, repeat_disable;
uniform float fade_far = 96.0;
uniform float fade_near = 34.0;
uniform vec4 truck = vec4(0.0, -999.0, 0.0, 0.0);      // Mitte des Autos
uniform vec2 truck_dir = vec2(0.0, 1.0);

varying vec3 tone;
varying float glow;

vec3 lin(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#endif
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float t = UV.y;
	float d = distance(o, CAMERA_POSITION_WORLD);
	float far = smoothstep(fade_far * 0.45, fade_far, d + fract(o.x * 7.3 + o.z * 3.1) * fade_far * 0.12);
	float keep = 1.0 - far;
	if (UV.x > 0.25) {
		keep *= 1.0 - smoothstep(fade_near * 0.60, fade_near, d);
		if (UV.x > 0.95) {
			keep *= smoothstep(1.0, 1.35, length(MODEL_MATRIX[1].xyz));
		}
	} else {
		// In der Nähe übernimmt die feine Lage
		keep *= smoothstep(fade_near * 0.38, fade_near * 0.68, d);
	}
	// Ferne Halme etwas breiter, sonst flimmern sie
	vec3 side = NORMAL * (1.0 - t) * 0.022 * smoothstep(12.0, 70.0, d);
	vec3 q = (VERTEX - o) * vec3(mix(0.7, 1.0, keep), keep, mix(0.7, 1.0, keep)) + side * keep;
	float h = max(q.y, 0.0);
	// Böen laufen als Wellen über die Wiese
	vec2 wd = vec2(0.94, 0.34);
	float gust = 0.5 + 0.5 * sin(dot(o.xz, wd) * 0.09 - TIME * 1.15 + 1.4 * sin(dot(o.xz, vec2(-0.02, 0.055)) + TIME * 0.17));
	gust *= gust;
	float fl = sin(TIME * 4.3 + o.x * 1.9 + o.z * 1.3 + t * 1.5);
	float lean = t * h * (0.06 + 0.34 * gust + 0.05 * fl);
	q.xz += wd * lean;
	q.y -= lean * lean * 0.45 / max(h, 0.1);
	// Unter und neben dem Auto weicht das Gras aus
	vec2 r = o.xz - truck.xz;
	r -= truck_dir * clamp(dot(r, truck_dir), -1.5, 1.5);
	float l = length(r);
	float push = (1.0 - smoothstep(0.75, 1.7, l)) * step(abs(o.y - truck.y), 2.5);
	q.xz += r / max(l, 0.05) * push * h * 0.7;
	q.y *= 1.0 - push * 0.72;
	VERTEX = o + q;

	vec3 ground = textureLod(cmap, (o.xz + 2048.0) / 4096.0, 0.0).rgb;
	vec3 c = lin(COLOR.rgb);
	vec3 root = mix(ground, c, 0.28) * 0.80;
	vec3 top = mix(ground, c, UV.x > 0.6 ? 0.95 : 0.78) * (1.10 + 0.14 * gust);
	// In der Ferne geht die Wiese in die Bodenfarbe über
	tone = mix(mix(root, top, t), ground, smoothstep(fade_far * 0.25, fade_far * 0.9, d) * 0.75);
	glow = t * keep;
	NORMAL = normalize(vec3(wd.x * 0.25 * gust, 1.0, wd.y * 0.25 * gust) + NORMAL * 0.18);
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = tone;
	BACKLIGHT = tone * 0.45 * glow;
	ROUGHNESS = 1.0;
}
