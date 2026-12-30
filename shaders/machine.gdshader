shader_type spatial;
// Siege machines: solid models that follow the same soldier numbers. COLOR.r is the row on the ramps, COLOR.g a seed.
render_mode skip_vertex_transform, ambient_light_disabled, specular_disabled;

#include "ramp.gdshaderinc"
#include "land.gdshaderinc"
#include "regiment.gdshaderinc"

uniform vec4 outline : source_color = vec4(0.0);
uniform float volley = -99.0;
varying flat vec2 look;
varying vec3 world_normal;

void vertex() {
	Soldier s = soldier(INSTANCE_ID);
	vec3 f = vec3(s.face.x, 0.0, s.face.y), r = vec3(-s.face.y, 0.0, s.face.x);
	float kick = exp(-max(0.0, battle_time - volley) * 5.0) * step(volley, battle_time) * step(0.0, volley);
	vec3 v = VERTEX; v.z -= kick * 0.5;
	if (s.mode > 1.5) { v.y *= 0.35; v.x *= 1.3; } // a wreck
	vec3 world = vec3(s.at.x, height_at(s.at) + s.up, s.at.y) + r * v.x + vec3(0.0, v.y, 0.0) + f * v.z;
	world_normal = r * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) + f * NORMAL.z;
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
	if (outline.a > 0.5) EMISSION = outline.rgb * 0.18;
}

#include "ramp_light.gdshaderinc"
