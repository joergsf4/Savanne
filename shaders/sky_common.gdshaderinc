// Gemeinsamer Himmel für Sky-Shader und Wasserspiegelung
uniform vec3 top : source_color = vec3(0.3, 0.55, 0.8);
uniform vec3 horizon : source_color = vec3(0.95, 0.8, 0.6);
uniform vec3 glow : source_color = vec3(1.0, 0.7, 0.4);
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 sun_dir = vec3(0, 1, 0);
uniform float stars = 0.0;
uniform float cloud_t = 0.0;
uniform float cloud_amount = 0.5;

float sk_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float sk_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sk_hash(i), sk_hash(i + vec2(1, 0)), f.x), mix(sk_hash(i + vec2(0, 1)), sk_hash(i + vec2(1, 1)), f.x), f.y);
}

float sk_fbm(vec2 p) {
	float a = 0.0;
	float w = 0.5;
	for (int i = 0; i < 5; i++) {
		a += sk_noise(p) * w;
		p = p * 2.07 + vec2(13.1, 7.7);
		w *= 0.5;
	}
	return a;
}

vec3 sky_gradient(vec3 d) {
	float y = max(d.y, 0.0);
	vec3 s = normalize(sun_dir);
	vec3 c = mix(horizon, top, 1.0 - exp(-y * 4.2));
	// Warmer Saum um die tief stehende Sonne
	float az = max(dot(normalize(vec3(d.x, 0.0001, d.z)), normalize(vec3(s.x, 0.0001, s.z))), 0.0);
	float low = 1.0 - smoothstep(0.05, 0.55, s.y);
	c = mix(c, glow, pow(az, 3.0) * exp(-y * 5.0) * low * 0.85 * (1.0 - stars));
	float m = max(dot(d, s), 0.0);
	c += sun_col * (pow(m, 8.0) * 0.10 + pow(m, 90.0) * 0.30) * (1.0 - stars);
	return c;
}

// Haufenwolken auf einer gedachten Ebene, zur Sonne hin heller
vec3 sky_clouds(vec3 d, vec3 c) {
	if (d.y < 0.025) {
		return c;
	}
	vec2 uv = d.xz / (d.y + 0.12) * 1.15 + vec2(cloud_t, cloud_t * 0.35);
	float n = sk_fbm(uv);
	float cover = 0.66 - cloud_amount * 0.22;
	float a = smoothstep(cover, cover + 0.13, n);
	if (a <= 0.0) {
		return c;
	}
	vec3 s = normalize(sun_dir);
	float lit = clamp((n - sk_fbm(uv + s.xz * 0.16 + vec2(0.0, 0.02))) * 4.5 + 0.55, 0.0, 1.0);
	vec3 shade = mix(horizon, top, 0.45) * 0.78;
	vec3 light = mix(vec3(1.0), sun_col, 0.75) * mix(1.12, 0.10, stars);
	vec3 cc = mix(shade, light, lit);
	return mix(c, cc, a * smoothstep(0.03, 0.17, d.y) * 0.92);
}
