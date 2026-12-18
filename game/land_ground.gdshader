shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D contact : repeat_disable, filter_linear_mipmap;
uniform sampler2D litter : repeat_enable, filter_linear_mipmap;
uniform bool stone = false;
uniform bool aramis = false;
varying vec3 world;
varying vec3 slope;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(slope);
	vec2 uv = world.xz + world.y * vec2(0.21, 0.17);
	vec3 broad = texture(grain, uv * 0.002).rgb;
	vec3 patch = texture(grain, uv * 0.012 + broad.rg * 0.004).rgb;
	vec3 grit = texture(grain, uv * 0.11 + patch.gb * 0.027).rgb;
	vec3 sand = texture(grain, vec2(uv.x - uv.y, uv.x + uv.y) * 0.43).rgb;
	float flecks = smoothstep(0.74, 0.88, grit.b + 0.18 * (sand.r - 0.5));
	float rock = stone ? 1.0 : 1.0 - smoothstep(0.54, 0.87, n.y + 0.24 * (patch.r - 0.5));
	float wet = 1.0 - smoothstep(-0.06, 0.22, world.y + (grit.r - 0.5) * 0.12 + (patch.g - 0.5) * 0.17);
	float moss = smoothstep(0.4, 0.74, 0.43 * broad.r + 0.44 * patch.g + 0.19 * grit.g);
	float bump = patch.b * 0.014 + grit.r * 0.009 + sand.b * 0.002;
	vec3 base = vec3(0.0);
	if (!stone) {
		float woods = COLOR.r;
		float edge = (patch.b - 0.5) * 0.69 + (grit.b - 0.5) * 0.36;
		float trail = 1.0 - smoothstep(0.21, 1.07, UV.y + edge);
		float gravel = 1.0 - smoothstep(-0.14, 1.6, UV.x + edge);
		float shade = texture(contact, world.xz * (5.0 / 1024.0) + 0.5).r;
		float pocket = smoothstep(0.42, 0.72, 0.47 * broad.b + 0.35 * patch.g + 0.18 * grit.g + 0.19 * woods);
		float bare = smoothstep(0.32, 0.74, 0.42 * woods + 0.43 * patch.b + 0.29 * grit.g + 0.14 * shade);
		vec3 loam;
		vec3 grass;
		vec3 bank;
		if (aramis) {
			loam = mix(vec3(0.218, 0.133, 0.073), vec3(0.51, 0.32, 0.164), patch.r);
			grass = mix(vec3(0.54, 0.419, 0.183), vec3(0.188, 0.276, 0.092), pocket);
			bank = mix(vec3(0.31, 0.217, 0.115), vec3(0.52, 0.405, 0.258), grit.g);
		} else {
			loam = mix(vec3(0.234, 0.145, 0.109), vec3(0.465, 0.35, 0.267), patch.r);
			grass = mix(vec3(0.421, 0.38, 0.215), vec3(0.185, 0.241, 0.129), pocket);
			bank = mix(vec3(0.326, 0.304, 0.27), vec3(0.567, 0.54, 0.454), grit.r);
			rock = max(rock, smoothstep(0.73, 1.0, 0.5 * broad.g + 0.34 * patch.r + 0.2 * grit.b + 0.23 * (1.0 - woods) - 0.4 * trail));
		}
		wet = max(wet, (1.0 - smoothstep(0.2, 4.2, UV.x + edge)) * pocket * 0.77);
		base = mix(grass, loam, bare);
		base = mix(base, vec3(0.196, 0.241, 0.096), moss * pocket);
		base = mix(base, loam * 1.24, trail);
		base = mix(base, bank, gravel);
		base += flecks * vec3(0.11, 0.089, 0.063);
		vec4 scraps = texture(litter, world.xz * 0.193 + broad.gb * 0.103);
		float cover = scraps.a * (1.0 - gravel) * (1.0 - 0.69 * trail) * smoothstep(0.21, 0.74, woods * 0.47 + patch.g * 0.86);
		vec3 dry = mix(vec3(0.24, 0.127, 0.062), vec3(0.65, 0.49, 0.227), scraps.r);
		base = mix(base, dry * (1.0 - 0.42 * scraps.g), cover);
		bump += cover * 0.0045;
		base *= (0.73 + 0.39 * broad.g + 0.24 * patch.b) * (1.0 - 0.55 * shade) * (1.0 - woods * 0.21);
		if (!aramis) {
			rock = max(rock, smoothstep(8.0, 18.0, world.y + 7.0 * (broad.g - 0.5)));
		}
	}
	if (rock > 0.0) {
		vec3 weights = n * n;
		weights *= weights;
		weights /= dot(weights, vec3(1.0));
		vec3 strata = texture(grain, world.zy * vec2(0.021, 0.076)).rgb * weights.x
			+ texture(grain, world.xz * 0.031).rgb * weights.y
			+ texture(grain, world.xy * vec2(0.021, 0.076)).rgb * weights.z;
		vec3 slab;
		if (aramis) {
			slab = mix(vec3(0.172, 0.148, 0.134), vec3(0.425, 0.322, 0.234), strata.r);
		} else {
			float seam = world.y + dot(world.xz, vec2(0.042, -0.024)) + 0.28 * broad.g + 0.08 * patch.r;
			float band = abs(fract(seam * 1.23) - 0.5);
			float joint = (1.0 - smoothstep(0.01, 0.072, band)) * (1.0 - abs(n.y)) * (1.0 - smoothstep(0.02, 0.41, fwidth(seam)));
			slab = mix(vec3(0.308, 0.291, 0.252), vec3(0.661, 0.623, 0.513), strata.r);
			slab *= 1.0 - 0.37 * joint + 0.19 * (strata.b - 0.5);
			bump -= joint * 0.034;
		}
		slab += (strata.g - 0.5) * 0.148 + 0.08 * flecks;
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
	ALBEDO = base * (0.72 + 0.31 * grit.r + 0.25 * sand.g) * (1.0 - 0.39 * wet);
	ROUGHNESS = 0.96 - wet * 0.55;
	SPECULAR = 0.16 + wet * 0.28;
}
