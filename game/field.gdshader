shader_type spatial;

uniform vec3 tint : source_color;
uniform bool timber;
uniform bool boulder;
uniform bool burned;
varying vec3 local;
varying vec3 offset;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 id = floor(p);
	vec3 f = smoothstep(vec3(0.), vec3(1.), fract(p));
	vec3 a = vec3(1.,0.,0.);
	float low = mix(mix(hash(id), hash(id+a), f.x), mix(hash(id+a.yxz), hash(id+a.xxy), f.x), f.y);
	id.z += 1.;
	float high = mix(mix(hash(id), hash(id+a), f.x), mix(hash(id+a.yxz), hash(id+a.xxy), f.x), f.y);
	return mix(low, high, f.z);
}

void vertex() {
	offset = MODEL_MATRIX[3].xyz;
	if (boulder) {
		VERTEX *= 0.78 + 0.5 * noise(VERTEX * 3.2 + offset);
		VERTEX.y = clamp(VERTEX.y, -0.37, 0.35 + 0.19 * VERTEX.x);
	} else if (timber) {
		VERTEX.xz *= 0.83 + 0.31 * noise(VERTEX * vec3(33., 3., 33.) + offset);
	}
	local = VERTEX;
}

void fragment() {
	vec3 p = local * (timber ? vec3(35., 3., 35.) : vec3(3., 4., 3.)) + fract(offset * 0.17) * 3.;
	float mass = noise(p);
	float seam = noise(p * 2.8 + mass);
	float grain = noise(p * 9.7);
	float relief = mass * 0.41 + seam * 0.42 + grain * 0.17;
	vec2 grit = vec2(dFdx(relief), dFdy(relief));
	NORMAL = normalize(NORMAL - vec3(grit * vec2(0.8,-0.8), 0.));
	float base = smoothstep(0.2,0.86,relief);
	ALBEDO = tint * (0.39 + 0.83 * base + 0.17 * grain);
	ROUGHNESS = 0.95 - 0.14 * base;
	SPECULAR = 0.22;
	if (burned) {
		float cracks = smoothstep(0.82, 0.97, seam + grain * 0.23);
		float charred = smoothstep(-0.25, 0.23, local.y + (mass - 0.65) * 0.23);
		ALBEDO *= 1.0 - 0.76 * charred;
		EMISSION = vec3(1.0,0.11,0.012) * charred * (0.027 + 1.36 * cracks) * (0.78 + 0.22 * sin(TIME * 4.0 + offset.z * 41.0));
	}
}
