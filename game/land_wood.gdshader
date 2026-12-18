shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool aramis = false;
uniform bool palm = false;
varying vec3 wood;
varying vec3 axis;

void vertex() {
	float seed = length(MODEL_MATRIX[0].xyz);
	wood = VERTEX + vec3(5.7, 9.3, 3.8) * seed;
	axis = NORMAL;
	UV.y = VERTEX.y;
}

void fragment() {
	float height = UV.y;
	float weight = smoothstep(0.33, 0.92, abs(axis.x));
	vec3 mottle = texture(grain, vec2(wood.x * 0.77 + wood.z, wood.y) * vec2(0.033, 0.018)).rgb;
	vec2 warp = (mottle.bg - 0.5) * vec2(0.053, 0.025);
	vec2 front = wood.xy + warp;
	vec2 side = wood.zy + warp;
	vec3 plates = mix(texture(grain, front * vec2(0.15, 0.031)).rgb,
		texture(grain, side * vec2(0.15, 0.031)).rgb, weight);
	vec3 grainy = mix(texture(grain, front * vec2(0.86, 0.21)).rgb,
		texture(grain, side * vec2(0.86, 0.21)).rgb, weight);
	float split = smoothstep(0.31, 0.52, plates.r + (grainy.b - 0.5) * 0.28);
	float ridges = smoothstep(0.22, 0.73, plates.b * 0.68 + grainy.r * 0.32);
	vec3 timber = mix(vec3(0.118, 0.091, 0.079), vec3(0.332, 0.239, 0.171), split * (0.53 + 0.47 * ridges));
	float relief = 0.009 * split + 0.006 * ridges;
	if (palm) {
		float stem = height * 6.7 + 0.21 * mottle.g + 0.06 * grainy.b;
		float ring = (1.0 - smoothstep(0.03, 0.21, abs(fract(stem) - 0.5))) * (1.0 - smoothstep(0.15, 0.58, fwidth(stem)));
		timber = mix(vec3(0.283, 0.191, 0.105), vec3(0.503, 0.396, 0.238), ridges);
		timber *= 1.0 - 0.39 * ring;
		relief = 0.004 * ridges - 0.011 * ring;
	} else if (aramis) {
		float freckle = smoothstep(0.49, 0.77, mottle.r * 0.51 + plates.g * 0.32 + grainy.b * 0.17);
		vec3 bark = mix(vec3(0.277, 0.226, 0.169), vec3(0.49, 0.445, 0.339), mottle.r * 0.44 + plates.b * 0.56);
		timber = mix(bark, vec3(0.182, 0.149, 0.108), freckle);
		relief = relief * 0.31 - freckle * 0.003;
	} else {
		timber += vec3(0.087, 0.082, 0.064) * mottle.g;
		relief += 0.005 * split;
	}
	float moss = smoothstep(0.51, 0.8, 0.56 * mottle.g + 0.29 * grainy.r + 0.15 * plates.b) * (1.0 - smoothstep(0.3, 2.4, height));
	timber = mix(timber, vec3(0.226, 0.254, 0.132), moss);
	relief += 0.0024 * grainy.g + 0.004 * moss;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float det = dot(dx, a);
	vec3 grad = dFdx(relief) * a + dFdy(relief) * b;
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * grad);
	ALBEDO = timber * (0.72 + 0.22 * mottle.b + 0.34 * grainy.g) * smoothstep(-0.49, 0.35, height);
	ROUGHNESS = 0.94;
	SPECULAR = 0.13;
}
