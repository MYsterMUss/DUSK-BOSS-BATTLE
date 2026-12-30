// Included after ramp.gdshaderinc. ALBEDO must be white: the ramp is applied here, where the shadow is known.
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = step(0.5, ATTENUATION) * (1.0 - cloud(ground_at.xz));
		float s = paint.y - (1.0 - lit) * paint.z;
		DIFFUSE_LIGHT += mute(ramp(paint.x, s), paint.w * land_mute) * mix(shade_tint.rgb, sun_tint.rgb, lit);
	} else {
		float a = ATTENUATION * (0.35 + 0.65 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0));
		a = floor(a * 6.0 + 0.5 + bayer(FRAGCOORD.xy) * 0.5) / 6.0;
		DIFFUSE_LIGHT += (ramp(paint.x, min(paint.y + 2.0, 7.0)) + vec3(0.04)) * LIGHT_COLOR / PI * a;
	}
}
