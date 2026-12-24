shader_type spatial;
render_mode depth_draw_never, specular_disabled;
// Reifenspuren: Stollenprofil, je Untergrund verschieden tief und dunkel.
// COLOR.rgb: Ton, COLOR.a: Kraft; INSTANCE_CUSTOM: Weg entlang der Spur, Länge, Weichheit des Bodens

uniform int newest = 0;
uniform int count = 1600;

varying vec2 pos;       // quer (-1 bis 1), entlang in Metern
varying float age;
varying float soft;

void vertex() {
	pos = vec2(UV.x * 2.0 - 1.0, INSTANCE_CUSTOM.x + (UV.y - 0.5) * INSTANCE_CUSTOM.y);
	soft = INSTANCE_CUSTOM.z;
	int back = (newest - INSTANCE_ID + count) % count;
	age = 1.0 - smoothstep(0.7, 1.0, float(back) / float(count));
}

void fragment() {
	float dist = length(VERTEX);
	float u = abs(pos.x);
	// Schräge Stollen links und rechts, dazwischen eine Mittelrippe
	float w = fract(pos.y * 7.0 + u * 0.55 + (pos.x > 0.0 ? 0.5 : 0.0));
	float lug = smoothstep(0.10, 0.22, w) * (1.0 - smoothstep(0.55, 0.67, w)) * smoothstep(0.10, 0.18, u);
	float clear = 1.0 - smoothstep(7.0, 22.0, dist);
	lug = mix(0.45, lug, clear);
	float bed = 1.0 - smoothstep(0.72, 0.86, u);
	// In weichem Boden drückt sich ein heller Wulst hoch
	float rim = smoothstep(0.74, 0.86, u) * (1.0 - smoothstep(0.90, 1.0, u)) * soft;
	float a = bed * mix(0.42, 1.0, lug) + rim * 0.55;
	vec3 c = COLOR.rgb;
	ALBEDO = mix(c, c * 2.6 + 0.04, rim * (1.0 - bed));
	ALPHA = clamp(a * COLOR.a * age * (1.0 - smoothstep(60.0, 110.0, dist)), 0.0, 0.9);
	ROUGHNESS = 1.0;
}
