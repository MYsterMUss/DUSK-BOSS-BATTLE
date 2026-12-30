// Height of the ground, for everything the graphics card puts on it.
uniform sampler2D heights : filter_linear, repeat_disable, hint_default_black;
const float LAND = 320.0;
float height_at(vec2 p) { return textureLod(heights, p / LAND + 0.5, 0.0).r; }
