shader_type spatial;
// The beam of a boss: a strip between two points that always faces the camera. White inside, hot at the rim.
render_mode skip_vertex_transform, unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;

uniform vec3 from;
uniform vec3 tip;
uniform float width = 3.0;
uniform sampler2D noise_picture : filter_linear, repeat_enable;
global uniform float battle_time;
varying vec2 on;

void vertex() {
	vec4 p = VIEW_MATRIX * vec4(from, 1.0), q = VIEW_MATRIX * vec4(tip, 1.0);
	vec2 way = normalize(q.xy - p.xy + vec2(0.0001));
	on = vec2(VERTEX.x * 2.0, VERTEX.y);
	float w = width * (1.0 + 0.09 * sin(battle_time * 50.0));
	VERTEX = mix(p.xyz, q.xyz, VERTEX.y) + vec3(vec2(-way.y, way.x) * VERTEX.x * w, 0.6);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float flow = textureLod(noise_picture, vec2(on.y * distance(from, tip) / 90.0 - battle_time * 1.7, on.x * 0.07), 0.0).r;
	float e = abs(on.x) + (flow - 0.5) * 0.35;
	if (e > 0.96) discard;
	ALBEDO = e < 0.52 ? vec3(2.2, 2.1, 2.2) : e < 0.72 ? vec3(1.7, 1.1, 1.5) : vec3(1.6, 0.16, 0.62);
}
