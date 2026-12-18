shader_type spatial;

varying vec3 local_mm;

void vertex() {
	local_mm = VERTEX * 1000.0;
}

float hash_at(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_at(cell), hash_at(cell + vec2(1, 0)), f.x),
		mix(hash_at(cell + vec2(0, 1)), hash_at(cell + vec2(1, 1)), f.x), f.y) - 0.5;
}

void fragment() {
	vec2 plane = local_mm.xy + local_mm.z * vec2(0.67, -0.81);
	float footprint = length(fwidth(local_mm));
	float wear = grain(plane * 0.049);
	float pores = grain(plane * 0.62) * (1.0 - smoothstep(1.0, 3.4, footprint));
	float relief;
	vec3 tint = COLOR.rgb;
	if (COLOR.a > 0.8) {
		float axis = local_mm.z;
		float u = length(local_mm.xy - vec2(12.0, -6.0)) + 1.8 * sin(axis * 0.018) + wear;
		float fibers = grain(vec2(u * 0.46, axis * 0.009));
		float split = grain(vec2(1.4 * u, axis * 0.015)) * (1.0 - smoothstep(1.0, 4.0, footprint));
		relief = fibers + split * 0.55 + pores * 0.21;
		tint *= 0.96 + relief * 0.64 + wear * 0.25;
		tint *= 1.0 - 0.43 * (1.0 - smoothstep(38.0, 81.0, abs(axis)));
		ROUGHNESS = 0.72 - wear * 0.16;
	} else if (COLOR.a > 0.3) {
		relief = wear + pores;
		tint *= 1.0 + 0.42 * relief;
		ROUGHNESS = 0.41 + 0.23 * wear;
	} else {
		float creases = grain(plane * vec2(0.21, 0.13) + wear);
		relief = pores * 0.66 + creases;
		tint *= 1.0 + 0.39 * wear + 0.36 * relief;
		ROUGHNESS = 0.83 - 0.23 * wear;
	}
	NORMAL = normalize(NORMAL + vec3(-dFdx(relief), -dFdy(relief), 0.0) * 0.27);
	float sky = dot(NORMAL, vec3(-0.49, 0.84, 0.22));
	tint *= 0.83 + 0.32 * sky + 0.14 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
}
