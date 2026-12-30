shader_type canvas_item;
// The sky behind the climb, and the clouds in front of the mountain. Everything snaps to the big pixels of the painting.
uniform vec2 size = vec2(427.0, 240.0); // of the window, in pixels of the painting
uniform float above = 0.0;              // how many of them lie above the painting in a tall window
uniform bool in_front = false;          // false: sky, stars, aurora, beam, far clouds. true: only the near clouds and the snow
uniform vec2 beam_from = vec2(150.0, 34.0);
uniform float beam = 1.0;               // 0 when the giant has fallen

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float bayer(vec2 p) {
	ivec2 i = ivec2(p) & ivec2(3);
	int n = i.x ^ i.y;
	return (float(((n & 1) << 3) | ((i.y & 1) << 2) | (n & 2) | ((i.y & 2) >> 1)) + 0.5) / 16.0;
}

float smooth_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

const int STEPS = 9;
vec3 dusk(float t) { // from the top of the sky to the horizon
	vec3 c[STEPS] = vec3[](vec3(0.043, 0.039, 0.129), vec3(0.071, 0.059, 0.204), vec3(0.125, 0.086, 0.294), vec3(0.216, 0.114, 0.372), vec3(0.365, 0.153, 0.424), vec3(0.573, 0.212, 0.435), vec3(0.812, 0.333, 0.404), vec3(0.953, 0.522, 0.376), vec3(1.0, 0.761, 0.471));
	return c[int(clamp(t, 0.0, 0.999) * float(STEPS))];
}

// Tops of clouds: round heaps with sharp valleys between them.
float heap(float x, float seed) {
	return 7.0 * abs(sin(x * 0.041 + seed)) + 4.5 * abs(sin(x * 0.093 + seed * 2.3)) + 2.2 * abs(sin(x * 0.217 + seed * 4.1));
}

vec4 clouds(vec2 p, vec4 under, int from, int to, float first, float gap) {
	for (int k = from; k < to; k++) {
		float f = float(k), top = first + f * gap - heap(p.x + TIME * (1.2 + f * 0.9), f * 1.7 + 0.4);
		if (p.y < top) continue;
		float deep = (p.y - top) / 26.0 + bayer(p) * 0.22;
		vec3 lit = mix(vec3(1.0, 0.72, 0.52), vec3(0.62, 0.36, 0.56), f / 6.0), body = mix(vec3(0.80, 0.42, 0.50), vec3(0.24, 0.16, 0.36), f / 6.0), low = mix(vec3(0.50, 0.25, 0.47), vec3(0.12, 0.09, 0.22), f / 6.0);
		under = vec4(p.y - top < 1.5 ? mix(lit, vec3(1.0, 0.90, 0.72), 0.35) : deep < 0.28 ? lit : deep < 0.62 ? body : low, 1.0);
	}
	return under;
}

void fragment() {
	vec2 p = floor(UV * size) - vec2(0.0, floor(above));
	vec4 c = vec4(0.0);
	if (!in_front) {
		float horizon = 158.0;
		c = vec4(dusk(p.y / horizon + (bayer(p) - 0.5) * 0.11), 1.0);
		// the sun sinks into the clouds
		float sun = distance(p, vec2(236.0, 150.0));
		if (sun < 19.0) c.rgb = vec3(1.0, 0.93, 0.74);
		else if (sun < 24.0 + bayer(p) * 6.0) c.rgb = vec3(1.0, 0.80, 0.52);
		else if (sun < 58.0 && bayer(p) > (sun - 24.0) / 34.0) c.rgb = mix(c.rgb, vec3(1.0, 0.66, 0.44), 0.55);
		// stars
		float h = hash(p), dark = 1.0 - p.y / 105.0;
		if (h > 0.9975 && dark > 0.0) {
			float beat = 0.5 + 0.5 * sin(TIME * (0.7 + hash(p + 3.0) * 2.0) + h * 900.0);
			c.rgb = mix(c.rgb, vec3(1.0, 0.95, 0.86), clamp(dark * 1.3, 0.0, 1.0) * (0.35 + 0.65 * beat));
		}
		// aurora: curtains that hang from a slow wave
		for (int k = 0; k < 2; k++) {
			float f = float(k), foot = 58.0 - f * 20.0 + 13.0 * sin(p.x * 0.017 + TIME * 0.05 + f * 2.0) + 6.0 * sin(p.x * 0.043 - TIME * 0.07 + f);
			float up = (foot - p.y) / (34.0 + 12.0 * sin(p.x * 0.03 + f));
			if (up < 0.0 || up > 1.0) continue;
			float fold = 0.45 + 0.55 * smooth_noise(vec2(p.x * 0.11 + TIME * 0.22 + f * 9.0, f));
			float glow = (1.0 - up) * fold * (0.55 + 0.45 * smooth_noise(vec2(p.x * 0.012 - TIME * 0.03, 5.0 + f))) * 0.95;
			if (glow > bayer(p) * 0.62 + 0.10) c.rgb += mix(vec3(0.10, 0.42, 0.40), vec3(0.32, 0.16, 0.46), up) * (glow > bayer(p) + 0.25 ? 0.62 : 0.34);
		}
		// the giant on the summit sweeps its beam over the sky
		vec2 d = p - beam_from;
		float at = -1.5708 + 1.05 * sin(TIME * 0.23), off = abs(atan(d.y, d.x) - at), far = length(d);
		if (beam > 0.0 && off < 0.055 && far > 3.0 && (1.0 - far / 260.0) * 0.8 > bayer(p)) c.rgb = mix(c.rgb, vec3(1.0, 0.36, 0.66), off < 0.02 ? 0.75 : 0.38);
		// far peaks, then the first clouds
		float peaks = 152.0 - 26.0 * pow(abs(sin(p.x * 0.021 + 1.0)), 3.0) - 9.0 * abs(sin(p.x * 0.083)) - 3.0 * abs(sin(p.x * 0.31));
		if (p.y > peaks) c.rgb = p.y - peaks < 5.0 + 4.0 * hash(vec2(p.x, 2.0)) && peaks < 138.0 ? vec3(0.86, 0.55, 0.60) : mix(vec3(0.42, 0.21, 0.44), vec3(0.62, 0.30, 0.47), step(0.5, bayer(p) + (p.y - 150.0) / 30.0));
		c = clouds(p, c, 0, 3, 160.0, 11.0);
	} else {
		c = clouds(p, c, 3, 7, 176.0, 14.0);
		for (int k = 0; k < 3; k++) { // snow over the upper half, sparks over the lower one
			float f = float(k), cell = 26.0 + f * 9.0;
			vec2 q = p + vec2(TIME * (5.0 + f * 3.0) + 5.0 * sin(TIME * 0.6 + p.y * 0.05), -TIME * (9.0 + f * 5.0)), id = floor(q / cell), in_cell = floor(q - id * cell);
			vec2 spot = floor(vec2(hash(id + f), hash(id + f + 7.0)) * cell);
			if (in_cell == spot && p.y < 112.0 && p.x < 260.0) c = vec4(1.0, 0.96, 0.94, 0.85);
		}
	}
	COLOR = c;
}
