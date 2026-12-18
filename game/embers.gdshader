shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 200.0), vec2(127.1, 311.7))) * 43758.545);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x), mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x), f.y);
}

void fragment() {
	vec2 p = vec2(UV.x - .5, 1. - UV.y);
	float t = TIME * 3.8;
	float wind = noise(vec2(p.y*2.7, t*.36));
	p.x += p.y * (wind - .5) * .55;
	float n = noise(p * vec2(8.,4.) - vec2(.15*t, t)) + noise(p * 21. - vec2(0,t*2.4))*.42;
	float fire = 1. - length(vec2(p.x*3.1, p.y*1.52)) + .66 * (n - .88);
	ALBEDO = mix(vec3(1.,.12,.012), vec3(1.,.88,.43), smoothstep(.18,.92,fire)) * 1.5;
	ALPHA = smoothstep(.0,.24,fire) * smoothstep(0.,.1,p.y);
}
