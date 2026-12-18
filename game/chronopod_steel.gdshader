shader_type spatial;
#include "res://game/chronopod_grain.gdshaderinc"

uniform vec4 signal_tint : source_color;
varying vec2 plate;

void vertex() {
	plate = VERTEX.xy + VERTEX.z * vec2(0.69, -0.74);
}

void fragment() {
	float grit = grain(plate*403.0);
	float scale = grain(plate*56.0);
	float stain = grain(plate*8.0)*0.5 + scale*0.31 + grit*0.19;
	float grooves = grain(vec2(plate.x*16.0, (plate.y-0.22*plate.x)*530.0));
	float wet = grain(plate*vec2(143.0,6.0));
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 dye = COLOR.rgb * (1.11 - stain*0.35 + (grit-0.5)*0.44 + (wet-0.5)*0.1);
	if (COLOR.a > 0.95) {
		ALBEDO = signal_tint.rgb * 0.28;
		EMISSION = signal_tint.rgb * (1.18-rim*0.4);
	} else {
		float enamel = step(0.75,COLOR.a);
		float metal = step(0.2,COLOR.a) * (1.0-enamel);
		float bare = smoothstep(0.41,0.7,stain) * step(0.5,COLOR.a);
		float scratch = smoothstep(0.86,0.97,grooves)*smoothstep(0.27,0.81,scale);
		float scuff = max(bare*0.81,scratch*0.58)*metal;
		float rust = smoothstep(0.61,0.8,stain+0.16*(wet-0.5))*(1.0-scuff)*metal;
		dye = mix(dye,vec3(0.39,0.21,0.115)*(grit+0.42),rust);
		dye = mix(dye,vec3(0.76,0.76,0.69),scuff);
		dye = mix(dye,vec3(0.18,0.19,0.17),enamel*smoothstep(0.65,0.78,stain));
		ALBEDO = dye;
		METALLIC = (0.44 + 0.32*scuff - 0.3*rust)*metal;
		ROUGHNESS = clamp(0.55 + 0.27*rust - 0.3*scuff + (grit-0.5)*0.29,0.17,0.94);
		EMISSION = dye*(0.16 + 0.25*rim*rim*metal + 0.17*enamel + 0.12*scuff);
	}
}
