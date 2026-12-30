shader_type spatial;
// Trees and grass: drawings that stand up. INSTANCE_CUSTOM is the rectangle on the sheet.
render_mode skip_vertex_transform, cull_disabled, ambient_light_disabled, specular_disabled;

#include "ramp.gdshaderinc"

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float sway = 1.6;
global uniform float card_stretch;
varying flat vec4 cell;

void vertex() {
	cell = INSTANCE_CUSTOM;
	vec3 foot = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz) * 0.125;
	vec2 corner = VERTEX.xy;
	UV = vec2(corner.x + 0.5, 1.0 - corner.y) * cell.zw;
	vec2 o = vec2(corner.x * cell.z + floor(sin(battle_time * 1.6 + foot.x * 0.35 + foot.z * 0.2) * sway * corner.y * corner.y + 0.5), corner.y * cell.w) * size;
	vec3 across = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 world = foot + across * o.x + vec3(0.0, o.y * (IN_SHADOW_PASS ? 1.0 : card_stretch), 0.0);
	ground_at = foot;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	if (!IN_SHADOW_PASS) world = foot + vec3(0.0, cell.w * size * 0.75, 0.0) + to_sun * (cell.z * size * 0.55 + 0.9);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec4 t = texelFetch(sheet, ivec2(cell.xy + clamp(floor(UV), vec2(0.0), cell.zw - 1.0)), 0);
	if (t.a < 0.5) discard;
	ALBEDO = vec3(1.0);
	ROUGHNESS = TAG_NONE;
	paint = vec4(floor(t.g * 32.0), floor(t.r * 8.0), 1.4, 1.0);
}

#include "ramp_light.gdshaderinc"
