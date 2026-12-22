shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, shadows_disabled;
#include "sky_common.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 light = vec3(1.0);          // Gesamthelligkeit (Sonne + Himmel)
uniform vec3 fog_col : source_color = vec3(0.9, 0.8, 0.6);
uniform float flow = 0.0;                // > 0: Fluss, Strömung entlang UV.y
uniform vec3 truck = vec3(0.0, -999.0, 0.0);
uniform float truck_v = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float waves(vec2 p, float t) {
	return sk_noise(p * 0.9 + vec2(t * 0.35, t * 0.22)) * 0.55
		+ sk_noise(p * 2.1 - vec2(t * 0.5, -t * 0.3)) * 0.30
		+ sk_noise(p * 5.3 + vec2(-t * 0.7, t * 0.9)) * 0.13;
}

vec3 view_at(vec2 uv, mat4 inv_p) {
	float z = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0;      // WebGL zählt die Tiefe von -1 bis 1
#endif
	vec4 p = inv_p * vec4(uv * 2.0 - 1.0, z, 1.0);
	return p.xyz / p.w;
}

void fragment() {
	float t = TIME;
	vec2 p = UV - vec2(0.0, t * flow);
	float dist = length(VERTEX);
	float e = 0.08 + dist * 0.004;
	float amp = mix(0.085, 0.13, step(0.01, abs(flow))) / (1.0 + dist * 0.012);
	float h0 = waves(p, t);
	vec2 g = vec2(waves(p + vec2(e, 0.0), t) - h0, waves(p + vec2(0.0, e), t) - h0) / e * amp;
	vec2 td = wpos.xz - truck.xz;
	float tl = length(td) + 0.001;
	float near = exp(-tl * 0.33) * (1.0 - smoothstep(1.0, 2.5, abs(truck.y - wpos.y)));
	g += td / tl * cos(tl * 5.0 - t * 9.0) * near * clamp(truck_v * 0.16, 0.0, 0.45);
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 nv = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// Grund durch bewegtes Wasser sehen
	vec3 bed = view_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float thick0 = max(VERTEX.z - bed.z, 0.0);
	vec2 ruv = SCREEN_UV + nv.xy * vec2(1.0, -1.0) * 0.045 * clamp(thick0, 0.0, 1.0) * clamp(6.0 / dist, 0.1, 1.0);
	vec3 bed2 = view_at(ruv, INV_PROJECTION_MATRIX);
	if (bed2.z > VERTEX.z) {
		ruv = SCREEN_UV;
		bed2 = bed;
	}
	float depth = max(wpos.y - (INV_VIEW_MATRIX * vec4(bed, 1.0)).y, 0.0);
	float depth2 = max(wpos.y - (INV_VIEW_MATRIX * vec4(bed2, 1.0)).y, 0.0);
	vec3 refr = texture(screen_tex, ruv).rgb;
	vec3 absorb = exp(-vec3(3.4, 1.5, 1.7) * depth2);
	vec3 deep = vec3(0.030, 0.150, 0.150) * light;
	vec3 body = mix(deep, refr, absorb);

	// Spiegelung: Bildraum, sonst Himmel
	vec3 vdir = normalize(VERTEX);
	vec3 rv = reflect(vdir, nv);
	vec3 rw = (INV_VIEW_MATRIX * vec4(rv, 0.0)).xyz;
	rw.y = abs(rw.y) + 0.01;
	rw = normalize(rw);
	vec3 refl = sky_clouds(rw, sky_gradient(rw));
	float stp = 0.35 + dist * 0.03;
	vec3 q = VERTEX + rv * stp * (0.4 + 0.6 * sk_hash(FRAGCOORD.xy));
	for (int i = 0; i < 22; i++) {
		vec4 c = PROJECTION_MATRIX * vec4(q, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (c.w < 0.0 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		float dz = view_at(uv, INV_PROJECTION_MATRIX).z - q.z;
		if (dz > 0.0 && dz < stp * 2.5) {
			vec2 ed = smoothstep(vec2(0.0), vec2(0.08), uv) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - uv);
			refl = mix(refl, texture(screen_tex, uv).rgb, ed.x * ed.y);
			break;
		}
		stp *= 1.22;
		q += rv * stp;
	}
	float ndv = clamp(dot(-vdir, nv), 0.0, 1.0);
	float fres = 0.035 + 0.80 * pow(1.0 - ndv, 4.0);
	vec3 col = mix(body, refl, fres * smoothstep(0.0, 0.12, depth));

	// Sonnenglitzern
	vec3 s = normalize(sun_dir);
	float sp = max(dot(rw, s), 0.0);
	float gl = pow(sp, 420.0) * 7.0 + pow(sp, 48.0) * 0.22;
	gl += pow(sp, 14.0) * smoothstep(0.80, 0.95, sk_noise(p * 9.0 + t * 1.3)) * 0.9 / (1.0 + dist * 0.03);
	col += sun_col * gl * (1.0 - stars);

	// Schaumsaum am Ufer, an Steinen und am Auto
	float fn = sk_noise(p * 3.2 + t * 0.25) * 0.6 + sk_noise(p * 8.0 - t * 0.4) * 0.4;
	float line = 1.0 - smoothstep(0.0, 0.10 + 0.05 * sin(t * 0.8 + fn * 5.0), depth);
	float fine = sk_noise(p * 9.0 + t * 0.6) * 0.5 + sk_noise(p * 21.0 - t * 0.9) * 0.5;
	float foam = line * smoothstep(0.30, 0.62, fn + line * 0.25) * 0.50;
	foam += exp(-max(tl - 1.6, 0.0) * 0.75) * step(0.05, near) * clamp(truck_v * 0.11, 0.0, 0.5) * smoothstep(0.52, 0.78, fine + near * 0.10);
	if (flow != 0.0) {
		foam += smoothstep(0.74, 0.90, sk_noise(p * vec2(4.0, 1.1))) * (1.0 - smoothstep(0.05, 0.40, depth)) * 0.16;
	}
	col = mix(col, vec3(0.93, 0.95, 0.92) * light, clamp(foam, 0.0, 0.85));
	ALBEDO = mix(col, fog_col, smoothstep(250.0, 3000.0, dist) * 0.7);
	ALPHA = smoothstep(0.0, 0.035, depth);
}
