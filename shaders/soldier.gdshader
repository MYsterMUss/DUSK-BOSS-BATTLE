shader_type spatial;
// Soldiers: one flat drawing each, placed, turned and animated on the graphics card.
render_mode skip_vertex_transform, cull_disabled, ambient_light_disabled, specular_disabled;

#include "ramp.gdshaderinc"
#include "land.gdshaderinc"
#include "regiment.gdshaderinc"

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform float row = 0.0;
uniform float cloth = 16.0;
uniform vec4 outline : source_color = vec4(0.0); // alpha 1: selected or under the pointer
uniform vec4 fight = vec4(0.0);                  // x z of the part they hit, reach, 1 when fighting
uniform float volley = -99.0;                    // time of the last volley
uniform float reload = 3.0;
uniform int crew = 0;                            // people for each machine
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
global uniform float card_stretch;               // upright cards are made taller, so a tilted camera does not squash them

uniform float cell_size = 20.0;                  // 32 for a hero
uniform bool hides_first = false;                // the first man is a hero, who is drawn from another sheet
const float TEXEL = 0.125;

varying flat vec2 cell;
varying flat float fresh;

void vertex() {
	int group = max(crew, 1);
	Soldier s = soldier(INSTANCE_ID / group);
	if (crew > 0) { // the crew stands around its machine and dies with it
		int k = INSTANCE_ID % group;
		vec2 side = vec2(-s.face.y, s.face.x);
		s.at += (k == 0 ? side * 1.7 - s.face * 0.6 : k == 1 ? -side * 1.7 - s.face * 0.9 : -s.face * 2.9) * (s.mode > 1.5 ? 1.6 : 1.0);
		s.seed = fract(s.seed + float(k) * 0.37);
	}
	vec3 foot = vec3(s.at.x, height_at(s.at) + s.up, s.at.y);
	if (hides_first && INSTANCE_ID == 0) foot.y = -200.0;
	if (s.mode > 1.5 && s.since > 9.0) foot.y -= (s.since - 9.0) * 0.6; // the fallen sink into the ground

	vec2 away = vec2(INV_VIEW_MATRIX[2].x, INV_VIEW_MATRIX[2].z), right = vec2(INV_VIEW_MATRIX[0].x, INV_VIEW_MATRIX[0].z);
	bool back = dot(s.face, away) < 0.0, left = dot(s.face, right) < 0.0;

	float frame = 0.0, beat = battle_time - volley - s.seed * 0.35;
	if (s.mode > 0.5) frame = 8.0;
	else if (s.moving > 0.5) frame = 1.0 + float(int(battle_time * speed * 1.9 + s.seed * 4.0) & 3);
	else if (fight.w > 0.5 && distance(s.at, fight.xy) < fight.z) {
		float swing = fract(battle_time * 0.9 + s.seed);
		frame = swing < 0.35 ? 5.0 : swing < 0.6 ? 6.0 : swing < 0.75 ? 7.0 : 0.0;
	} else if (beat > 0.0 && beat < 0.3) frame = 6.0;
	else if (volley > 0.0 && beat > reload - 1.1 && beat < reload + 0.4) frame = 5.0;
	cell = vec2(frame + (back ? 9.0 : 0.0), row) * cell_size;
	fresh = s.mode > 1.5 && s.since > 0.0 ? 0.0 : 1.0;

	float stretch = IN_SHADOW_PASS ? 1.0 : card_stretch;
	vec2 corner = VERTEX.xy; // x from -0.5 to 0.5, y from 0 to 1
	UV = vec2(left ? 0.5 - corner.x : corner.x + 0.5, 1.0 - corner.y) * cell_size;
	vec2 o = vec2(corner.x, corner.y - 0.4) * cell_size;
	o = vec2(o.x * cos(s.turn) - o.y * sin(s.turn), o.x * sin(s.turn) + o.y * cos(s.turn)) + vec2(0.0, 0.4 * cell_size);
	vec3 across = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 world = foot + across * o.x * TEXEL + vec3(0.0, o.y * TEXEL * stretch, 0.0);
	ground_at = foot;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	if (!IN_SHADOW_PASS) {
		// one pixel of the drawing covers whole pixels of the picture, or the drawings flicker
		vec4 f = PROJECTION_MATRIX * VIEW_MATRIX * vec4(foot, 1.0);
		float each = TEXEL * PROJECTION_MATRIX[0][0] / f.w * VIEWPORT_SIZE.x * 0.5;
		float whole = each > 0.62 ? max(1.0, floor(each + 0.42)) : each;
		vec2 px = floor((f.xy / f.w * 0.5 + 0.5) * VIEWPORT_SIZE + 0.5) + vec2(o.x, o.y * sign(PROJECTION_MATRIX[1][1])) * whole;
		POSITION = vec4((px / VIEWPORT_SIZE * 2.0 - 1.0) * POSITION.w, POSITION.z, POSITION.w);
		world = foot + vec3(0.0, 1.3, 0.0) + to_sun * 1.6; // light for the whole drawing is measured at one point, in front of itself
	}
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec4 t = texelFetch(sheet, ivec2(cell + clamp(floor(UV), vec2(0.0), vec2(cell_size - 1.0))), 0);
	if (t.a < 0.5) discard;
	float s = floor(t.r * 8.0), mat = floor(t.g * 32.0);
	bool edge = mat == INK && s < 2.0;
	if (mat == AMBER) { // the colour of the regiment, with a lighter upper rim that no land has
		mat = cloth;
		vec4 above = texelFetch(sheet, ivec2(cell + clamp(floor(UV) - vec2(0.0, 1.0), vec2(0.0), vec2(cell_size - 1.0))), 0);
		if (floor(above.g * 32.0) == INK && above.a > 0.5) s += 1.0;
	}
	ALBEDO = vec3(1.0);
	ROUGHNESS = TAG_NONE;
	paint = vec4(mat, s - (1.0 - fresh) * 1.3, 1.4, 0.0);
	if (edge && outline.a > 0.5) { ALBEDO = vec3(0.0); EMISSION = outline.rgb; }
}

#include "ramp_light.gdshaderinc"
