shader_type spatial;
render_mode specular_disabled;
//LEAN
// ROUGHNESS und NORMAL dürfen nur von der Geometrie abhängen: für SSAO läuft vorab ein
// Durchgang, der genau diese beiden ausgibt, und der soll keine Texturen brauchen.
// Das feine Relief steckt deshalb als Sonnenneigung in der Farbe.

uniform sampler2D hmap : filter_nearest, repeat_disable;
uniform sampler2D cmap : source_color, filter_nearest, repeat_disable;
uniform sampler2D csoft : source_color, filter_linear, repeat_disable;
uniform sampler2D rmap : filter_linear, repeat_disable;
#ifdef LEAN
uniform sampler2D coarse : filter_linear_mipmap, repeat_enable;
#else
uniform sampler2D coarse : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform sampler2D fine : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.3, 0.8, 0.4);
uniform vec3 moon_dir = vec3(0.3, 0.8, 0.4);
uniform float stars = 0.0;

varying flat vec3 col;
varying vec3 wp;
varying vec4 mats;      // Sand, Gras, Nässe, festgetreten
varying flat vec2 sun;  // Helligkeitsänderung je Neigung

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ivec2 t = clamp(ivec2(round((w.xz + 2048.0) / 4.0)), ivec2(0), ivec2(1024));
	VERTEX.y += texelFetch(hmap, t, 0).r;
	vec4 c = texelFetch(cmap, t, 0);
	col = c.rgb;
	int code = int(c.a * 255.0 + 0.5);
	int kind = code & 3;
	mats = vec4(kind == 0 ? 1.0 : 0.0, kind == 2 ? 1.0 : 0.0, float((code >> 2) & 3), float(code >> 4) / 15.0);
	if (mats.z > 1.5) {
		mats.xz = vec2(1.0);      // Gewässergrund: nasser Sand
	}
	wp = vec3(w.x, VERTEX.y, w.z);
	vec3 l = stars > 0.5 ? moon_dir : sun_dir;
	sun = l.xz / max(l.y, 0.45);
}

// Alles wird linear gerechnet; der Kompatibilitätsrenderer liefert und erwartet sRGB
vec3 to_lin(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pow(c, vec3(2.2));
#else
	return c;
#endif
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n, VIEW) < 0.0 ? -n : n;
	NORMAL = n;
	ROUGHNESS = 0.25;
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(60.0, 240.0, dist);
	float close = 1.0 - smoothstep(14.0, 60.0, dist);
	vec2 p = wp.xz;

	// Dieselbe Struktur in zwei Maßstäben, gegeneinander gedreht: keine sichtbare Kachelung
	vec4 big = texture(coarse, mat2(vec2(0.0205, 0.0113), vec2(-0.0113, 0.0205)) * p);
	vec4 mid = vec4(0.5, 0.0, 0.15, 0.5);
	if (near > 0.0) {
		mid = texture(coarse, mat2(vec2(0.041, -0.095), vec2(0.095, 0.041)) * p);
	}
	float patches = (big.a - 0.5) * 2.0;
	float blot = (mid.a - 0.5) * 2.0;

	vec2 uv = (p + 2048.0) / 4096.0 * (1024.0 / 1025.0) + 0.5 / 1025.0;
	vec4 r = texture(rmap, uv);
	vec2 wob = vec2(mid.a + big.r, mid.r + big.a) - 1.0;
	// In der Nähe weiche Übergänge, in der Ferne bleiben die Facetten
	vec3 c = to_lin(mix(col, texture(csoft, uv + wob * 0.0012).rgb, mix(0.72, 0.92, near)));

	float rock = clamp((0.91 - wn.y) * 16.0, 0.0, 1.0);
	float flatn = 1.0 - rock;
	float sand = clamp((mats.x + blot * 0.35) * 2.5 - 0.75, 0.0, 1.0) * flatn;
	float grass = clamp((mats.y + blot * 0.35 + patches * 0.15) * 2.5 - 0.75, 0.0, 1.0) * flatn;
	float wet = mats.z;
	float mud = smoothstep(0.55, 0.9, wet + blot * 0.25) * (1.0 - mats.x);
	float worn = mats.w * flatn;
	float dry = 1.0 - worn;
	vec2 g = vec2(0.0);     // Neigung des feinen Reliefs

	float turf = 0.0;
	float clay = 0.0;
	if (near > 0.0) {
		// Wiese: trockene Halme und offene Erde in Flecken
		float bare = smoothstep(0.10, 0.38, blot * 0.6 - patches * 0.7) * grass * near * dry;
		turf = grass * dry - bare;
		// Lehm: rötlich gefleckt, Trockenrisse in Schollen
		clay = clamp(flatn - grass - sand, 0.0, 1.0) * dry + bare * 0.6;
		c = mix(c, vec3(0.42, 0.245, 0.12), bare * 0.6);
		float t = turf * near;
		float e = clay * near;
		float lum = ((mid.b - 0.15) * 0.30 + (big.r - 0.5) * 0.5) * t;
		// Festgetretene Plätze: glatt, feine Schleifspuren
		lum += (blot * 0.14 - mid.b * 0.16 + (big.r - 0.5) * 0.3) * worn * near;
		lum -= mid.g * 0.55 * smoothstep(0.0, 0.35, (big.r - 0.5) * 2.0 + blot * 0.3) * e * (1.0 - wet);
		c *= 1.0 + e * 0.07 + lum + (blot * vec3(0.16, 0.22, 0.26) + patches * vec3(0.10, 0.16, 0.20)) * e + vec3(0.10, 0.03, -0.10) * (t * clamp(patches * 2.0, 0.0, 1.0));
	}

	// Sand: Windrippeln
	float dune = sand * (1.0 - wet) * dry;
	if (dune > 0.01) {
		float ph = dot(p, vec2(8.5, 14.0)) + blot * 5.0 + patches * 9.0;
		float calm = (1.0 - smoothstep(0.6, 2.2, fwidth(ph))) * smoothstep(-0.7, 0.0, patches + 0.25) * dune;
		float cs = cos(ph + sin(ph) * 0.5);
		g += vec2(0.5, 0.82) * cs * 0.17 * calm;
		c *= 1.0 + (blot * 0.12 + patches * 0.08) * near * dune;
	}

	// Fels: waagerechte Schichten und senkrechte Klüfte
	if (rock > 0.01) {
		float along = dot(p, normalize(vec2(-wn.z, wn.x) + 1e-4));
		vec4 lay = texture(coarse, vec2((p.x - p.y) * 0.0009, wp.y * 0.017 + patches * 0.010));
		vec4 rk = texture(coarse, vec2(along * 0.035, wp.y * 0.009 + 0.3));
		float band = (lay.a - 0.5) * 2.0;
		float ledge = smoothstep(0.06, 0.12, abs(fract(band * 2.5) - 0.5));
		vec3 rc = c * (1.0 + band * 0.42) * mix(0.80, 1.05, ledge);
		rc *= mix(vec3(1.0), vec3(1.14, 0.97, 0.86), smoothstep(-0.1, 0.3, band));
		rc *= 1.0 + ((rk.a - 0.5) * 0.7 + blot * 0.12) * near - smoothstep(0.62, 0.70, rk.r) * 0.22 * near;
		c = mix(c, rc, rock);
	}

	// Pisten
	float gravel = 0.20 * clay + 0.12 * worn + 0.04 * turf;
	float d = r.x * 24.0;
	float road_r = 0.0;
	float jag = 0.0;
	vec4 fin = vec4(0.5, 0.5, 0.0, 0.42);
	if (close > 0.0) {
		fin = texture(fine, p * 0.31);
		jag = min(fin.a - 0.42, 0.12) * close;
	}
	if (d < 7.0) {
		float s = (r.z * 2.0 - 1.0) * 8.0;
		float lane = smoothstep(0.02, 0.24, r.w);
		float u = abs(s + blot * 0.10 + patches * 0.15);
		float rut = (u - 0.82) * 2.2;
		rut = max(1.0 - rut * rut, 0.0);
		rut *= rut * lane;
		float e = max(u, d - 0.8) + blot * 0.8 + jag;
		float main_r = 1.0 - smoothstep(2.6, 3.3, e);
		float track_r = max(smoothstep(0.62, 0.30, abs(u - 0.82) + blot * 0.15 + jag * 0.3) * 0.92 * lane, smoothstep(2.4, 1.3, e) * mix(0.75, 0.30, lane));
		road_r = mix(main_r, track_r, r.y);
		// Im Schlamm bleiben von der Fahrbahn nur dunkle Rinnen
		c *= 1.0 - rut * mud * 0.45;
		road_r *= 1.0 - mud * 0.85;
		// Helle lose Mitte und Schultern, dunkle feste Rinnen
		float loose = 1.0 - rut;
		vec3 road = mix(vec3(0.385, 0.165, 0.072), vec3(0.575, 0.285, 0.135), loose * (0.8 + blot * 0.35));
		float wash = sin((r.w * 255.0 - 64.0) / 191.0 * 144.0);
		wash *= lane * (1.0 - r.y) * smoothstep(-0.1, 0.4, patches) * (1.0 - smoothstep(20.0, 60.0, dist)) * (0.35 + 0.65 * rut);
		road *= 1.0 + wash * 0.10;
		c = mix(c, road, road_r);
		// Schotter liegt in Haufen, am Rand und zwischen den Spuren, kaum in den Rinnen
		float heap = clamp((mid.r - 0.5) * 3.2 + (big.r - 0.5) * 2.0 + 0.35, 0.0, 1.0);
		float free = clamp(abs(u - 0.82) * 2.6 - 0.75, 0.0, 1.0);
		gravel = mix(gravel, free * (0.22 + heap * 0.70 + smoothstep(1.7, 2.7, u) * 0.22), road_r);
		turf *= 1.0 - road_r;
		g *= 1.0 - road_r;
	}

	// Aus der Nähe: Kiesel, Halme, Körner
	gravel *= 1.0 - mud;
	turf *= 1.0 - mud;
	if (close > 0.0) {
		float stone = smoothstep(0.86 - gravel * 0.66, 0.98 - gravel * 0.66, fin.b) * close;
		float straw = smoothstep(0.55, 0.75, fin.a) * turf * close;
		c *= 1.0 + (fin.a - 0.42) * (fin.a < 0.62 ? 0.9 : 0.0) * close;
		c = mix(c, mix(c, vec3(0.34, 0.235, 0.165), 0.6) * (0.50 + fin.b * 0.60), stone);
		c *= 1.0 + straw * (fin.a - 0.60) * 0.8;
		g += (fin.rg - 0.5) * (stone * 1.5 + straw * 0.8);
	}
	c *= clamp(1.0 - dot(g, sun), 0.35, 1.7);

	// Schlamm und nasser Ufersaum, Pfützenreste in den Senken
	float gloss = 0.0;
	if (wet > 0.01) {
		float soak = smoothstep(0.04, 0.38, wet + blot * 0.10);
		c *= mix(vec3(1.0), mix(vec3(0.56, 0.50, 0.46), vec3(0.92, 0.97, 1.05), mud), soak);
		c *= 1.0 + (blot * 0.5 + jag * 0.8) * mud;
		float pool = smoothstep(0.31, 0.37, -blot * 0.8 - patches * 0.3 + jag * 0.15) * mud * smoothstep(0.975, 0.992, wn.y);
		gloss = max(soak * (0.10 + 0.10 * mud) * (1.0 + jag * 2.0), pool);
		c = mix(c, vec3(0.040, 0.040, 0.034), pool * 0.85);
	}

#ifdef LEAN
	SPECULAR = 0.0;         // specular_disabled schaltet nur die Lampen ab, nicht den Himmel
	c = mix(c, vec3(0.15, 0.20, 0.26), max(gloss - 0.2, 0.0) * 0.8);
#else
	SPECULAR = gloss;       // Pfützen spiegeln den Himmel
#endif
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	c = pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
#endif
	ALBEDO = c;
}
