// Gemeinsamer Himmel für Sky-Shader, Wasserspiegelung und Sterne
uniform vec3 top : source_color = vec3(0.3, 0.55, 0.8);
uniform vec3 horizon : source_color = vec3(0.95, 0.8, 0.6);
uniform vec3 glow : source_color = vec3(1.0, 0.7, 0.4);
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 sun_dir = vec3(0, 1, 0);
uniform vec3 moon_dir = vec3(0, 1, 0);
uniform float stars = 0.0;
// Zwei fertige Wolkenkarten, zwischen denen überblendet wird (siehe clouds.gd):
// R Sonnenlicht, G Himmelslicht, B Schleierwolken, A Deckung; alles mit der Deckung malgenommen
uniform sampler2D cloud_a : filter_linear, repeat_enable;
uniform sampler2D cloud_b : filter_linear, repeat_enable;
uniform vec4 cloud_shift = vec4(0.0);    // Weg des Windes seit Aufnahme der Karten in m: xy für a, zw für b
uniform float cloud_fade = 1.0;
uniform float cloud_on = 0.0;
uniform float cloud_lift = 1.0;           // WebGL drückt dunkle Töne stärker

const float SK_R = 3.0e6;                // Erdkrümmung, etwas stärker als echt
const float SK_MID = 1900.0;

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

// Entfernung bis zur Höhe h auf der gekrümmten Erde
float sk_dist(float y, float h) {
	float b = SK_R * y;
	return (2.0 * SK_R * h + h * h) / (b + sqrt(b * b + 2.0 * SK_R * h + h * h));
}

vec2 sk_map(vec3 d) {
	return vec2(atan(d.x, d.z) / TAU, 1.0 - sqrt(clamp(asin(clamp(d.y, 0.0, 1.0)) / (0.5 * PI), 0.0, 1.0)));
}

vec4 cloud_map(vec3 d) {
	vec3 p = d * sk_dist(max(d.y, 0.0), SK_MID);
	vec4 a = textureLod(cloud_a, sk_map(normalize(p + vec3(cloud_shift.x, 0.0, cloud_shift.y))), 0.0);
	vec4 b = textureLod(cloud_b, sk_map(normalize(p + vec3(cloud_shift.z, 0.0, cloud_shift.w))), 0.0);
	return mix(a, b, cloud_fade) * cloud_on * smoothstep(0.004, 0.03, d.y);
}

float sk_hg(float m, float g) {
	return (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * m, 1.5);
}

vec3 sky_clouds(vec3 d, vec3 c) {
	if (d.y < 0.004) {
		return c;
	}
	vec4 k = cloud_map(d);
	vec3 s = normalize(stars > 0.5 ? moon_dir : sun_dir);
	float m = dot(d, s);
	float low = 1.0 - smoothstep(0.05, 0.50, sun_dir.y);
	vec3 lc = mix(sun_col, glow, low * 0.45 * (1.0 - stars)) * mix(1.0, 0.085 * cloud_lift, stars);
	// Vorwärtsstreuung lässt Ränder vor der Sonne leuchten
	float ph = min(0.72 + 0.30 * sk_hg(m, 0.72) + 0.12 * sk_hg(m, -0.3), 3.2);
	vec3 amb = mix(horizon, top, 0.55);
	amb = mix(amb, vec3(dot(amb, vec3(0.33))), 0.35) * mix(mix(0.78, 0.60, low), 0.50, stars) * cloud_lift;
	vec3 clear = c;
	// Schleierwolken liegen höher, also hinter den Haufenwolken
	c = mix(c, lc * (0.85 + 0.25 * ph) + amb * 0.25, k.b * mix(0.75, 0.10, stars));
	vec3 lit = lc * k.r * ph * 1.08 + amb * k.g;
	float haze = 1.0 - exp(-sk_dist(d.y, SK_MID) / 26000.0);
	return c * (1.0 - k.a) + mix(lit, clear * k.a, haze);
}
