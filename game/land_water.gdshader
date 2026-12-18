shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool aramis = false;

void fragment() {
	vec2 uv = UV * vec2(0.018, 0.045);
	vec2 flow = vec2(TIME * (aramis ? 0.006 : 0.014), 0.0);
	vec3 wave = texture(grain, uv - flow).rgb;
	vec3 riffle = texture(grain, uv * 3.1 - flow * 2.4 + (wave.rg - 0.5) * 0.012).rgb;
	float depth = smoothstep(0.0, 0.96, COLOR.r);
	vec2 swell = (wave.gr - 0.5) * 0.10 + (riffle.bg - 0.5) * 0.065;
	vec3 n = normalize(vec3(swell.x, 1.0, swell.y));
	NORMAL = mat3(VIEW_MATRIX) * n;
	vec3 reflection = reflect(-VIEW, NORMAL) * mat3(VIEW_MATRIX);
	float fresnel = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.5);
	float trees = texture(grain, reflection.xz * 0.052 + UV * 0.001).r;
	float canopy = smoothstep(0.06, 0.52, reflection.y - trees * 0.18);
	vec3 sky = mix(vec3(0.19, 0.25, 0.215), vec3(0.57, 0.66, 0.70), canopy);
	vec3 pool = aramis ? mix(vec3(0.421, 0.322, 0.181), vec3(0.19, 0.191, 0.101), depth)
		: mix(vec3(0.282, 0.324, 0.27), vec3(0.076, 0.162, 0.166), depth);
	float lace = smoothstep(aramis ? 0.82 : 0.7, 0.95, 0.68 * riffle.r + 0.32 * wave.r) * (1.0 - depth);
	ALBEDO = pool + 0.38 * lace;
	EMISSION = sky * (0.18 + 0.63 * fresnel);
	ALPHA = mix(0.43, 0.88, max(depth, fresnel)) + 0.10 * lace;
	ROUGHNESS = 0.19;
	SPECULAR = 0.55;
}
