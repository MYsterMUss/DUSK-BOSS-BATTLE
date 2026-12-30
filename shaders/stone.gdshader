shader_type spatial;
// Blocks of the boss, rubble and rocks. Cracks open as `crack` rises, and what glows inside shows through them.
render_mode ambient_light_disabled, specular_disabled;

#include "ramp.gdshaderinc"

// Each giant keeps the same colours when a block breaks into rubble.
uniform float surface_row = 10.0;
uniform float core_row = 11.0;

instance uniform vec4 look = vec4(10.0, 0.5, 0.0, 0.0); // row on the ramps, seed, cracks 0 to 1, glow 0 to 1
instance uniform vec4 state = vec4(0.0, 0.0, 0.0, 0.0); // carved, under the pointer, flash of a hit, rubble
varying vec3 inside;
varying vec3 face;
varying vec3 world_normal;

void vertex() {
	inside = VERTEX;
	face = NORMAL;
	ground_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal), a = abs(face);
	vec2 uv = a.x > a.y && a.x > a.z ? inside.zy : a.y > a.z ? inside.xz : inside.xy;
	float row = look.x, seed = look.y;
	vec4 fine = noise(uv / 13.0 + seed * 7.0), wide = noise(uv / 47.0 + seed * 3.0);
	float s = 3.4 + n.y * 1.3 - n.x * 0.9 + n.z * 0.4 + (fine.r - 0.5) * 0.9 + (wide.g - 0.5) * 0.8 + bayer(FRAGCOORD.xy) * 0.3;
	s += fine.b > 0.985 ? 1.0 : fine.b < 0.012 ? -1.0 : 0.0;
	float shine = 0.0;
	if (row == FLESH) {
		s = 2.6 + look.w * 3.0 + sin(battle_time * 5.0 + seed * 40.0 + inside.y * 1.4) * 0.8 + (fine.g - 0.5) * 2.0;
		shine = 0.7 + look.w * 1.2;
	} else {
		float line = noise(uv / 36.0 + seed * 5.0).a, open = look.z * 0.15;
		if (line < open) { row = FLESH; s = 3.5 + look.w * 3.0; shine = 1.0; }
		else if (line < open + 0.05 * step(0.01, look.z)) s = 0.0;
		if (state.x > 0.5 && a.z > 0.8) { // carved with a bamboo shoot, the triangle of old Malay cloth
			vec2 g = uv * 0.62; float t = 1.0 - (abs(g.x) * 1.5 + (g.y + 0.62) * 0.82);
			if (t > 0.0 && g.y > -0.62 && fract(t * 3.2) < 0.42) { row = FLESH; s = 3.6 + look.w * 3.0; shine = 0.7 + look.w; }
		}
	}
	if (row == FLESH) row = core_row;
	else if (row == STONE) row = surface_row;
	ROUGHNESS = state.w > 0.5 ? TAG_THING : TAG_BOSS;
	paint = vec4(row, s, 1.9, 0.0);
	ALBEDO = vec3(1.0);
	if (shine > 0.0) { ALBEDO = vec3(0.0); EMISSION = ramp(row, s) * (0.75 + shine * 0.55); }
	EMISSION += vec3(1.0, 0.85, 0.55) * state.y * 0.12 + vec3(1.0) * state.z * 0.6;
}

#include "ramp_light.gdshaderinc"
