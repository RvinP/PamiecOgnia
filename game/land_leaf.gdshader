shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D spray : filter_linear_mipmap, repeat_disable;
uniform bool blades = false;
uniform float breeze = 0.08;
varying float shade;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wind = sin(dot(p.xz, vec2(0.52, 0.33)) + TIME * 1.45) + 0.42 * sin(2.4 * TIME + p.y * 1.7 + p.x);
	VERTEX.xz += vec2(wind, 0.34 * wind) * breeze * (1.0 - UV.y);
	shade = 0.96 + 0.09 * sin(base.x * 2.0 + base.z);
	if (blades) {
		VERTEX.y *= 1.0 - smoothstep(27.0, 40.0, distance(CAMERA_POSITION_WORLD, base));
	}
}

void fragment() {
	vec3 leaves = COLOR.rgb * shade;
	if (!blades) {
		vec2 sprig = texture(spray, UV).ra;
		ALPHA = sprig.y;
		ALPHA_SCISSOR_THRESHOLD = 0.37;
		leaves *= 0.54 + sprig.x * 0.68;
	} else {
		ALPHA = 1.0;
	}
	NORMAL = normalize(mix(NORMAL, VIEW_MATRIX[1].xyz, 0.52));
	ALBEDO = leaves;
	EMISSION = leaves * 0.094;
	ROUGHNESS = 0.92;
	SPECULAR = 0.13;
}
