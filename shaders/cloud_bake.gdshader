shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Tastet die Wolkenschicht Punkt für Punkt ab und schreibt das Ergebnis in die Himmelskarte.

uniform sampler3D perlin : filter_linear, repeat_enable;
uniform sampler3D worley : filter_linear, repeat_enable;
uniform vec3 light_dir = vec3(0.0, 1.0, 0.0);
uniform vec2 wind = vec2(0.0);
uniform float amount = 0.5;
uniform float morph = 0.0;
uniform float jitter = 0.0;
uniform vec2 span = vec2(0.0, 1.0);      // Ausschnitt der Karte in x
uniform int steps = 200;
uniform vec4 spread = vec4(0.0, 1.0, 0.0, 1.0);

const float R = 3.0e6;
const float BASE = 1350.0;
const float TOP = 1950.0;
const float P = 38400.0;                 // hiernach wiederholt sich alles (Wind läuft im Kreis)

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float per(vec3 p) {
	return clamp((textureLod(perlin, p, 0.0).r - spread.x) * spread.y, 0.0, 1.0);
}

float wor(vec3 p) {
	return clamp((textureLod(worley, p, 0.0).r - spread.z) * spread.w, 0.0, 1.0);
}

float dist_to(float y, float h) {
	float b = R * y;
	return (2.0 * R * h + h * h) / (b + sqrt(b * b + 2.0 * R * h + h * h));
}

float height(vec3 p) {
	return (p.y + dot(p.xz, p.xz) / (2.0 * R) - BASE) / (TOP - BASE);
}

float cover(vec2 q) {
	float w = per(vec3(q / P * 2.0, 0.37 + morph)) * 0.42 + per(vec3(q / P * 6.0, 0.71 - morph)) * 0.58;
	float th = mix(0.74, 0.34, amount);
	return smoothstep(th, th + 0.34, w);
}

// fine: 0 grobe Form, 1 mit aller Struktur; wird mit der Entfernung weniger
float density(vec3 p, float fine) {
	float h = height(p);
	if (h < 0.0 || h > 1.0) {
		return 0.0;
	}
	vec3 q = vec3(p.x + wind.x, p.y, p.z + wind.y);
	float c = cover(q.xz);
	if (c < 0.01) {
		return 0.0;
	}
	// Flache, breite Bänke: kaum Kuppe, nichts quillt nach oben
	float crown = mix(0.25, 0.80, c);
	float body = c * (1.0 - smoothstep(0.0, 1.0, h / crown)) * smoothstep(-0.01, 0.035, h);
	// In der Höhe gestaucht, damit die Struktur liegt statt steht
	vec3 g = q / P * vec3(1.0, 3.0, 1.0);
	float n = wor(g * 9.0) * 0.35 + per(g * 11.0) * 0.65;
	float d = (body * 1.55 + n * 0.75 - 0.86) / 0.45;
	if (d <= 0.0) {
		return 0.0;
	}
	if (fine > 0.0) {
		float e = wor(g * 37.0) * 0.67 + wor(g * 113.0) * 0.33 * fine + 0.19 * (1.0 - fine);
		// Überall faserig, oben nur ein Hauch Blumenkohl
		e = mix(e * 0.8, 1.0 - e, 0.35 * smoothstep(0.1, 0.5, h));
		d -= e * 1.15 * (0.35 + 0.65 * fine) * (1.0 - 0.6 * clamp(d - 0.6, 0.0, 1.0));
	}
	return clamp(d * 0.60, 0.0, 0.62) * mix(0.7, 1.15, h);
}

float shade(vec3 p, float j, float fine) {
	float o = 0.0;
	float s = 55.0;
	vec3 q = p;
	for (int i = 0; i < 6; i++) {
		q += light_dir * s * (i == 0 ? 0.8 + 0.4 * j : 1.0);
		o += density(q, i < 2 ? fine : 0.0) * s;
		s *= 1.65;
	}
	return o;
}

void fragment() {
	vec2 uv = vec2(mix(span.x, span.y, UV.x), UV.y);
	float el = (1.0 - uv.y) * (1.0 - uv.y) * 0.5 * PI;
	float az = uv.x * TAU;
	vec3 d = vec3(sin(az) * cos(el), sin(el), cos(az) * cos(el));
	float t0 = dist_to(d.y, BASE);
	float t1 = min(dist_to(d.y, TOP), t0 + 30000.0);
	float j = hash(FRAGCOORD.xy + jitter * 61.0);
	// In der Wolke kleine Schritte, im Leeren dreifache; bei Berührung einmal zurück
	float small = clamp(t0 * 0.0075, 20.0, 130.0);
	float fine = 1.0 - smoothstep(9000.0, 36000.0, t0) * 0.85;
	float t = t0 + small * j * 2.0;
	float tr = 1.0;
	float sun = 0.0;
	float sky = 0.0;
	int gap = 9;
	for (int i = 0; i < steps; i++) {
		if (t > t1) {
			break;
		}
		vec3 p = d * t;
		float n = density(p, fine);
		if (n > 0.001) {
			if (gap > 3) {
				t = max(t - small * 2.0, t0);
				gap = 0;
				continue;
			}
			gap = 0;
			float k = n * 0.008;
			float o = shade(p, j, fine) * 0.016;
			// Mehrfachstreuung: ein Teil des Lichts dringt viel tiefer ein
			float l = exp(-o * 1.3) * 0.80 + exp(-o * 0.25) * 0.21 + exp(-o * 0.05) * 0.05;
			l *= 1.0 - 0.55 * exp(-n * 5.0);
			float h = clamp(height(p), 0.0, 1.0);
			float a = 1.0 - exp(-k * small);
			sun += tr * a * l;
			sky += tr * a * mix(0.40, 1.0, h) * mix(1.0, 0.72, smoothstep(0.1, 0.8, n));
			tr *= 1.0 - a;
			if (tr < 0.01) {
				break;
			}
			t += small;
		} else {
			gap++;
			t += gap > 3 ? small * 3.0 : small;
		}
	}
	// Federwolken in 8 km Höhe, vom Wind lang gezogen
	vec2 q = d.xz * dist_to(d.y, 8000.0) + wind;
	vec2 w = vec2(per(vec3(q / P * 1.0, 0.13)), per(vec3(q / P * 1.0, 0.83))) - 0.5;
	vec2 r = vec2(q.x + q.y, (q.y - q.x) * 4.0) / P + w * 0.34;
	float ci = per(vec3(r * 1.0, 0.21)) * 0.50 + per(vec3(r * 3.0, 0.47)) * 0.30 + per(vec3(r * 9.0, 0.93)) * 0.20;
	float area = per(vec3(q / P, 0.55 + morph)) + amount * 0.08;
	ci *= smoothstep(0.30, 0.80, area);
	// Fasern und dazwischen ein weicher Hauch
	ci = smoothstep(0.16, 0.95, ci) * 0.52 + smoothstep(0.35, 0.95, area) * 0.10;
	float dn = (hash(FRAGCOORD.xy + 7.3) - 0.5) / 255.0;
	COLOR = clamp(vec4(sun, sky, ci, 1.0 - tr) + dn, 0.0, 1.0);
}
