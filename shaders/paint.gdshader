shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Lack mit Klarlack und Staubschicht, die sich unten und nach hinten sammelt

uniform float dirt : hint_range(0.0, 1.0) = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float rough = 0.32;
uniform float metal = 0.0;
uniform float coat = 0.8;
uniform vec3 dust : source_color = vec3(0.70, 0.47, 0.29);

// Beulen: Ort und Radius, Weg nach innen. Dieselbe Rechnung steht in bodywork.gd (push)
uniform int dents = 0;
uniform vec4 dent_at[24];
uniform vec4 dent_to[24];
uniform vec3 dent_most = vec3(0.10, 0.08, 0.28);
uniform float bare = 0.0;      // wie leicht der Lack abplatzt
uniform float crease = 1.0;    // 1 = Blech knickt, 0 = Stoff gibt weich nach
// Starre Teile (Ersatzrad, Winde, Motorblock) verrücken nur als Ganzes. Welches es ist, steht im Alphawert der Eckenfarbe
uniform vec3 solid_by[8];

varying vec3 lp;
varying vec3 ln;
varying vec2 hurt;             // zerkratzt, verformt

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	hurt = vec2(0.0);
	int solid = int(round((1.0 - COLOR.a) * 16.0)) - 1;
	if (dents > 0 && solid >= 0) {
		VERTEX += solid_by[solid];
	} else if (dents > 0) {
		vec3 b = VERTEX;
		vec3 o = vec3(0.0);
		for (int i = 0; i < dents; i++) {
			vec3 to = dent_to[i].xyz;
			float depth = max(length(to), 0.0001);
			vec3 dir = to / depth;
			vec3 e = b - dent_at[i].xyz;
			float a = dot(e, dir);
			float l = length(e - dir * a);
			float r = dent_at[i].w;
			float deep = (1.0 - smoothstep(0.05, 0.55, a)) * smoothstep(-1.0, -0.5, a);
			o += to * (1.0 - smoothstep(0.0, r, l)) * deep;
			hurt.x = max(hurt.x, (1.0 - smoothstep(r * 0.15, r * 0.95, l)) * (1.0 - smoothstep(0.10, 0.40, a)) * min(0.35 + depth * 3.0, 1.0));
		}
		hurt.y = length(o);
		o *= 1.0 + 0.30 * sin(b.x * 23.0 + b.y * 11.0) * sin(b.z * 19.0 - b.y * 17.0 + 1.3);
		vec3 lim = vec3(dent_most.xy, dent_most.z * mix(1.0, 0.5, smoothstep(0.5, 0.7, abs(b.x))));
		VERTEX = b + clamp(o, -lim, lim);
	}
}

void fragment() {
	vec3 c = COLOR.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#endif
	float n = noise(lp * 5.0) * 0.6 + noise(lp * 17.0) * 0.4;
	float low = 1.0 - smoothstep(0.10, 1.0, lp.y);
	float up = clamp(ln.y, 0.0, 1.0) * 0.35;
	float back = clamp(ln.z, 0.0, 1.0) * 0.30;
	float d = smoothstep(0.55, 0.95, n * 0.55 + (low + up + back) * 0.75 + dirt * 0.55 - 0.30) * dirt;
	float raw = 0.0;
	float prime = 0.0;
	if (hurt.x > 0.01) {
		// Lange Schrammen in Fahrtrichtung und abgeplatzte Flecken
		float s = noise(lp * vec3(60.0, 95.0, 6.0)) * 0.62 + noise(lp * vec3(24.0, 40.0, 24.0)) * 0.38;
		prime = smoothstep(0.0, 0.08, hurt.x * 0.56 - s) * bare;
		raw = smoothstep(0.0, 0.07, hurt.x * 0.42 - s) * bare;
		c = mix(mix(c, vec3(0.17, 0.16, 0.15), prime), vec3(0.34, 0.34, 0.35), raw);
	}
	if (hurt.y > 0.004 && crease > 0.5) {
		// Verformtes Blech ist geknickt: Flächenrichtung aus der neuen Form
		vec3 nn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = dot(nn, VERTEX) > 0.0 ? -nn : nn;
	}
	ALBEDO = mix(c, dust, d * 0.85) * mix(1.0, 0.72, wet * low);
	ROUGHNESS = mix(mix(rough, 0.95, d), 0.12, wet * low * 0.8);
	ROUGHNESS = mix(ROUGHNESS, 0.55, max(prime, raw));
	METALLIC = mix(metal, 0.7, raw) * (1.0 - d);
	SPECULAR = 0.5;
	CLEARCOAT = coat * (1.0 - d) * (1.0 - prime);
	CLEARCOAT_ROUGHNESS = 0.10;
}
