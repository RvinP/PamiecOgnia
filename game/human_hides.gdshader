shader_type spatial;
render_mode specular_schlick_ggx;

float grain(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

vec3 grain_and_slope(vec2 uv, vec2 frequency, vec2 pixel) {
	vec2 span = pixel * frequency;
	float visible = 1.0 - smoothstep(0.35, 0.95, max(span.x, span.y));
	if (visible <= 0.0) {
		return vec3(0.0);
	}
	vec2 p = uv * frequency;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	float a = grain(cell);
	vec2 delta = vec2(grain(cell + vec2(1, 0)), grain(cell + vec2(0, 1))) - a;
	float twist = grain(cell + vec2(1, 1)) - a - delta.x - delta.y;
	float value = a + dot(delta, w) + twist * w.x * w.y;
	vec2 slope = (delta + twist * w.yx) * 6.0 * f * (1.0 - f) * frequency;
	return vec3(value - 0.5, slope) * visible;
}

void fragment() {
	float tag = COLOR.a;
	vec3 tint = COLOR.rgb;
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	vec2 pixel = sqrt(ux * ux + uy * uy);
	vec3 dx = dFdx(VERTEX) * 100.0;
	vec3 dy = dFdy(VERTEX) * 100.0;
	vec3 nx = dFdx(NORMAL);
	vec3 ny = dFdy(NORMAL);
	float normal_variance = dot(nx, nx) + dot(ny, ny);
	float roughness;
	RIM_TINT = 0.78;
	if (tag > 0.97) {
		roughness = 0.14;
		SPECULAR = 0.54;
	} else if (tag > 0.92) {
		vec3 scuff = grain_and_slope(UV, vec2(1.2, 4.0), pixel);
		roughness = 0.28 + 0.16 * scuff.x;
		METALLIC = 0.82;
		SPECULAR = 0.52;
	} else {
		vec3 a = cross(dy, NORMAL);
		vec3 b = cross(NORMAL, dx);
		float det = dot(dx, a);
		vec3 across = a * ux.x + b * uy.x;
		vec3 along = a * ux.y + b * uy.y;
		vec3 tone = grain_and_slope(UV, vec2(0.34, 0.29), pixel);
		vec2 drift = tag < 0.03 ? vec2(0.0, 0.42) : vec2(tag > 0.805 ? 0.09 : 0.76, 0.0);
		vec2 uv = UV + drift * tone.x;
		vec2 footprint = pixel + abs(drift) * dot(abs(tone.yz), pixel);
		vec2 slope;
		if (tag < 0.03) {
			vec3 fold = grain_and_slope(uv, vec2(1.1, 3.2), footprint);
			vec3 pores = grain_and_slope(uv, vec2(7.8, 8.5), footprint);
			float crease = max(-fold.x, 0.0);
			float pit = max(-pores.x, 0.0);
			slope = fold.yz * (0.016 + 0.085 * crease) + pores.yz * (0.008 + 0.042 * pit);
			tint *= 1.0 + vec3(0.26, 0.12, 0.07) * tone.x - 0.26 * crease - 0.16 * pit;
			roughness = 0.62 - 0.21 * tone.x + 0.18 * crease + 0.18 * pit;
			SPECULAR = 0.27 + 0.08 * tone.x;
			RIM = 0.055;
		} else if (tag < 0.805) {
			float nap = smoothstep(0.345, 0.74, tag);
			vec3 wear = grain_and_slope(uv, mix(vec2(1.6, 1.1), vec2(1.45, 0.32), nap), footprint);
			vec3 fiber = grain_and_slope(uv, mix(vec2(4.0, 3.3), vec2(5.6, 0.58), nap), footprint);
			slope = wear.yz * (0.075 + 0.12 * nap) + fiber.yz * (0.027 + 0.034 * nap);
			tint *= 1.0 + 0.24 * tone.x + 0.19 * wear.x + (0.11 + 0.18 * nap) * fiber.x;
			roughness = 0.69 + 0.18 * nap - 0.13 * tone.x - 0.10 * wear.x;
			SPECULAR = 0.24 - 0.09 * nap;
			RIM = 0.045 + 0.07 * nap;
		} else {
			vec3 lock = grain_and_slope(uv, vec2(2.35, 0.21), footprint);
			vec3 strand = grain_and_slope(uv, vec2(8.7, 0.62), footprint);
			float fleck = smoothstep(0.29, 0.51, strand.x + 0.32 * lock.x);
			float lateral = dot(across, VIEW);
			float sheen = lateral * lateral / max(dot(across, across), 1e-10);
			slope = lock.yz * 0.10 + strand.yz * 0.028;
			tint *= 1.0 + 0.26 * lock.x + 0.31 * strand.x;
			tint += vec3(0.067, 0.055, 0.039) * fleck;
			roughness = 0.46 - 0.17 * lock.x - 0.11 * strand.x - 0.05 * fleck + 0.08 * sheen;
			SPECULAR = 0.24 + 0.1 * sheen + 0.075 * fleck;
			RIM = 0.065 + 0.08 * sheen;
		}
		slope += tone.yz * dot(drift, slope);
		vec3 grad = across * slope.x + along * slope.y;
		float scale = sqrt(det * det + 6.0 * dot(grad, grad) + 1e-14);
		NORMAL = normalize(scale * NORMAL - sign(det) * grad);
		tint += 0.016 * (1.0 - tint) * (1.0 - tint);
	}
	float r2 = roughness * roughness;
	ROUGHNESS = sqrt(sqrt(r2 * r2 + min(0.025, 0.10 * normal_variance)));
	tint = clamp(tint, vec3(0.0), vec3(1.0));
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
}
