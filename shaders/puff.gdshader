shader_type spatial;
// Balls of smoke and earth, and sparks, from a GpuRing.
// pixel 0: start, time | 1: speed, life | 2: radius, row on the ramps, gravity, seed | 3: glow, 1 for a spark
render_mode skip_vertex_transform, cull_disabled, ambient_light_disabled, specular_disabled;

#include "ramp.gdshaderinc"

uniform sampler2D things : filter_nearest, repeat_disable;
varying flat vec4 look;
varying flat float glow;
varying vec2 on;

void vertex() {
	vec4 a = texelFetch(things, ivec2(0, INSTANCE_ID), 0), b = texelFetch(things, ivec2(1, INSTANCE_ID), 0), c = texelFetch(things, ivec2(2, INSTANCE_ID), 0), d = texelFetch(things, ivec2(3, INSTANCE_ID), 0);
	float age = battle_time - a.w, k = age / max(b.w, 0.001);
	look = c; glow = d.x;
	on = VERTEX.xy * 2.0 - vec2(0.0, 1.0);
	if (k < 0.0 || k >= 1.0 || b.w <= 0.0 || (IN_SHADOW_PASS && d.y > 0.5)) { // light throws no shadow
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float slow = c.z > 0.5 ? age : (1.0 - exp(-2.2 * age)) / 2.2; // smoke is braked by the air, earth is not
		vec3 p = a.xyz + vec3(b.x, 0.0, b.z) * slow + vec3(0.0, b.y * slow - 0.5 * c.z * age * age, 0.0);
		ground_at = p;
		vec3 v = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		if (d.y > 0.5) {
			vec2 way = (VIEW_MATRIX * vec4(b.x, b.y - c.z * age, b.z, 0.0)).xy;
			float pixel = -v.z * 2.0 / (PROJECTION_MATRIX[0][0] * VIEWPORT_SIZE.x);
			v.xy += way * 0.07 * (VERTEX.y - 1.0) + normalize(vec2(-way.y, way.x) + vec2(0.0001)) * VERTEX.x * max(c.x * (1.0 - k), pixel);
		} else {
			float r = c.x * (1.0 + 0.4 * k) * (k > 0.55 ? 1.0 - (k - 0.55) / 0.45 : min(1.0, 0.5 + k * 5.0));
			v.xy += on * r;
		}
		VERTEX = v;
		POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ROUGHNESS = TAG_NONE;
	ALBEDO = vec3(1.0);
	if (glow > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = ramp(look.y, 6.5) * 1.6;
		paint = vec4(look.y, 7.0, 0.0, 0.0);
	} else {
		float lump = noise(on * 0.11 + look.w).r - 0.5, r = length(on) + lump * 0.42;
		if (r > 0.86) discard;
		vec2 o = on * 1.1 + lump * 0.5;
		vec3 n = normalize(vec3(o, sqrt(max(0.04, 1.0 - dot(o, o)))));
		vec3 w = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
		NORMAL = n;
		paint = vec4(look.y, 3.4 + w.y * 1.9 - w.x * 1.2 + lump * 1.5, 1.2, 0.0);
	}
}

#include "ramp_light.gdshaderinc"
