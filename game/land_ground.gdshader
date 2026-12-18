shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool stone = false;
varying vec3 world;
varying vec3 slope;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(slope);
	vec3 weights = pow(abs(n), vec3(4.0));
	weights /= dot(weights, vec3(1.0));
	vec2 uv = world.xz + world.y * vec2(0.21, 0.17);
	vec3 broad = texture(grain, uv * 0.002).rgb;
	vec3 patch = texture(grain, uv * 0.012 + broad.rg * 0.004).rgb;
	vec3 grit = texture(grain, uv * 0.11).rgb;
	vec3 sand = texture(grain, uv * 0.44).rgb;
	float flecks = smoothstep(0.74, 0.88, grit.b + 0.18 * (sand.r - 0.5));
	float rock = stone ? 1.0 : 1.0 - smoothstep(0.54, 0.87, n.y + 0.24 * (patch.r - 0.5));
	float wet = 1.0 - smoothstep(-0.02, 0.18, world.y + (grit.r - 0.5) * 0.08);
	float moss = smoothstep(0.4, 0.74, 0.43 * broad.r + 0.44 * patch.g + 0.19 * grit.g);
	float bump = patch.b * 0.014 + grit.r * 0.009 + sand.b * 0.002;
	vec3 base = vec3(0.0);
	if (!stone) {
		float woods = COLOR.r;
		float edge = (patch.b - 0.5) * 0.69 + (grit.b - 0.5) * 0.36;
		float trail = 1.0 - smoothstep(0.25, 1.03, UV.y + edge);
		float gravel = 1.0 - smoothstep(-0.14, 1.6, UV.x + edge);
		vec3 loam = mix(vec3(0.245, 0.188, 0.133), vec3(0.41, 0.332, 0.225), patch.r);
		vec3 grass = mix(vec3(0.34, 0.332, 0.184), vec3(0.235, 0.268, 0.137), broad.b);
		base = mix(grass, loam * 0.81, woods);
		base = mix(base, vec3(0.237, 0.279, 0.139), moss);
		base += flecks * vec3(0.19, 0.125, 0.054);
		base = mix(base, loam * 1.24 + 0.07 * flecks, trail);
		base = mix(base, vec3(0.35, 0.318, 0.276) + 0.14 * flecks, gravel);
		base *= 0.82 + 0.25 * broad.g + 0.17 * patch.b;
		rock = max(rock, smoothstep(9.0, 24.0, world.y + 8.0 * (broad.g - 0.5)));
	}
	if (rock > 0.0) {
		vec3 strata = texture(grain, world.zy * vec2(0.021, 0.076)).rgb * weights.x
			+ texture(grain, world.xz * 0.031).rgb * weights.y
			+ texture(grain, world.xy * vec2(0.021, 0.076)).rgb * weights.z;
		vec3 slab = mix(vec3(0.225, 0.238, 0.232), vec3(0.463, 0.425, 0.362), strata.r);
		slab += (strata.g - 0.5) * 0.122 + 0.08 * flecks;
		float lichen = smoothstep(0.52, 0.81, 0.42 * strata.b + 0.38 * moss + 0.21 * grit.r);
		slab = mix(slab, vec3(0.39, 0.414, 0.225), lichen * smoothstep(0.16, 0.93, n.y));
		base = mix(base, slab, rock);
		bump += rock * 0.022 * strata.g;
	}
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float det = dot(dx, a);
	vec3 grad = dFdx(bump) * a + dFdy(bump) * b;
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * grad);
	ALBEDO = base * (0.735 + 0.28 * grit.r + 0.25 * sand.g) * (1.0 - 0.33 * wet);
	ROUGHNESS = 0.94 - wet * 0.41;
	SPECULAR = 0.18 + wet * 0.21;
}
