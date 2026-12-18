shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool birch = false;
varying vec3 wood;
varying vec3 axis;

void vertex() {
	wood = VERTEX;
	axis = NORMAL;
}

void fragment() {
	float height = wood.y;
	float weight = smoothstep(0.33, 0.92, abs(axis.x));
	vec3 mottling = texture(grain, vec2(wood.x * 0.77 + wood.z, height) * vec2(0.028, 0.014)).rgb;
	vec2 uv = vec2(wood.x + mottling.b * 0.045, height);
	vec2 side = vec2(wood.z + mottling.g * 0.045, height);
	vec3 bark = mix(texture(grain, uv * vec2(0.17, 0.038)).rgb, texture(grain, side * vec2(0.17, 0.038)).rgb, weight);
	vec3 grainy = mix(texture(grain, uv * vec2(0.71, 0.24)).rgb, texture(grain, side * vec2(0.71, 0.24)).rgb, weight);
	float furrows = smoothstep(0.19, 0.54, bark.g + 0.22 * (grainy.b - 0.5));
	vec3 timber = mix(vec3(0.122, 0.098, 0.084), vec3(0.334, 0.264, 0.189), furrows);
	if (birch) {
		float marks = texture(grain, uv * vec2(0.056, 0.52)).g;
		float white = smoothstep(0.26, 0.41, marks * 0.6 + mottling.r * 0.4) * smoothstep(0.18, 1.8, height + bark.g);
		timber = mix(timber * 0.7, vec3(0.71, 0.68, 0.59), white);
	} else {
		timber += vec3(0.134, 0.067, 0.025) * smoothstep(3.0, 11.0, height);
	}
	float moss = smoothstep(0.49, 0.8, 0.57 * mottling.g + 0.43 * grainy.r) * (1.0 - smoothstep(0.3, 2.7, height));
	timber = mix(timber, vec3(0.27, 0.31, 0.155), moss);
	ALBEDO = timber * (0.66 + 0.28 * mottling.r + 0.41 * grainy.g) * smoothstep(-0.49, 0.31, height);
	ROUGHNESS = 0.94;
	SPECULAR = 0.13;
}
