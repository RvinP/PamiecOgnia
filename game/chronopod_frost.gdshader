shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://game/chronopod_grain.gdshaderinc"

uniform float thaw;
varying vec2 pane;

void vertex() {
	pane = VERTEX.xy - vec2(0.0,1.575);
}

void fragment() {
	float mist = grain(pane*12.0);
	float crystals = grain(pane*122.0);
	float filaments = grain(pane*vec2(392.0,27.0));
	float frost = mist*0.38 + grain(pane*43.0)*0.26 + crystals*0.22 + filaments*0.14;
	float border = min(0.395-length(pane),abs(pane.x)*1.6);
	float ice = smoothstep(0.25,0.64,frost - border*3.1 + (1.0-thaw)*0.53);
	vec3 ray = reflect(-VIEW,NORMAL);
	float glare = 1.0-smoothstep(0.01,0.17,abs(ray.y+0.48*ray.x-0.26));
	float drops = smoothstep(0.75,0.94,crystals*0.64+filaments*0.36);
	ALBEDO = mix(vec3(0.18,0.25,0.255),vec3(0.82,0.87,0.84),ice*(0.58+0.42*crystals)) + glare*0.16 + drops*0.26;
	ALPHA = clamp(0.13 + ice*0.74 + mist*0.08 + drops*0.27 + glare*0.09,0.0,0.94);
}
