shader_type spatial;
// Arrows, bolts and stones from a GpuRing: a thin strip along the way it flies.
// pixel 0: start, time it leaves | 1: goal, time it lands | 2: height of the arc, kind (0 arrow, 1 bolt, 2 stone), width
render_mode skip_vertex_transform, unshaded, cull_disabled, shadows_disabled;

uniform sampler2D things : filter_nearest, repeat_disable;
global uniform float battle_time;
varying flat float heavy;

vec3 on_way(vec4 a, vec4 b, float arc, float t) {
	return mix(a.xyz, b.xyz, t) + vec3(0.0, arc * 4.0 * t * (1.0 - t), 0.0);
}

void vertex() {
	vec4 a = texelFetch(things, ivec2(0, INSTANCE_ID), 0), b = texelFetch(things, ivec2(1, INSTANCE_ID), 0), c = texelFetch(things, ivec2(2, INSTANCE_ID), 0);
	float t = (battle_time - a.w) / max(b.w - a.w, 0.001);
	heavy = c.y;
	if (t <= 0.0 || t >= 1.0) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
	else {
		float tail = (c.y > 1.5 ? 1.2 : c.y > 0.5 ? 3.4 : 1.5) / max(distance(a.xyz, b.xyz), 0.1);
		vec4 p = VIEW_MATRIX * vec4(on_way(a, b, c.x, max(0.0, t - tail)), 1.0), q = VIEW_MATRIX * vec4(on_way(a, b, c.x, t), 1.0);
		vec2 way = normalize(q.xy - p.xy + vec2(0.0001));
		float thin = max(c.z, -q.z * 1.5 / (PROJECTION_MATRIX[0][0] * VIEWPORT_SIZE.x)); // never thinner than a pixel
		VERTEX = mix(p.xyz, q.xyz, VERTEX.y) + vec3(vec2(-way.y, way.x) * VERTEX.x * thin * (c.y > 0.5 ? 1.0 : 1.4), 0.0);
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	ALBEDO = heavy > 1.5 ? mix(vec3(0.24, 0.21, 0.25), vec3(0.52, 0.49, 0.54), step(UV.x + UV.y, 0.9)) : heavy > 0.5 ? mix(vec3(0.35, 0.16, 0.06), vec3(0.95, 0.93, 0.88), step(UV.y, 0.25)) : vec3(0.92, 0.80, 0.52);
	ROUGHNESS = 1.0;
}
