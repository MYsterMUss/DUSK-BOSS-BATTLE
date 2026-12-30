shader_type spatial;
// Things that only stand there, like tents. Built like the machines: COLOR.r is the row on the ramps, COLOR.g a seed.
render_mode skip_vertex_transform, ambient_light_disabled, specular_disabled;

#include "ramp.gdshaderinc"

varying flat vec2 look;
varying vec3 world_normal;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = mat3(MODEL_MATRIX) * NORMAL;
	ground_at = world;
	look = COLOR.rg;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(world_normal, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(world_normal);
	ALBEDO = vec3(1.0);
	ROUGHNESS = TAG_THING;
	paint = vec4(floor(look.x * 32.0 + 0.5), 3.4 + n.y * 1.5 - n.x * 0.9 + (look.y - 0.5) * 0.8, 1.6, 0.0);
}

#include "ramp_light.gdshaderinc"
