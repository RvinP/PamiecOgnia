shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D spray : filter_linear_mipmap, repeat_disable;
uniform bool blades = false;
uniform float breeze = 0.054;
varying vec3 shade;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wind = sin(dot(p.xz, vec2(0.52, 0.33)) + TIME * 1.45) + 0.42 * sin(2.4 * TIME + p.y * 1.7 + p.x);
	VERTEX.xz += vec2(wind, 0.34 * wind) * breeze * (1.0 - UV.y);
	float warmth = 0.5 + 0.5 * sin(base.x * 2.0 + base.z);
	shade = mix(vec3(0.78, 0.88, 0.91), vec3(1.15, 1.05, 0.84), warmth);
	if (blades) {
		VERTEX.y *= 1.0 - smoothstep(27.0, 40.0, distance(CAMERA_POSITION_WORLD, base));
	}
}

void fragment() {
	vec3 leaves = COLOR.rgb * shade;
	if (!blades) {
		vec4 sprig = texture(spray, UV, -0.36);
		ALPHA = sprig.a;
		ALPHA_SCISSOR_THRESHOLD = mix(0.41, 0.22, smoothstep(0.008, 0.057, length(fwidth(UV))));
		leaves *= 0.42 + sprig.r * 0.96;
		leaves = mix(leaves, vec3(0.204, 0.144, 0.084), sprig.g);
	} else {
		ALPHA = 1.0;
		leaves *= 0.89 + 0.22 * (1.0 - abs(UV.x * 2.0 - 1.0));
	}
	vec3 sky = VIEW_MATRIX[1].xyz;
	NORMAL = normalize((dot(NORMAL, sky) < 0.0 ? -NORMAL : NORMAL) + 0.24 * sky);
	ALBEDO = leaves;
	EMISSION = leaves * 0.032;
	ROUGHNESS = 0.92;
	SPECULAR = 0.13;
}
