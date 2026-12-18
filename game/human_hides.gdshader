shader_type spatial;
render_mode specular_disabled;

float grain(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(cell), grain(cell + vec2(1, 0)), f.x),
		mix(grain(cell + vec2(0, 1)), grain(cell + vec2(1, 1)), f.x), f.y) - 0.5;
}

void fragment() {
	float fur = COLOR.a;
	float mottling = noise_at(UV * 0.21);
	vec2 thread = vec2(UV.x + fur * (UV.y * 0.14 + mottling * 0.86), UV.y);
	thread *= mix(vec2(2.6), vec2(5.5, 0.46), fur);
	float detail = noise_at(thread) * (1.0 - smoothstep(0.55, 2.0, length(fwidth(thread))));
	vec3 tint = COLOR.rgb * (1.0 + (0.17 + 0.22 * fur) * mottling + (0.19 + 0.45 * fur) * detail);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	ROUGHNESS = 1.0;
}
