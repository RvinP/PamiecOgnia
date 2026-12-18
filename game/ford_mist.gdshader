shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.103,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1)), f.x), f.y);
}

void fragment() {
	float t = TIME * (0.18 + UV2.x * 0.04);
	vec2 p = vec2(UV.x * 0.44 - t, UV.y * 3.4 + UV2.x * 17.0);
	float swell = noise(p * 0.59 + vec2(0.0, t * 0.19));
	float curl = noise(p * 1.7 + swell * 1.5);
	float veil = 0.51 * swell + 0.34 * curl + 0.15 * noise(p * 4.3 + curl);
	float height = smoothstep(0.0, 0.16, UV.y) * (1.0 - smoothstep(0.22, 0.99, UV.y));
	float fade = (1.0 - smoothstep(4.5, 10.0, abs(UV.x))) * smoothstep(0.7, 2.8, length(VERTEX));
	NORMAL = VIEW_MATRIX[1].xyz;
	ALBEDO = vec3(0.84, 0.89, 0.91);
	ALPHA = 0.29 * height * fade * smoothstep(0.32, 0.76, veil);
}
