shader_type sky;
#include "sky_common.gdshaderinc"

uniform vec3 bounce : source_color = vec3(0.45, 0.30, 0.17);
uniform sampler2D milky : filter_linear, repeat_enable;
uniform float night_gain = 1.0;            // WebGL drückt dunkle Töne stärker
uniform mat3 galaxy;                      // Welt -> galaktische Koordinaten

vec3 milky_way(vec3 d) {
	vec3 g = galaxy * d;
	float v = asinh(-asin(clamp(g.z, -1.0, 1.0)) * 6.0) / asinh(6.0 * PI * 0.5);
	vec3 c = textureLod(milky, vec2(atan(g.y, g.x) / TAU + 0.5, v * 0.5 + 0.5), 0.0).rgb;
	return c * c;
}

vec3 moon(vec3 d, vec3 c) {
	vec3 mo = normalize(moon_dir);
	float m = dot(d, mo);
	c += vec3(0.62, 0.74, 1.0) * (pow(max(m, 0.0), 1400.0) * 0.16 + pow(max(m, 0.0), 90.0) * 0.045) * stars;
	if (m > 0.9996) {
		vec3 r = normalize(cross(mo, vec3(0.0, 1.0, 0.0)));
		vec2 q = vec2(dot(d, r), dot(d, cross(r, mo))) / 0.0200;
		float rr = dot(q, q);
		vec2 u = q * (1.0 + 0.25 * rr);
		float mare = smoothstep(0.40, 0.66, sk_fbm(u * 1.5 + vec2(4.2, 8.1)));
		float fine = sk_fbm(u * 6.0 + 20.0);
		float ray = pow(max(0.0, 1.0 - length(q - vec2(0.12, -0.62)) * 2.6), 2.0);
		vec3 f = mix(vec3(1.0, 0.97, 0.90), vec3(0.52, 0.53, 0.56), mare * 0.8) * (0.80 + 0.35 * fine) + ray * 0.25;
		f *= 0.72 + 0.28 * sqrt(max(1.0 - rr, 0.0));
		c = mix(c, f * f * 0.62, (1.0 - smoothstep(0.93, 1.0, sqrt(rr))) * stars);
	}
	return c;
}

// Ab und zu eine Sternschnuppe
vec3 meteor(vec3 d) {
	float slot = floor(TIME / 7.0);
	float t = (TIME - slot * 7.0) / 0.75 - sk_hash(vec2(slot, 3.0)) * 6.0;
	if (t < 0.0 || t > 1.0 || sk_hash(vec2(slot, 9.0)) < 0.35) {
		return vec3(0.0);
	}
	float az = sk_hash(vec2(slot, 1.0)) * TAU;
	vec3 a = normalize(vec3(sin(az), 0.45 + sk_hash(vec2(slot, 2.0)) * 0.9, cos(az)));
	vec3 side = normalize(cross(a, vec3(0.0, 1.0, 0.0)));
	vec3 way = normalize(side * (sk_hash(vec2(slot, 4.0)) > 0.5 ? 1.0 : -1.0) - vec3(0.0, 0.55, 0.0));
	way = normalize(way - a * dot(way, a));
	float x = dot(d, way);
	float y = dot(d, cross(a, way));
	float head = t * 0.34;
	float tail = smoothstep(head - 0.16, head, x) * (1.0 - smoothstep(head, head + 0.0015, x)) * step(0.0, dot(d, a));
	return vec3(0.85, 0.95, 1.0) * tail * tail * exp(-pow(y / 0.0011, 2.0)) * sin(t * PI) * 1.6;
}

void sky() {
	vec3 d = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		// Für Umgebungslicht und Lackspiegelung: unten das Licht, das der Boden zurückwirft
		vec3 c = sky_clouds(d, sky_gradient(d));
		COLOR = mix(bounce, c, smoothstep(-0.12, 0.03, d.y));
	} else {
		vec3 c = sky_gradient(d);
		if (stars > 0.01) {
			// Das Auge gewöhnt sich ans Dunkel: über dem Horizontschein fast schwarz
			c *= mix(1.0, mix(0.85, 0.34, smoothstep(0.0, 0.42, d.y)), stars);
			c += milky_way(d) * 0.36 * stars * stars * smoothstep(0.0, 0.30, d.y);
			c += meteor(d) * stars * smoothstep(0.02, 0.15, d.y);
			c *= mix(1.0, night_gain, stars);
			c = moon(d, c);
		}
		float disc = smoothstep(0.99925, 0.99945, dot(d, normalize(sun_dir)));
		c += sun_col * disc * 5.0 * (1.0 - stars);
		c = sky_clouds(d, c);
		// Gegen Farbstufen im dunklen Himmel
		COLOR = max(c + (sk_hash(FRAGCOORD.xy) - 0.5) * 0.0035, vec3(0.0));
	}
}
