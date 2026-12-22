shader_type sky;
#include "sky_common.gdshaderinc"

uniform vec3 bounce : source_color = vec3(0.45, 0.30, 0.17);

float h3(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.7))) * 43758.5); }

void sky() {
	vec3 d = EYEDIR;
	vec3 s = normalize(sun_dir);
	if (AT_CUBEMAP_PASS) {
		// Für Umgebungslicht und Lackspiegelung: unten das Licht, das der Boden zurückwirft
		vec3 c = sky_clouds(d, sky_gradient(d));
		COLOR = mix(bounce, c, smoothstep(-0.12, 0.03, d.y));
	} else {
		vec3 c = sky_gradient(d);
		if (stars > 0.01) {
			vec3 g = floor(d * 170.0);
			float tw = 0.7 + 0.3 * sin(TIME * 2.0 + h3(g) * 60.0);
			c += vec3(0.9, 0.95, 1.0) * step(0.9972, h3(g)) * h3(g + 3.0) * 1.3 * tw * stars * smoothstep(0.02, 0.25, d.y);
			float band = exp(-pow(dot(d, normalize(vec3(0.5, 0.45, -0.75))), 2.0) * 16.0);
			c += vec3(0.30, 0.34, 0.50) * band * sk_fbm(d.xz * 5.0 + d.y * 3.0) * 0.30 * stars * smoothstep(0.0, 0.3, d.y);
			float m = dot(d, normalize(vec3(-s.x, max(-s.y, 0.25), -s.z)));
			c += vec3(0.85, 0.90, 1.0) * (smoothstep(0.99955, 0.99965, m) * 1.4 + pow(max(m, 0.0), 300.0) * 0.18) * stars;
		}
		float disc = smoothstep(0.99925, 0.99945, dot(d, s));
		c += sun_col * disc * 5.0 * (1.0 - stars);
		COLOR = sky_clouds(d, c);
	}
}
