shader_type spatial;
// Runs over the finished picture. Dark lines around solid things, a light rim inside the outline of the boss, light on ridges.
// Belongs on a 2 x 2 quad in front of the camera.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;

uniform sampler2D picture : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_picture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D shape_picture : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec4 rim : source_color = vec4(1.0, 0.86, 0.72, 1.0);
uniform vec4 haze : source_color = vec4(0.10, 0.20, 0.24, 1.0);

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

float far(vec2 uv, mat4 back) {
	vec4 v = back * vec4(uv * 2.0 - 1.0, textureLod(depth_picture, uv, 0.0).r, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 c = textureLod(picture, SCREEN_UV, 0.0).rgb;
	vec4 here = texture(shape_picture, SCREEN_UV);
	float d = far(SCREEN_UV, INV_PROJECTION_MATRIX);
	bool bright = max(c.r, max(c.g, c.b)) > 0.95;
	if (here.a < 0.8 && !bright) {
		float line = 0.0, ridge = 0.0, edge = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 o = i == 0 ? vec2(1.0, 0.0) : i == 1 ? vec2(-1.0, 0.0) : i == 2 ? vec2(0.0, -1.0) : vec2(0.0, 1.0);
			vec4 next = texture(shape_picture, SCREEN_UV + o * px);
			float nd = far(SCREEN_UV + o * px, INV_PROJECTION_MATRIX);
			if (nd > d + 0.35) line = 1.0;
			else if ((i == 1 || i == 2) && distance(next.xyz, here.xyz) > 0.2) ridge = 1.0;
			if (here.a < 0.45 && texture(shape_picture, SCREEN_UV + o * px * 2.0).a > 0.8 && far(SCREEN_UV + o * px * 2.0, INV_PROJECTION_MATRIX) > d + 1.0) edge = 1.0;
		}
		if (line > 0.5) c *= 0.10;
		else if (edge > 0.5) c = mix(c, rim.rgb, 0.55 * rim.a);
		else if (ridge > 0.5) c = c * 1.7 + 0.012;
	}
	ALBEDO = mix(c, haze.rgb, smoothstep(300.0, 460.0, d) * 0.8);
}
