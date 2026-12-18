float grain_hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain_hash(i), grain_hash(i+vec2(1,0)), f.x), mix(grain_hash(i+vec2(0,1)), grain_hash(i+vec2(1,1)), f.x), f.y);
}
