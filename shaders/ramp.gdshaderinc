// The look, shared by every material: a surface never has a colour of its own. It has a row on the ramp picture and a
// step from 0 (deep shadow) to 7 (highlight). Sun and shadow only choose the step. Lamps (core, beam) add their colour in bands.
const float GROUND = 0.0; const float DIRT = 2.0; const float BANK = 3.0; const float WATER = 4.0; const float SHALLOW = 5.0;
const float STONE = 10.0; const float FLESH = 11.0; const float AMBER = 16.0; const float INK = 20.0; const float PUFF = 21.0;

// How the ink pass (ink.gdshader) knows what a pixel belongs to: ROUGHNESS is a name tag, nothing here is shiny.
const float TAG_BOSS = 0.3;   // ink line and light rim
const float TAG_THING = 0.6;  // ink line only: rubble, machines, rocks
const float TAG_NONE = 1.0;   // land and drawings, which have their own ink

uniform sampler2D ramps : source_color, filter_nearest, repeat_disable;
uniform sampler2D noise_picture : filter_linear, repeat_enable, hint_default_black;
global uniform float battle_time;
global uniform vec4 sun_tint : source_color;
global uniform vec4 shade_tint : source_color;

// material row, step in the light, steps lost in full shadow, 1 when it must be muted during a battle
varying vec4 paint;
varying vec3 ground_at;

global uniform float land_mute;

vec3 ramp(float row, float step_) {
	return texelFetch(ramps, ivec2(int(clamp(step_, 0.0, 7.0)), int(row + 0.5)), 0).rgb;
}

vec4 noise(vec2 p) { return textureLod(noise_picture, p, 0.0); }

float bayer(vec2 frag) {
	ivec2 i = ivec2(frag) & ivec2(3);
	int n = i.x ^ i.y;
	return (float(((n & 1) << 3) | ((i.y & 1) << 2) | (n & 2) | ((i.y & 2) >> 1)) + 0.5) / 16.0 - 0.5;
}

float cloud(vec2 p) { // shadows of clouds that drift over the land, with a hard edge
	return step(0.70, noise((p + battle_time * vec2(1.3, 0.55)) / 330.0).r + (noise(p / 46.0).g - 0.5) * 0.06);
}

// While a battle runs the land steps back: less colour and less contrast, so soldiers and boss come forward.
vec3 mute(vec3 c, float amount) {
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(grey), amount);
	return mix(c, vec3(0.10, 0.12, 0.09), amount * 0.45);
}
