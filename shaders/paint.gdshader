shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Lack mit Klarlack und Staubschicht, die sich unten und nach hinten sammelt

uniform float dirt : hint_range(0.0, 1.0) = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float rough = 0.32;
uniform float metal = 0.0;
uniform float coat = 0.8;
uniform vec3 dust : source_color = vec3(0.70, 0.47, 0.29);

varying vec3 lp;
varying vec3 ln;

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
	ALBEDO = mix(c, dust, d * 0.85) * mix(1.0, 0.72, wet * low);
	ROUGHNESS = mix(mix(rough, 0.95, d), 0.12, wet * low * 0.8);
	METALLIC = metal * (1.0 - d);
	SPECULAR = 0.5;
	CLEARCOAT = coat * (1.0 - d);
	CLEARCOAT_ROUGHNESS = 0.10;
}
