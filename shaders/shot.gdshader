shader_type spatial;
// Arrows, bolts and stones from a GpuRing: a thin strip along the way it flies.
// pixel 0: start, time it leaves | 1: goal, time it lands | 2: height of the arc, kind (0 arrow, 1 bolt, 2 stone, 3 star), width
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
		float tail = (c.y > 2.5 ? 16.0 : c.y > 1.5 ? c.z : c.y > 0.5 ? 3.4 : 1.5) / max(distance(a.xyz, b.xyz), 0.1);
		vec4 p = VIEW_MATRIX * vec4(on_way(a, b, c.x, max(0.0, t - tail)), 1.0), q = VIEW_MATRIX * vec4(on_way(a, b, c.x, t), 1.0);
		vec2 way = normalize(q.xy - p.xy + vec2(0.0001));
		float thin = max(c.z, -q.z * 1.5 / (PROJECTION_MATRIX[0][0] * VIEWPORT_SIZE.x)); // never thinner than a pixel
		VERTEX = mix(p.xyz, q.xyz, VERTEX.y) + vec3(vec2(-way.y, way.x) * VERTEX.x * thin * (c.y > 0.5 ? 1.0 : 1.4), 0.0);
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	if (heavy > 2.5) { // a burning tail, white at the head
		float wide = abs(UV.x - 0.5) * 2.0, back = UV.y;
		if (wide > 1.0 - back * 0.85) discard;
		ALBEDO = back < 0.14 ? vec3(1.6, 1.8, 1.8) : wide < 0.45 - back * 0.3 ? vec3(0.75, 1.5, 1.5) : vec3(0.22, 0.62, 0.95);
	} else if (heavy > 1.5) { // a rough ball, lit from above
		vec2 p = (floor(UV * 9.0) + 0.5) / 4.5 - 1.0;
		float far = length(p) + 0.12 * step(0.55, fract(sin(dot(floor(UV * 4.5), vec2(12.99, 78.2))) * 437.5));
		if (far > 1.0) discard;
		float light = 0.5 - p.y * 0.35 - p.x * 0.25;
		ALBEDO = far > 0.80 ? vec3(0.10, 0.07, 0.10) : light > 0.68 ? vec3(0.62, 0.58, 0.63) : light > 0.38 ? vec3(0.40, 0.36, 0.42) : vec3(0.23, 0.20, 0.25);
	} else ALBEDO = heavy > 0.5 ? mix(vec3(0.35, 0.16, 0.06), vec3(0.95, 0.93, 0.88), step(UV.y, 0.25)) : vec3(0.92, 0.80, 0.52);
	ROUGHNESS = 1.0;
}
