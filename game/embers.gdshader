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
	float t = TIME * 2.4;
	float wind = noise(vec2(p.y*2.7, t*.36));
	p.x -= p.y * ((wind - .5) * .31 + .12);
	vec2 lift = p * vec2(7.5, 3.5) - vec2(.15*t,t);
	float curl = noise(lift + .7 * noise(lift*2.3));
	float body = .54*curl + .29*noise(lift*2.57+curl) + .13*noise(lift*5.7) + .04*noise(lift*12.);
	float d = length(vec2(p.x*3.1,p.y*1.17));
	float tips = 1.14 - d + (body - .61) * (1.1 + p.y);
	float stream = .57 + .43 * sin(43.*p.x + 7.*curl - 3.*p.y);
	float flame = tips - .28 * stream - .14;
	float lick = smoothstep(.012,.148,flame) * (1. - smoothstep(.71,.99,p.y));
	vec3 coal = vec3(1.,.165,.019);
	vec3 gold = mix(coal,vec3(1.,.64,.125),smoothstep(.06,.43,flame));
	ALBEDO = mix(gold,vec3(1.,.93,.63),smoothstep(.39,.75,flame)) * 1.52;
	ALPHA = (lick + .17*exp(-3.2*d)) * smoothstep(.01,.12,p.y);
}
