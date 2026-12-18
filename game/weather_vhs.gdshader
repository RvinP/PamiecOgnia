shader_type canvas_item;
render_mode unshaded;

float noise(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void fragment() {
	float frame = mod(floor(TIME * 24.0), 256.0);
	vec2 pixel = floor(FRAGCOORD.xy);
	float grain = noise(pixel + vec2(frame, 2.0 * frame)) - 0.5;
	float flutter = noise(vec2(pixel.y, frame)) - 0.5;
	float signal = 0.052 * grain + 0.011 * flutter - 0.009 * mod(pixel.y, 2.0);
	COLOR = vec4(vec3(step(0.0, signal)), abs(signal));
}
