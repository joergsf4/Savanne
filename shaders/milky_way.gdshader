shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Zeichnet die Milchstraße einmal in galaktischen Koordinaten (Mitte des Bildes: Zentrum).

float h3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p, int oct) {
	float a = 0.0;
	float w = 0.5;
	for (int i = 0; i < oct; i++) {
		a += n3(p) * w;
		p = p.zxy * 2.03 + vec3(11.3, 5.1, 7.7);
		w *= 0.52;
	}
	return a;
}

float spot(vec3 d, float l, float b, float r) {
	l = radians(l);
	b = radians(b);
	return exp(-pow(distance(d, vec3(cos(b) * cos(l), cos(b) * sin(l), sin(b))) / r, 2.0));
}

void fragment() {
	float l = (UV.x - 0.5) * TAU;
	float x = (UV.y * 2.0 - 1.0) * asinh(6.0 * PI * 0.5);
	float b = -sinh(x) / 6.0;
	vec3 d = vec3(cos(b) * cos(l), cos(b) * sin(l), sin(b));
	float mid = exp(-l * l / 0.50);          // Richtung Zentrum
	float n = fbm(d * 5.0, 6);
	float f = fbm(d * 17.0 + 4.0, 6);
	float bb = b + (n - 0.5) * 0.10;
	float wide = mix(0.13, 0.24, mid);
	float band = exp(-pow(abs(bb) / wide, 1.35)) * mix(0.42, 1.0, exp(-l * l / 2.2));
	float bulge = exp(-(l * l / 0.075 + b * b / 0.022)) * 0.75;
	float g = band * (0.40 + 1.05 * smoothstep(0.25, 0.80, f)) + bulge;
	// Staub: der große Riss läuft als zerfaserte dunkle Ader durch die Mitte
	float vein = fbm(d * 9.0 + vec3(3.0, 1.0, 8.0), 7);
	float lane = b - 0.012 - 0.055 * (fbm(vec3(l * 2.2, 3.0, 1.0), 4) - 0.5) * 2.0;
	float dust = exp(-pow(abs(lane) / mix(0.045, 0.080, mid), 1.6)) * smoothstep(0.30, 0.62, vein) * mix(0.75, 1.25, mid);
	dust += smoothstep(0.52, 0.80, vein) * exp(-abs(b) / 0.20) * 0.75;
	dust += spot(d, 303.0, -0.5, 0.055) * 1.1;   // Kohlensack
	g *= exp(-dust * 2.3);
	vec3 c = mix(vec3(0.62, 0.74, 1.0), vec3(1.0, 0.80, 0.58), clamp(mid * 0.75 + bulge * 0.4, 0.0, 1.0)) * g;
	c = mix(c, c * vec3(1.10, 0.78, 0.60), clamp(dust, 0.0, 1.0) * 0.6);
	// Leuchtende Gasnebel
	float neb = spot(d, 287.5, -0.7, 0.022) * 1.1 + spot(d, 6.0, -1.2, 0.016) + spot(d, 15.0, -0.8, 0.014) * 0.8 + spot(d, 351.5, 0.5, 0.020) * 0.6 + spot(d, 209.0, -19.4, 0.014) * 0.9;
	c += vec3(1.0, 0.32, 0.42) * neb * (0.35 + f) * 0.55;
	// Magellansche Wolken
	c += vec3(0.75, 0.84, 1.0) * (spot(d, 280.5, -32.9, 0.055) * 0.50 + spot(d, 279.0, -33.6, 0.025) * 0.35 + spot(d, 302.8, -44.3, 0.030) * 0.42) * (0.45 + 1.1 * f);
	// Unzählige Sterne, zu schwach für das Auge, als feiner Glitzer
	float gr = h3(floor(d * 620.0));
	c *= 0.86 + 0.5 * smoothstep(0.90, 1.0, gr);
	COLOR = vec4(sqrt(clamp(c * 0.62 + (h3(vec3(FRAGCOORD.xy, 3.0)) - 0.5) / 400.0, 0.0, 1.0)), 1.0);
}
