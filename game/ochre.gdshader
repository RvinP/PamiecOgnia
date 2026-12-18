shader_type spatial;
render_mode depth_prepass_alpha;

float grit(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.103,.0973));
	q += dot(q,q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float digit(vec2 p, vec2 a, vec2 b, float r) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0., 1.);
	return length(p - a - t * ab) - r * (1.0 - 0.27 * t);
}

void fragment() {
	vec2 p = UV - vec2(.51,.64);
	float salt = grit(floor(UV * 134.));
	float pigment = grit(floor(UV * 43.)) * 0.35 + 0.65 * salt;
	float mark = length((p + vec2(.01,0.)) * vec2(1.0, 0.93)) - 0.231;
	mark = min(mark, digit(p, vec2(-.15,.048),vec2(-.367,-.144),.064));
	mark = min(mark, digit(p, vec2(-.152,-.089),vec2(-.21,-.467),.053));
	mark = min(mark, digit(p, vec2(-.046,-.131),vec2(-.051,-.523),.054));
	mark = min(mark, digit(p, vec2(.058,-.134),vec2(.114,-.481),.05));
	mark = min(mark, digit(p, vec2(.155,-.078),vec2(.246,-.369),.046));
	float gap = length((p - vec2(.023,.011)) * vec2(1.3,1.)) - .112;
	ALPHA = (1. - smoothstep(-.013,.018,mark + .039 * (pigment - .5))) * smoothstep(.08,.47,pigment + min(0.,gap) * 2.4);
	ALBEDO = vec3(.39,.085,.025) * (.5 + pigment);
	ROUGHNESS = 1.0;
}
