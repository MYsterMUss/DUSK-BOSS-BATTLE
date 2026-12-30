shader_type spatial;
// The dome of a hero: whole pixels of light, dense at the rim and thin in the middle, so everybody below stays visible.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
global uniform float battle_time;

varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	ivec2 i = ivec2(FRAGCOORD.xy) & ivec2(3);
	int n = i.x ^ i.y;
	float grid = (float(((n & 1) << 3) | ((i.y & 1) << 2) | (n & 2) | ((i.y & 2) >> 1)) + 0.5) / 16.0;
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float lines = step(0.94, fract(at.y * 7.0 - battle_time * 0.5)) * 0.5 + step(0.95, fract(atan(at.z, at.x) * 2.5465)) * 0.4;
	if (rim * 0.75 + lines * 0.45 < grid) discard;
	ALBEDO = mix(vec3(0.25, 0.75, 0.95), vec3(0.85, 1.25, 1.25), rim);
	ROUGHNESS = 1.0;
}
