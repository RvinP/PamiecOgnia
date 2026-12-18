shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec2 wind_direction = vec2(0.);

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
	if (wind_direction == vec2(0.)) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	} else {
		float h = 1. - UV.y;
		float gust = sin(8. * h - 1.54 * TIME);
		vec3 downwind = vec3(wind_direction.x, 0., wind_direction.y);
		vec3 crosswind = vec3(-downwind.z, 0., downwind.x);
		float drift = 5.2 * h * h * (1.55 - .55 * h);
		float lift = VERTEX.y * length(MODEL_MATRIX[1].xyz) + h * (.75 - 1.4 * h);
		vec3 center = downwind * drift + vec3(0., lift, 0.);
		center += h * (crosswind * (.21 * gust + .085 * sin(14. * h - TIME * 2.8)) + vec3(0., .14 * gust, 0.));
		vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0., INV_VIEW_MATRIX[0].z));
		float slope = 5.2 * h * (3.1 - 1.65 * h) * dot(downwind, right);
		vec3 across = normalize(right * (3.8 - 2.8 * h) - vec3(0., slope, 0.));
		VERTEX = center + across * VERTEX.x;
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1.,0.,0.,0.), vec4(0.,1.,0.,0.), vec4(0.,0.,1.,0.), MODEL_MATRIX[3]);
	}
}

void fragment() {
	vec2 p = vec2(UV.x - .5, 1. - UV.y);
	bool bent = wind_direction != vec2(0.);
	float t = TIME * (bent ? .65 : .49);
	float h = p.y;
	if (!bent) {
		p.x -= h * (.22 + .105 * sin(h*8. - t*1.6));
	}
	vec2 flow = p * vec2(4., 3.) - vec2(.021*t,t);
	float n = noise(flow);
	float v = .48*n + .29*noise(flow*2.7+n) + .16*noise(flow*7.+n*1.7) + .07*noise(flow*19.);
	float plume = smoothstep(.009, .22, h) * (1. - smoothstep(.29, 1., h));
	float billow = 1. - smoothstep(.02,.117 + .26*h, abs(p.x + .21 * (v-.5)));
	float mist = smoothstep(.35,.76,v) * plume * billow;
	if (bent) {
		float trail = 1. - smoothstep(.57, 1., h);
		mist = (.68 + 1.1 * smoothstep(.28, .75, v)) * billow * smoothstep(.035, .21, h) * trail;
	}
	float flare = exp(-12.0 * length(vec2(p.x*1.52, h-.109)));
	vec3 ash = bent ? mix(vec3(.21,.17,.14), vec3(.87,.86,.81), smoothstep(.26,.7,v)) : vec3(.39,.43,.45);
	ALBEDO = mix(ash, vec3(1.,.42,.14), exp(-4.3*h));
	ALPHA = (mist*.42 + flare*.36) * (1. - smoothstep(.39,.5,abs(UV.x-.5)));
}
