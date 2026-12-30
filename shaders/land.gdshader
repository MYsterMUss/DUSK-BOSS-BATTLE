shader_type spatial;
// The ground. Every pixel works out for itself what it is made of. The telegraphs are part of it, so they follow every slope.
render_mode ambient_light_disabled, specular_disabled;

#include "ramp.gdshaderinc"
#include "land.gdshaderinc"

uniform sampler2D land_map : filter_linear, repeat_disable; // red: distance to the shore, green: distance to a path
uniform float ripples = 0.0;
const int MARKS = 8;
uniform vec4 mark_area[MARKS]; // a.x a.z b.x b.z
uniform vec4 mark_look[MARKS]; // radius, progress, kind (0 none, 1 circle, 2 lane, 3 the ring of a command), beam position along the lane
const vec3 WARN = vec3(1.0, 0.13, 0.07);

void vertex() {
	VERTEX.y = height_at(VERTEX.xz);
	float e = 1.0;
	NORMAL = normalize(vec3(height_at(VERTEX.xz - vec2(e, 0.0)) - height_at(VERTEX.xz + vec2(e, 0.0)), 2.0 * e, height_at(VERTEX.xz - vec2(0.0, e)) - height_at(VERTEX.xz + vec2(0.0, e))));
	ground_at = VERTEX;
}

void fragment() {
	vec2 q = ground_at.xz;
	vec4 m = texture(land_map, q / LAND + 0.5), n1 = noise(q / 118.0), n2 = noise(q / 37.0 + 0.37), n3 = noise(q / 9.3);
	float shore = m.r + (n3.r - 0.5) * 1.1, path = m.g + (n3.g - 0.5) * 1.3;
	float grain = noise((floor(q * 5.0) + 0.5) / 256.0).b;

	// wide flat patches with hard edges
	float mat = GROUND, s = 3.0 + step(0.42, n1.r * 0.8 + n2.g * 0.2) + step(0.74, n1.r * 0.72 + n2.g * 0.28) - step(n1.g * 0.8 + n2.r * 0.2, 0.22);
	if (ripples > 0.5 && sin(q.y * 5.2 + n2.r * 16.0 + n1.g * 9.0) > 0.93 && n1.g > 0.3) s -= 1.0;
	s += grain > 0.988 ? 1.6 : grain < 0.010 ? -1.4 : 0.0;
	if (path < 0.55 && shore > 0.2) { // trodden earth, dark at the rim and darkest in the middle
		mat = DIRT;
		s = path > 0.22 ? 2.4 : path < -0.55 + (n2.g - 0.5) * 1.4 ? 2.7 : 4.0;
		if (grain > 0.975) s += 1.0;
	}
	if (shore < 1.9) {
		mat = BANK;
		s = (shore < 0.35 ? 2.5 : shore < 1.2 + (n3.r - 0.5) ? 5.0 : 4.0) - step(0.94, grain);
	}
	if (shore < 0.0) { // streaks that run with the river
		vec2 f = vec2(q.x * 0.93 + q.y * 0.36, q.y * 0.93 - q.x * 0.36);
		mat = -shore + (n2.g - 0.5) * 3.0 + (n1.r - 0.5) * 9.0 > 2.4 ? WATER : SHALLOW;
		float wave = noise(vec2(f.x / 60.0 - battle_time * 0.018, f.y / 7.0)).r;
		float streak = noise(vec2(floor(f.x * 1.1 - battle_time * 2.4 + floor(f.y * 3.3) * 37.7) + 0.5, floor(f.y * 3.3) + 0.5) / 256.0).b;
		s = 2.0 + step(0.45, wave) + step(0.86, wave) - step(wave, 0.12) + (mat == SHALLOW ? 1.0 : 0.0);
		if (streak > 0.984 || shore > -0.3) s = 6.0; else if (streak > 0.93) s += 1.4;
	}
	ALBEDO = vec3(1.0);
	ROUGHNESS = TAG_NONE;
	paint = vec4(mat, s, 1.7, 1.0);

	for (int i = 0; i < MARKS; i++) { // where the boss will strike: the fill shows how much time is left
		vec4 a = mark_area[i], k = mark_look[i];
		if (k.z < 0.5) continue;
		if (k.z > 2.5) { // it runs outwards and fades
			float far = distance(q, a.xy) - k.x * k.y, left = 1.0 - k.y;
			float band = abs(far) < 0.55 ? 0.95 : far < 0.0 && far > -5.0 ? 0.35 * (1.0 + far / 5.0) : 0.0;
			ALBEDO *= 1.0 - band * left;
			EMISSION += vec3(0.30, 0.95, 0.92) * band * left;
			continue;
		}
		vec2 ab = a.zw - a.xy;
		float t = k.z > 1.5 ? clamp(dot(q - a.xy, ab) / max(dot(ab, ab), 0.001), 0.0, 1.0) : 0.0, d = distance(q, a.xy + ab * t);
		if (d > k.x + 0.35) continue;
		float hatch = step(0.5, fract((q.x + q.y) * 0.4 - battle_time * 0.5));
		float filled = k.z > 1.5 ? step(t, k.y) : step(d, k.x * k.y);
		float strength = d < k.x ? 0.52 + 0.18 * filled + 0.14 * filled * hatch : 0.0;
		float line = min(abs(d - k.x), k.z > 1.5 ? 9.0 : abs(d - k.x * k.y));
		if (line < 0.24) strength = 1.0;
		ALBEDO *= 1.0 - strength;
		EMISSION += WARN * strength * (line < 0.24 ? 1.15 : 0.8);
	}
}

#include "ramp_light.gdshaderinc"
