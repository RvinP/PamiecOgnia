shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.103,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x), mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x), f.y);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x - .5, 1. - UV.y);
	float t = TIME * .49;
	float h = p.y;
	float wind = h * (.22 + .105 * sin(h*8. - t*1.6));
	p.x -= wind;
	vec2 flow = p * vec2(4., 3.) - vec2(.021*t,t);
	float n = noise(flow);
	float v = .48*n + .29*noise(flow*2.7+n) + .16*noise(flow*7.+n*1.7) + .07*noise(flow*19.);
	float plume = smoothstep(.009, .22, h) * (1. - smoothstep(.29, 1., h));
	float billow = 1. - smoothstep(.02,.117 + .26*h, abs(p.x + .21 * (v-.5)));
	float mist = smoothstep(.35,.76,v) * plume * billow;
	float flare = exp(-12.0 * length(vec2(p.x*1.52, h-.109)));
	ALBEDO = mix(vec3(.39,.43,.45), vec3(1.,.42,.14), exp(-4.3*h));
	ALPHA = (mist*.42 + flare*.36) * (1. - smoothstep(.39,.5,abs(UV.x-.5)));
}
